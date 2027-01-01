import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/chat_message_ui_model.dart';
import '../widgets/chat_destination_tile.dart';
import '../widgets/chat_department_icon.dart';

/// Choosing a destination does not open a thread until its row is tapped.
class DepartmentSupportPage extends StatelessWidget {
  const DepartmentSupportPage({
    super.key,
    required this.onOpenDepartment,
    this.unreadCounts = const {},
    this.previews = const {},
    this.currentStudentId,
    this.fallbackKey = 'chatOpenConversation',
  });
  final Map<String, int> unreadCounts;
  final Map<String, ChatMessageUiModel?> previews;
  final String? currentStudentId;
  final String fallbackKey;
  final ValueChanged<SupportDepartment> onOpenDepartment;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < SupportDepartment.values.length; i++) ...[
            if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
            Builder(
              builder: (context) {
                final department = SupportDepartment.values[i];
                final message = previews[department.name];
                return ChatDestinationTile(
                  key: ValueKey('support-department-${department.name}'),
                  framed: false,
                  title: s.t(department.labelKey),
                  unreadCount: unreadCounts[department.name] ?? 0,
                  subtitle: message == null
                      ? s.t(
                          previews.containsKey(department.name)
                              ? 'chatStartConversation'
                              : fallbackKey,
                        )
                      : chatPreviewText(context, message, currentStudentId),
                  messageAt: message?.sentAt,
                  icon: department.chatIcon,
                  onTap: () => onOpenDepartment(department),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

String chatPreviewText(
  BuildContext context,
  ChatMessageUiModel message,
  String? currentStudentId,
) {
  final s = CampusStrings.of(context);
  final sender = message.senderId == currentStudentId
      ? s.t('you')
      : message.role == ChatSenderRole.departmentAdmin
      ? s.t('designAdminRole')
      : message.senderAlias;
  return '$sender: ${message.text.replaceAll(RegExp(r"\s+"), " ").trim()}';
}
