import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/data/student_leaderboard_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/models/leaderboard_entry_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/view_models/leaderboard_view_model.dart';

LeaderboardRecord ranking(
  String id, {
  int rank = 1,
  int points = 123,
  int contributions = 4,
}) => LeaderboardRecord(
  profileId: id,
  rank: rank,
  publicAlias: 'Alias $id',
  points: points,
  verifiedContributions: contributions,
);

class FakeLeaderboardService extends LeaderboardService {
  final top = <DbRankingPeriod, List<LeaderboardRecord>>{};
  final mine = <DbRankingPeriod, LeaderboardRecord>{};
  final requested = <DbRankingPeriod>[];
  final limits = <int>[];
  DbRankingPeriod? failedPeriod;
  @override
  Future<List<LeaderboardRecord>> getStudentLeaderboard(
    DbRankingPeriod period, {
    int limit = 20,
  }) async {
    requested.add(period);
    limits.add(limit);
    if (period == failedPeriod) throw StateError('offline');
    return top[period] ?? [];
  }

  @override
  Future<LeaderboardRecord?> getMyStudentRank(DbRankingPeriod period) async =>
      mine[period];
}

void main() {
  test('loads both periods and own rank outside Top 20 without recalculating points', () async {
    final service = FakeLeaderboardService()
      ..top[DbRankingPeriod.monthly] = [ranking('leader', points: 500)]
      ..mine[DbRankingPeriod.monthly] = ranking(
        'me',
        rank: 42,
        points: 17,
        contributions: 2,
      )
      ..top[DbRankingPeriod.allTime] = [ranking('other-leader', points: 1500)]
      ..mine[DbRankingPeriod.allTime] = ranking(
        'me',
        rank: 24,
        points: 137,
        contributions: 19,
      );
    final gateway = SupabaseStudentLeaderboardGateway(service: service);
    final vm = LeaderboardViewModel(
      currentStudentId: 'me',
      rankings: {},
      loadSnapshot: () => gateway.load('me'),
    );
    addTearDown(vm.dispose);
    await vm.refresh();
    expect(service.requested, containsAll(DbRankingPeriod.values));
    expect(service.limits, [20, 20]);
    expect(vm.entries.single.alias, 'Alias leader');
    expect(vm.currentStudent?.rank, 42);
    expect(vm.currentStudent?.points, 17);
    expect(vm.currentStudent?.verifiedContributions, 2);
    expect(vm.entries.any((entry) => entry.studentId == 'me'), isFalse);
    vm.setPeriod(RankingPeriod.allTime);
    expect(vm.currentStudent?.rank, 24);
    expect(vm.currentStudent?.points, 137);
    expect(vm.currentStudent?.verifiedContributions, 19);
    expect(vm.lastUpdated, isNotNull);
  });

  test('ties and backend-supplied ranks are preserved', () async {
    final service = FakeLeaderboardService()
      ..top[DbRankingPeriod.monthly] = [
        ranking('a', rank: 1),
        ranking('b', rank: 1),
        ranking('c', rank: 2),
      ];
    final snapshot = await SupabaseStudentLeaderboardGateway(service: service)
        .load('me');
    expect(
      snapshot.rankings[RankingPeriod.monthly]!.map((entry) => entry.rank),
      [1, 1, 2],
    );
    expect(
      snapshot.rankings[RankingPeriod.monthly]!.map((entry) => entry.points),
      [123, 123, 123],
    );
  });

  test('empty results do not invent a zero-score rank', () async {
    final gateway = SupabaseStudentLeaderboardGateway(
      service: FakeLeaderboardService(),
    );
    final vm = LeaderboardViewModel(
      currentStudentId: 'me',
      rankings: {},
      loadSnapshot: () => gateway.load('me'),
    );
    addTearDown(vm.dispose);
    await vm.refresh();
    expect(vm.hasError, isFalse);
    expect(vm.entries, isEmpty);
    expect(vm.currentStudent, isNull);
    expect(vm.hasData, isFalse);
  });

  test('rejects a current-rank response for another account', () async {
    final service = FakeLeaderboardService()
      ..mine[DbRankingPeriod.monthly] = ranking('other');
    await expectLater(
      SupabaseStudentLeaderboardGateway(service: service).load('me'),
      throwsStateError,
    );
  });

  test('rejects invalid negative contribution points safely', () async {
    final service = FakeLeaderboardService()
      ..top[DbRankingPeriod.monthly] = [ranking('a', points: -1)];
    await expectLater(
      SupabaseStudentLeaderboardGateway(service: service).load('me'),
      throwsStateError,
    );
  });

  test(
    'rejects duplicate student rows instead of showing two positions',
    () async {
      final service = FakeLeaderboardService()
        ..top[DbRankingPeriod.monthly] = [ranking('a'), ranking('a', rank: 2)];
      await expectLater(
        SupabaseStudentLeaderboardGateway(service: service).load('me'),
        throwsStateError,
      );
    },
  );

  test('one failed period retains the previous complete refresh and supports retry', () async {
    final service = FakeLeaderboardService()
      ..top[DbRankingPeriod.monthly] = [ranking('leader')]
      ..mine[DbRankingPeriod.monthly] = ranking('me', rank: 42);
    final gateway = SupabaseStudentLeaderboardGateway(service: service);
    final vm = LeaderboardViewModel(
      currentStudentId: 'me',
      rankings: {},
      loadSnapshot: () => gateway.load('me'),
    );
    addTearDown(vm.dispose);
    await vm.refresh();
    final originalTime = vm.lastUpdated;
    service.top[DbRankingPeriod.monthly] = [ranking('new-leader')];
    service.failedPeriod = DbRankingPeriod.allTime;
    await vm.refresh();
    expect(vm.hasError, isTrue);
    expect(vm.entries.single.studentId, 'leader');
    expect(vm.currentStudent?.rank, 42);
    expect(vm.lastUpdated, originalTime);
    service.failedPeriod = null;
    await vm.refresh();
    expect(vm.hasError, isFalse);
    expect(vm.entries.single.studentId, 'new-leader');
  });

  test(
    'refresh clears an old own rank when the backend returns not ranked',
    () async {
      final service = FakeLeaderboardService()
        ..mine[DbRankingPeriod.monthly] = ranking('me', rank: 42);
      final gateway = SupabaseStudentLeaderboardGateway(service: service);
      final vm = LeaderboardViewModel(
        currentStudentId: 'me',
        rankings: {},
        loadSnapshot: () => gateway.load('me'),
      );
      addTearDown(vm.dispose);
      await vm.refresh();
      expect(vm.currentStudent?.rank, 42);
      service.mine.clear();
      await vm.refresh();
      expect(vm.currentStudent, isNull);
    },
  );

  test(
    'late refresh result cannot populate a disposed account view model',
    () async {
      final pending = Completer<LeaderboardSnapshot>();
      final vm = LeaderboardViewModel(
        currentStudentId: 'me',
        rankings: {},
        loadSnapshot: () => pending.future,
      );
      final request = vm.refresh();
      vm.dispose();
      pending.complete(
        LeaderboardSnapshot(
          rankings: {
            RankingPeriod.monthly: [
              const LeaderboardEntryUiModel(
                studentId: 'leader',
                rank: 1,
                alias: 'Owl',
                points: 99,
                verifiedContributions: 8,
              ),
            ],
          },
          currentStudentEntries: {},
        ),
      );
      await request;
      expect(vm.entries, isEmpty);
      expect(vm.lastUpdated, isNull);
    },
  );
}
