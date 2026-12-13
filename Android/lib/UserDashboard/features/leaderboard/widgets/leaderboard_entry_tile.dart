import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/leaderboard_entry_ui_model.dart';

class LeaderboardEntryTile extends StatelessWidget {
  const LeaderboardEntryTile({
    super.key,
    required this.entry,
    this.highlight = false,
    this.hero = false,
  });
  final LeaderboardEntryUiModel entry;
  final bool highlight;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (hero) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF075E4E),
          borderRadius: BorderRadius.circular(12),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final children = [
              Text(
                s.t('yourPosition'),
                style: theme.textTheme.bodySmall?.copyWith(color: Colors.white),
              ),
              Text(
                '#${entry.rank} ${s.t('you')}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                ),
              ),
              Text(
                '${entry.points} ${s.t('referencePoints')}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                ),
              ),
            ];
            return constraints.maxWidth < 280 ||
                    MediaQuery.textScalerOf(context).scale(1) > 1.3
                ? Wrap(spacing: 20, runSpacing: 10, children: children)
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: children,
                  );
          },
        ),
      );
    }
    return Tooltip(
      message: '${entry.verifiedContributions} ${s.t('contributions')}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: highlight ? scheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 25,
              child: Text('${entry.rank}', style: theme.textTheme.titleSmall),
            ),
            CircleAvatar(
              radius: 11,
              backgroundColor: scheme.primaryContainer,
              child: Icon(
                Icons.person_outline,
                size: 15,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    highlight ? s.t('you') : entry.alias,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${entry.verifiedContributions} ${s.t('contributions')}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${entry.points} ${s.t('referencePoints')}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
