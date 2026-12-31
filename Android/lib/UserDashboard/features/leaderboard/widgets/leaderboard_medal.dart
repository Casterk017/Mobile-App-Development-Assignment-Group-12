import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../models/leaderboard_entry_ui_model.dart';

class LeaderboardMedal extends StatelessWidget {
  const LeaderboardMedal({super.key, required this.entry, this.size = 56});
  final LeaderboardEntryUiModel entry;
  final double size;
  @override
  Widget build(BuildContext context) {
    final color = switch (entry.rank) {
      1 => const Color(0xFFE8D37E),
      2 => const Color(0xFFD8E5E2),
      _ => const Color(0xFFD2AA83),
    };
    return SizedBox(
      width: size + 6,
      height: size + 7,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(color, Colors.white, .45)!,
                  color,
                  Color.lerp(color, CampusColors.primary, .35)!,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .18),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF174E40),
                border: Border.all(color: color),
              ),
              child: Center(
                child: Text(
                  entry.initials,
                  key: ValueKey('medal-initials-${entry.studentId}'),
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'LibreFranklin',
                    height: 1.1,
                    fontSize: size * .34,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(color: Colors.white.withValues(alpha: .5)),
              ),
              child: Text(
                '${entry.rank}',
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontFamily: 'LibreFranklin',
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF173F32),
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
