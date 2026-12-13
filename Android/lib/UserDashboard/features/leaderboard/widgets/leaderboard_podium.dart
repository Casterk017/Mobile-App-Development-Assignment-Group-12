import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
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
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
    final initials = entry.alias
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => String.fromCharCode(word.runes.first))
        .join()
        .toUpperCase();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: scheme.primaryContainer,
          child: Text(
            initials,
            style: theme.textTheme.titleSmall?.copyWith(color: scheme.primary),
          ),
        ),
        Container(
          transform: Matrix4.translationValues(0, -3, 0),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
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
            color: scheme.primaryContainer,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
          child: Column(
            children: [
              Text(
                entry.alias,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${entry.points} ${s.t('referencePoints')}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
