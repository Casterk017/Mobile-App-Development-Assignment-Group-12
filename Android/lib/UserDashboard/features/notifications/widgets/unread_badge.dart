import 'package:flutter/material.dart';

/// Numeric red badge shared by the navigation and individual conversations.
class UnreadBadge extends StatelessWidget {
  const UnreadBadge({super.key, required this.count, this.child});
  final int count;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final badge = Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: const Color(0xFFC8323C),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.surface,
          width: 1.5,
        ),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          height: 1.2,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    if (child == null) return count > 0 ? badge : const SizedBox.shrink();
    if (count <= 0) return child!;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child!,
        Positioned(top: -8, right: -10, child: badge),
      ],
    );
  }
}
