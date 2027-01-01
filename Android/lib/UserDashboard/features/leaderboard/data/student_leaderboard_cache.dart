import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/leaderboard_entry_ui_model.dart';

/// Account-scoped, last-confirmed Top 20 for display only. Never awards points.
class StudentLeaderboardCache {
  StudentLeaderboardCache({
    required this.readString,
    required this.writeString,
    required this.removeKey,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;
  factory StudentLeaderboardCache.device() {
    final preferences = SharedPreferencesAsync();
    return StudentLeaderboardCache(
      readString: preferences.getString,
      writeString: preferences.setString,
      removeKey: preferences.remove,
    );
  }
  final Future<String?> Function(String) readString;
  final Future<void> Function(String, String) writeString;
  final Future<void> Function(String) removeKey;
  final DateTime Function() _clock;
  String _key(String id) {
    if (id.isEmpty) throw ArgumentError('Missing leaderboard owner.');
    return 'campussafe.student.$id.leaderboard.v1';
  }

  Map<String, Object> _entry(LeaderboardEntryUiModel e) => {
    'id': e.studentId,
    'rank': e.rank,
    'alias': e.alias,
    'points': e.points,
    'contributions': e.verifiedContributions,
  };
  LeaderboardEntryUiModel _parse(dynamic value) {
    final row = value as Map<String, dynamic>;
    final id = row['id'] as String, alias = row['alias'] as String;
    final rank = row['rank'] as int, points = row['points'] as int;
    final contributions = row['contributions'] as int;
    if (id.isEmpty || rank < 1 || points < 0 || contributions < 0) {
      throw const FormatException('Invalid cached ranking.');
    }
    return LeaderboardEntryUiModel(
      studentId: id,
      rank: rank,
      alias: alias,
      points: points,
      verifiedContributions: contributions,
    );
  }

  Future<void> write(String studentId, LeaderboardSnapshot snapshot) async {
    if (snapshot.offline || snapshot.personalOnly) return;
    if (snapshot.currentStudentEntries.values.any(
      (e) => e.studentId != studentId,
    )) {
      throw const FormatException('Wrong cached leaderboard owner.');
    }
    await writeString(
      _key(studentId),
      jsonEncode({
        'owner': studentId,
        'savedAt': _clock().toUtc().toIso8601String(),
        'periods': {
          for (final period in RankingPeriod.values)
            period.name: {
              'leaders': (snapshot.rankings[period] ?? [])
                  .take(20)
                  .map(_entry)
                  .toList(),
              'mine': snapshot.currentStudentEntries[period] == null
                  ? null
                  : _entry(snapshot.currentStudentEntries[period]!),
            },
        },
      }),
    );
  }

  Future<LeaderboardSnapshot?> read(String studentId) async {
    final raw = await readString(_key(studentId));
    if (raw == null) return null;
    try {
      final row = jsonDecode(raw) as Map<String, dynamic>;
      if (row['owner'] != studentId) return null;
      final savedAt = DateTime.parse(row['savedAt'] as String).toUtc();
      final now = _clock().toUtc();
      if (savedAt.isAfter(now.add(const Duration(minutes: 5)))) return null;
      final periods = row['periods'] as Map<String, dynamic>;
      final rankings = <RankingPeriod, List<LeaderboardEntryUiModel>>{};
      final mine = <RankingPeriod, LeaderboardEntryUiModel>{};
      for (final period in RankingPeriod.values) {
        // Last month's scores must never be labelled "This month".
        if (period == RankingPeriod.monthly &&
            (savedAt.year != now.year || savedAt.month != now.month))
          continue;
        final data = periods[period.name] as Map<String, dynamic>;
        final leaders = (data['leaders'] as List).map(_parse).toList();
        if (leaders.length > 20 ||
            leaders.map((e) => e.studentId).toSet().length != leaders.length) {
          return null;
        }
        rankings[period] = leaders;
        if (data['mine'] != null) {
          final entry = _parse(data['mine']);
          if (entry.studentId != studentId) return null;
          mine[period] = entry;
        }
      }
      return LeaderboardSnapshot(
        rankings: rankings,
        currentStudentEntries: mine,
        offline: true,
        syncedAt: savedAt,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clear(String studentId) => removeKey(_key(studentId));
}
