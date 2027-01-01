import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/report_ui_model.dart';

Color reportStatusAccent(ReportStatus status) => switch (status) {
  ReportStatus.pending => const Color(0xFFEDB719),
  ReportStatus.inProgress => const Color(0xFF2999DC),
  ReportStatus.resolved => const Color(0xFF23A76E),
  ReportStatus.rejected => const Color(0xFFE05252),
};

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
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.circle,
            size: 8,
            color: status == null ? color : reportStatusAccent(status),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              s.t(key),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
            ),
          ),
        ],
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
    final colors = theme.colorScheme;
    final update = report.latestUpdate;
    final accent = report.status == null
        ? colors.error
        : reportStatusAccent(report.status!);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 4,
              child: ColoredBox(color: accent),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final large =
                      MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
                      constraints.maxWidth < 280;
                  final title = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!compact)
                        Text(
                          '${report.id} \u00b7 ${s.date(report.displayDate)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10,
                            height: 1.35,
                          ),
                        ),
                      if (!compact) const SizedBox(height: 4),
                      Text(
                        report.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ],
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (large) ...[
                        title,
                        const SizedBox(height: 7),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: ReportStatusChip(report: report),
                        ),
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: title),
                            const SizedBox(width: 8),
                            ReportStatusChip(report: report),
                          ],
                        ),
                      const SizedBox(height: 7),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${report.location} \u00b7 ${s.reportCategory(report.categoryKey)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11,
                                height: 1.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right,
                            size: 20,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                      if (!compact && update != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${s.t("reportsLatestUpdate")}: ${update.note}',
                                      maxLines: large ? null : 2,
                                      overflow: large
                                          ? null
                                          : TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontSize: 10.5,
                                            height: 1.4,
                                          ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      s.date(update.at),
                                      key: ValueKey(
                                        'report-update-time-${report.id}',
                                      ),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontSize: 10,
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              if (report.hasAttachment) ...[
                                const SizedBox(width: 5),
                                Tooltip(
                                  message: s.t('attachment'),
                                  child: const Icon(
                                    Icons.attach_file,
                                    size: 16,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ] else if (report.hasAttachment)
                        Padding(
                          padding: const EdgeInsets.only(top: 7),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Tooltip(
                              message: s.t('attachment'),
                              child: const Icon(Icons.attach_file, size: 16),
                            ),
                          ),
                        ),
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
