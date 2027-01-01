import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../Database/database.dart';
import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../../../app/student_offline.dart';

class StudentOutboxPanel extends StatelessWidget {
  const StudentOutboxPanel({super.key, required this.controller});
  final StudentOutboxController controller;

  Future<bool> _confirm(BuildContext context, String title, String body) async {
    final s = CampusStrings.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s.t(title)),
            content: Text(s.t(body)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(s.t('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(s.t('continue')),
              ),
            ],
          ),
        ) ==
        true;
  }

  Future<void> _retry(BuildContext context, PendingReportDraft draft) async {
    if (await _confirm(
      context,
      'offlineRetryTitle',
      draft.needsSubmissionCheck ? 'offlineRetryUncertain' : 'offlineRetryBody',
    )) {
      await controller.retry(draft.localId);
    }
  }

  Future<void> _details(BuildContext context, PendingReportDraft draft) async {
    final s = CampusStrings.of(context);
    await showCampusSheet<void>(
      context: context,
      title: draft.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(draft.location),
          const SizedBox(height: 8),
          Text(CampusStrings.of(context).reportCategory(draft.categoryKey)),
          const SizedBox(height: 8),
          Text(draft.description),
          const SizedBox(height: 8),
          Text(s.date(draft.createdAt)),
          if (draft.photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final photo in draft.photos)
                  Image.file(
                    File(photo.localPath),
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox(
                      width: 80,
                      height: 80,
                      child: Icon(Icons.broken_image_outlined),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Text(
            s.t(
              draft.confirmedReportId != null
                  ? 'outboxFinishingBody'
                  : draft.needsSubmissionCheck
                  ? 'offlineNeedsCheckBody'
                  : 'offlineQueuedBody',
            ),
          ),
        ],
      ),
      footer: OverflowBar(
        alignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.t('close')),
          ),
          if (draft.syncStatus == PendingReportSyncStatus.failed &&
              draft.confirmedReportId == null)
            OutlinedButton(
              onPressed: controller.busy
                  ? null
                  : () {
                      Navigator.pop(context);
                      _retry(context, draft);
                    },
              child: Text(s.t('retry')),
            ),
        ],
      ),
    );
  }

  Widget _badge(BuildContext context, PendingReportDraft draft) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final submitted = draft.confirmedReportId != null;
    final failed =
        draft.syncStatus == PendingReportSyncStatus.failed &&
        !draft.needsSubmissionCheck &&
        !submitted;
    final sending = draft.syncStatus == PendingReportSyncStatus.syncing;
    final label = submitted
        ? 'outboxSubmitted'
        : draft.needsSubmissionCheck
        ? 'outboxNeedsCheck'
        : failed
        ? 'outboxFailed'
        : sending
        ? 'offlineSyncing'
        : 'outboxWaiting';
    final foreground = failed
        ? theme.colorScheme.onErrorContainer
        : submitted
        ? theme.colorScheme.primary
        : dark
        ? const Color(0xFFF4CD70)
        : const Color(0xFF805500);
    final background = failed
        ? theme.colorScheme.errorContainer
        : submitted
        ? theme.colorScheme.primaryContainer
        : dark
        ? const Color(0xFF40371E)
        : const Color(0xFFFFF0CB);
    return Container(
      key: ValueKey('outbox-status-${draft.localId}'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: foreground.withValues(alpha: .3)),
      ),
      child: Text(
        CampusStrings.of(context).t(label),
        textAlign: TextAlign.center,
        style: theme.textTheme.labelSmall?.copyWith(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          height: 1.2,
        ),
      ),
    );
  }

  Widget _metadata(BuildContext context, IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        icon,
        size: 15,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );

  Widget _card(BuildContext context, PendingReportDraft draft) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final local = MaterialLocalizations.of(context);
    final date = draft.createdAt.toLocal();
    final savedAt =
        '${local.formatShortDate(date)}, ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
    final canRetry =
        draft.confirmedReportId == null &&
        draft.syncStatus == PendingReportSyncStatus.failed;
    Widget actions(bool compact) {
      final details = TextButton(
        key: ValueKey('outbox-details-${draft.localId}'),
        onPressed: () => _details(context, draft),
        child: Text(s.t('outboxViewDetails')),
      );
      final review = OutlinedButton(
        key: ValueKey('outbox-review-${draft.localId}'),
        onPressed: controller.busy ? null : () => _retry(context, draft),
        child: Text(s.t(draft.needsSubmissionCheck ? 'outboxReview' : 'retry')),
      );
      final menu = PopupMenuButton<String>(
        key: ValueKey('outbox-actions-${draft.localId}'),
        enabled: !controller.busy,
        tooltip: s.t('outboxActions'),
        icon: const Icon(Icons.more_vert, size: 20),
        onSelected: (action) async {
          if (action == 'retry') {
            await _retry(context, draft);
            return;
          }
          if (await _confirm(
            context,
            'offlineRemoveTitle',
            'offlineRemoveBody',
          ))
            await controller.remove(draft.localId);
        },
        itemBuilder: (_) => [
          if (canRetry)
            PopupMenuItem(value: 'retry', child: Text(s.t('retry'))),
          PopupMenuItem(value: 'remove', child: Text(s.t('offlineRemove'))),
        ],
      );
      if (compact)
        return Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [details, if (canRetry) review, menu],
        );
      return Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: details,
            ),
          ),
          if (canRetry) review,
          menu,
        ],
      );
    }

    return CampusPanel(
      key: ValueKey('outbox-card-${draft.localId}'),
      padding: const EdgeInsets.fromLTRB(12, 11, 8, 2),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact =
              constraints.maxWidth < 290 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.3;
          final title = Text(
            draft.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => _details(context, draft),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (compact) ...[
                        title,
                        const SizedBox(height: 7),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _badge(context, draft),
                        ),
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: title),
                            const SizedBox(width: 10),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth * .42,
                              ),
                              child: _badge(context, draft),
                            ),
                          ],
                        ),
                      const SizedBox(height: 7),
                      _metadata(
                        context,
                        Icons.location_on_outlined,
                        draft.location,
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 14,
                        runSpacing: 5,
                        children: [
                          _metadata(
                            context,
                            Icons.calendar_today_outlined,
                            savedAt,
                          ),
                          if (draft.hasAttachment)
                            _metadata(
                              context,
                              Icons.attach_file,
                              s
                                  .t(
                                    draft.photos.length == 1
                                        ? 'outboxPhoto'
                                        : 'outboxPhotos',
                                  )
                                  .replaceAll(
                                    '{count}',
                                    '${draft.photos.length}',
                                  ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: theme.colorScheme.outlineVariant),
              actions(compact),
            ],
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        key: const ValueKey('student-report-outbox'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final heading = Row(
                children: [
                  Icon(
                    Icons.cloud_upload_outlined,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.t('outboxOnDevice'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${controller.drafts.length}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              );
              final sync = OutlinedButton.icon(
                key: const ValueKey('outbox-sync'),
                onPressed: controller.busy ? null : controller.synchronize,
                icon: controller.busy
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync, size: 17),
                label: Text(
                  s.t(controller.busy ? 'offlineSyncing' : 'outboxSync'),
                ),
              );
              if (constraints.maxWidth < 310 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading,
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: sync,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: heading),
                  const SizedBox(width: 10),
                  sync,
                ],
              );
            },
          ),
          const SizedBox(height: 4),
          Text(
            s.t('outboxAutoUpload'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (controller.hasError)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                s.t('offlineSyncError'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (controller.loading ||
          (controller.drafts.isEmpty && !controller.hasError)) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _header(context),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverList.builder(
              itemCount: controller.drafts.length,
              itemBuilder: (context, index) {
                final draft = controller.drafts[index];
                return Padding(
                  key: ValueKey('outbox-row-${draft.localId}'),
                  padding: EdgeInsets.only(top: index == 0 ? 0 : 9),
                  child: _card(context, draft),
                );
              },
            ),
          ),
        ],
      );
    },
  );
}
