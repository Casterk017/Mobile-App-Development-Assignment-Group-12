/// Ranks and points are supplied by the scoring owner, never awarded by the UI.
class LeaderboardEntryUiModel {
  const LeaderboardEntryUiModel({
    required this.studentId,
    required this.rank,
    required this.alias,
    required this.points,
    required this.verifiedContributions,
  }) : assert(rank > 0),
       assert(points >= 0),
       assert(verifiedContributions >= 0);
  final String studentId;
  final int rank;
  final String alias;
  final int points;
  final int verifiedContributions;

  String get initials {
    final words = alias
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (words.length == 1)
      return String.fromCharCodes(words.single.runes.take(2)).toUpperCase();
    final value = alias
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => String.fromCharCode(part.runes.first))
        .join()
        .toUpperCase();
    return value.isEmpty ? '?' : value;
  }
}

enum RankingPeriod { monthly, allTime }

/// One complete refresh, including the current student's rank outside the Top 20.
class LeaderboardSnapshot {
  LeaderboardSnapshot({
    this.offline = false,
    this.syncedAt,
    this.personalOnly = false,
    required Map<RankingPeriod, List<LeaderboardEntryUiModel>> rankings,
    required Map<RankingPeriod, LeaderboardEntryUiModel> currentStudentEntries,
  }) : rankings = Map.unmodifiable({
         for (final entry in rankings.entries)
           entry.key: List<LeaderboardEntryUiModel>.unmodifiable(entry.value),
       }),
       currentStudentEntries = Map.unmodifiable(currentStudentEntries);
  final bool offline, personalOnly;
  final DateTime? syncedAt;
  final Map<RankingPeriod, List<LeaderboardEntryUiModel>> rankings;
  final Map<RankingPeriod, LeaderboardEntryUiModel> currentStudentEntries;
}
