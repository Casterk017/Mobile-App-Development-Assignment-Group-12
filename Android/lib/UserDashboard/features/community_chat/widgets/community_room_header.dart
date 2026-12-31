import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';

/// A compact conversation header. No implied online or membership information.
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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('chat-room-header'),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          if (onBack != null)
            BackButton(
              key: const ValueKey('back-to-chat-list'),
              onPressed: onBack,
            )
          else
            const SizedBox(width: 12),
          CircleAvatar(
            radius: 18,
            backgroundColor: scheme.primaryContainer,
            child: Icon(
              roomIcon ??
                  (support
                      ? Icons.support_agent_outlined
                      : Icons.groups_outlined),
              size: 21,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                  if (support && !compact) ...[
                    const SizedBox(height: 3),
                    Text(
                      audience,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('community-rules'),
            tooltip: s.t('guidelines'),
            onPressed: onRules,
            iconSize: 21,
            icon: const Icon(Icons.policy_outlined),
          ),
        ],
      ),
    );
  }
}
