import 'package:flutter/material.dart';

import '../data/models.dart';
import '../../../../UserDashboard/app/locale_controller.dart';

/// Content for the large, scrollable place-reports sheet.
class PinReportsDialog extends StatelessWidget {
  const PinReportsDialog({super.key, required this.reports});
  final List<PinReportSummary> reports;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    if (reports.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(s.t('mapNoReports')),
      );
    }
    return Column(
      children: [
        for (final report in reports)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(report.title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Text(
                    '${s.t('submittedAt')}: ${s.date(report.reportedAt)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (report.isSolved && report.resolvedAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${s.t('resolved')}: ${s.date(report.resolvedAt!)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 10),
                  Chip(
                    label: Text(
                      s.t(report.isSolved ? 'resolved' : 'mapUnsolved'),
                    ),
                    backgroundColor: report.isSolved
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerLow,
                    side: BorderSide.none,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
