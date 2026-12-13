import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../models/leaderboard_entry_ui_model.dart';
import '../view_models/leaderboard_view_model.dart';
import '../widgets/leaderboard_entry_tile.dart';
import '../widgets/leaderboard_podium.dart';

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key, required this.viewModel});
  final LeaderboardViewModel viewModel;
  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: _RefreshRanking(
              vm: vm,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  StudentHeading(
                    title: s.t('compactRanking'),
                    subtitle: s.t('referenceRankingSubtitle'),
                  ),
                  CampusTabs<RankingPeriod>(
                    values: const [
                      RankingPeriod.monthly,
                      RankingPeriod.allTime,
                    ],
                    labels: [s.t('monthly'), s.t('allTime')],
                    selected: vm.period,
                    onSelected: vm.setPeriod,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (vm.period == RankingPeriod.monthly &&
                          vm.month != null)
                        Text(
                          MaterialLocalizations.of(context)
                              .formatMonthYear(vm.month!),
                        ),
                    ],
                  ),
                  if (vm.lastUpdated case final updated?)
                    Text(
                      '${s.t('lastUpdated')}: ${s.date(updated)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (vm.offline)
                    ListTile(
                      leading: const Icon(Icons.cloud_off_outlined),
                      title: Text(s.t('offline')),
                    ),
                  if (vm.loading && vm.hasData) const LinearProgressIndicator(),
                  if (vm.hasError && vm.hasData)
                    ListTile(
                      leading: const Icon(Icons.cloud_off_outlined),
                      title: Text(s.t('refreshFailed')),
                      trailing: IconButton(
                        tooltip: s.t('retry'),
                        onPressed: vm.refresh,
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  const SizedBox(height: 10),
                  if (vm.loading && !vm.hasData)
                    StudentStatePanel(
                      icon: Icons.leaderboard_outlined,
                      title: s.t('loadingRanking'),
                      message: '',
                      loading: true,
                    )
                  else if (vm.hasError && !vm.hasData)
                    StudentStatePanel(
                      icon: Icons.cloud_off,
                      title: s.t('loadError'),
                      message: s.t('tryAgain'),
                      action: s.t('retry'),
                      onAction: vm.loadRankings == null ? null : vm.refresh,
                    )
                  else ...[
                    if (vm.currentStudent case final current?)
                      LeaderboardEntryTile(
                        key: const ValueKey('current-student-ranking'),
                        entry: current,
                        highlight: true,
                        hero: true,
                      )
                    else
                      Text(s.t('notRanked')),
                    const SizedBox(height: 10),
                    if (vm.entries.isNotEmpty) ...[
                      LeaderboardPodium(entries: vm.entries),
                      const SizedBox(height: 10),
                    ],
                    const Divider(height: 16),
                    if (vm.entries.isEmpty)
                      StudentStatePanel(
                        icon: Icons.people_outline,
                        title: s.t('noRanking'),
                        message: s.t('noRankingBody'),
                      ),
                    if (vm.entries.any((entry) => entry.rank > 3))
                      CampusPanel(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          children: [
                            for (final entry in vm.entries.where(
                              (entry) => entry.rank > 3,
                            )) ...[
                              LeaderboardEntryTile(
                                entry: entry,
                                highlight:
                                    entry.studentId == vm.currentStudentId,
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    CampusPanel(
                      padding: const EdgeInsets.all(4),
                      child: TextButton.icon(
                        key: const ValueKey('points-guide'),
                        icon: const Icon(Icons.info_outline),
                        label: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.t('pointsGuide')),
                            const SizedBox(height: 3),
                            Text(
                              s.t('referencePointsCaption'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text(s.t('pointsGuide')),
                            content: SingleChildScrollView(
                              child: Text(s.t('pointsGuideBody')),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(s.t('close')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RefreshRanking extends StatelessWidget {
  const _RefreshRanking({required this.vm, required this.child});
  final LeaderboardViewModel vm;
  final Widget child;
  @override
  Widget build(BuildContext context) => vm.loadRankings == null
      ? child
      : RefreshIndicator(onRefresh: vm.refresh, child: child);
}
