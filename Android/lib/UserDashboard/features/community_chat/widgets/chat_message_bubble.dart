import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/chat_message_ui_model.dart';

class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    required this.onReport,
    this.grouped = false,
    this.onBlock,
  });
  final ChatMessageUiModel message;
  final bool isMine;
  final bool grouped;
  final VoidCallback onReport;
  final VoidCallback? onBlock;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth * .82),
          child: Padding(
            padding: EdgeInsets.only(bottom: grouped ? 8 : 18),
            child: Column(
              crossAxisAlignment: isMine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!grouped)
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 6,
                      right: 6,
                      bottom: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (message.role == ChatSenderRole.departmentAdmin) ...[
                          Icon(
                            Icons.verified_user_outlined,
                            size: 13,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            isMine ? s.t('you') : message.senderAlias,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                GestureDetector(
                  onLongPress: () => _showMessageActions(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: isMine ? scheme.primaryContainer : scheme.surface,
                      border: isMine
                          ? null
                          : Border.all(
                              color:
                                  message.role == ChatSenderRole.departmentAdmin
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                            ),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(12),
                        topRight: const Radius.circular(12),
                        bottomLeft: Radius.circular(isMine ? 12 : 3),
                        bottomRight: Radius.circular(isMine ? 3 : 12),
                      ),
                    ),
                    child: SelectableText(
                      message.text,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 5, right: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        MaterialLocalizations.of(context).formatTimeOfDay(
                          TimeOfDay.fromDateTime(message.sentAt.toLocal()),
                          alwaysUse24HourFormat:
                              MediaQuery.alwaysUse24HourFormatOf(context),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 10,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (message.delivery == MessageDelivery.demoLocal) ...[
                        const SizedBox(width: 4),
                        Tooltip(
                          message: s.t('localOnly'),
                          child: Icon(
                            Icons.phone_android_outlined,
                            size: 11,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMessageActions(BuildContext context) {
    final s = CampusStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(s.t('reportMessage')),
              onTap: () {
                Navigator.pop(sheetContext);
                onReport();
              },
            ),
            if (!isMine && onBlock != null)
              ListTile(
                leading: const Icon(Icons.block_outlined),
                title: Text(s.t('blockSender')),
                onTap: () {
                  Navigator.pop(sheetContext);
                  onBlock!();
                },
              ),
          ],
        ),
      ),
    );
  }
}
