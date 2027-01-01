import 'package:flutter/foundation.dart';

import '../models/leaderboard_entry_ui_model.dart';

class LeaderboardViewModel extends ChangeNotifier {
  LeaderboardViewModel({
    required this.currentStudentId,
    required Map<RankingPeriod, List<LeaderboardEntryUiModel>> rankings,
    Map<RankingPeriod, LeaderboardEntryUiModel> currentStudentEntries =
        const {},
    this.loadRankings,
    this.loadSnapshot,
    this.month,
    DateTime? lastUpdated,
    this.offline = false,
    bool initialLoading = false,
    bool initialError = false,
  }) : assert(loadRankings == null || loadSnapshot == null),
       _lastUpdated = lastUpdated,
       _rankings = {
         for (final entry in rankings.entries) entry.key: List.of(entry.value),
       },
       _currentStudentEntries = Map.of(currentStudentEntries),
       _loading = initialLoading,
       _hasError = initialError;

  final String currentStudentId;
  final DateTime? month;
  DateTime? _lastUpdated;
  DateTime? get lastUpdated => _lastUpdated;
  bool offline;
  bool personalOnly = false;
  bool get hasData =>
      _rankings.values.any((entries) => entries.isNotEmpty) ||
      _currentStudentEntries.isNotEmpty;
  bool get hasLoader => loadSnapshot != null || loadRankings != null;
  final Future<LeaderboardSnapshot> Function()? loadSnapshot;
  final Future<Map<RankingPeriod, List<LeaderboardEntryUiModel>>> Function()?
  loadRankings;
  Map<RankingPeriod, List<LeaderboardEntryUiModel>> _rankings;
  Map<RankingPeriod, LeaderboardEntryUiModel> _currentStudentEntries;
  RankingPeriod _period = RankingPeriod.monthly;
  bool _loading;
  bool _hasError;
  bool _disposed = false;
  RankingPeriod get period => _period;
  bool get loading => _loading;
  bool get hasError => _hasError;
  List<LeaderboardEntryUiModel> get entries => List.unmodifiable(
    List<LeaderboardEntryUiModel>.of(_rankings[_period] ?? [])
      ..sort((a, b) => a.rank.compareTo(b.rank)),
  );
  LeaderboardEntryUiModel? get currentStudent {
    final supplied = _currentStudentEntries[_period];
    if (supplied?.studentId == currentStudentId) return supplied;
    // The connected own-rank endpoint is authoritative, including "not ranked".
    if (loadSnapshot != null) return null;
    for (final entry in entries) {
      if (entry.studentId == currentStudentId) return entry;
    }
    return null;
  }

  void setPeriod(RankingPeriod value) {
    _period = value;
    notifyListeners();
  }

  void replaceRankings(
    Map<RankingPeriod, List<LeaderboardEntryUiModel>> rankings,
  ) {
    _rankings = {
      for (final entry in rankings.entries) entry.key: List.of(entry.value),
    };
    _hasError = false;
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_disposed || !hasLoader || _loading) return;
    _loading = true;
    _hasError = false;
    notifyListeners();
    try {
      if (loadSnapshot case final load?) {
        final snapshot = await load();
        if (!_disposed) {
          _rankings = {
            for (final entry in snapshot.rankings.entries)
              entry.key: List.of(entry.value),
          };
          _currentStudentEntries = Map.of(snapshot.currentStudentEntries);
          offline = snapshot.offline;
          personalOnly = snapshot.personalOnly;
          _lastUpdated = snapshot.syncedAt ?? DateTime.now();
        }
      } else {
        final results = await loadRankings!();
        if (!_disposed) {
          _rankings = {
            for (final entry in results.entries)
              entry.key: List.of(entry.value),
          };
          _lastUpdated = DateTime.now();
        }
      }
    } catch (_) {
      if (!_disposed) _hasError = true;
    } finally {
      if (!_disposed) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
