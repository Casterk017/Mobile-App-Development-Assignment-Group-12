import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../models/leaderboard_entry_ui_model.dart';
import 'leaderboard_entry_tile.dart';

class LeaderboardPodium extends StatelessWidget {
  const LeaderboardPodium({super.key, required this.entries});
  final List<LeaderboardEntryUiModel> entries;

  @override
  Widget build(BuildContext context) {
    final leaders = entries.where((entry) => entry.rank <= 3).toList();
    if (leaders.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('leaderboard-podium'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            CampusStrings.of(context).t('topContributors'),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final complete = [1, 2, 3].every(
                (rank) =>
                    leaders.where((item) => item.rank == rank).length == 1,
              );
              if (!complete ||
                  constraints.maxWidth < 260 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                return Column(
                  children: [
                    for (final entry in leaders)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LeaderboardEntryTile(entry: entry),
                      ),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final rank in [2, 1, 3])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: _PodiumPlace(
                          entry: leaders.firstWhere(
                            (item) => item.rank == rank,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PodiumPlace extends StatelessWidget {
  const _PodiumPlace({required this.entry});
  final LeaderboardEntryUiModel entry;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final winner = entry.rank == 1;
    final medal = switch (entry.rank) {
      1 => const Color(0xFFE8C773),
      2 => const Color(0xFFDDE6E3),
      _ => const Color(0xFFD5B799),
    };
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: winner ? 22 : 19,
          backgroundColor: scheme.secondaryContainer,
          child: Text(
            entry.initials,
            style: theme.textTheme.titleSmall?.copyWith(color: scheme.primary),
          ),
        ),
        Container(
          transform: Matrix4.translationValues(0, -3, 0),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: medal, shape: BoxShape.circle),
          child: Text(
            '${entry.rank}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: const Color(0xFF263B2B),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          constraints: BoxConstraints(
            minHeight: winner
                ? 80
                : entry.rank == 2
                ? 64
                : 54,
          ),
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
          decoration: BoxDecoration(
            color: winner ? CampusColors.primary : scheme.secondaryContainer,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          ),
          child: Column(
            children: [
              Text(
                entry.alias,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: winner ? Colors.white : scheme.onSecondaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${entry.points} ${s.t('referencePoints')}',
                style:
                    (winner
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.bodySmall)
                        ?.copyWith(
                          color: winner
                              ? Colors.white
                              : scheme.onSecondaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
