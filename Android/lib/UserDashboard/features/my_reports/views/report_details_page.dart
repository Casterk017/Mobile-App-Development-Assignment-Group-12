import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/report_ui_model.dart';
import '../data/student_attachment_gateway.dart';
import '../widgets/report_attachments_panel.dart';
import '../widgets/report_history_card.dart';

class ReportDetailsPage extends StatelessWidget {
  const ReportDetailsPage({super.key, required this.report});
  final ReportUiModel report;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final updates = report.updates.toList()
      ..sort((a, b) => b.at.compareTo(a.at));
    return Scaffold(
      appBar: AppBar(title: Text(s.t('reportDetails'))),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(report.id, style: theme.textTheme.labelLarge),
                  ReportStatusChip(report: report),
                ],
              ),
              const SizedBox(height: 12),
              Text(report.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 24),
              _Detail(
                icon: Icons.location_on_outlined,
                label: s.t('location'),
                value: report.location,
              ),
              const SizedBox(height: 16),
              _Detail(
                icon: Icons.category_outlined,
                label: s.t('category'),
                value: s.reportCategory(report.categoryKey),
              ),
              if (report.submittedAt case final time?) ...[
                const SizedBox(height: 16),
                _Detail(
                  icon: Icons.schedule_outlined,
                  label: s.t('submittedAt'),
                  value: s.date(time, showZone: true),
                ),
              ],
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 16),
              Text(s.t('description'), style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              Text(report.description),
              if (report.hasAttachment) ...[
                const SizedBox(height: 24),
                if (report.databaseId != null &&
                    StudentAttachmentScope.of(context)?.gateway != null)
                  ReportAttachmentsPanel(reportId: report.databaseId!)
                else
                  _Detail(
                    icon: Icons.attach_file,
                    label: s.t('attachment'),
                    value: s.t('attachmentUnavailable'),
                  ),
              ],
              if (updates.isNotEmpty) ...[
                const SizedBox(height: 28),
                Text(s.t('timeline'), style: theme.textTheme.titleMedium),
                const SizedBox(height: 18),
                for (final (index, update) in updates.indexed)
                  Stack(
                    children: [
                      if (index < updates.length - 1)
                        Positioned(
                          left: 8,
                          top: 18,
                          bottom: 0,
                          child: Container(
                            width: 2,
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(left: 32, bottom: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.t(update.status.labelKey),
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: update.status.displayColor(context),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              s.date(update.at, showZone: true),
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Text(update.note),
                          ],
                        ),
                      ),
                      Icon(
                        index == 0 ? Icons.check_circle : Icons.circle_outlined,
                        size: 18,
                        color: update.status.displayColor(context),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        icon,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stacked =
                constraints.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(1) > 1.3;
            final title = Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            );
            final content = Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium,
            );
            return stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [title, const SizedBox(height: 4), content],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 100, child: title),
                      Expanded(child: content),
                    ],
                  );
          },
        ),
      ),
    ],
  );
}
