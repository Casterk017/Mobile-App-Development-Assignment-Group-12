import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/chat_message_ui_model.dart';

/// A connected send callback must return the service-confirmed message.
class CommunityChatViewModel extends ChangeNotifier {
  CommunityChatViewModel({
    required this.currentStudentId,
    required this.currentAlias,
    required List<ChatMessageUiModel> messages,
    this.sendMessage,
    this.queueOffline = false,
    this.retryQueuedMessage,
    this.removeQueuedMessage,
    this.loadMessages,
    this.loadPage,
    this.reportMessage,
    this.blockSender,
    this.reconnectLive,
    bool initialLoading = false,
    bool initialError = false,
  }) : assert(loadMessages == null || loadPage == null),
       _messages = List.of(messages),
       _loading = initialLoading,
       _hasError = initialError;

  final bool queueOffline;
  final Future<void> Function(String id)? retryQueuedMessage,
      removeQueuedMessage;
  final String currentStudentId;
  final String currentAlias;
  final Future<ChatMessageUiModel> Function(String text)? sendMessage;
  final Future<List<ChatMessageUiModel>> Function()? loadMessages;
  final Future<ChatMessagePage> Function(ChatMessageUiModel? before)? loadPage;
  final Future<void> Function(ChatMessageUiModel message)? reportMessage;
  final Future<void> Function(String senderId)? blockSender;
  final Future<void> Function()? reconnectLive;
  final _blockedSenders = <String>{};
  final _deletedIds = <String>{};
  // Exactly one history read runs at a time. Live changes received during it
  // override the HTTP snapshot so old responses cannot undo inserts/deletions.
  final _readChanges = <String, ChatMessageUiModel?>{};
  List<ChatMessageUiModel> _messages;
  bool _loading, _hasError;
  bool _hasOlder = false, _loadingOlder = false, _olderError = false;
  bool _sending = false, _disposed = false, _syncing = false;
  bool _syncRequested = false, _refreshRequested = false, _reading = false;
  int _localSequence = 0;
  ChatLiveStatus _liveStatus = ChatLiveStatus.off;

  bool offline = false;
  DateTime? syncedAt;
  bool get demoMode => sendMessage == null;
  bool get loading => _loading;
  bool get hasError => _hasError;
  bool get sending => _sending;
  bool get syncing => _syncing;
  bool get hasLoader => loadPage != null || loadMessages != null;
  bool get hasOlder => _hasOlder;
  bool get loadingOlder => _loadingOlder;
  bool get olderError => _olderError;
  ChatLiveStatus get liveStatus => _liveStatus;
  List<ChatMessageUiModel> get messages =>
      List.unmodifiable(List<ChatMessageUiModel>.of(_messages)..sort(_compare));
  static int _compare(ChatMessageUiModel a, ChatMessageUiModel b) {
    final time = a.sentAt.compareTo(b.sentAt);
    return time == 0 ? a.id.compareTo(b.id) : time;
  }

  void setLiveStatus(ChatLiveStatus status) {
    if (_disposed || status == _liveStatus) return;
    _liveStatus = status;
    notifyListeners();
  }

  void receiveMessage(ChatMessageUiModel message) {
    if (_disposed ||
        _blockedSenders.contains(message.senderId) ||
        _deletedIds.contains(message.id)) {
      return;
    }
    if (_reading) _readChanges[message.id] = message;
    _messages = _unique([..._messages, message]);
    notifyListeners();
  }

  void removeMessage(String id) {
    if (_disposed) return;
    _deletedIds.add(id);
    if (_reading) _readChanges[id] = null;
    _messages.removeWhere((message) => message.id == id);
    notifyListeners();
  }

