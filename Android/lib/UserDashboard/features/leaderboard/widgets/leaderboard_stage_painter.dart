import 'package:flutter/material.dart';

/// Decorative geometry only: ranks, aliases and points remain real text widgets.
class LeaderboardStagePainter extends CustomPainter {
  const LeaderboardStagePainter({required this.dark, this.steps = true});
  final bool dark, steps;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 320, size.height / 252);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .65
      ..color = Colors.white.withValues(alpha: .12);
    for (final radius in [60.0, 85.0, 111.0]) {
      canvas.drawCircle(const Offset(160, 92), radius, ring);
    }
    final light = Paint()..color = Colors.white.withValues(alpha: .7);
    for (final point in [
      const Offset(33, 83),
      const Offset(60, 56),
      const Offset(267, 92),
    ]) {
      canvas.drawCircle(point, 1.35, light);
    }
    if (steps) {
      canvas.drawOval(
        const Rect.fromLTWH(7, 239, 306, 12),
        Paint()
          ..color = Colors.black.withValues(alpha: .15)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      void block(
        double x,
        double top,
        double width,
        double bottomWidth,
        String label, {
        bool winner = false,
      }) {
        final bottomX = x - (bottomWidth - width) / 2;
        final face = Path()
          ..moveTo(x, top)
          ..lineTo(x + width, top)
          ..lineTo(bottomX + bottomWidth, 246)
          ..lineTo(bottomX, 246)
          ..close();
        final topFace = Path()
          ..moveTo(x, top)
          ..lineTo(x + width, top)
          ..lineTo(x + width - 12, top - 9)
          ..lineTo(x + 12, top - 9)
          ..close();
        final rect = Rect.fromLTRB(bottomX, top, bottomX + bottomWidth, 246);
        canvas.drawPath(
          face,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: winner
                  ? const [Color(0xFF398F73), Color(0xFF0D5140)]
                  : const [Color(0xFF317D66), Color(0xFF104737)],
            ).createShader(rect),
        );
        canvas.drawPath(
          topFace,
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFF96DEC0), Color(0xFF56A88A)],
            ).createShader(Rect.fromLTWH(x, top - 9, width, 10)),
        );
        final edge = Path()
          ..moveTo(x, top)
          ..lineTo(x + width, top);
        canvas.drawPath(
          edge,
          Paint()
            ..strokeWidth = .8
            ..style = PaintingStyle.stroke
            ..color = const Color(0xFFA9E7CD),
        );
        final bevel = Path()
          ..moveTo(x, top)
          ..lineTo(x + 8, top)
          ..lineTo(bottomX + 11, 246)
          ..lineTo(bottomX, 246)
          ..close();
        canvas.drawPath(
          bevel,
          Paint()..color = Colors.white.withValues(alpha: .08),
        );
        final tp = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: label,
            style: TextStyle(
              fontFamily: 'LibreFranklin',
              fontSize: winner ? 40 : 26,
              fontWeight: FontWeight.w700,
              color: winner ? const Color(0xFFDBCD83) : const Color(0xFFC7E5D7),
            ),
          ),
        );
        tp.layout();
        tp.paint(
          canvas,
          Offset(
            x + width / 2 - tp.width / 2,
            top + (246 - top - tp.height) / 2,
          ),
        );
      }

      block(14, 207, 91, 108, '2');
      block(215, 216, 91, 108, '3');
      block(110, 188, 100, 124, '1', winner: true);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LeaderboardStagePainter oldDelegate) =>
      oldDelegate.dark != dark || oldDelegate.steps != steps;
}

class LeaderboardCrownPainter extends CustomPainter {
  const LeaderboardCrownPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(size.width * .16, size.height * .8)
      ..lineTo(0, size.height * .18)
      ..lineTo(size.width * .31, size.height * .48)
      ..lineTo(size.width * .5, 0)
      ..lineTo(size.width * .69, size.height * .48)
      ..lineTo(size.width, size.height * .18)
      ..lineTo(size.width * .84, size.height * .8)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFE8D37E),
    );
    canvas.drawLine(
      Offset(size.width * .22, size.height),
      Offset(size.width * .78, size.height),
      Paint()
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFE8D37E),
    );
  }

  @override
  bool shouldRepaint(LeaderboardCrownPainter oldDelegate) => false;
}
