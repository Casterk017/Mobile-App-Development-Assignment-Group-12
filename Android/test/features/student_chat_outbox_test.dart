import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_offline.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_preferences.dart';

import 'student_auth_test.dart' show FakeAuth, student;
import 'student_offline_ui_test.dart' show MemoryQueue, LocalSync;
import 'student_chat_ui_test.dart' show tapKey;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/data/student_chat_outbox.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/data/student_chat_outbox_store.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/data/queued_student_chat_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/data/student_chat_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/chat_message_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/pending_chat_message.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/view_models/student_chat_session.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/views/community_chat_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide DatabaseException;

class MemoryChatStore extends StudentChatOutboxStore {
  final rows = <String, PendingChatMessage>{};
  bool failSave = false;
  @override
  Future<List<PendingChatMessage>> load(String owner) async =>
      rows.values.where((r) => r.owner == owner).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  @override
  Future<void> save(PendingChatMessage row) async {
    if (failSave) throw StateError('Disk full');
    rows[row.id] = row;
  }

  @override
  Future<void> remove(String owner, String id) async {
    if (rows[id]?.owner == owner) rows.remove(id);
  }

  @override
  Future<void> clear(String owner) async {
    rows.removeWhere((_, row) => row.owner == owner);
  }
}

class QueueTransport extends StudentChatQueueTransport {
  final server = <String, ChatMessageRecord>{};
  final attempts = <PendingChatMessage>[];
  bool loseResponse = false, failBeforeInsert = false;
  Future<void> Function()? beforeSend;
  Object? reject;
  @override
  Future<String> resolve(String owner, String room) async =>
      'channel-$owner-$room';
  @override
  Future<ChatMessageRecord?> receipt(PendingChatMessage row) async =>
      server[row.id];
  @override
  Future<ChatMessageRecord> send(PendingChatMessage row) async {
    attempts.add(row);
    await beforeSend?.call();
    if (reject != null) throw reject!;
    if (failBeforeInsert) throw const SocketException('No response');
    final record = server.putIfAbsent(
      row.id,
      () => ChatMessageRecord(
        id: row.id,
        channelId: row.channelId!,
        senderId: row.owner,
        senderAlias: 'Server alias',
        senderRole: UserRole.user,
        body: row.body,
        sentAt: DateTime.now().toUtc(),
      ),
    );
    if (loseResponse) throw const SocketException('Response lost');
    return record;
  }
}

class QueueHistoryGateway implements StudentChatGateway {
  QueueHistoryGateway(this.online, this.transport);
  final bool Function() online;
  final QueueTransport transport;
  Future<StudentChatRoom> _open(String owner, String room) async {
    if (!online()) throw const SocketException('offline');
    return QueueHistoryRoom(owner, room, transport);
  }

  @override
  Future<StudentChatRoom> openCommunity(String owner) =>
      _open(owner, 'community');
  @override
  Future<StudentChatRoom> openDepartment(
    String owner,
    SupportDepartment department,
  ) => _open(owner, department.name);
}

