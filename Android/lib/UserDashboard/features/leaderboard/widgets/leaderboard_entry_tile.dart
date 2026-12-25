import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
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
    final avatar = CircleAvatar(
      radius: hero ? 17 : 12,
      backgroundColor: hero
          ? const Color(0xFFD4EFE5)
          : highlight
          ? scheme.secondaryContainer
          : scheme.primaryContainer,
      child: Text(
        entry.initials,
        style: theme.textTheme.labelSmall?.copyWith(
          color: hero ? CampusColors.primary : scheme.primary,
          fontSize: hero ? 13 : 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    if (hero) {
      final white = theme.textTheme.titleSmall?.copyWith(color: Colors.white);
      return Tooltip(
        message: '${entry.verifiedContributions} ${s.t('contributions')}',
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: CampusColors.primary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('designYourRanking'),
                style: white?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact =
                      constraints.maxWidth < 280 ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.3;
                  Widget identity() => Row(
                    children: [
                      avatar,
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          entry.alias,
                          style: white,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  );
                  final rank = Text(
                    '#${entry.rank}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                  final points = Text(
                    '${entry.points} ${s.t('referencePoints')}',
                    style: white?.copyWith(fontWeight: FontWeight.w700),
                  );
                  Widget divider() => Container(
                    width: 1,
                    height: 26,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: Colors.white.withValues(alpha: .4),
                  );
                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        identity(),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 20,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [rank, points],
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: identity()),
                      divider(),
                      rank,
                      divider(),
                      points,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      );
    }
    return Tooltip(
      message: '${entry.verifiedContributions} ${s.t('contributions')}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: highlight ? scheme.primaryContainer : Colors.transparent,
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text('${entry.rank}', style: theme.textTheme.bodyMedium),
            ),
            avatar,
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                entry.alias,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${entry.points}',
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
