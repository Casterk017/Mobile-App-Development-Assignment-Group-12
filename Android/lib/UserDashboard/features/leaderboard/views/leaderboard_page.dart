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
        final scheme = Theme.of(context).colorScheme;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _RefreshRanking(
              vm: vm,
              child: ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: StudentHeading(title: s.t('compactRanking')),
                      ),
                      if (vm.hasLoader)
                        IconButton(
                          key: const ValueKey('refresh-ranking'),
                          tooltip: s.t('refresh'),
                          onPressed: vm.loading ? null : vm.refresh,
                          icon: const Icon(Icons.refresh, size: 20),
                        ),
                    ],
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
                  const SizedBox(height: 16),
                  if (vm.period == RankingPeriod.monthly && vm.month != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        MaterialLocalizations.of(context)
                            .formatMonthYear(vm.month!),
                      ),
                    ),
                  if (vm.offline || (vm.hasError && vm.hasData))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.cloud_off_outlined, size: 20),
                      title: Text(
                        s.t(vm.offline ? 'offline' : 'refreshFailed'),
                      ),
                      trailing: TextButton(
                        onPressed: vm.refresh,
                        child: Text(s.t('retry')),
                      ),
                    ),
                  if (vm.loading && vm.hasData) const LinearProgressIndicator(),
                  if (vm.loading && !vm.hasData)
                    StudentStatePanel(
                      icon: Icons.leaderboard_outlined,
                      title: s.t('loadingRanking'),
                      message: '',
                      loading: true,
                    )
                  else if (vm.hasError && !vm.hasData)
                    StudentStatePanel(
                      icon: Icons.cloud_off_outlined,
                      title: s.t('loadError'),
                      message: s.t('tryAgain'),
                      action: s.t('retry'),
                      onAction: vm.hasLoader ? vm.refresh : null,
                    )
                  else ...[
                    if (vm.entries.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: StudentStatePanel(
                          icon: Icons.emoji_events_outlined,
                          title: s.t('noRanking'),
                          message: s.t('noRankingBody'),
                        ),
                      )
                    else
                      LeaderboardPodium(entries: vm.entries),
                    const SizedBox(height: 12),
                    if (vm.currentStudent case final current?)
                      LeaderboardEntryTile(
                        key: const ValueKey('current-student-ranking'),
                        entry: current,
                        highlight: true,
                        hero: true,
                      )
                    else
                      CampusPanel(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: scheme.primaryContainer,
                              child: Icon(
                                Icons.person_outline,
                                color: scheme.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                s.t('you'),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            Text(s.t('notRanked')),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (vm.entries.any((entry) => entry.rank > 3))
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          border: Border.all(color: scheme.outlineVariant),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 42,
                                    child: Text(
                                      s.t('designRankColumn'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      s.t('designContributorColumn'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  Text(
                                    s.t('designPointsColumn'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                            for (final entry in vm.entries.where(
                              (entry) => entry.rank > 3,
                            ))
                              LeaderboardEntryTile(
                                entry: entry,
                                highlight:
                                    entry.studentId == vm.currentStudentId,
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    CampusPanel(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        key: const ValueKey('points-guide'),
                        leading: const Icon(Icons.info_outline, size: 20),
                        title: Text(s.t('pointsGuide')),
                        trailing: const Icon(Icons.chevron_right, size: 18),
                        onTap: () => showCampusSheet<void>(
                          context: context,
                          title: s.t('pointsGuide'),
                          child: Text(s.t('pointsGuideBody')),
                          footer: FilledButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(s.t('close')),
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
  Widget build(BuildContext context) => !vm.hasLoader
      ? child
      : RefreshIndicator(onRefresh: vm.refresh, child: child);
}
