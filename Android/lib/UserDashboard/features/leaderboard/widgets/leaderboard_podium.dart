import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../models/leaderboard_entry_ui_model.dart';
import 'leaderboard_entry_tile.dart';
import 'leaderboard_medal.dart';
import 'leaderboard_stage_painter.dart';

class LeaderboardPodium extends StatelessWidget {
  const LeaderboardPodium({super.key, required this.entries});
  final List<LeaderboardEntryUiModel> entries;
  @override
  Widget build(BuildContext context) {
    final leaders = entries.where((entry) => entry.rank <= 3).toList();
    if (leaders.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final s = CampusStrings.of(context);
    return Container(
      key: const ValueKey('leaderboard-podium'),
      clipBehavior: Clip.antiAlias,
      decoration: CampusColors.heroDecoration(context, radius: 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final uniquePlaces = leaders.every(
            (leader) =>
                leaders.where((entry) => entry.rank == leader.rank).length == 1,
          );
          final staged =
              uniquePlaces &&
              constraints.maxWidth >= 280 &&
              MediaQuery.textScalerOf(context).scale(1) <= 1.3;
          return Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(.8, -1),
                      radius: 1.2,
                      colors: [
                        Colors.white.withValues(alpha: .2),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              if (staged)
                Positioned(
                  right: 12,
                  top: -3,
                  child: ExcludeSemantics(
                    child: Text(
                      '01',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontSize: 74,
                        fontWeight: FontWeight.w700,
                        fontStyle: FontStyle.italic,
                        color: Colors.white.withValues(alpha: .09),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      s.t('topContributors'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        letterSpacing: .4,
                      ),
                    ),
                    if (staged)
                      SizedBox(
                        height: 252,
                        child: LayoutBuilder(
                          builder: (context, size) => Stack(
                            children: [
                              Positioned.fill(
                                child: ExcludeSemantics(
                                  child: CustomPaint(
                                    painter: LeaderboardStagePainter(
                                      dark: theme.brightness == Brightness.dark,
                                    ),
                                  ),
                                ),
                              ),
                              for (final rank in [2, 1, 3].where(
                                (rank) =>
                                    leaders.any((entry) => entry.rank == rank),
                              ))
                                Positioned(
                                  left:
                                      size.maxWidth *
                                      (rank == 2
                                          ? .02
                                          : rank == 1
                                          ? .35
                                          : .68),
                                  width: size.maxWidth * .30,
                                  top: rank == 1
                                      ? 7
                                      : rank == 2
                                      ? 64
                                      : 75,
                                  child: _PodiumIdentity(
                                    entry: leaders.firstWhere(
                                      (entry) => entry.rank == rank,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      const SizedBox(height: 12),
                      for (final entry in leaders)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: LeaderboardEntryTile(entry: entry),
                        ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PodiumIdentity extends StatelessWidget {
  const _PodiumIdentity({required this.entry});
  final LeaderboardEntryUiModel entry;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final winner = entry.rank == 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (winner) ...[
          const SizedBox(
            width: 27,
            height: 18,
            child: ExcludeSemantics(
              child: CustomPaint(painter: LeaderboardCrownPainter()),
            ),
          ),
          const SizedBox(height: 5),
        ],
        LeaderboardMedal(
          key: ValueKey('podium-medal-${entry.rank}'),
          entry: entry,
          size: winner ? 72 : 54,
        ),
        const SizedBox(height: 5),
        Tooltip(
          message: entry.alias,
          child: Text(
            entry.alias,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '${entry.points} ${CampusStrings.of(context).t('referencePoints')}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
