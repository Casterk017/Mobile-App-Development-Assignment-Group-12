import '../../../../Database/database.dart';
import '../models/leaderboard_entry_ui_model.dart';

abstract class StudentLeaderboardGateway {
  Future<LeaderboardSnapshot> load(String studentId);
}

/// Display adapter only: ranks and contribution points come from the backend.
class SupabaseStudentLeaderboardGateway implements StudentLeaderboardGateway {
  SupabaseStudentLeaderboardGateway({LeaderboardService? service})
    : _service = service ?? LeaderboardService();
  final LeaderboardService _service;

  @override
  Future<LeaderboardSnapshot> load(String studentId) async {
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
