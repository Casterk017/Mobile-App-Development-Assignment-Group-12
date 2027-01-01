import 'student_leaderboard_cache.dart';

import '../../../../Database/database.dart';
import '../models/leaderboard_entry_ui_model.dart';

abstract class StudentLeaderboardGateway {
  Future<LeaderboardSnapshot> load(String studentId);
}

abstract interface class StudentLeaderboardCacheLifecycle {
  Future<void> clearCached(String studentId);
}

/// Display adapter only: ranks and contribution points come from the backend.
class SupabaseStudentLeaderboardGateway
    implements StudentLeaderboardGateway, StudentLeaderboardCacheLifecycle {
  SupabaseStudentLeaderboardGateway({
    LeaderboardService? service,
    this.cache,
    this.savedLeaderboard,
    String Function()? currentStudentId,
  }) : _service = service ?? LeaderboardService(),
       _currentStudentId =
           currentStudentId ?? DatabaseConfig.requireCurrentUserId;
  final OfflineCacheService? cache;
  final StudentLeaderboardCache? savedLeaderboard;
  @override
  Future<void> clearCached(String studentId) async {
    await savedLeaderboard?.clear(studentId);
  }

  final String Function() _currentStudentId;
  final LeaderboardService _service;

  Future<LeaderboardSnapshot> _live(String studentId) async {
    final periods = await Future.wait(
      RankingPeriod.values.map((period) async {
        final dbPeriod = switch (period) {
          RankingPeriod.monthly => DbRankingPeriod.monthly,
          RankingPeriod.allTime => DbRankingPeriod.allTime,
        };
        final leaders = await _service.getStudentLeaderboard(
          dbPeriod,
          limit: 20,
        );
        final mine = await _service.getMyStudentRank(dbPeriod);
        if (mine != null && mine.profileId != studentId) {
          throw StateError(
            'Current student ranking did not match this account.',
          );
        }
        final ids = <String>{};
        final entries = leaders
            .map((entry) {
              if (!ids.add(entry.profileId)) {
                throw StateError('Duplicate ranking entry.');
              }
              return _entry(entry);
            })
            .toList(growable: false);
        return (
          period: period,
          entries: entries,
          mine: mine == null ? null : _entry(mine),
        );
      }),
    );
    return LeaderboardSnapshot(
      rankings: {for (final result in periods) result.period: result.entries},
      currentStudentEntries: {
        for (final result in periods)
          if (result.mine != null) result.period: result.mine!,
      },
    );
  }

  @override
  Future<LeaderboardSnapshot> load(String studentId) async {
    void check() {
      if ((cache != null || savedLeaderboard != null) &&
          _currentStudentId() != studentId)
        throw StateError('Rank account changed.');
    }

    check();
    try {
      final snapshot = await _live(studentId)
          .timeout(const Duration(seconds: 8));
      check();
      try {
        await savedLeaderboard?.write(studentId, snapshot);
      } catch (_) {}
      check();
      if (cache != null) {
        try {
          await cache!.getProfileAndRanks(studentId);
        } catch (_) {}
      }
      check();
      return snapshot;
    } catch (error) {
      check();
      if (!OfflineCacheService.isOfflineNetworkError(error)) rethrow;
      try {
        final board = await savedLeaderboard?.read(studentId);
        check();
        if (board != null) return board;
      } catch (_) {
        check();
      }
      if (cache == null) rethrow;
      final saved = await cache!.getProfileAndRanks(studentId);
      check();
      if (saved.data.profile.id != studentId || !saved.isFromCache)
        throw StateError('Rank cache was not authoritative. Retry.');
      return LeaderboardSnapshot(
        rankings: const {},
        currentStudentEntries: {
          if (saved.data.monthlyRank != null)
            RankingPeriod.monthly: _entry(saved.data.monthlyRank!),
          if (saved.data.allTimeRank != null)
            RankingPeriod.allTime: _entry(saved.data.allTimeRank!),
        },
        offline: true,
        personalOnly: true,
        syncedAt: saved.syncedAt,
      );
    }
  }
}

LeaderboardEntryUiModel _entry(LeaderboardRecord record) {
  if (record.profileId.isEmpty ||
      record.rank < 1 ||
      record.points < 0 ||
      record.verifiedContributions < 0) {
    throw StateError('Invalid ranking data.');
  }
  return LeaderboardEntryUiModel(
    studentId: record.profileId,
    rank: record.rank,
    alias: record.publicAlias,
    points: record.points,
    verifiedContributions: record.verifiedContributions,
  );
}
