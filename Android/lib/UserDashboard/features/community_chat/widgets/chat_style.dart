import 'package:flutter/material.dart';

abstract final class ChatStyle {
  static const headerStart = Color(0xFF07513F);
  static LinearGradient headerGradient(BuildContext context) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: Theme.of(context).brightness == Brightness.dark
        ? const [headerStart, Color(0xFF098B69)]
        : const [headerStart, Color(0xFF0BA67B)],
  );
}

/// Use the same department identity on the inbox row and conversation header.
class ChatRoomAvatar extends StatelessWidget {
  const ChatRoomAvatar({
    super.key,
    required this.icon,
    this.size = 44,
    this.circular = false,
  });
  final IconData icon;
  final double size;
  final bool circular;
  @override
  Widget build(BuildContext context) {
    final soft =
        icon == Icons.groups_outlined ||
        icon == Icons.cleaning_services_outlined;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: soft
              ? (dark
                    ? const [Color(0xFF9BDFC1), Color(0xFF71CDA9)]
                    : const [Color(0xFFBEF1D8), Color(0xFF8DDEB9)])
              : const [Color(0xFF288A6C), Color(0xFF145540)],
        ),
        borderRadius: BorderRadius.circular(circular ? size / 2 : size * .28),
      ),
      child: Icon(
        icon,
        size: size * .56,
        color: soft ? const Color(0xFF145540) : Colors.white,
      ),
    );
  }
}
