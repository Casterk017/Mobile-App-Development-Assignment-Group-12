import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../my_reports/models/report_ui_model.dart';
import '../../my_reports/view_models/my_reports_view_model.dart';
import '../data/student_activity_gateway.dart';
import '../models/student_popup_event.dart';
import '../../community_chat/models/chat_message_ui_model.dart';

class ReportNotice {
  const ReportNotice(this.report, this.update);
  final ReportUiModel report;
  final ReportUpdate update;
  String get id => jsonEncode([
    report.databaseId ?? report.id,
    update.id ?? update.at.toUtc().toIso8601String(),
    update.status.name,
  ]);
}

/// Account-scoped device read markers; report/chat content stays on Supabase.
class StudentActivityController extends ChangeNotifier
    with WidgetsBindingObserver {
  StudentActivityController({
    required this.studentId,
    required this.reports,
    required this.gateway,
    required this.read,
    required this.write,
    this.pollInterval = const Duration(seconds: 30),
  }) {
    reports.addListener(_reportsChanged);
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    ready = _start();
  }
  final String studentId;
  final MyReportsViewModel reports;
  final StudentActivityGateway gateway;
  final Future<String?> Function(String) read;
  final Future<void> Function(String, String) write;
  final Duration pollInterval;
  late final Future<void> ready;
  String get _key => 'campussafe.student.$studentId.activity.v1';
  final _positions = <String, MessagePosition>{};
  final _seenNotices = <String>{};
  final _knownNoticeIds = <String>{};
  final _knownRoomMessageIds = <String, String>{};
  final _knownRoomUnreadCounts = <String, int>{};
  final _popups = StreamController<StudentPopupEvent>.broadcast();
  bool _storageLoaded = false;
  bool _reportBaselineCaptured = false;
  bool _chatBaselineCaptured = false;
  Map<String, int> _counts = {};
  Map<String, ChatMessageUiModel?> _previews = {};
  bool hasInboxPreviews = false;
  bool previewError = false;
  Stream<StudentPopupEvent> get popups => _popups.stream;
  ChatMessageUiModel? previewFor(String room) => _previews[room];
  bool hasPreviewFor(String room) => _previews.containsKey(room);
  bool _closed = false, _foreground = true, _busy = false, _again = false;
  bool loading = true, hasError = false, storageError = false;
  String? _openRoom;
  bool _readDisplayedOnly = false;
  MessagePosition? _displayedThrough;
  int _roomRevision = 0;
  Timer? _poll, _debounce;
  Future<void> Function()? _cancel;
  Future<void> _writes = Future.value();
  int unreadFor(String room) => _counts[room] ?? 0;
  int get unreadChats => _counts.values.fold(0, (a, b) => a + b);
  bool isUnread(ReportNotice notice) => !_seenNotices.contains(notice.id);
  List<ReportNotice> get notifications {
    final result = <ReportNotice>[];
    for (final report in reports.studentReports) {
      if (report.studentId != studentId ||
          report.submissionState != SubmissionState.submitted)
        continue;
      for (final update in report.updates) {
        // The insert trigger creates this initial acknowledgement at submitted_at.
        // Status transitions AND subsequent staff notes are genuine updates.
        if (!update.at.isAfter(report.submittedAt!)) continue;
        result.add(ReportNotice(report, update));
      }
    }
    result.sort((a, b) => b.update.at.compareTo(a.update.at));
    final unique = <String>{};
    return result.where((n) => unique.add(n.id)).toList(growable: false);
  }

  int get unreadNotifications => notifications.where(isUnread).length;
  Future<void> _start() async {
    try {
      final raw = await read(_key);
      if (_closed) return;
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        for (final entry
            in (data['rooms'] as Map<String, dynamic>? ?? {}).entries) {
          try {
            _positions[entry.key] = MessagePosition.fromJson(
              entry.value as Map<String, dynamic>,
            );
          } catch (_) {
            /* One damaged marker must not hide other unread rooms. */
          }
        }
        _seenNotices.addAll(
          (data['notices'] as List? ?? []).whereType<String>(),
        );
      }
    } catch (_) {
      storageError = true;
    }
    if (_closed) return;
    _storageLoaded = true;
    _syncReportPopups();
    loading = false;
    notifyListeners();
    if (_foreground) _connect();
    await refresh();
  }

  void _reportsChanged() {
    if (_closed) return;
    _syncReportPopups();
    notifyListeners();
  }

  void _syncReportPopups() {
    if (!_storageLoaded || reports.loading) return;
    final current = notifications;
    if (!_reportBaselineCaptured) {
      for (final notice in current) {
        _knownNoticeIds.add(notice.id);
      }
      _reportBaselineCaptured = true;
      return;
    }
    for (final notice in current.reversed) {
      if (_knownNoticeIds.add(notice.id) && isUnread(notice)) {
        _emitPopup(StudentPopupEvent.reportUpdate(notice));
      }
    }
  }

  void _syncChatPopups({
    required Map<String, int> counts,
    required Map<String, ChatMessageUiModel?> previews,
    required bool hasPreviews,
  }) {
    if (!_chatBaselineCaptured) {
      for (final entry in previews.entries) {
        final msg = entry.value;
        if (msg != null) _knownRoomMessageIds[entry.key] = msg.id;
      }
      _knownRoomUnreadCounts
        ..clear()
        ..addAll(counts);
      _chatBaselineCaptured = true;
      return;
    }

    if (hasPreviews) {
      for (final entry in previews.entries) {
        final roomKey = entry.key;
        final msg = entry.value;
        if (msg == null) continue;
        final prevId = _knownRoomMessageIds[roomKey];
        _knownRoomMessageIds[roomKey] = msg.id;
        final unreadCount = counts[roomKey] ?? 0;
        if (prevId != msg.id &&
            msg.senderId != studentId &&
            unreadCount > 0 &&
            _openRoom != roomKey) {
          _emitPopup(
            StudentPopupEvent.chatMessage(roomKey: roomKey, message: msg),
          );
        }
      }
    } else {
      for (final entry in counts.entries) {
        final roomKey = entry.key;
        final prevCount = _knownRoomUnreadCounts[roomKey] ?? 0;
        if (entry.value > prevCount && _openRoom != roomKey) {
          _emitPopup(StudentPopupEvent.chatMessage(roomKey: roomKey));
        }
      }
    }
    _knownRoomUnreadCounts
      ..clear()
      ..addAll(counts);
  }

  void _emitPopup(StudentPopupEvent event) {
    if (_closed || _popups.isClosed) return;
    _popups.add(event);
  }

  void markNotificationsRead(Iterable<ReportNotice> notices) {
    var changed = false;
    for (final n in notices) {
      changed = _seenNotices.add(n.id) || changed;
    }
    if (changed && !_closed) {
      _persist();
      notifyListeners();
    }
  }

  void openRoom(
    String key, {
    bool readDisplayedOnly = false,
    MessagePosition? displayedThrough,
  }) {
    if (_closed) return;
    if (_openRoom == key &&
        _readDisplayedOnly == readDisplayedOnly &&
        (_displayedThrough == null && displayedThrough == null ||
            _displayedThrough != null &&
                displayedThrough != null &&
                _displayedThrough!.compareTo(displayedThrough) == 0))
      return;
    _openRoom = key;
    _readDisplayedOnly = readDisplayedOnly;
    _displayedThrough = displayedThrough;
    ++_roomRevision;
    unawaited(ready.then((_) => refresh()));
  }

  void closeRoom() {
    _openRoom = null;
    ++_roomRevision;
  }

  Future<void> refresh() async {
    if (_closed || !_foreground) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        final revision = _roomRevision;
        final rooms = await gateway.rooms(studentId);
        if (_closed || !_foreground) return;
        final counts = <String, int>{};
        final previews = <String, ChatMessageUiModel?>{};
        final previewGateway = gateway is StudentRoomPreviewGateway
            ? gateway as StudentRoomPreviewGateway
            : null;
        var failedPreview = false;
        for (final room in rooms) {
          if (_closed || !_foreground) return;
          var position = _positions[room.id];
          if (_openRoom == room.key && revision == _roomRevision) {
            final latest = _readDisplayedOnly
                ? _displayedThrough
                : await gateway.latestIncoming(studentId, room);
            if (_closed || !_foreground) return;
            // Closing a room while a request runs must never mark unseen messages read.
            if (_openRoom == room.key &&
                revision == _roomRevision &&
                latest != null &&
                (position == null || latest.compareTo(position) > 0)) {
              position = latest;
              _positions[room.id] = latest;
              _persist();
            }
          }
          final count = await gateway.unread(studentId, room, position);
          counts[room.key] = (counts[room.key] ?? 0) + count;
          if (previewGateway != null) {
            try {
              final preview = await previewGateway.latestMessage(
                studentId,
                room,
              );
              if (_closed || !_foreground) return;
              final previous = previews[room.key];
              if (!previews.containsKey(room.key) ||
                  preview != null &&
                      (previous == null ||
                          preview.sentAt.isAfter(previous.sentAt) ||
                          preview.sentAt == previous.sentAt &&
                              preview.id.compareTo(previous.id) > 0)) {
                previews[room.key] = preview;
              }
            } catch (_) {
              failedPreview = true;
              if (_previews.containsKey(room.key))
                previews[room.key] = _previews[room.key];
            }
          }
        }
        if (_closed || !_foreground) return;
        if (revision != _roomRevision) {
          _again = true;
          continue;
        }
        _counts = counts;
        if (previewGateway != null) {
          _previews = previews;
          hasInboxPreviews = true;
          previewError = failedPreview;
        }
        _syncChatPopups(
          counts: counts,
          previews: previews,
          hasPreviews: previewGateway != null,
        );
        hasError = false;
        loading = false;
        notifyListeners();
      } while (_again && !_closed && _foreground);
    } catch (_) {
      if (!_closed) {
        hasError = true;
        loading = false;
        notifyListeners();
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> reload() async {
    await Future.wait([refresh(), reports.refresh()]);
  }

  void _changed() {
    if (_closed || !_foreground) return;
    // Coalesce reports + timeline events from the same admin transaction.
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(reload()),
    );
  }

  void _connect() {
    try {
      _cancel = gateway.watch(studentId, _changed);
    } catch (_) {
      hasError = true;
    }
    _poll?.cancel();
    // Recovery if a table is not published or a websocket event is missed.
    _poll = Timer.periodic(pollInterval, (_) => unawaited(reload()));
  }

  void _disconnect() {
    _poll?.cancel();
    _debounce?.cancel();
    final cancel = _cancel;
    _cancel = null;
    if (cancel != null) unawaited(cancel().catchError((Object _) {}));
  }

  void _persist() {
    final value = jsonEncode({
      'rooms': _positions.map((k, v) => MapEntry(k, v.toJson())),
      'notices': _seenNotices.toList(),
    });
    _writes = _writes.then((_) async {
      try {
        await write(_key, value);
      } catch (_) {
        if (!_closed) {
          storageError = true;
          notifyListeners();
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground || _closed) return;
    _foreground = foreground;
    ++_roomRevision;
    if (foreground) {
      _connect();
      unawaited(reload());
    } else {
      _disconnect();
    }
  }

  @override
  void dispose() {
    _closed = true;
    _disconnect();
    unawaited(_popups.close());
    reports.removeListener(_reportsChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
