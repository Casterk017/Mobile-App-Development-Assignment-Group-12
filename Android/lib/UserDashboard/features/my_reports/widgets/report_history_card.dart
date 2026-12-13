import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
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
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        s.t(key),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w600, fontSize: 10),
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
    final color =
        report.status?.displayColor(context) ?? theme.colorScheme.error;
    final icon = switch (report.categoryKey) {
      'lighting' => Icons.lightbulb_outline,
      'facilities' => Icons.stairs_outlined,
      'access' => Icons.accessible_outlined,
      _ => Icons.description_outlined,
    };
    Widget heading() => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!compact) ...[
          Text(report.id, style: theme.textTheme.labelSmall),
          const SizedBox(height: 4),
        ],
        Text(
          report.title,
          maxLines: compact ? 2 : null,
          overflow: compact ? TextOverflow.ellipsis : null,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          '${s.t(report.categoryKey)} \u00b7 ${report.location}',
          maxLines: MediaQuery.textScalerOf(context).scale(1) <= 1.3 ? 1 : null,
          overflow: MediaQuery.textScalerOf(context).scale(1) <= 1.3
              ? TextOverflow.ellipsis
              : null,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 260 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3;
        final trailing = Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ReportStatusChip(report: report),
            if (compact) ...[
              const SizedBox(height: 4),
              Text(
                MaterialLocalizations.of(context).formatTimeOfDay(
                  TimeOfDay.fromDateTime(
                    (report.latestUpdate?.at ?? report.displayDate).toLocal(),
                  ),
                ),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (compact)
                  Container(
                    width: 4,
                    height: 42,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  )
                else
                  CampusIconTile(icon, size: 34),
                const SizedBox(width: 10),
                Expanded(child: heading()),
                if (!stacked) ...[
                  const SizedBox(width: 10),
                  trailing,
                  const SizedBox(width: 3),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ],
            ),
            if (stacked)
              Padding(padding: const EdgeInsets.only(top: 10), child: trailing),
            if (!compact) ...[
              const SizedBox(height: 10),
              Text(
                '${s.t(switch (report.submissionState) {
                  SubmissionState.submitted => 'submittedAt',
                  SubmissionState.failed => 'failed',
                  SubmissionState.draft => 'draft',
                })}: ${s.date(report.displayDate)}',
                style: theme.textTheme.bodySmall,
              ),
              if (report.hasAttachment) ...[
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(Icons.attach_file, size: 14),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        s.t('attachment'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
              if (report.latestUpdate case final update?) ...[
                const SizedBox(height: 5),
                Text(
                  '${s.t('latestUpdate')}: ${update.note}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ],
        );
      },
    );
    final interactive = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: compact ? 14 : 16,
            horizontal: compact ? 0 : 14,
          ),
          child: content,
        ),
      ),
    );
    return compact
        ? DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: interactive,
          )
        : CampusPanel(padding: EdgeInsets.zero, child: interactive);
  }
}
