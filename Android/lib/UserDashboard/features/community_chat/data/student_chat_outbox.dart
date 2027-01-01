import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../../Database/database.dart';
import '../models/chat_message_ui_model.dart';
import '../models/pending_chat_message.dart';
import 'student_chat_outbox_store.dart';

abstract class StudentChatQueueTransport {
  Future<String> resolve(String owner, String room);
  Future<ChatMessageRecord?> receipt(PendingChatMessage message);
  Future<ChatMessageRecord> send(PendingChatMessage message);
}

/// Durable FIFO per account; only starts network mutations in the foreground.
class StudentChatOutbox extends ChangeNotifier {
  StudentChatOutbox({
    required this.store,
    required this.transport,
    required this.currentUserId,
    required this.onlineProbe,
    required this.foreground,
    this.pollInterval = const Duration(seconds: 30),
  });
  final StudentChatOutboxStore store;
  final StudentChatQueueTransport transport;
  final String? Function() currentUserId;
  final Future<bool> Function() onlineProbe;
  final bool Function() foreground;
  final Duration pollInterval;
  String? _owner;
  String _alias = '';
  int _generation = 0;
  Timer? _timer;
  bool _paused = false, _disposed = false;
  bool storageError = false;
  Future<void>? _loading, _operation;
  int _writes = 0;
  List<PendingChatMessage> _rows = [];
  bool get busy => _operation != null || _writes > 0;
  int get pendingCount => _rows.where((r) => r.pending).length;
  List<PendingChatMessage> forRoom(String room) =>
      List.unmodifiable(_rows.where((r) => r.room == room));
  bool _active(String owner, int generation) =>
      !_disposed &&
      _owner == owner &&
      currentUserId() == owner &&
      generation == _generation;
  void _check(String owner, int generation) {
    if (!_active(owner, generation))
      throw StateError('Queued chat account changed.');
  }

  Future<void> start(String owner, String alias) {
    if (_owner == owner && _loading != null) return _loading!;
    _owner = owner;
    _alias = alias;
    _rows = [];
    _paused = false;
    final generation = ++_generation;
    _timer?.cancel();
    _timer = Timer.periodic(pollInterval, (_) => unawaited(flush()));
    return _loading = _restore(owner, generation);
  }

  Future<void> _restore(String owner, int generation) async {
    try {
      final rows = await store.load(owner);
      _check(owner, generation);
      for (final row in rows.where(
        (r) => r.delivery == MessageDelivery.sending,
      )) {
        await store.save(row.copy(delivery: MessageDelivery.needsCheck));
        _check(owner, generation);
      }
      await reload();
      unawaited(flush());
    } catch (_) {
      if (_active(owner, generation)) {
        storageError = true;
        notifyListeners();
      }
    }
  }

  Future<void> reload() async {
    final owner = _owner, generation = _generation;
    if (owner == null || !_active(owner, generation)) return;
    try {
      final rows = await store.load(owner);
      _check(owner, generation);
      _rows = rows;
      storageError = false;
      notifyListeners();
    } catch (_) {
      if (_active(owner, generation)) {
        storageError = true;
        notifyListeners();
      }
      rethrow;
    }
  }

