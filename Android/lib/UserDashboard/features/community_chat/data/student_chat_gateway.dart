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
  SupabaseStudentChatGateway({ChatService? service})
    : _service = service ?? ChatService();
  final ChatService _service;
  @override
  Future<StudentChatRoom> openCommunity(String studentId) async {
    final channel = await _service.getCommunityChannel();
    if (channel.type != ChatChannelType.community) {
      throw StateError('Unexpected chat room.');
    }
    return _SupabaseChatRoom(_service, channel.id, studentId);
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
    final channel = await _service.getOrCreateDepartmentChat(dbDepartment);
    if (channel.type != ChatChannelType.userAdmin ||
        channel.studentId != studentId ||
        channel.department != dbDepartment) {
      throw StateError(
        'Department chat did not match this student and department.',
      );
    }
    return _SupabaseChatRoom(_service, channel.id, studentId);
  }
}

class _SupabaseChatRoom implements StudentChatRoom {
  _SupabaseChatRoom(this.service, this.channelId, this.studentId);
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
    final record = await service.sendMessage(channelId: channelId, body: text);
    if (record.senderId != studentId) {
      throw StateError('Message sender did not match this student.');
    }
    return _message(record);
  }

  @override
  Future<void> report(ChatMessageUiModel message) =>
      service.reportMessage(messageId: message.id);
  @override
  Future<void> block(String senderId) => service.blockSender(senderId);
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
          onInsert(_message(record));
        } catch (_) {
          onStatus(ChatLiveStatus.interrupted);
        }
      },
      onDelete: (id) {
        if (active) onDelete(id);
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
