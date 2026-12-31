import 'package:flutter/material.dart';

import '../features/notifications/widgets/unread_badge.dart';

/// Keeps destinations stationary while one shared selection moves between them.
class StudentBottomNavigation extends StatelessWidget {
  const StudentBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.labels,
    this.unreadChats = 0,
  });

  final int selectedIndex;
  final int unreadChats;
  final ValueChanged<int> onSelected;
  final List<String> labels;

  static const _keys = ['nav-home', 'nav-reports', 'nav-chat', 'nav-ranking'];
  static const _icons = [
    Icons.home_outlined,
    Icons.description_outlined,
    Icons.chat_bubble_outline,
    Icons.bar_chart_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final media = MediaQuery.of(context);
    final largeText = media.textScaler.scale(1) > 1.4;
    final reducedMotion = media.disableAnimations || media.accessibleNavigation;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Material(
        key: const ValueKey('student-navigation-frame'),
        color: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth / 4;
              final rtl = Directionality.of(context) == TextDirection.rtl;
              return SizedBox(
                height: largeText ? 104 : 54,
                child: Stack(
                  children: [
                    AnimatedPositioned(
                      duration: reducedMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 320),
                      curve: Curves.easeInOutCubic,
                      left: (rtl ? 3 - selectedIndex : selectedIndex) * width,
                      top: 0,
                      bottom: 0,
                      width: width,
                      child: DecoratedBox(
                        key: const ValueKey('student-navigation-selection'),
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(17),
                        ),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: List.generate(4, (index) {
                        final selected = index == selectedIndex;
                        final color = selected
                            ? colors.onPrimary
                            : colors.onSurfaceVariant;
                        return Expanded(
                          child: Semantics(
                            label: index == 2 && unreadChats > 0
                                ? '${labels[index]} ($unreadChats)'
                                : labels[index],
                            button: true,
                            selected: selected,
                            child: Tooltip(
                              message: labels[index],
                              excludeFromSemantics: true,
                              child: InkWell(
                                key: ValueKey(_keys[index]),
                                borderRadius: BorderRadius.circular(17),
                                onTap: () => onSelected(index),
                                child: ExcludeSemantics(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 4,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        UnreadBadge(
                                          key: index == 2
                                              ? const ValueKey(
                                                  'chat-unread-badge',
                                                )
                                              : null,
                                          count: index == 2 ? unreadChats : 0,
                                          child: Icon(
                                            _icons[index],
                                            size: 20,
                                            color: color,
                                          ),
                                        ),
                                        if (!largeText || selected) ...[
                                          const SizedBox(height: 4),
                                          Flexible(
                                            child: Text(
                                              labels[index],
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                    color: color,
                                                    fontSize: 10.5,
                                                    fontWeight: selected
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
