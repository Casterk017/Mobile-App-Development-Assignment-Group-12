import 'dart:async';

import '../../../../Database/database.dart';
import '../models/chat_message_ui_model.dart';
import '../models/pending_chat_message.dart';
import 'student_chat_gateway.dart';
import 'student_chat_outbox.dart';

/// Adds a durable sending queue while retaining existing history/moderation APIs.
class QueuedStudentChatGateway implements StudentChatGateway {
  QueuedStudentChatGateway({required this.delegate, required this.outbox});
  final StudentChatGateway delegate;
  final StudentChatOutbox outbox;
  @override
  Future<StudentChatRoom> openCommunity(String studentId) async => _QueuedRoom(
    studentId,
    'community',
    () => delegate.openCommunity(studentId),
    outbox,
  );
  @override
  Future<StudentChatRoom> openDepartment(
    String studentId,
    SupportDepartment department,
  ) async => _QueuedRoom(
    studentId,
    department.name,
    () => delegate.openDepartment(studentId, department),
    outbox,
  );
}

class _QueuedRoom implements StudentChatRoom {
  _QueuedRoom(this.owner, this.key, this.open, this.outbox);
  final String owner, key;
  final Future<StudentChatRoom> Function() open;
  final StudentChatOutbox outbox;
  StudentChatRoom? _delegate;
  Future<StudentChatRoom>? _opening;
  void _check() {
    if (outbox.currentUserId() != owner)
      throw StateError('Chat queue session changed.');
  }

  Future<StudentChatRoom> _room() async {
    _check();
    if (_delegate != null) return _delegate!;
    try {
      _delegate = await (_opening ??= open());
      _check();
      return _delegate!;
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  @override
  Future<ChatMessagePage> load({ChatMessageUiModel? before}) async {
    _check();
    final started = DateTime.now().toUtc();
    ChatMessagePage page;
    try {
      page = await (await _room()).load(before: before);
    } catch (error) {
      _check();
      if (!OfflineCacheService.isOfflineNetworkError(error)) rethrow;
      page = const ChatMessagePage(
        messages: [],
        hasOlder: false,
        offline: true,
      );
    }
    _check();
    await outbox.reload();
    if (!page.offline && before == null) await outbox.reconcile(key, started);
    final records = {for (final message in page.messages) message.id: message};
    if (before == null) {
      for (final pending in outbox.forRoom(key)) {
        records.putIfAbsent(pending.id, () => pending.message);
      }
    }
    return ChatMessagePage(
      messages: records.values.toList(),
      hasOlder: page.hasOlder,
      offline: page.offline,
      syncedAt: page.syncedAt,
    );
  }

  @override
  Future<ChatMessageUiModel> send(String text) {
    _check();
    return outbox.enqueue(owner, key, text);
  }

  @override
  Future<void> report(ChatMessageUiModel message) async {
    if (message.delivery != MessageDelivery.delivered)
      throw StateError('Message is not submitted.');
    await (await _room()).report(message);
  }

  @override
  Future<void> block(String senderId) async => (await _room()).block(senderId);
  @override
  StudentChatSubscription subscribe({
    required void Function(ChatMessageUiModel) onInsert,
    required void Function(String) onDelete,
    required void Function(ChatLiveStatus) onStatus,
  }) {
    return _QueuedSubscription(
      room: this,
      onInsert: onInsert,
      onDelete: onDelete,
      onStatus: onStatus,
    );
  }
}

class _QueuedSubscription implements StudentChatSubscription {
  _QueuedSubscription({
    required this.room,
    required this.onInsert,
    required this.onDelete,
    required this.onStatus,
  }) {
    room.outbox.addListener(_changed);
    _changed();
    unawaited(_connect());
  }
  final _QueuedRoom room;
  final void Function(ChatMessageUiModel) onInsert;
  final void Function(String) onDelete;
  final void Function(ChatLiveStatus) onStatus;
  bool active = true, _connecting = false;
  StudentChatSubscription? _live;
  Map<String, PendingChatMessage> _previous = {};
  void _changed() {
    if (!active) return;
    try {
      room._check();
      final rows = {
        for (final row in room.outbox.forRoom(room.key)) row.id: row,
      };
      for (final row in rows.values) {
        final old = _previous[row.id];
        if (old == null ||
            old.delivery != row.delivery ||
            old.serverTime != row.serverTime)
          onInsert(row.message);
      }
      for (final old in _previous.values) {
        if (!rows.containsKey(old.id) && old.pending) onDelete(old.id);
      }
      _previous = rows;
      if (_live == null && rows.values.any((r) => !r.pending))
        unawaited(_connect());
    } catch (_) {
      if (active) onStatus(ChatLiveStatus.interrupted);
    }
  }

  Future<void> _connect() async {
    if (!active || _connecting || _live != null) return;
    _connecting = true;
    try {
      final delegate = await room._room();
      if (!active) return;
      _live = delegate.subscribe(
        onInsert: (message) {
          if (active) onInsert(message);
        },
        onDelete: (id) {
          if (active) onDelete(id);
        },
        onStatus: (status) {
          if (active) onStatus(status);
        },
      );
    } catch (_) {
      if (active) onStatus(ChatLiveStatus.interrupted);
    } finally {
      _connecting = false;
    }
  }

  @override
  Future<void> cancel() async {
    active = false;
    room.outbox.removeListener(_changed);
    await _live?.cancel();
  }
}
