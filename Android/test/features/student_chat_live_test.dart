import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/data/student_chat_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/chat_message_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/view_models/community_chat_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/view_models/student_chat_session.dart';

import 'support/fake_student_chat.dart';
import 'student_chat_ui_test.dart' show ChatTestAuth, tapKey, draft;

Future<void> flush() async {
  for (var i = 0; i < 12; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

StudentChatSession session(FakeStudentChatGateway gateway) =>
    StudentChatSession(studentId: 'account-a', alias: 'Owl', gateway: gateway);
void main() {
  test('deduplicates live inserts and delayed sends, prevents deleted resurrection and blocks future events', () async {
    final send = Completer<ChatMessageUiModel>();
    final vm = CommunityChatViewModel(
      currentStudentId: 'account-a',
      currentAlias: 'Owl',
      messages: [],
      sendMessage: (_) => send.future,
    );
    addTearDown(vm.dispose);
    final pending = vm.send('hello');
    final m = chatMessage('confirmed', sender: 'account-a');
    vm.receiveMessage(m);
    vm.receiveMessage(m);
    expect(vm.messages.length, 1);
    vm.removeMessage(m.id);
    send.complete(m);
    expect(await pending, isTrue);
    expect(vm.messages, isEmpty);
    vm.hideSender('blocked');
    vm.receiveMessage(chatMessage('hidden', sender: 'blocked'));
    expect(vm.messages, isEmpty);
  });
  test('initial snapshot preserves concurrent insert and delete', () async {
    final page = Completer<ChatMessagePage>();
    final vm = CommunityChatViewModel(
      currentStudentId: 'a',
      currentAlias: 'Owl',
      messages: [],
      loadPage: (_) => page.future,
    );
    addTearDown(vm.dispose);
    final pending = vm.refresh();
    vm.receiveMessage(chatMessage('new', minute: 2));
    vm.removeMessage('deleted');
    page.complete(
      ChatMessagePage(messages: [chatMessage('deleted')], hasOlder: false),
    );
    await pending;
    expect(vm.messages.map((m) => m.id), ['new']);
  });
  test('rejoin recovers missed records and deletions while retaining older history', () async {
    final room = FakeChatRoom()..pageSize = 2;
    room.records.addAll(List.generate(6, (i) => chatMessage('m$i', minute: i)));
    final vm = CommunityChatViewModel(
      currentStudentId: 'a',
      currentAlias: 'Owl',
      messages: [],
      loadPage: (before) => room.load(before: before),
    );
    addTearDown(vm.dispose);
    await vm.refresh();
    await vm.loadOlder();
    room.records.removeWhere((m) => m.id == 'm3');
    room.records.add(chatMessage('m6', minute: 6));
    await vm.synchronize();
    expect(vm.messages.map((m) => m.id), ['m2', 'm4', 'm5', 'm6']);
    expect(vm.hasOlder, isTrue);
  });
  test('join during initial read queues recovery and sync failure preserves history', () async {
    final first = Completer<ChatMessagePage>();
    var reads = 0;
    var fail = false;
    final vm = CommunityChatViewModel(
      currentStudentId: 'a',
      currentAlias: 'Owl',
      messages: [],
      loadPage: (_) async {
        if (fail) throw StateError('offline');
        if (++reads == 1) return first.future;
        return ChatMessagePage(
          messages: [chatMessage('missed')],
          hasOlder: false,
        );
      },
    );
    addTearDown(vm.dispose);
    final pending = vm.refresh();
    await vm.synchronize();
    first.complete(const ChatMessagePage(messages: [], hasOlder: false));
    await pending;
    await flush();
    expect(reads, 2);
    expect(vm.messages.single.id, 'missed');
    fail = true;
    await vm.synchronize();
    expect(vm.messages.single.id, 'missed');
    expect(vm.liveStatus, ChatLiveStatus.interrupted);
    expect(vm.loading, isFalse);
  });
  test('department histories stay separate and blocked events are hidden everywhere', () async {
    final gateway = FakeStudentChatGateway();
    final state = session(gateway);
    addTearDown(state.dispose);
    await flush();
    state.selectDepartment(SupportDepartment.security);
    await flush();
    gateway.community.subscriptions.single.insert(chatMessage('community'));
    final support =
        gateway.departments[SupportDepartment.security]!.subscriptions.single;
    support.insert(chatMessage('private'));
    expect(state.community.messages.single.id, 'community');
    expect(
      state.departments[SupportDepartment.security]!.messages.single.id,
      'private',
    );
    await state.community.blockSender!('other');
    support.insert(chatMessage('blocked-new'));
    expect(state.departments[SupportDepartment.security]!.messages, isEmpty);
  });
  test('pause invalidates callbacks, resume recovers missed records and logout cancels subscriptions', () async {
    final gateway = FakeStudentChatGateway();
    final state = session(gateway);
    await flush();
    final old = gateway.community.subscriptions.single;
    state.pauseLive();
    await flush();
    old.insert(chatMessage('late'));
    old.status(ChatLiveStatus.live);
    expect(state.community.messages, isEmpty);
    expect(old.cancellations, 1);
    expect(state.community.liveStatus, ChatLiveStatus.paused);
    state.resumeLive();
    state.resumeLive();
    await flush();
    expect(gateway.community.subscriptions.length, 2);
    final current = gateway.community.subscriptions.last;
    gateway.community.records.add(chatMessage('missed'));
    current.status(ChatLiveStatus.live);
    await flush();
    expect(state.community.messages.single.id, 'missed');
    state.dispose();
    await flush();
    expect(current.cancellations, 1);
    current.insert(chatMessage('after-logout'));
  });
  test('logout during room opening never starts subscription', () async {
    final gateway = FakeStudentChatGateway()
      ..pendingCommunity = Completer<StudentChatRoom>();
    final state = session(gateway);
    await flush();
    state.dispose();
    gateway.pendingCommunity!.complete(gateway.community);
    await flush();
    expect(gateway.community.subscriptions, isEmpty);
  });
  test('failed subscription retries and replacing a subscription invalidates stale callbacks', () async {
    final gateway = FakeStudentChatGateway();
    gateway.community.failSubscribe = true;
    final state = session(gateway);
    addTearDown(state.dispose);
    await flush();
    expect(state.community.liveStatus, ChatLiveStatus.interrupted);
    gateway.community.failSubscribe = false;
    await state.community.reconnectLive!();
    final old = gateway.community.subscriptions.single;
    await state.community.reconnectLive!();
    old.insert(chatMessage('stale'));
    old.status(ChatLiveStatus.live);
    expect(state.community.messages, isEmpty);
    expect(old.cancellations, 1);
    gateway.community.subscriptions.last.insert(chatMessage('current'));
    expect(state.community.messages.single.id, 'current');
  });
  testWidgets('incoming messages, retry and lifecycle changes preserve draft', (
    tester,
  ) async {
    final auth = ChatTestAuth();
    addTearDown(auth.events.close);
    final gateway = FakeStudentChatGateway();
    await tester.pumpWidget(MyApp(auth: auth, chatGateway: gateway));
    await tester.pumpAndSettle();
    await tapKey(tester, 'nav-chat');
    final old = gateway.community.subscriptions.single;
    old.status(ChatLiveStatus.live);
    await tester.pumpAndSettle();
    old.insert(chatMessage('incoming', body: 'Live safety update'));
    await tester.pumpAndSettle();
    expect(find.text('Live safety update'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('chat-input')),
      'Keep this draft',
    );
    old.status(ChatLiveStatus.interrupted);
    await tester.pumpAndSettle();
    await tapKey(tester, 'reconnect-chat');
    expect(draft(tester), 'Keep this draft');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    expect(gateway.community.subscriptions.last.cancellations, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(gateway.community.subscriptions.length, 3);
    expect(draft(tester), 'Keep this draft');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(gateway.community.subscriptions.last.cancellations, 1);
  });
}
