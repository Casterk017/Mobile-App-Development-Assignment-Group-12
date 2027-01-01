import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../notifications/widgets/unread_badge.dart';
import 'chat_style.dart';

class ChatDestinationTile extends StatelessWidget {
  const ChatDestinationTile({
    super.key,
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.unreadCount = 0,
    this.messageAt,
    this.framed = true,
  });
  final String title;
  final int unreadCount;
  final String? subtitle;
  final DateTime? messageAt;
  final IconData icon;
  final VoidCallback onTap;
  final bool framed;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final local = messageAt?.toLocal();
    final time = local == null
        ? null
        : DateUtils.isSameDay(local, DateTime.now())
        ? MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(local),
            alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
          )
        : CampusStrings.of(context).date(local, time: false);
    return Material(
      color: framed ? scheme.surface : Colors.transparent,
      shape: framed
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: scheme.outlineVariant),
            )
          : null,
      clipBehavior: framed ? Clip.antiAlias : Clip.none,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: ChatRoomAvatar(
                  icon: icon,
                  circular: icon == Icons.groups_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        maxLines: large ? 3 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (time != null || unreadCount > 0) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: large ? 78 : 66),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (time != null)
                        Text(
                          time,
                          textAlign: TextAlign.end,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      if (time != null && unreadCount > 0)
                        const SizedBox(height: 7),
                      if (unreadCount > 0) UnreadBadge(count: unreadCount),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
