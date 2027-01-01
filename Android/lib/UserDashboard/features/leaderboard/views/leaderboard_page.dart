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
  bool _showAll = false;
  static const _previewCount = 5;
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final current = vm.currentStudent;
        final entries = vm.entries;
        final visibleEntries = _showAll ? entries : entries.take(_previewCount);
        Widget tabs() => CampusTabs<RankingPeriod>(
          compact: true,
          values: const [RankingPeriod.monthly, RankingPeriod.allTime],
          labels: [s.t('rankingThisMonth'), s.t('allTime')],
          selected: vm.period,
          onSelected: (period) {
            if (period == vm.period) return;
            setState(() => _showAll = false);
            vm.setPeriod(period);
          },
        );
        Widget mine() => current != null
            ? LeaderboardEntryTile(
                key: const ValueKey('current-student-ranking'),
                entry: current,
                highlight: true,
                hero: true,
              )
            : CampusPanel(
                color: colors.primaryContainer,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.person_outline, color: colors.primary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.t('you'),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    Flexible(
                      child: Text(s.t('notRanked'), textAlign: TextAlign.end),
                    ),
                  ],
                ),
              );
        return ColoredBox(
          color: theme.scaffoldBackgroundColor,
          child: Column(
            children: [
              _RankingHeader(vm: vm),
              Expanded(
                child: Align(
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
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                        children: [
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 360),
                              child: tabs(),
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (vm.period == RankingPeriod.monthly &&
                              vm.month != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                MaterialLocalizations.of(context)
                                    .formatMonthYear(vm.month!),
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          if (vm.offline || (vm.hasError && vm.hasData))
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.cloud_off_outlined,
                                size: 20,
                              ),
                              title: Text(
                                s.t(vm.offline ? 'offline' : 'refreshFailed'),
                              ),
                              trailing: TextButton(
                                onPressed: vm.refresh,
                                child: Text(s.t('retry')),
                              ),
                            ),
                          if (vm.offline && vm.lastUpdated != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                '${s.t('offlineLastSynced')}: ${s.date(vm.lastUpdated!)}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          if (vm.loading && vm.hasData)
                            const LinearProgressIndicator(),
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
                            if (vm.personalOnly)
                              CampusPanel(
                                child: Text(s.t('offlinePersonalRankOnly')),
                              )
                            else if (vm.entries.isEmpty)
                              CampusHero(
                                radius: 20,
                                child: Column(
                                  children: [
                                    const SizedBox(height: 16),
                                    const Icon(
                                      Icons.emoji_events_outlined,
                                      size: 42,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      s.t('noRanking'),
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(color: Colors.white),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      s.t('noRankingBody'),
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: Colors.white),
                                    ),
                                    const SizedBox(height: 26),
                                  ],
                                ),
                              )
                            else
                              LeaderboardPodium(entries: vm.entries),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                              child: mine(),
                            ),
                            if (entries.isNotEmpty) ...[
                              Text(
                                s.t('rankingContributors'),
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                s.t('rankingVerified'),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (final entry in visibleEntries)
                                Padding(
                                  key: ValueKey(
                                    'ranking-list-${entry.studentId}',
                                  ),
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: LeaderboardEntryTile(
                                    entry: entry,
                                    highlight:
                                        entry.studentId == vm.currentStudentId,
                                  ),
                                ),
                              if (entries.length > _previewCount)
                                Center(
                                  child: TextButton.icon(
                                    key: const ValueKey('ranking-list-toggle'),
                                    onPressed: () =>
                                        setState(() => _showAll = !_showAll),
                                    icon: Icon(
                                      _showAll
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                    ),
                                    label: Text(
                                      s.t(
                                        _showAll
                                            ? 'rankingShowLess'
                                            : 'rankingShowAll',
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                key: const ValueKey('points-guide'),
                                icon: const Icon(Icons.info_outline, size: 18),
                                label: Text(s.t('pointsGuide')),
                                onPressed: () => showCampusSheet<void>(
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
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RankingHeader extends StatelessWidget {
  const _RankingHeader({required this.vm});
  final LeaderboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = CampusStrings.of(context);
    return Container(
      key: const ValueKey('ranking-gradient-header'),
      constraints: const BoxConstraints(minHeight: 84),
      padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: theme.brightness == Brightness.dark
              ? const [Color(0xFF07513F), Color(0xFF098B69)]
              : const [Color(0xFF07513F), Color(0xFF0BA67B)],
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.emoji_events_outlined,
            size: 30,
            color: Colors.white,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              s.t('compactRanking'),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (vm.hasLoader)
            IconButton(
              key: const ValueKey('refresh-ranking'),
              tooltip: s.t('refresh'),
              onPressed: vm.loading ? null : vm.refresh,
              style: IconButton.styleFrom(
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white54,
              ),
              icon: const Icon(Icons.refresh, size: 24),
            ),
        ],
      ),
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