  Future<bool> send(String text) async {
    final trimmed = text.trim();
    if (_disposed ||
        (offline && !queueOffline) ||
        _loading ||
        _loadingOlder ||
        _sending ||
        trimmed.isEmpty ||
        trimmed.length > 1000) {
      return false;
    }
    _sending = true;
    notifyListeners();
    try {
      final message = sendMessage == null
          ? ChatMessageUiModel(
              id: 'local-${DateTime.now().microsecondsSinceEpoch}-${_localSequence++}',
              senderId: currentStudentId,
              senderAlias: currentAlias,
              text: trimmed,
              sentAt: DateTime.now(),
            )
          : await sendMessage!(trimmed);
      if (_disposed) return false;
      final latest = _messages.where((m) => m.id == message.id);
      if (message.delivery != MessageDelivery.queued ||
          latest.isEmpty ||
          latest.single.delivery == MessageDelivery.queued) {
        receiveMessage(message);
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (!_disposed) {
        _sending = false;
        notifyListeners();
        _drainPending();
      }
    }
  }

  void replaceMessages(List<ChatMessageUiModel> messages) {
    if (_disposed) return;
    _messages = _unique(messages);
    _hasError = false;
    notifyListeners();
  }

  Future<ChatMessagePage> _page([ChatMessageUiModel? before]) async =>
      loadPage != null
      ? await loadPage!(before)
      : ChatMessagePage(messages: await loadMessages!(), hasOlder: false);
  void _beginRead() {
    _reading = true;
    _readChanges.clear();
  }

  void _commit(Iterable<ChatMessageUiModel> records) {
    final merged = {for (final record in records) record.id: record};
    for (final change in _readChanges.entries) {
      if (change.value == null) {
        merged.remove(change.key);
      } else {
        merged[change.key] = change.value!;
      }
    }
    _messages = _unique(merged.values);
  }

  void _endRead() {
    _reading = false;
    _readChanges.clear();
  }

  Future<void> refresh() async {
    if (_disposed || !hasLoader) return;
    if (_syncing || _loadingOlder || _sending) {
      _refreshRequested = true;
      return;
    }
    if (_loading) return;
    _loading = true;
    _hasError = false;
    _beginRead();
    notifyListeners();
    try {
      final page = await _page();
      if (!_disposed) {
        offline = page.offline;
        syncedAt = page.syncedAt;
        _commit(page.messages);
        _hasOlder = page.hasOlder;
        _olderError = false;
      }
    } catch (_) {
      if (!_disposed) _hasError = true;
    } finally {
      _endRead();
      if (!_disposed) {
        _loading = false;
        notifyListeners();
        _drainPending();
      }
    }
  }

  /// Re-read the displayed history after joining/rejoining the subscription.
  /// This recovers missed messages and moderation deletions without discarding
  /// already loaded older pages or clearing the student's draft.
  Future<void> synchronize() async {
    if (_disposed || !hasLoader || _liveStatus == ChatLiveStatus.paused) return;
    if (_loading || _loadingOlder || _sending || _syncing) {
      _syncRequested = true;
      return;
    }
    _syncing = true;
    _syncRequested = false;
    _beginRead();
    notifyListeners();
    final boundary = messages.isEmpty ? null : messages.first;
    try {
      final records = <ChatMessageUiModel>[];
      final ids = <String>{};
      ChatMessageUiModel? cursor;
      late ChatMessagePage page;
      do {
        page = await _page(cursor);
        if (_disposed) return;
        offline = page.offline;
        syncedAt = page.syncedAt;
        final sorted = List<ChatMessageUiModel>.of(page.messages)
          ..sort(_compare);
        if (page.hasOlder && sorted.isEmpty) {
          throw StateError('Incomplete chat history.');
        }
        for (final record in sorted) {
          if (!ids.add(record.id)) {
            throw StateError('Chat pagination did not advance.');
          }
          records.add(record);
        }
        cursor = sorted.isEmpty ? null : sorted.first;
      } while (loadPage != null &&
          boundary != null &&
          page.hasOlder &&
          cursor != null &&
          _compare(cursor, boundary) > 0);
      _commit(records);
      _hasOlder = page.hasOlder;
      _hasError = false;
    } catch (_) {
      if (!_disposed) setLiveStatus(ChatLiveStatus.interrupted);
    } finally {
      _endRead();
      if (!_disposed) {
        _syncing = false;
        notifyListeners();
        _drainPending();
      }
    }
  }

  List<ChatMessageUiModel> _unique(Iterable<ChatMessageUiModel> records) => {
    for (final record in records)
      if (!_blockedSenders.contains(record.senderId) &&
          !_deletedIds.contains(record.id))
        record.id: record,
  }.values.toList();

  Future<void> loadOlder() async {
    if (_disposed ||
        loadPage == null ||
        !_hasOlder ||
        _loading ||
        _loadingOlder ||
        _syncing ||
        _sending ||
        _messages.isEmpty) {
      return;
    }
    _loadingOlder = true;
    _olderError = false;
    _beginRead();
    notifyListeners();
    try {
      final page = await loadPage!(messages.first);
      if (!_disposed) {
        _commit([...page.messages, ..._messages]);
        _hasOlder = page.hasOlder;
      }
    } catch (_) {
      if (!_disposed) _olderError = true;
    } finally {
      _endRead();
      if (!_disposed) {
        _loadingOlder = false;
        notifyListeners();
        _drainPending();
      }
    }
  }

  void _drainPending() {
    if (_disposed || _loading || _loadingOlder || _sending || _syncing) return;
    if (_refreshRequested) {
      _refreshRequested = false;
      unawaited(refresh());
    } else if (_syncRequested) {
      _syncRequested = false;
      unawaited(synchronize());
    }
  }

  void hideSender(String id) {
    if (_disposed || id.isEmpty) return;
    _blockedSenders.add(id);
    _messages.removeWhere((message) => message.senderId == id);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _syncRequested = false;
    _refreshRequested = false;
    super.dispose();
  }
}
