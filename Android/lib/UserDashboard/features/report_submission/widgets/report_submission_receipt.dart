import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../../my_reports/models/report_ui_model.dart';
import '../../my_reports/widgets/report_history_card.dart';

/// Displays a confirmed server receipt; it never submits or changes a report.
class ReportSubmissionReceipt extends StatelessWidget {
  const ReportSubmissionReceipt({
    super.key,
    required this.report,
    required this.onViewReports,
    required this.onDone,
    this.scrollController,
  });

  final ReportUiModel report;
  final ScrollController? scrollController;
  final VoidCallback onViewReports;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget detail(IconData icon, String label, String value, {Key? key}) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: colors.primary, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(value, key: key, style: theme.textTheme.titleSmall),
            ],
          ),
        ),
      ],
    );
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        Center(
          child: CircleAvatar(
            radius: 36,
            backgroundColor: colors.primaryContainer,
            child: Icon(Icons.check_rounded, size: 42, color: colors.primary),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          s.t('reportSubmitted'),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          s.t('reportReceiptMessage'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        CampusPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.description_outlined,
                        color: colors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.t('receiptReportId'),
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              report.id,
                              key: const ValueKey('submitted-report-id'),
                              style: theme.textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ReportStatusChip(report: report),
                ],
              ),
              const Divider(height: 28),
              Text(report.title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 16),
              detail(
                Icons.location_on_outlined,
                s.t('location'),
                report.location,
              ),
              const Divider(height: 28),
              detail(
                Icons.schedule_outlined,
                s.t('submittedAt'),
                s.date(report.displayDate),
                key: const ValueKey('submitted-report-time'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        FilledButton(
          key: const ValueKey('submitted-view-reports'),
          onPressed: onViewReports,
          child: Text(s.t('receiptViewReports')),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          key: const ValueKey('submitted-done'),
          onPressed: onDone,
          child: Text(s.t('reportDone')),
        ),
      ],
    );
  }
}
