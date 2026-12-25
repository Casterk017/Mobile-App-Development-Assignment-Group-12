import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';

/// Authentication-only styling; shared student pages keep their existing theme.
class AuthBrand extends StatelessWidget {
  const AuthBrand({super.key, this.color});
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final ink = color ?? Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.verified_user_outlined,
          key: const ValueKey('auth-shield-tick'),
          size: 32,
          color: ink,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'CampusSafe',
              maxLines: 1,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: ink,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class AuthHero extends StatelessWidget {
  const AuthHero({
    super.key,
    required this.title,
    required this.caption,
    this.extraPadding = 0,
  });
  final String title, caption;
  final double extraPadding;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColoredBox(
      color: dark ? const Color(0xFF244437) : CampusColors.primary,
      child: Stack(
        children: [
          const Positioned(
            right: 0,
            bottom: 28,
            width: 145,
            height: 112,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: CampusArchitecture(color: Color(0x448FCEB7)),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              24 + extraPadding * .4,
              24,
              36 + extraPadding * .6,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthBrand(color: Colors.white),
                const SizedBox(height: 26),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontSize: 26,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  caption,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: const Color(0xFFD4EFE5)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AuthCard extends StatelessWidget {
  const AuthCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .045),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

class AuthField extends StatelessWidget {
  const AuthField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 6),
      Semantics(label: label, child: child),
    ],
  );
}

InputDecoration authInput(
  BuildContext context, {
  required IconData icon,
  String? hint,
  Widget? suffix,
  String? helper,
}) {
  final scheme = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  const radius = BorderRadius.all(Radius.circular(12));
  return InputDecoration(
    hintText: hint,
    helperText: helper,
    helperMaxLines: 3,
    counterText: '',
    filled: true,
    fillColor: dark ? const Color(0xFF263A30) : const Color(0xFFE6F1EC),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    prefixIcon: Icon(icon, size: 20, color: scheme.onSurfaceVariant),
    prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 48),
    suffixIcon: suffix,
    border: const OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide.none,
    ),
    enabledBorder: const OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide.none,
    ),
    disabledBorder: const OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.primary, width: 1.4),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.error),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.error, width: 1.4),
    ),
  );
}

class AuthCampusFooter extends StatelessWidget {
  const AuthCampusFooter({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Divider(color: Theme.of(context).colorScheme.outlineVariant),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 45,
            height: 38,
            child: CustomPaint(
              painter: CampusArchitecture(
                color: Theme.of(context).colorScheme.onSurfaceVariant
                    .withValues(alpha: .65),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Divider(color: Theme.of(context).colorScheme.outlineVariant),
          ),
        ],
      ),
    ),
  );
}

/// Decorative campus line art. The app logo remains the shield with a tick.
class CampusArchitecture extends CustomPainter {
  const CampusArchitecture({required this.color});
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 140, size.height / 110);
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(const Offset(4, 104), const Offset(138, 104), pen);
    canvas.drawRect(const Rect.fromLTWH(31, 47, 90, 57), pen);
    canvas.drawPath(
      Path()
        ..moveTo(22, 47)
        ..lineTo(76, 26)
        ..lineTo(130, 47)
        ..close(),
      pen,
    );
    canvas.drawLine(const Offset(76, 26), const Offset(76, 10), pen);
    canvas.drawPath(
      Path()
        ..moveTo(76, 10)
        ..lineTo(94, 10)
        ..lineTo(94, 20)
        ..lineTo(76, 20),
      pen,
    );
    for (final x in [42.0, 60.0, 78.0, 96.0, 114.0]) {
      canvas.drawLine(Offset(x, 57), Offset(x, 96), pen);
    }
    canvas.drawLine(const Offset(30, 96), const Offset(122, 96), pen);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CampusArchitecture oldDelegate) =>
      color != oldDelegate.color;
}
