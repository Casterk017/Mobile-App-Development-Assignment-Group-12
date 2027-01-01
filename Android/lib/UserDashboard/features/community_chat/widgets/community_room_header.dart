import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import 'chat_style.dart';

/// Compact room identity; no invented online, typing or membership states.
class CommunityRoomHeader extends StatelessWidget {
  const CommunityRoomHeader({
    super.key,
    required this.title,
    required this.audience,
    required this.support,
    required this.compact,
    required this.onRules,
    this.onBack,
    this.roomIcon,
  });
  final IconData? roomIcon;
  final String title, audience;
  final bool support, compact;
  final VoidCallback onRules;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return Container(
      key: const ValueKey('chat-room-header'),
      padding: EdgeInsets.fromLTRB(4, compact ? 8 : 14, 4, compact ? 10 : 16),
      decoration: BoxDecoration(gradient: ChatStyle.headerGradient(context)),
      child: Row(
        children: [
          if (onBack != null)
            BackButton(
              key: const ValueKey('back-to-chat-list'),
              color: Colors.white,
              onPressed: onBack,
            )
          else
            const SizedBox(width: 12),
          ChatRoomAvatar(
            icon:
                roomIcon ??
                (support
                    ? Icons.support_agent_outlined
                    : Icons.groups_outlined),
            size: compact ? 34 : 40,
            circular: true,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              label: audience,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontSize: compact ? 15 : 17,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('community-rules'),
            tooltip: s.t('guidelines'),
            onPressed: onRules,
            style: IconButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.shield_outlined, size: 24),
          ),
        ],
      ),
    );
  }
}
