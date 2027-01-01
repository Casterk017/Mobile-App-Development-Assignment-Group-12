import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/student_chat_gateway.dart';
import '../data/queued_student_chat_gateway.dart';
import '../models/chat_message_ui_model.dart';
import 'community_chat_view_model.dart';

/// Owns separate histories for the community and each opened support department.
class StudentChatSession extends ChangeNotifier {
  StudentChatSession({
    required this.studentId,
    required this.alias,
    required this.gateway,
  }) {
    if (gateway is QueuedStudentChatGateway) {
      unawaited(
        (gateway as QueuedStudentChatGateway).outbox.start(studentId, alias),
      );
    }
    community = _create(() => gateway.openCommunity(studentId));
  }
  final String studentId;
  final String alias;
  final StudentChatGateway gateway;
  late final CommunityChatViewModel community;
  final _departments = <SupportDepartment, CommunityChatViewModel>{};
  final _bindings = <_RoomBinding>[];
  final _blockedIds = <String>{};
  Map<SupportDepartment, CommunityChatViewModel> get departments =>
      Map.unmodifiable(_departments);
  SupportDepartment? selectedDepartment;
  bool _disposed = false;
  bool _paused = false;

  void selectDepartment(SupportDepartment department) {
    if (_disposed) return;
    selectedDepartment = department;
    if (!_departments.containsKey(department)) {
      final vm = _create(() => gateway.openDepartment(studentId, department));
      _departments[department] = vm;
      unawaited(vm.refresh());
    }
    notifyListeners();
  }

  CommunityChatViewModel _create(Future<StudentChatRoom> Function() open) {
    final binding = _RoomBinding(open);
    _bindings.add(binding);
    late final CommunityChatViewModel vm;
    vm = CommunityChatViewModel(
      reconnectLive: binding.startLive,
      currentStudentId: studentId,
      currentAlias: alias,
      messages: const [],
      loadPage: (before) => binding.run((room) => room.load(before: before)),
      queueOffline: gateway is QueuedStudentChatGateway,
      retryQueuedMessage: gateway is QueuedStudentChatGateway
          ? (gateway as QueuedStudentChatGateway).outbox.retry
          : null,
      removeQueuedMessage: gateway is QueuedStudentChatGateway
          ? (gateway as QueuedStudentChatGateway).outbox.remove
          : null,
      sendMessage: (text) => binding.run((room) => room.send(text)),
      reportMessage: (message) => binding.run((room) => room.report(message)),
      blockSender: (id) async {
        await binding.run((room) => room.block(id));
        if (_disposed) return;
        _blockedIds.add(id);
        for (final room in [community, ..._departments.values]) {
          room.hideSender(id);
        }
      },
    );
    binding.vm = vm;
    if (_paused) {
      binding.pause();
    } else {
      unawaited(binding.startLive());
    }
    for (final id in _blockedIds) {
      vm.hideSender(id);
    }
    return vm;
  }

  void pauseLive() {
    if (_disposed || _paused) return;
    _paused = true;
    if (gateway is QueuedStudentChatGateway)
      (gateway as QueuedStudentChatGateway).outbox.pause();
    for (final binding in _bindings) {
      binding.pause();
    }
  }

  void resumeLive() {
    if (_disposed || !_paused) return;
    _paused = false;
    if (gateway is QueuedStudentChatGateway)
      (gateway as QueuedStudentChatGateway).outbox.resume();
    for (final binding in _bindings) {
      binding.resume();
    }
  }

  void reconnect() {
    if (_disposed || _paused) return;
    for (final binding in _bindings) {
      unawaited(binding.startLive());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (gateway is QueuedStudentChatGateway)
      (gateway as QueuedStudentChatGateway).outbox.stop(studentId);
    for (final binding in _bindings) {
      binding.close();
    }
    community.dispose();
    for (final vm in _departments.values) {
      vm.dispose();
    }
    super.dispose();
  }
}

class _RoomBinding {
  _RoomBinding(this.open);
  final Future<StudentChatRoom> Function() open;
  Future<StudentChatRoom>? _pending;
  bool closed = false;
  bool _paused = false;
  int _generation = 0;
  late final CommunityChatViewModel vm;
  StudentChatSubscription? _subscription;
  Future<void> _cancelling = Future.value();

  bool _valid(int generation) =>
      !closed && !_paused && generation == _generation;
  void _detach() {
    final previous = _subscription;
    _subscription = null;
    if (previous != null) {
      _cancelling = _cancelling.then((_) async {
        try {
          await previous.cancel();
        } catch (_) {
          /* A closed session stays closed. */
        }
      });
    }
  }

  Future<void> startLive() async {
    if (closed || _paused) return;
    final generation = ++_generation;
    _detach();
    vm.setLiveStatus(ChatLiveStatus.connecting);
    try {
      await _cancelling;
      if (!_valid(generation)) return;
      final ready = await room();
      if (!_valid(generation)) return;
      final subscription = ready.subscribe(
        onInsert: (message) {
          if (_valid(generation)) vm.receiveMessage(message);
        },
        onDelete: (id) {
          if (_valid(generation)) vm.removeMessage(id);
        },
        onStatus: (status) {
          if (!_valid(generation)) return;
          vm.setLiveStatus(status);
          if (status == ChatLiveStatus.live) {
            unawaited(vm.synchronize());
          }
        },
      );
      if (!_valid(generation)) {
        try {
          await subscription.cancel();
        } catch (_) {
          /* Already invalidated. */
        }
        return;
      }
      _subscription = subscription;
    } catch (_) {
      if (_valid(generation)) vm.setLiveStatus(ChatLiveStatus.interrupted);
    }
  }

  void pause() {
    _paused = true;
    ++_generation;
    _detach();
    vm.setLiveStatus(ChatLiveStatus.paused);
  }

  void resume() {
    _paused = false;
    unawaited(startLive());
  }

  void close() {
    closed = true;
    ++_generation;
    _detach();
  }

  Future<T> run<T>(Future<T> Function(StudentChatRoom room) action) async {
    final ready = await room();
    if (closed) throw StateError('Chat session ended.');
    return action(ready);
  }

  Future<StudentChatRoom> room() async {
    if (closed) throw StateError('Chat session ended.');
    try {
      final room = await (_pending ??= open());
      if (closed) throw StateError('Chat session ended.');
      return room;
    } catch (_) {
      _pending = null;
      rethrow;
    }
  }
}
