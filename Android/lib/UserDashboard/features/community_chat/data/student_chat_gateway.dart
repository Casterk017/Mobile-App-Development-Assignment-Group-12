import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart'
    show RealtimeSubscribeStatus;

import '../../../../Database/database.dart';
import '../models/chat_message_ui_model.dart';

abstract class StudentChatGateway {
  Future<StudentChatRoom> openCommunity(String studentId);
  Future<StudentChatRoom> openDepartment(
    String studentId,
    SupportDepartment department,
  );
}

abstract class StudentChatRoom {
  Future<ChatMessagePage> load({ChatMessageUiModel? before});
  Future<ChatMessageUiModel> send(String text);
  Future<void> report(ChatMessageUiModel message);
  Future<void> block(String senderId);
  StudentChatSubscription subscribe({
    required void Function(ChatMessageUiModel message) onInsert,
    required void Function(String messageId) onDelete,
    required void Function(ChatLiveStatus status) onStatus,
  });
}

abstract class StudentChatSubscription {
  Future<void> cancel();
}

class SupabaseStudentChatGateway implements StudentChatGateway {
  SupabaseStudentChatGateway({
    ChatService? service,
    this.cache,
    String Function()? currentStudentId,
  }) : _service = service ?? ChatService(),
       _currentStudentId =
           currentStudentId ?? DatabaseConfig.requireCurrentUserId;
  final OfflineCacheService? cache;
  final String Function() _currentStudentId;
  void _check(String id) {
    if (cache != null && _currentStudentId() != id)
      throw StateError('Chat account changed.');
  }

  final ChatService _service;
  @override
  Future<StudentChatRoom> openCommunity(String studentId) async {
    _check(studentId);
    ChatChannelModel channel;
    try {
      channel = await _service.getCommunityChannel().timeout(
        const Duration(seconds: 8),
      );
    } catch (error) {
      _check(studentId);
      if (cache == null || !OfflineCacheService.isOfflineNetworkError(error))
        rethrow;
      final id = await cache!.cachedChannelId(
        studentId,
        ChatChannelType.community,
      );
      _check(studentId);
      if (id == null) rethrow;
      return _SupabaseChatRoom(
        _service,
        id,
        studentId,
        cache: cache,
        check: () => _check(studentId),
      );
    }
    if (channel.type != ChatChannelType.community) {
      throw StateError('Unexpected chat room.');
    }
    _check(studentId);
    return _SupabaseChatRoom(
      _service,
      channel.id,
      studentId,
      cache: cache,
      check: () => _check(studentId),
    );
  }

  @override
  Future<StudentChatRoom> openDepartment(
    String studentId,
    SupportDepartment department,
  ) async {
    final dbDepartment = switch (department) {
      SupportDepartment.facilities => AdminDepartment.facilities,
      SupportDepartment.cleaner => AdminDepartment.cleaner,
      SupportDepartment.parking => AdminDepartment.parking,
      SupportDepartment.security => AdminDepartment.security,
    };
    _check(studentId);
    ChatChannelModel channel;
    try {
      channel = await _service.getOrCreateDepartmentChat(dbDepartment);
    } catch (error) {
      _check(studentId);
      if (cache == null || !OfflineCacheService.isOfflineNetworkError(error))
        rethrow;
      final id = await cache!.cachedChannelId(
        studentId,
        ChatChannelType.userAdmin,
        department: dbDepartment,
      );
      _check(studentId);
      if (id == null) rethrow;
      return _SupabaseChatRoom(
        _service,
        id,
        studentId,
        cache: cache,
        department: dbDepartment,
        check: () => _check(studentId),
      );
    }
    if (channel.type != ChatChannelType.userAdmin ||
        channel.studentId != studentId ||
        channel.department != dbDepartment) {
      throw StateError(
        'Department chat did not match this student and department.',
      );
    }
    _check(studentId);
    return _SupabaseChatRoom(
      _service,
      channel.id,
      studentId,
      cache: cache,
      department: dbDepartment,
      check: () => _check(studentId),
    );
  }
}

