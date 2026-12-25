import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/data/student_chat_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/chat_message_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/view_models/student_chat_session.dart';

import 'support/fake_student_chat.dart';

class FakeRealtimeChannel implements RealtimeChannel {
  int cancellations = 0;
  @override
  Future<String> unsubscribe([Duration? timeout]) async {
    cancellations++;
    return 'ok';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class FakeSharedChatService extends ChatService {
  final channel = FakeRealtimeChannel();
  late void Function(ChatMessageRecord) liveInsert;
  void Function(String)? liveDelete;
  void Function(RealtimeSubscribeStatus, Object?)? liveStatus;
  @override
  RealtimeChannel subscribeToChannelMessages({
    required String channelId,
    required void Function(ChatMessageRecord) onInsert,
    void Function(String)? onDelete,
    void Function(RealtimeSubscribeStatus, Object?)? onStatus,
  }) {
    liveInsert = onInsert;
    liveDelete = onDelete;
    liveStatus = onStatus;
    return channel;
  }

  String owner = 'account-a';
  String? wrongChannel;
  ChatMessageRecord? cursor;
  String? reportedId;
  String? blockedId;
  AdminDepartment? department;
  final records = <ChatMessageRecord>[];
  @override
  Future<ChatChannelModel> getCommunityChannel() async => ChatChannelModel(
    id: 'community',
    type: ChatChannelType.community,
    createdAt: DateTime(2026),
  );
  @override
  Future<ChatChannelModel> getOrCreateDepartmentChat(
    AdminDepartment value,
  ) async {
    department = value;
    return ChatChannelModel(
      id: 'support',
      type: ChatChannelType.userAdmin,
      department: value,
      studentId: owner,
      createdAt: DateTime(2026),
    );
  }

  @override
  Future<List<ChatMessageRecord>> getMessages(
    String channelId, {
    int limit = 100,
    DateTime? beforeSentAt,
    String? beforeId,
  }) async {
    if (beforeSentAt != null) {
      cursor = record(beforeId!, channel: channelId, time: beforeSentAt);
    }
    return records;
  }

  @override
  Future<ChatMessageRecord> sendMessage({
    required String channelId,
    required String body,
  }) async => record(
    'confirmed',
    channel: wrongChannel ?? channelId,
    sender: owner,
    body: body,
  );
  @override
  Future<void> reportMessage({
    required String messageId,
    String reason = 'inappropriate',
  }) async {
    reportedId = messageId;
  }

  @override
  Future<void> blockSender(String senderId) async {
    blockedId = senderId;
  }
}

ChatMessageRecord record(
  String id, {
  String channel = 'community',
  String? sender = 'other',
  String body = 'Server message',
  DateTime? time,
  UserRole role = UserRole.user,
}) => ChatMessageRecord(
  id: id,
  channelId: channel,
  senderId: sender,
  senderAlias: 'Public alias',
  senderRole: role,
  body: body,
  sentAt: time ?? DateTime.utc(2026, 12, 23),
);

void main() {
  test(
    'adapter maps subscription events and stops delivering after cancellation',
    () async {
      final service = FakeSharedChatService();
      final room = await SupabaseStudentChatGateway(service: service)
          .openCommunity('account-a');
      final received = <ChatMessageUiModel>[];
      final deleted = <String>[];
      final statuses = <ChatLiveStatus>[];
      final subscription = room.subscribe(
        onInsert: received.add,
        onDelete: deleted.add,
        onStatus: statuses.add,
      );
      service.liveStatus!(RealtimeSubscribeStatus.subscribed, null);
      service.liveInsert(record('live', channel: 'community'));
      service.liveDelete!('removed');
      expect(received.single.id, 'live');
      expect(deleted, ['removed']);
      expect(statuses.last, ChatLiveStatus.live);
      service.liveInsert(record('wrong', channel: 'other'));
      expect(received.length, 1);
      expect(statuses.last, ChatLiveStatus.interrupted);
      service.liveStatus!(
        RealtimeSubscribeStatus.channelError,
        StateError('offline'),
      );
      expect(statuses.last, ChatLiveStatus.interrupted);
      await subscription.cancel();
      await subscription.cancel();
      service.liveInsert(record('late', channel: 'community'));
      service.liveDelete!('late');
      service.liveStatus!(RealtimeSubscribeStatus.subscribed, null);
      expect(received.length, 1);
      expect(deleted.length, 1);
      expect(service.channel.cancellations, 1);
      expect(statuses.last, ChatLiveStatus.interrupted);
    },
  );
  test(
    'maps delivered history, staff badges, deleted senders, and older cursor',
    () async {
      final service = FakeSharedChatService()
        ..records.addAll([
          record('a', role: UserRole.admin),
          record('b', sender: null),
        ]);
      final room = await SupabaseStudentChatGateway(service: service)
          .openCommunity('account-a');
      final page = await room.load();
      expect(page.messages.first.delivery, MessageDelivery.delivered);
      expect(page.messages.first.role, ChatSenderRole.departmentAdmin);
      expect(page.messages.first.senderAlias, 'Public alias');
      expect(page.messages.last.senderId, isEmpty);
      await room.load(before: page.messages.first);
      expect(service.cursor?.id, 'a');
      expect(service.cursor?.sentAt, page.messages.first.sentAt);
    },
  );
  test('all support choices use existing fixed department APIs', () async {
    final service = FakeSharedChatService();
    final gateway = SupabaseStudentChatGateway(service: service);
    for (final department in SupportDepartment.values) {
      await gateway.openDepartment('account-a', department);
      expect(service.department?.name, department.name);
    }
  });
  test('rejects support thread owned by a different student', () async {
    final service = FakeSharedChatService()..owner = 'other';
    await expectLater(
      SupabaseStudentChatGateway(service: service)
          .openDepartment('account-a', SupportDepartment.security),
      throwsStateError,
    );
  });
  test('does not publish history from another channel', () async {
    final service = FakeSharedChatService()
      ..records.add(record('a', channel: 'wrong'));
    final room = await SupabaseStudentChatGateway(service: service)
        .openCommunity('account-a');
    await expectLater(room.load(), throwsStateError);
  });
  test('send uses confirmed record and report/block use existing moderation wrappers', () async {
    final service = FakeSharedChatService();
    final room = await SupabaseStudentChatGateway(service: service)
        .openCommunity('account-a');
    final sent = await room.send('Hello');
    expect(sent.id, 'confirmed');
    expect(sent.delivery, MessageDelivery.delivered);
    expect(sent.senderId, 'account-a');
    await room.report(sent);
    await room.block('other');
    expect(service.reportedId, 'confirmed');
    expect(service.blockedId, 'other');
  });
  test(
    'does not accept send response from wrong channel or wrong sender',
    () async {
      final service = FakeSharedChatService()..wrongChannel = 'other';
      final room = await SupabaseStudentChatGateway(service: service)
          .openCommunity('account-a');
      await expectLater(room.send('Hello'), throwsStateError);
      service.wrongChannel = null;
      service.owner = 'other';
      await expectLater(room.send('Hello'), throwsStateError);
    },
  );
  test('opens support only after selection and caches separate department histories', () async {
    final gateway = FakeStudentChatGateway();
    final session = StudentChatSession(
      studentId: 'account-a',
      alias: 'Owl',
      gateway: gateway,
    );
    addTearDown(session.dispose);
    await session.community.refresh();
    expect(gateway.opened, isEmpty);
    session.selectDepartment(SupportDepartment.facilities);
    final facilities = session.departments[SupportDepartment.facilities]!;
    await Future<void>.delayed(Duration.zero);
    expect(await facilities.send('Facilities only'), isTrue);
    session.selectDepartment(SupportDepartment.security);
    await Future<void>.delayed(Duration.zero);
    expect(session.departments[SupportDepartment.security]!.messages, isEmpty);
    expect(session.community.messages, isEmpty);
    session.selectDepartment(SupportDepartment.facilities);
    expect(
      identical(session.departments[SupportDepartment.facilities], facilities),
      isTrue,
    );
    expect(facilities.messages.single.text, 'Facilities only');
    expect(gateway.opened, [
      SupportDepartment.facilities,
      SupportDepartment.security,
    ]);
  });
  test(
    'failed room opening retries without caching a permanently failed future',
    () async {
      final gateway = FakeStudentChatGateway()..failCommunity = true;
      final session = StudentChatSession(
        studentId: 'account-a',
        alias: 'Owl',
        gateway: gateway,
      );
      addTearDown(session.dispose);
      await session.community.refresh();
      expect(session.community.hasError, isTrue);
      gateway.failCommunity = false;
      await session.community.refresh();
      expect(session.community.hasError, isFalse);
      expect(gateway.communityOpens, 2);
    },
  );
  test('recent messages load first, older pages prepend, sending remains at bottom', () async {
    final gateway = FakeStudentChatGateway();
    gateway.community.pageSize = 2;
    gateway.community.records.addAll(
      List.generate(5, (i) => chatMessage('message-$i', minute: i)),
    );
    final session = StudentChatSession(
      studentId: 'account-a',
      alias: 'Owl',
      gateway: gateway,
    );
    addTearDown(session.dispose);
    final vm = session.community;
    await vm.refresh();
    expect(vm.messages.map((m) => m.id), ['message-3', 'message-4']);
    expect(vm.hasOlder, isTrue);
    await vm.loadOlder();
    expect(vm.messages.map((m) => m.id), [
      'message-1',
      'message-2',
      'message-3',
      'message-4',
    ]);
    await vm.loadOlder();
    expect(vm.hasOlder, isFalse);
    expect(vm.messages.length, 5);
    await vm.send('A new message');
    expect(vm.messages.last.text, 'A new message');
    expect(vm.messages.last.delivery, MessageDelivery.delivered);
  });
  test('older load failure preserves recent history and retries', () async {
    final gateway = FakeStudentChatGateway();
    gateway.community.pageSize = 1;
    gateway.community.records.addAll([
      chatMessage('a'),
      chatMessage('b', minute: 1),
    ]);
    final session = StudentChatSession(
      studentId: 'account-a',
      alias: 'Owl',
      gateway: gateway,
    );
    addTearDown(session.dispose);
    final vm = session.community;
    await vm.refresh();
    gateway.community.failOlder = true;
    await vm.loadOlder();
    expect(vm.olderError, isTrue);
    expect(vm.messages.single.id, 'b');
    gateway.community.failOlder = false;
    await vm.loadOlder();
    expect(vm.olderError, isFalse);
    expect(vm.messages.length, 2);
  });
  test('failed send adds no fabricated message', () async {
    final gateway = FakeStudentChatGateway();
    final session = StudentChatSession(
      studentId: 'account-a',
      alias: 'Owl',
      gateway: gateway,
    );
    addTearDown(session.dispose);
    await session.community.refresh();
    gateway.community.failSend = true;
    expect(await session.community.send('Draft'), isFalse);
    expect(session.community.messages, isEmpty);
  });
  test(
    'blocking removes sender from all open chats and future opened chats',
    () async {
      final gateway = FakeStudentChatGateway();
      gateway.community.records.add(chatMessage('a', sender: 'bad'));
      gateway.departments[SupportDepartment.security] = FakeChatRoom()
        ..records.add(chatMessage('b', sender: 'bad'));
      gateway.departments[SupportDepartment.parking] = FakeChatRoom()
        ..records.add(chatMessage('c', sender: 'bad'));
      final session = StudentChatSession(
        studentId: 'account-a',
        alias: 'Owl',
        gateway: gateway,
      );
      addTearDown(session.dispose);
      await session.community.refresh();
      session.selectDepartment(SupportDepartment.security);
      await Future<void>.delayed(Duration.zero);
      await session.community.blockSender!('bad');
      expect(session.community.messages, isEmpty);
      expect(
        session.departments[SupportDepartment.security]!.messages,
        isEmpty,
      );
      session.selectDepartment(SupportDepartment.parking);
      await Future<void>.delayed(Duration.zero);
      expect(session.departments[SupportDepartment.parking]!.messages, isEmpty);
    },
  );
  test(
    'logout while opening a room prevents late history and queued sends',
    () async {
      final gateway = FakeStudentChatGateway()
        ..pendingCommunity = Completer<StudentChatRoom>();
      final session = StudentChatSession(
        studentId: 'account-a',
        alias: 'Owl',
        gateway: gateway,
      );
      final loading = session.community.refresh();
      session.dispose();
      gateway.pendingCommunity!.complete(gateway.community);
      await loading;
      expect(session.community.messages, isEmpty);
      expect(await session.community.send('Old draft'), isFalse);
      expect(gateway.community.sent, isEmpty);
    },
  );
}
