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
  final bool highlight, hero;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? CampusColors.darkPrimary : CampusColors.primary;
    Widget avatar() => CircleAvatar(
      radius: hero ? 18 : 17,
      backgroundColor: dark ? const Color(0xFF9FDBC5) : CampusColors.mint,
      child: Text(
        entry.initials,
        maxLines: 1,
        style: theme.textTheme.labelMedium?.copyWith(
          color: CampusColors.ink,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    Widget points() => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          '${entry.points}',
          style: theme.textTheme.titleLarge?.copyWith(
            fontSize: hero ? 22 : 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(s.t('referencePoints'), style: theme.textTheme.bodySmall),
      ],
    );
    return Tooltip(
      message: '${entry.verifiedContributions} ${s.t('contributions')}',
      child: Container(
        key: ValueKey('ranking-card-${entry.studentId}'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: hero
              ? (dark ? const Color(0xFF214536) : scheme.surface)
              : highlight
              ? scheme.primaryContainer
              : scheme.surface,
          borderRadius: BorderRadius.circular(hero ? 18 : 14),
          border: Border.all(
            color: hero ? accent.withValues(alpha: .65) : scheme.outlineVariant,
          ),
          boxShadow: [
            BoxShadow(
              color: (dark ? Colors.black : CampusColors.primary).withValues(
                alpha: hero ? .13 : .06,
              ),
              blurRadius: hero ? 16 : 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: hero ? 5 : 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [CampusColors.mint, CampusColors.primary],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                15,
                hero ? 11 : 10,
                11,
                hero ? 11 : 10,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final large =
                      MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
                      constraints.maxWidth < 245 ||
                      entry.points.toString().length > 5 ||
                      entry.rank > 999;
                  Widget rank() => hero
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            gradient: CampusColors.heroGradient(context),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text(
                            '#${entry.rank}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      : Text(
                          '#${entry.rank}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        );
                  Widget identity() => Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hero) ...[
                        Text(
                          s.t('rankingPosition'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .3,
                          ),
                        ),
                        const SizedBox(height: 3),
                      ],
                      Text(
                        hero ? s.t('you') : entry.alias,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (!hero) ...[
                        const SizedBox(height: 3),
                        Text(
                          entry.verifiedContributions == 1
                              ? s.t('rankingOneVerified')
                              : '${entry.verifiedContributions} ${s.t('rankingVerified')}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ],
                  );
                  if (large) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [rank(), avatar()],
                        ),
                        const SizedBox(height: 8),
                        identity(),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${entry.points} ${s.t('referencePoints')}',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      rank(),
                      const SizedBox(width: 10),
                      if (!hero) ...[avatar(), const SizedBox(width: 10)],
                      if (hero) ...[
                        Container(
                          height: 32,
                          width: 1,
                          color: scheme.outlineVariant,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(child: identity()),
                      const SizedBox(width: 8),
                      if (hero)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: dark
                                ? CampusColors.darkMint
                                : CampusColors.mint,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            '${entry.points} ${s.t('referencePoints')}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else ...[
                        Container(
                          height: 28,
                          width: 1,
                          color: scheme.outlineVariant,
                        ),
                        const SizedBox(width: 12),
                        points(),
                        const SizedBox(width: 11),
                        Icon(
                          Icons.star_border_rounded,
                          color: accent,
                          size: 19,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