class _SupabaseChatRoom implements StudentChatRoom {
  _SupabaseChatRoom(
    this.service,
    this.channelId,
    this.studentId, {
    this.cache,
    this.department,
    required this.check,
  });
  final OfflineCacheService? cache;
  final AdminDepartment? department;
  final void Function() check;
  bool _offline = false;
  Future<void> _cacheLive() async {
    if (cache == null) return;
    try {
      check();
      await cache!.getChannelMessages(
        userId: studentId,
        channelId: channelId,
        channelType: department == null
            ? ChatChannelType.community
            : ChatChannelType.userAdmin,
        department: department,
        limit: 100,
      );
      check();
    } catch (_) {
      /* Next authorized refresh will retry cache reconciliation. */
    }
  }

  final ChatService service;
  final String channelId;
  final String studentId;
  static const pageSize = 50;
  ChatMessageUiModel _message(ChatMessageRecord record) {
    if (record.channelId != channelId) {
      throw StateError('Message belongs to another chat.');
    }
    return ChatMessageUiModel(
      id: record.id,
      senderId: record.senderId ?? '',
      senderAlias: record.senderAlias,
      text: record.body,
      sentAt: record.sentAt,
      delivery: MessageDelivery.delivered,
      role: record.isStaff
          ? ChatSenderRole.departmentAdmin
          : ChatSenderRole.student,
    );
  }

  @override
  Future<ChatMessagePage> load({ChatMessageUiModel? before}) async {
    check();
    if (cache != null && before == null) {
      final result = await cache!.getChannelMessages(
        userId: studentId,
        channelId: channelId,
        channelType: department == null
            ? ChatChannelType.community
            : ChatChannelType.userAdmin,
        department: department,
        limit: 100,
      );
      check();
      _offline = result.isFromCache;
      return ChatMessagePage(
        messages: result.data.map(_message).toList(),
        hasOlder: !result.isFromCache && result.data.length == 100,
        offline: result.isFromCache,
        syncedAt: result.syncedAt,
      );
    }
    if (_offline)
      return const ChatMessagePage(
        messages: [],
        hasOlder: false,
        offline: true,
      );
    final rows = await service.getMessages(
      channelId,
      limit: pageSize,
      beforeSentAt: before?.sentAt,
      beforeId: before?.id,
    );
    return ChatMessagePage(
      messages: rows.map(_message).toList(growable: false),
      hasOlder: rows.length == pageSize,
    );
  }

  @override
  Future<ChatMessageUiModel> send(String text) async {
    check();
    if (_offline) throw StateError('Offline chat is read-only.');
    final record = await service.sendMessage(channelId: channelId, body: text);
    if (record.senderId != studentId) {
      throw StateError('Message sender did not match this student.');
    }
    check();
    unawaited(_cacheLive());
    return _message(record);
  }

  @override
  Future<void> report(ChatMessageUiModel message) async {
    check();
    if (_offline) throw StateError('Moderation requires a connection.');
    await service.reportMessage(messageId: message.id);
  }

  @override
  Future<void> block(String senderId) async {
    check();
    if (_offline) throw StateError('Blocking requires a connection.');
    await service.blockSender(senderId);
    check();
    if (cache != null) await cache!.removeCachedSender(studentId, senderId);
  }

  @override
  StudentChatSubscription subscribe({
    required void Function(ChatMessageUiModel message) onInsert,
    required void Function(String messageId) onDelete,
    required void Function(ChatLiveStatus status) onStatus,
  }) {
    var active = true;
    final channel = service.subscribeToChannelMessages(
      channelId: channelId,
      onInsert: (record) {
        if (!active) return;
        try {
          check();
          onInsert(_message(record));
          unawaited(_cacheLive());
        } catch (_) {
          onStatus(ChatLiveStatus.interrupted);
        }
      },
      onDelete: (id) {
        if (active) {
          onDelete(id);
          if (cache != null)
            unawaited(
              cache!
                  .removeCachedMessage(studentId, id)
                  .catchError((Object _) {}),
            );
        }
      },
      onStatus: (status, _) {
        if (!active) return;
        onStatus(
          status == RealtimeSubscribeStatus.subscribed
              ? ChatLiveStatus.live
              : ChatLiveStatus.interrupted,
        );
      },
    );
    return _ChatSubscription(() async {
      active = false;
      await channel.unsubscribe();
    });
  }
}

class _ChatSubscription implements StudentChatSubscription {
  _ChatSubscription(this.close);
  final Future<void> Function() close;
  bool _cancelled = false;
  @override
  Future<void> cancel() async {
    if (_cancelled) return;
    _cancelled = true;
    await close();
  }
}