class QueueHistoryRoom implements StudentChatRoom {
  QueueHistoryRoom(this.owner, this.key, this.transport);
  final String owner, key;
  final QueueTransport transport;
  @override
  Future<ChatMessagePage> load({ChatMessageUiModel? before}) async =>
      ChatMessagePage(
        messages: transport.server.values
            .where((r) => r.channelId == 'channel-$owner-$key')
            .map(
              (r) => ChatMessageUiModel(
                id: r.id,
                senderId: r.senderId!,
                senderAlias: r.senderAlias,
                text: r.body,
                sentAt: r.sentAt,
                delivery: MessageDelivery.delivered,
              ),
            )
            .toList(),
        hasOlder: false,
      );
  @override
  StudentChatSubscription subscribe({
    required void Function(ChatMessageUiModel) onInsert,
    required void Function(String) onDelete,
    required void Function(ChatLiveStatus) onStatus,
  }) => NoopSubscription();
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class NoopSubscription implements StudentChatSubscription {
  @override
  Future<void> cancel() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late StudentChatOutboxStore store;
  late QueueTransport transport;
  late StudentChatOutbox queue;
  var online = false, foreground = true;
  String? owner = 'a';
  StudentChatOutbox makeQueue(StudentChatOutboxStore storage) =>
      StudentChatOutbox(
        store: storage,
        transport: transport,
        currentUserId: () => owner,
        onlineProbe: () async => online,
        foreground: () => foreground,
        pollInterval: const Duration(hours: 1),
      );
  setUp(() async {
    sqfliteFfiInit();
    temp = await Directory.systemTemp.createTemp('student-chat-outbox-');
    store = StudentChatOutboxStore(
      factory: databaseFactoryFfi,
      path: '${temp.path}/queue.db',
    );
    transport = QueueTransport();
    online = false;
    foreground = true;
    owner = 'a';
    queue = makeQueue(store);
    await queue.start('a', 'Student');
    await queue.flush();
  });
  tearDown(() async {
    await queue.flush();
    queue.dispose();
    await store.close();
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  test('offline sends persist after restart and every room uploads in FIFO only in foreground', () async {
    final ids = <String>[];
    for (final room in [
      'community',
      'facilities',
      'cleaner',
      'parking',
      'security',
    ]) {
      final message = await queue.enqueue('a', room, 'Message to $room');
      ids.add(message.id);
      expect(message.delivery, MessageDelivery.queued);
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(message.id),
        isTrue,
      );
    }
    await queue.flush();
    expect(transport.attempts, isEmpty);
    queue.dispose();
    await store.close();
    store = StudentChatOutboxStore(
      factory: databaseFactoryFfi,
      path: '${temp.path}/queue.db',
    );
    queue = makeQueue(store);
    await queue.start('a', 'Student');
    await queue.flush();
    expect(queue.pendingCount, 5);
    online = true;
    foreground = false;
    await queue.flush();
    expect(transport.attempts, isEmpty);
    foreground = true;
    await queue.flush();
    expect(queue.pendingCount, 0);
    expect(transport.attempts.map((r) => r.id), ids);
    expect(transport.server, hasLength(5));
    expect(
      queue.forRoom('community').single.message.sentAt,
      transport.server[ids.first]!.sentAt,
    );
    await queue.flush();
    expect(transport.attempts, hasLength(5));
  });

  test(
    'lost server response is reconciled by exact UUID without a second insert',
    () async {
      final message = await queue.enqueue('a', 'community', 'Hello');
      await queue.flush();
      online = true;
      transport.loseResponse = true;
      await queue.flush();
      expect(
        queue.forRoom('community').single.delivery,
        MessageDelivery.needsCheck,
      );
      expect(transport.server, hasLength(1));
      await queue.flush();
      expect(
        queue.forRoom('community').single.delivery,
        MessageDelivery.delivered,
      );
      expect(transport.attempts.single.id, message.id);
    },
  );

  test('unconfirmed absent receipt stays held until explicit retry with the same UUID', () async {
    final message = await queue.enqueue('a', 'community', 'Hello');
    await queue.flush();
    online = true;
    transport.failBeforeInsert = true;
    await queue.flush();
    await queue.flush();
    expect(transport.attempts, hasLength(1));
    expect(transport.server, isEmpty);
    expect(
      queue.forRoom('community').single.delivery,
      MessageDelivery.needsCheck,
    );
    transport.failBeforeInsert = false;
    await queue.retry(message.id);
    expect(transport.attempts.map((r) => r.id), [message.id, message.id]);
    expect(transport.server, hasLength(1));
    expect(queue.pendingCount, 0);
  });

  test('interrupted sending is checked on restart rather than automatically resent', () async {
    final message = await queue.enqueue('a', 'security', 'Help');
    await queue.flush();
    final row = (await store.load('a')).single.copy(
      delivery: MessageDelivery.sending,
      channelId: 'channel-a-security',
    );
    await store.save(row);
    queue.dispose();
    queue = makeQueue(store);
    await queue.start('a', 'Student');
    await queue.flush();
    expect(
      queue.forRoom('security').single.delivery,
      MessageDelivery.needsCheck,
    );
    online = true;
    await queue.flush();
    expect(transport.attempts, isEmpty);
    expect(queue.forRoom('security').single.id, message.id);
  });

  test('concurrent sync calls share one upload and pausing stops subsequent queued sends', () async {
    await queue.enqueue('a', 'community', 'First');
    await queue.enqueue('a', 'parking', 'Second');
    await queue.flush();
    final entered = Completer<void>(), finish = Completer<void>();
    transport.beforeSend = () async {
      entered.complete();
      await finish.future;
    };
    online = true;
    final first = queue.flush();
    await entered.future;
    expect(identical(first, queue.flush()), isTrue);
    queue.pause();
    finish.complete();
    await first;
    expect(transport.attempts, hasLength(1));
    expect(queue.pendingCount, 1);
    transport.beforeSend = null;
    queue.resume();
    await queue.flush();
    expect(transport.attempts, hasLength(2));
  });

  test('signout/account switch cannot expose or send another students queued messages', () async {
    await queue.enqueue('a', 'community', 'Private A');
    await queue.flush();
    owner = 'b';
    await queue.start('b', 'B');
    await queue.flush();
    expect(queue.pendingCount, 0);
    await expectLater(
      queue.enqueue('a', 'community', 'Wrong owner'),
      throwsStateError,
    );
    await queue.enqueue('b', 'security', 'Private B');
    await queue.flush();
    await queue.clear('a');
    expect(await store.load('a'), isEmpty);
    expect((await store.load('b')).single.body, 'Private B');
    online = true;
    await queue.flush();
    expect(transport.attempts.single.owner, 'b');
  });

  test('confirmed messages disappear from the outbox after authoritative history and stay deleted', () async {
    await queue.enqueue('a', 'community', 'Hello');
    await queue.flush();
    online = true;
    await queue.flush();
    expect(queue.forRoom('community'), hasLength(1));
    await queue.reconcile(
      'community',
      DateTime.now().toUtc().add(const Duration(seconds: 1)),
    );
    expect(queue.forRoom('community'), isEmpty);
    transport.server.clear();
    await queue.flush();
    expect(transport.attempts, hasLength(1));
  });

  test(
    'new department can be queued without creating a server thread offline',
    () async {
      final gateway = QueuedStudentChatGateway(
        delegate: QueueHistoryGateway(() => online, transport),
        outbox: queue,
      );
      final room = await gateway.openDepartment(
        'a',
        SupportDepartment.security,
      );
      expect((await room.load()).offline, isTrue);
      final local = await room.send('Support request');
      await queue.flush();
      expect((await room.load()).messages.single.id, local.id);
      expect(transport.attempts, isEmpty);
      online = true;
      await queue.flush();
      final page = await room.load();
      expect(page.offline, isFalse);
      expect(page.messages.single.id, local.id);
      expect(page.messages.single.delivery, MessageDelivery.delivered);
    },
  );

  test(
    'server rejection stays failed and never becomes a delivered bubble',
    () async {
      await queue.enqueue('a', 'community', 'Rejected');
      await queue.flush();
      online = true;
      transport.reject = const DatabaseException(
        code: '42501',
        message: 'Forbidden',
      );
      await queue.flush();
      await queue.flush();
      expect(
        queue.forRoom('community').single.delivery,
        MessageDelivery.failed,
      );
      expect(transport.attempts, hasLength(1));
      expect(transport.server, isEmpty);
    },
  );

  test(
    'disk failure never claims the message was queued or uploads it',
    () async {
      queue.dispose();
      await store.close();
      final memory = MemoryChatStore()..failSave = true;
      queue = makeQueue(memory);
      await queue.start('a', 'Student');
      await queue.flush();
      await expectLater(
        queue.enqueue('a', 'community', 'Cannot save'),
        throwsStateError,
      );
      expect(queue.pendingCount, 0);
      expect(transport.attempts, isEmpty);
    },
  );

  test('removing an unsent message cannot delete a server message', () async {
    final message = await queue.enqueue('a', 'community', 'Remove me');
    await queue.flush();
    await queue.remove(message.id);
    expect(queue.pendingCount, 0);
    online = true;
    await queue.flush();
    expect(transport.attempts, isEmpty);
  });

  testWidgets(
    'sign-out warns about queued chat even when there are no queued reports',
    (tester) async {
      queue.dispose();
      await tester.runAsync(store.close);
      owner = 'account-a';
      final memory = MemoryChatStore();
      queue = makeQueue(memory);
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      final reports = MemoryQueue()..rows = [];
      final offline = StudentOfflineServices(
        cache: OfflineCacheService(),
        queue: reports,
        sync: LocalSync(),
        currentUserId: () => owner,
      );
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          offlineServices: offline,
          chatGateway: QueuedStudentChatGateway(
            delegate: QueueHistoryGateway(() => online, transport),
            outbox: queue,
          ),
          accountPreferences: (id) => StudentPreferences(
            studentId: id,
            readString: (_) async => null,
            writeString: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await queue.enqueue('account-a', 'community', 'Keep until sent');
      await queue.flush();
      await tapKey(tester, 'student-settings');
      await tester.ensureVisible(find.text('Sign out').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out').last);
      await tester.pumpAndSettle();
      await tapKey(tester, 'confirm-sign-out');
      expect(find.text('Unsent items on this device'), findsOneWidget);
      expect(auth.logouts, 0);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(queue.pendingCount, 1);
      expect(auth.logouts, 0);
      expect((await memory.load('account-a')).single.body, 'Keep until sent');
      await tester.ensureVisible(find.text('Sign out').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out').last);
      await tester.pumpAndSettle();
      await tapKey(tester, 'confirm-sign-out');
      await tester.tap(find.text('Sign out').last);
      await tester.pumpAndSettle();
      expect(auth.logouts, 1);
      expect(await memory.load('account-a'), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'offline Send shows a queued bubble and reconnect sends without reopening the conversation',
    (tester) async {
      // Widget test uses a memory store; persistence is exercised by SQLite tests above.
      queue.dispose();
      await tester.runAsync(store.close);
      final memory = MemoryChatStore();
      queue = makeQueue(memory);
      final session = StudentChatSession(
        studentId: 'a',
        alias: 'Student',
        gateway: QueuedStudentChatGateway(
          delegate: QueueHistoryGateway(() => online, transport),
          outbox: queue,
        ),
      );
      await session.community.refresh();
      await queue.flush();
      await tester.pumpWidget(
        MaterialApp(
          theme: campusTheme(),
          localizationsDelegates: const [CampusStrings.delegate],
          home: Scaffold(body: CommunityChatPage(viewModel: session.community)),
        ),
      );
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('chat-input'));
      await tester.enterText(input, 'Offline hello');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(
        session.community.messages.single.delivery,
        MessageDelivery.queued,
      );
      expect(find.text('Waiting to send'), findsOneWidget);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(transport.server, isEmpty);
      online = true;
      await queue.flush();
      await tester.pumpAndSettle();
      expect(
        session.community.messages.single.delivery,
        MessageDelivery.delivered,
      );
      expect(transport.server, hasLength(1));
      await session.community.refresh();
      await tester.pumpAndSettle();
      expect(session.community.messages, hasLength(1));
      expect(find.text('Waiting to send'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
    },
  );
}
