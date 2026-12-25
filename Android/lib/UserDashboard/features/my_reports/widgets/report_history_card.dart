import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/report_ui_model.dart';

class ReportStatusChip extends StatelessWidget {
  const ReportStatusChip({super.key, required this.report});
  final ReportUiModel report;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final status = report.status;
    final key = switch (report.submissionState) {
      SubmissionState.failed => 'failed',
      SubmissionState.draft => 'draft',
      SubmissionState.submitted => status!.labelKey,
    };
    final color =
        status?.displayColor(context) ?? Theme.of(context).colorScheme.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: status?.backgroundColor(context) ?? color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Text(
        s.t(key),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

class ReportHistoryCard extends StatelessWidget {
  const ReportHistoryCard({
    super.key,
    required this.report,
    required this.onTap,
    this.compact = false,
  });
  final ReportUiModel report;
  final VoidCallback onTap;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!compact) ...[
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(report.id, style: theme.textTheme.labelSmall),
                    Text(
                      s.date(report.displayDate),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      report.title,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (MediaQuery.textScalerOf(context).scale(1) <= 1.3)
                    ReportStatusChip(report: report),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
              const SizedBox(height: 5),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${report.location} \u00b7 ${s.reportCategory(report.categoryKey)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (report.hasAttachment)
                    Tooltip(
                      message: s.t('attachment'),
                      child: const Icon(Icons.attach_file, size: 15),
                    ),
                ],
              ),
              if (MediaQuery.textScalerOf(context).scale(1) > 1.3)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ReportStatusChip(report: report),
                ),
              if (!compact)
                if (report.latestUpdate case final update?)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      update.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
