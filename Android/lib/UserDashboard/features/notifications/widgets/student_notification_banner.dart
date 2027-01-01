import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/student_popup_event.dart';

class FormattedStudentPopup {
  const FormattedStudentPopup({
    required this.title,
    required this.body,
    required this.icon,
  });

  final String title;
  final String body;
  final IconData icon;
}

/// Formats a [StudentPopupEvent] into localized title + body strings shared by
/// both the in-app floating banner and native Android OS heads-up notifications.
FormattedStudentPopup formatStudentPopup(
  StudentPopupEvent event,
  CampusStrings s,
) {
  if (event.kind == StudentPopupKind.reportUpdate &&
      event.reportNotice != null) {
    final notice = event.reportNotice!;
    final title = s
        .t('reportNotificationMessage')
        .replaceAll('{id}', notice.report.id)
        .replaceAll('{status}', s.t(notice.update.status.labelKey));
    final note = notice.update.note.trim();
    final body = note.isEmpty
        ? notice.report.title
        : '${notice.report.title} — $note';
    return FormattedStudentPopup(
      title: title,
      body: body,
      icon: Icons.assignment_turned_in_rounded,
    );
  }

  final roomTitle = switch (event.roomKey) {
    'community' => s.t('popupCommunityChat'),
    'facilities' => s.t('popupFacilitiesChat'),
    'cleaner' => s.t('popupCleanerChat'),
    'parking' => s.t('popupParkingChat'),
    'security' => s.t('popupSecurityChat'),
    _ => s.t('popupNewMessage'),
  };
  final msg = event.chatMessage;
  final body = msg == null
      ? s.t('popupNewMessage')
      : '${msg.senderAlias}: ${msg.text}';
  return FormattedStudentPopup(
    title: roomTitle,
    body: body,
    icon: Icons.chat_bubble_rounded,
  );
}

/// Floating Material 3 top banner shown inside [StudentShell] whenever a live
/// report status update or incoming chat message arrives.
class StudentNotificationBanner extends StatelessWidget {
  const StudentNotificationBanner({
    super.key,
    required this.event,
    required this.onTap,
    required this.onDismiss,
  });

  final StudentPopupEvent event;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final formatted = formatStudentPopup(event, s);

    final isReport =
        event.kind == StudentPopupKind.reportUpdate &&
        event.reportNotice != null;
    final iconBg = isReport
        ? event.reportNotice!.update.status.backgroundColor(context)
        : colors.primaryContainer;
    final iconFg = isReport
        ? event.reportNotice!.update.status.displayColor(context)
        : colors.onPrimaryContainer;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Dismissible(
        key: ValueKey('popup-banner-${event.id}'),
        direction: DismissDirection.down,
        onDismissed: (_) => onDismiss(),
        child: Material(
            key: const ValueKey('student-notification-popup'),
            elevation: 8,
            shadowColor: Colors.black26,
            color: colors.surfaceContainerHigh,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: colors.primary.withValues(alpha: 0.28),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: iconBg,
                      child: Icon(formatted.icon, color: iconFg, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatted.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatted.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey('dismiss-notification-popup'),
                      tooltip: s.t('dismissNotification'),
                      onPressed: onDismiss,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
  }
}
