import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../my_reports/views/report_details_page.dart';
import '../view_models/student_activity_controller.dart';

class StudentNotificationsPage extends StatefulWidget {
  const StudentNotificationsPage({super.key, required this.activity});
  final StudentActivityController activity;
  @override
  State<StudentNotificationsPage> createState() =>
      _StudentNotificationsPageState();
}

class _StudentNotificationsPageState extends State<StudentNotificationsPage> {
  // Keep the original unread highlight while this page is visible.
  final _initialUnread = <String>{};
  @override
  void initState() {
    super.initState();
    _initialUnread.addAll(
      widget.activity.notifications
          .where(widget.activity.isUnread)
          .map((n) => n.id),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted)
        widget.activity.markNotificationsRead(widget.activity.notifications);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('notifications'))),
      body: ListenableBuilder(
        listenable: widget.activity,
        builder: (context, _) {
          final a = widget.activity;
          final notices = a.notifications;
          if (notices.any(a.isUnread)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
                a.markNotificationsRead(notices);
              }
            });
          }
          return RefreshIndicator(
            onRefresh: a.reload,
            child: ListView(
              key: const ValueKey('notifications-list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (a.reports.loading && notices.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (a.reports.hasError)
                  ListTile(
                    leading: const Icon(Icons.cloud_off_outlined),
                    title: Text(s.t('loadError')),
                    trailing: TextButton(
                      onPressed: a.reload,
                      child: Text(s.t('retry')),
                    ),
                  ),
                if (a.storageError) Text(s.t('activityStorageError')),
                if (notices.isEmpty &&
                    !a.reports.loading &&
                    !a.reports.hasError)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 70),
                    child: Column(
                      children: [
                        Icon(
                          Icons.notifications_none_rounded,
                          size: 48,
                          color: colors.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          s.t('noNewNotifications'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                for (final notice in notices)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color:
                          a.isUnread(notice) ||
                              _initialUnread.contains(notice.id)
                          ? colors.primaryContainer
                          : colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: notice.update.status.backgroundColor(
                            context,
                          ),
                          child: Icon(
                            Icons.assignment_turned_in_outlined,
                            color: notice.update.status.displayColor(context),
                          ),
                        ),
                        title: Text(
                          s
                              .t('reportNotificationMessage')
                              .replaceAll('{id}', notice.report.id)
                              .replaceAll(
                                '{status}',
                                s.t(notice.update.status.labelKey),
                              ),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(notice.report.title),
                            if (notice.update.note.trim().isNotEmpty)
                              Text(notice.update.note),
                            const SizedBox(height: 6),
                            Text(
                              s.date(notice.update.at, showZone: true),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          a.markNotificationsRead([notice]);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ReportDetailsPage(report: notice.report),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
