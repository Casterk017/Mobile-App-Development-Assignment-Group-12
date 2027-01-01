import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/data/student_leaderboard_cache.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/data/student_leaderboard_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/models/leaderboard_entry_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/view_models/leaderboard_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/views/leaderboard_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/chat_message_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/view_models/community_chat_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/views/community_chat_page.dart';

import 'student_leaderboard_gateway_test.dart'
    show FakeLeaderboardService, ranking;

class CachedRankingService extends FakeLeaderboardService {
  Object? error;
  @override
  Future<List<LeaderboardRecord>> getStudentLeaderboard(
    DbRankingPeriod period, {
    int limit = 20,
  }) async {
    if (error != null) throw error!;
    return super.getStudentLeaderboard(period, limit: limit);
  }
}

void main() {
  late Map<String, String> storage;
  late DateTime clock;
  StudentLeaderboardCache cache() => StudentLeaderboardCache(
    readString: (key) async => storage[key],
    writeString: (key, value) async {
      storage[key] = value;
    },
    removeKey: (key) async {
      storage.remove(key);
    },
    clock: () => clock,
  );
  CachedRankingService service() => CachedRankingService()
    ..top[DbRankingPeriod.monthly] = [
      ranking('cedar', points: 100),
      ranking('river', rank: 2, points: 80),
      ranking('iris', rank: 3, points: 60),
    ]
    ..mine[DbRankingPeriod.monthly] = ranking('me', rank: 4, points: 40)
    ..top[DbRankingPeriod.allTime] = [
      ranking('river', points: 500),
      ranking('iris', rank: 2, points: 400),
      ranking('cedar', rank: 3, points: 300),
    ]
    ..mine[DbRankingPeriod.allTime] = ranking('me', rank: 8, points: 200);
  setUp(() {
    storage = {};
    clock = DateTime.now().toUtc();
  });
  Widget host(Widget page, {Brightness brightness = Brightness.light}) =>
      MaterialApp(
        theme: campusTheme(brightness: brightness),
        localizationsDelegates: const [CampusStrings.delegate],
        home: Scaffold(body: page),
      );

  test('both leaderboard periods survive adapter recreation without changing scores', () async {
    final api = service();
    final gateway = SupabaseStudentLeaderboardGateway(
      service: api,
      savedLeaderboard: cache(),
      currentStudentId: () => 'me',
    );
    await gateway.load('me');
    api.error = const SocketException('offline');
    final restored = await SupabaseStudentLeaderboardGateway(
      service: api,
      savedLeaderboard: cache(),
      currentStudentId: () => 'me',
    ).load('me');
    expect(restored.offline, isTrue);
    expect(restored.personalOnly, isFalse);
    expect(restored.syncedAt, clock);
    expect(restored.rankings[RankingPeriod.monthly]!.map((e) => e.points), [
      100,
      80,
      60,
    ]);
    expect(restored.rankings[RankingPeriod.allTime]!.map((e) => e.points), [
      500,
      400,
      300,
    ]);
    expect(restored.currentStudentEntries[RankingPeriod.monthly]!.rank, 4);
    expect(restored.currentStudentEntries[RankingPeriod.allTime]!.rank, 8);
  });

  test(
    'cached leaders never hide authorization errors and remain account-scoped',
    () async {
      final api = service();
      final gateway = SupabaseStudentLeaderboardGateway(
        service: api,
        savedLeaderboard: cache(),
        currentStudentId: () => 'me',
      );
      await gateway.load('me');
      api.error = const DatabaseException(code: '42501', message: 'Forbidden');
      await expectLater(gateway.load('me'), throwsA(isA<DatabaseException>()));
      expect(await cache().read('someone-else'), isNull);
      await expectLater(gateway.load('someone-else'), throwsStateError);
      await gateway.clearCached('me');
      expect(storage, isEmpty);
    },
  );

  test(
    'previous month snapshot is not presented as this months scores',
    () async {
      clock = DateTime.utc(2027, 1, 31, 12);
      await SupabaseStudentLeaderboardGateway(
        service: service(),
        savedLeaderboard: cache(),
        currentStudentId: () => 'me',
      ).load('me');
      clock = DateTime.utc(2027, 2, 1, 12);
      final saved = (await cache().read('me'))!;
      expect(saved.rankings[RankingPeriod.monthly], isNull);
      expect(saved.currentStudentEntries[RankingPeriod.monthly], isNull);
      expect(saved.rankings[RankingPeriod.allTime], hasLength(3));
      expect(saved.currentStudentEntries[RankingPeriod.allTime]!.points, 200);
    },
  );

  test('damaged or wrong-owner snapshots are rejected', () async {
    await SupabaseStudentLeaderboardGateway(
      service: service(),
      savedLeaderboard: cache(),
      currentStudentId: () => 'me',
    ).load('me');
    final key = storage.keys.single;
    final value = jsonDecode(storage[key]!) as Map<String, dynamic>;
    value['owner'] = 'someone-else';
    storage[key] = jsonEncode(value);
    expect(await cache().read('me'), isNull);
    storage[key] = '{broken';
    expect(await cache().read('me'), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'offline ranking keeps its podium and score list in $brightness',
      (tester) async {
        final api = service();
        final gateway = SupabaseStudentLeaderboardGateway(
          service: api,
          savedLeaderboard: cache(),
          currentStudentId: () => 'me',
        );
        await gateway.load('me');
        api.error = const SocketException('offline');
        final vm = LeaderboardViewModel(
          currentStudentId: 'me',
          rankings: {},
          loadSnapshot: () => gateway.load('me'),
        );
        addTearDown(vm.dispose);
        await vm.refresh();
        await tester.pumpWidget(
          host(LeaderboardPage(viewModel: vm), brightness: brightness),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('leaderboard-podium')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('ranking-list-cedar')),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const ValueKey('ranking-list-cedar')),
          findsOneWidget,
        );
        expect(vm.entries.map((e) => e.points), [100, 80, 60]);
        vm.setPeriod(RankingPeriod.allTime);
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('leaderboard-podium')),
          findsOneWidget,
        );
        expect(vm.entries.map((e) => e.points), [500, 400, 300]);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'offline chat accepts a draft and Enter cannot send until reconnected',
    (tester) async {
      var online = false;
      var sent = 0;
      TextEditingValue? draft;
      final vm = CommunityChatViewModel(
        currentStudentId: 'me',
        currentAlias: 'You',
        messages: [],
        loadPage: (_) async =>
            ChatMessagePage(messages: [], hasOlder: false, offline: !online),
        sendMessage: (text) async {
          sent++;
          return ChatMessageUiModel(
            id: 'confirmed',
            senderId: 'me',
            senderAlias: 'You',
            text: text,
            sentAt: DateTime.now(),
            delivery: MessageDelivery.delivered,
          );
        },
      );
      addTearDown(vm.dispose);
      await vm.refresh();
      await tester.pumpWidget(
        host(
          CommunityChatPage(
            viewModel: vm,
            onDraftChanged: (value) => draft = value,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('chat-input'));
      expect(tester.widget<TextField>(input).enabled, isTrue);
      await tester.tap(input);
      await tester.enterText(input, 'Please check the walkway');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(sent, 0);
      expect(vm.messages, isEmpty);
      expect(draft!.text, 'Please check the walkway');
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('send-message')))
            .onPressed,
        isNull,
      );
      online = true;
      await vm.refresh();
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(input).controller!.text,
        'Please check the walkway',
      );
      expect(sent, 0); // Drafts are never silently auto-sent on reconnection.
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();
      expect(sent, 1);
      expect(vm.messages.single.delivery, MessageDelivery.delivered);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
