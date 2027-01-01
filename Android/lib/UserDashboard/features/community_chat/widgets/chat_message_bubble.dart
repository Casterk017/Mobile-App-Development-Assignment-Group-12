import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../../app/app_theme.dart';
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
    this.onRetry,
    this.onRemove,
  });
  final ChatMessageUiModel message;
  final bool isMine;
  final bool grouped;
  final VoidCallback onReport;
  final VoidCallback? onBlock, onRetry, onRemove;
  bool get _pending =>
      message.delivery != MessageDelivery.delivered &&
      message.delivery != MessageDelivery.demoLocal;
  bool get _canRetry =>
      message.delivery == MessageDelivery.needsCheck ||
      message.delivery == MessageDelivery.failed;
  String get _status => switch (message.delivery) {
    MessageDelivery.queued => 'chatQueued',
    MessageDelivery.sending => 'chatSending',
    MessageDelivery.needsCheck => 'chatNeedsCheck',
    MessageDelivery.failed => 'chatFailed',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final admin = message.role == ChatSenderRole.departmentAdmin;
    final initials = message.senderAlias
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => String.fromCharCode(part.runes.first))
        .join()
        .toUpperCase();
    final dark = theme.brightness == Brightness.dark;
    final foreground = isMine ? CampusColors.ink : scheme.onSurface;
    final metadata = isMine ? CampusColors.primary : scheme.onSurfaceVariant;

    Widget messageBody() => Column(
      crossAxisAlignment: isMine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!grouped) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  isMine ? s.t('you') : message.senderAlias,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                if (admin && !isMine)
                  Container(
                    key: ValueKey('chat-admin-label-${message.id}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: scheme.primary),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      s.t('designAdminRole'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 5),
        ],
        Semantics(
          onLongPress: () => _showMessageActions(context),
          customSemanticsActions: {
            if (!_pending)
              CustomSemanticsAction(label: s.t('reportMessage')): onReport,
            if (_pending && _canRetry && onRetry != null)
              CustomSemanticsAction(label: s.t('retry')): onRetry!,
            if (_pending &&
                message.delivery != MessageDelivery.sending &&
                onRemove != null)
              CustomSemanticsAction(label: s.t('chatRemoveQueued')): onRemove!,
            if (!isMine && onBlock != null)
              CustomSemanticsAction(label: s.t('blockSender')): onBlock!,
          },
          child: GestureDetector(
            onLongPress: () => _showMessageActions(context),
            child: Container(
              key: ValueKey('chat-bubble-${message.id}'),
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 6),
              decoration: BoxDecoration(
                color: isMine
                    ? (dark ? const Color(0xFFA9E3CC) : const Color(0xFFB4EED4))
                    : (dark ? CampusColors.darkSurfaceMuted : scheme.surface),
                border: Border.all(
                  color: isMine
                      ? const Color(0xFF8DCCB5)
                      : scheme.outlineVariant.withValues(
                          alpha: admin ? 1 : .75,
                        ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? .08 : .025),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(isMine || grouped ? 16 : 4),
                  topRight: Radius.circular(!isMine || grouped ? 16 : 4),
                  bottomLeft: const Radius.circular(16),
                  bottomRight: const Radius.circular(16),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    child: SelectableText(
                      message.text,
                      contextMenuBuilder: (context, editable) =>
                          AdaptiveTextSelectionToolbar.buttonItems(
                            anchors: editable.contextMenuAnchors,
                            buttonItems: [
                              if (!_pending)
                                ContextMenuButtonItem(
                                  label: s.t('reportMessage'),
                                  onPressed: () {
                                    _dismissSelection(editable);
                                    onReport();
                                  },
                                ),
                              if (!isMine && onBlock != null)
                                ContextMenuButtonItem(
                                  label: s.t('blockSender'),
                                  onPressed: () {
                                    _dismissSelection(editable);
                                    onBlock!();
                                  },
                                ),
                              ...editable.contextMenuButtonItems,
                            ],
                          ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        height: 1.4,
                        fontSize: 13,
                        color: foreground,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 5,
                    children: [
                      if (isMine && _pending) ...[
                        Icon(
                          message.delivery == MessageDelivery.queued
                              ? Icons.schedule
                              : message.delivery == MessageDelivery.sending
                              ? Icons.cloud_upload_outlined
                              : Icons.error_outline,
                          size: 13,
                          color: metadata,
                        ),
                        Text(
                          s.t(_status),
                          key: ValueKey('chat-delivery-${message.id}'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10,
                            color: metadata,
                          ),
                        ),
                      ],
                      Text(
                        MaterialLocalizations.of(context).formatTimeOfDay(
                          TimeOfDay.fromDateTime(message.sentAt.toLocal()),
                          alwaysUse24HourFormat:
                              MediaQuery.alwaysUse24HourFormatOf(context),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 10,
                          color: metadata,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) => Padding(
        padding: EdgeInsets.only(bottom: grouped ? 7 : 15),
        child: Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: constraints.maxWidth * (isMine ? .82 : .94),
            ),
            child: isMine
                ? messageBody()
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (grouped)
                        const SizedBox(width: 32)
                      else
                        ExcludeSemantics(
                          child: CircleAvatar(
                            key: ValueKey('chat-avatar-${message.id}'),
                            radius: 16,
                            backgroundColor: dark
                                ? const Color(0xFF9FDBC5)
                                : const Color(0xFFD4F4E5),
                            foregroundColor: const Color(0xFF145540),
                            child: admin
                                ? const Icon(
                                    Icons.verified_user_outlined,
                                    size: 19,
                                  )
                                : Text(
                                    initials.isEmpty ? '?' : initials,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: const Color(0xFF145540),
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                          ),
                        ),
                      const SizedBox(width: 8),
                      Expanded(child: messageBody()),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  void _dismissSelection(EditableTextState editable) {
    editable.hideToolbar();
    final value = editable.textEditingValue;
    editable.userUpdateTextEditingValue(
      value.copyWith(
        selection: TextSelection.collapsed(offset: value.selection.end),
      ),
      SelectionChangedCause.toolbar,
    );
    editable.widget.focusNode.unfocus();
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
            if (_pending && _canRetry && onRetry != null)
              ListTile(
                leading: const Icon(Icons.refresh),
                title: Text(s.t('retry')),
                onTap: () {
                  Navigator.pop(sheetContext);
                  onRetry!();
                },
              ),
            if (_pending &&
                message.delivery != MessageDelivery.sending &&
                onRemove != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(s.t('chatRemoveQueued')),
                onTap: () {
                  Navigator.pop(sheetContext);
                  onRemove!();
                },
              ),
            if (!_pending)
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