  static String _uuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final s = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
  }

  Future<ChatMessageUiModel> enqueue(
    String owner,
    String room,
    String text,
  ) async {
    await _loading;
    final generation = _generation;
    _check(owner, generation);
    final body = text.trim();
    if (storageError ||
        body.isEmpty ||
        body.length > 1000 ||
        (room != 'community' &&
            !SupportDepartment.values.any((d) => d.name == room))) {
      throw StateError('Message could not be saved.');
    }
    final row = PendingChatMessage(
      id: _uuid(),
      owner: owner,
      room: room,
      body: body,
      alias: _alias,
      createdAt: DateTime.now().toUtc(),
    );
    _writes++;
    try {
      await store.save(row);
      if (!_active(owner, generation)) {
        await store.remove(owner, row.id);
        throw StateError('Chat account ended.');
      }
      await reload();
      unawaited(flush());
      return row.message;
    } finally {
      _writes--;
    }
  }

  Future<void> _save(PendingChatMessage row, int generation) async {
    _check(row.owner, generation);
    await store.save(row);
    _check(row.owner, generation);
    await reload();
  }

  Future<void> _confirmed(
    PendingChatMessage row,
    ChatMessageRecord result,
    int generation,
  ) async {
    _check(row.owner, generation);
    if (result.id != row.id ||
        result.senderId != row.owner ||
        result.channelId != row.channelId ||
        result.body != row.body)
      throw StateError('Chat receipt mismatch.');
    await _save(
      row.copy(
        delivery: MessageDelivery.delivered,
        alias: result.senderAlias,
        serverTime: result.sentAt,
        confirmedAt: DateTime.now().toUtc(),
      ),
      generation,
    );
  }

  Future<void> flush() {
    final owner = _owner;
    if (owner == null ||
        !_active(owner, _generation) ||
        _paused ||
        !foreground())
      return Future.value();
    return _operation ??= _flush(
      owner,
      _generation,
    ).whenComplete(() => _operation = null);
  }

  Future<void> _flush(String owner, int generation) async {
    try {
      await _loading;
      _check(owner, generation);
      if (!await onlineProbe()) return;
      _check(owner, generation);
      final rows = await store.load(owner);
      for (var row in rows.where((r) => r.pending)) {
        _check(owner, generation);
        if (_paused || !foreground()) break;
        if (row.delivery == MessageDelivery.failed) continue;
        if (row.delivery == MessageDelivery.needsCheck ||
            row.delivery == MessageDelivery.sending) {
          final record = await transport.receipt(row);
          _check(owner, generation);
          if (record != null) await _confirmed(row, record, generation);
          // An absent receipt is not proof a timed-out insert never committed.
          if (record == null) break;
          continue;
        }
        try {
          final channel =
              row.channelId ?? await transport.resolve(owner, row.room);
          _check(owner, generation);
          if (_paused || !foreground()) break;
          row = row.copy(channelId: channel);
          // Look up this exact UUID before retrying, never match by message text.
          final prior = await transport.receipt(row);
          _check(owner, generation);
          if (prior != null) {
            await _confirmed(row, prior, generation);
            continue;
          }
          if (_paused || !foreground()) break;
          row = row.copy(delivery: MessageDelivery.sending);
          await _save(row, generation);
          if (_paused || !foreground()) {
            await _save(row.copy(delivery: MessageDelivery.queued), generation);
            break;
          }
          try {
            final result = await transport.send(row);
            _check(owner, generation);
            await _confirmed(row, result, generation);
          } catch (error) {
            _check(owner, generation);
            final rejected =
                error is DatabaseException &&
                {
                  '42501',
                  'invalid_message',
                  '23503',
                  '23514',
                }.contains(error.code);
            await _save(
              row.copy(
                delivery: rejected
                    ? MessageDelivery.failed
                    : MessageDelivery.needsCheck,
              ),
              generation,
            );
            break;
          }
        } catch (_) {
          _check(owner, generation);
          break;
        }
      }
    } catch (_) {
      /* A later foreground check can recover pending sends. */
    }
  }

  Future<void> reconcile(String room, DateTime readStarted) async {
    final owner = _owner, generation = _generation;
    if (owner == null) return;
    _check(owner, generation);
    final rows = await store.load(owner);
    for (final row in rows) {
      if (row.room == room &&
          !row.pending &&
          row.confirmedAt != null &&
          !row.confirmedAt!.isAfter(readStarted)) {
        _check(owner, generation);
        await store.remove(owner, row.id);
      }
    }
    await reload();
  }

  Future<void> retry(String id) async {
    await _loading;
    final owner = _owner, generation = _generation;
    if (owner == null || busy) return;
    _check(owner, generation);
    final matches = _rows.where(
      (r) => r.id == id && r.pending && r.delivery != MessageDelivery.sending,
    );
    if (matches.isEmpty) return;
    await _save(
      matches.single.copy(delivery: MessageDelivery.queued),
      generation,
    );
    await flush();
  }

  Future<void> remove(String id) async {
    final owner = _owner, generation = _generation;
    if (owner == null || busy) return;
    _check(owner, generation);
    if (!_rows.any(
      (r) => r.id == id && r.pending && r.delivery != MessageDelivery.sending,
    ))
      return;
    await store.remove(owner, id);
    _check(owner, generation);
    await reload();
  }

  void pause() {
    _paused = true;
  }

  void resume() {
    _paused = false;
    unawaited(flush());
  }

  void stop(String owner) {
    if (_owner != owner) return;
    _timer?.cancel();
    _timer = null;
    ++_generation;
    _owner = null;
    _rows = [];
  }

  Future<void> clear(String owner) async {
    stop(owner);
    try {
      await _loading;
    } catch (_) {}
    try {
      await _operation;
    } catch (_) {}
    await store.clear(owner);
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    _timer?.cancel();
    super.dispose();
  }
}
