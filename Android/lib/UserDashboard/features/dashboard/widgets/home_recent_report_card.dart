import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../../my_reports/models/report_ui_model.dart';
import '../../my_reports/widgets/report_history_card.dart';

class HomeRecentReportCard extends StatelessWidget {
  const HomeRecentReportCard({
    super.key,
    required this.report,
    required this.onTap,
  });
  final ReportUiModel report;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = CampusStrings.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return CampusPanel(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              bottom: 0,
              child: ColoredBox(
                color: theme.colorScheme.primary.withValues(alpha: .7),
                child: const SizedBox(width: 3),
              ),
            ),
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(
                        Icons.description_outlined,
                        color: theme.colorScheme.primary,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.title,
                            maxLines: largeText ? null : 2,
                            overflow: largeText ? null : TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            report.location,
                            maxLines: largeText ? null : 1,
                            overflow: largeText ? null : TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                            ),
                          ),
                          Text(
                            s.date(report.displayDate),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 10.5,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (largeText)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: ReportStatusChip(report: report),
                            ),
                        ],
                      ),
                    ),
                    if (!largeText) ...[
                      const SizedBox(width: 6),
                      ReportStatusChip(report: report),
                    ],
                    const SizedBox(width: 2),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
