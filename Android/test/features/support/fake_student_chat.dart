import 'dart:async';

import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/data/student_chat_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/chat_message_ui_model.dart';

ChatMessageUiModel chatMessage(
  String id, {
  String sender = 'other',
  String? body,
  int minute = 0,
}) => ChatMessageUiModel(
  id: id,
  senderId: sender,
  senderAlias: 'Public student alias',
  text: body ?? 'Message $id',
  sentAt: DateTime.utc(2026, 12, 23, 12, minute),
  delivery: MessageDelivery.delivered,
);

class FakeChatRoom implements StudentChatRoom {
  final subscriptions = <FakeChatSubscription>[];
  bool failSubscribe = false;
  @override
  StudentChatSubscription subscribe({
    required void Function(ChatMessageUiModel) onInsert,
    required void Function(String) onDelete,
    required void Function(ChatLiveStatus) onStatus,
  }) {
    if (failSubscribe) throw StateError('offline');
    final subscription = FakeChatSubscription(onInsert, onDelete, onStatus);
    subscriptions.add(subscription);
    return subscription;
  }

  final records = <ChatMessageUiModel>[];
  final sent = <String>[];
  final reports = <String>[];
  final blocked = <String>[];
  bool failLoad = false;
  bool failSend = false;
  bool failOlder = false;
  int loads = 0;
  int pageSize = 50;
  String studentId = 'account-a';
  @override
  Future<ChatMessagePage> load({ChatMessageUiModel? before}) async {
    loads++;
    if (failLoad || (before != null && failOlder)) throw StateError('offline');
    final ordered =
        records.where((entry) => !blocked.contains(entry.senderId)).toList()
          ..sort((a, b) {
            final time = a.sentAt.compareTo(b.sentAt);
            return time == 0 ? a.id.compareTo(b.id) : time;
          });
    final available = before == null
        ? ordered
        : ordered
              .where(
                (entry) =>
                    entry.sentAt.isBefore(before.sentAt) ||
                    (entry.sentAt == before.sentAt &&
                        entry.id.compareTo(before.id) < 0),
              )
              .toList();
    return ChatMessagePage(
      messages: available
          .skip(available.length > pageSize ? available.length - pageSize : 0)
          .toList(),
      hasOlder: available.length > pageSize,
    );
  }

  @override
  Future<ChatMessageUiModel> send(String text) async {
    if (failSend) throw StateError('offline');
    sent.add(text);
    final record = chatMessage(
      'server-${sent.length}',
      sender: studentId,
      body: text,
      minute: 40 + sent.length,
    );
    records.add(record);
    return record;
  }

  @override
  Future<void> report(ChatMessageUiModel message) async {
    reports.add(message.id);
  }

  @override
  Future<void> block(String senderId) async {
    blocked.add(senderId);
  }
}

class FakeStudentChatGateway implements StudentChatGateway {
  final community = FakeChatRoom();
  final departments = <SupportDepartment, FakeChatRoom>{};
  final opened = <SupportDepartment>[];
  int communityOpens = 0;
  bool failCommunity = false;
  Completer<StudentChatRoom>? pendingCommunity;
  @override
  Future<StudentChatRoom> openCommunity(String studentId) async {
    communityOpens++;
    if (failCommunity) throw StateError('offline');
    community.studentId = studentId;
    return pendingCommunity == null
        ? community
        : await pendingCommunity!.future;
  }

  @override
  Future<StudentChatRoom> openDepartment(
    String studentId,
    SupportDepartment department,
  ) async {
    opened.add(department);
    return (departments[department] ??= FakeChatRoom())..studentId = studentId;
  }
}

class FakeChatSubscription implements StudentChatSubscription {
  FakeChatSubscription(this.insert, this.delete, this.status);
  final void Function(ChatMessageUiModel) insert;
  final void Function(String) delete;
  final void Function(ChatLiveStatus) status;
  int cancellations = 0;
  @override
  Future<void> cancel() async {
    cancellations++;
  }
}
