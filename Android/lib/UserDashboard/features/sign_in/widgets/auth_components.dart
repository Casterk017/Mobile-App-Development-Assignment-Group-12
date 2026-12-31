import 'package:flutter/material.dart';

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
        const SizedBox(width: 11),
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

/// Shared scrollable composition for the approved student authentication screens.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.caption,
    required this.child,
    this.footer,
    this.onBack,
    this.backEnabled = true,
    this.dense = false,
  });
  final String title, caption;
  final Widget child;
  final Widget? footer;
  final VoidCallback? onBack;
  final bool backEnabled, dense;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            final hero = AuthHero(
              title: title,
              caption: caption,
              dense: dense,
              compact: keyboardOpen,
              onBack: onBack,
              backEnabled: backEnabled,
              minHeight: keyboardOpen
                  ? 0
                  : (viewport.maxHeight * (dense ? .24 : .34)).clamp(
                      dense ? 200.0 : 260.0,
                      dense ? 230.0 : 310.0,
                    ),
            );
            final form = Transform.translate(
              offset: const Offset(0, -18),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuthCard(
                      key: const ValueKey('auth-form-card'),
                      padding: EdgeInsets.all(dense ? 20 : 24),
                      child: child,
                    ),
                    if (footer != null) ...[
                      const SizedBox(height: 12),
                      footer!,
                    ],
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
            // Match the reference's separate login/signup header proportions.
            // The header grows naturally for translations or enlarged text.
            final body = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [hero, form],
            );
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: body,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class AuthHero extends StatelessWidget {
  const AuthHero({
    super.key,
    required this.title,
    required this.caption,
    this.compact = false,
    this.dense = false,
    this.onBack,
    this.backEnabled = true,
    this.minHeight = 0,
  });
  final double minHeight;
  final String title, caption;
  final bool compact, dense, backEnabled;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: IntrinsicHeight(
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: Theme.of(context).brightness == Brightness.dark
                        ? const [Color(0xFF0E503F), Color(0xFF11664E)]
                        : const [Color(0xFF10654D), Color(0xFF1A8564)],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topRight,
                    radius: 1.05,
                    colors: [
                      const Color(0xFF79FFD1).withValues(
                        alpha: Theme.of(context).brightness == Brightness.dark
                            ? .30
                            : .44,
                      ),
                      const Color(0x0079FFD1),
                    ],
                  ),
                ),
              ),
            ),
            if (!compact)
              Positioned(
                right: -4,
                top: dense ? 44 : 66,
                child: ExcludeSemantics(
                  child: CustomPaint(
                    key: const ValueKey('auth-header-watermark'),
                    size: const Size(148, 168),
                    painter: _AuthShieldWatermark(
                      Colors.white.withValues(alpha: .12),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                compact ? 12 : (dense ? 16 : 24),
                24,
                compact ? 30 : (dense ? 56 : 84),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      if (onBack != null) ...[
                        SizedBox(
                          width: 40,
                          height: 48,
                          child: IconButton(
                            key: const ValueKey('auth-back'),
                            color: Colors.white,
                            tooltip: MaterialLocalizations.of(context)
                                .backButtonTooltip,
                            icon: const BackButtonIcon(),
                            onPressed: backEnabled ? onBack : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      const Expanded(child: AuthBrand(color: Colors.white)),
                    ],
                  ),
                  if (!compact)
                    Padding(
                      padding: EdgeInsets.only(top: dense ? 12 : 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            title,
                            key: const ValueKey('auth-heading'),
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontSize: dense ? 28 : 32,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            caption,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: .9),
                                  fontSize: 15,
                                  height: 1.4,
                                ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Decorative only; the foreground logo remains the existing shield-with-tick.
class _AuthShieldWatermark extends CustomPainter {
  const _AuthShieldWatermark(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 116);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(50, 7)
        ..lineTo(89, 24)
        ..lineTo(89, 59)
        ..cubicTo(89, 82, 73, 100, 50, 109)
        ..cubicTo(27, 100, 11, 82, 11, 59)
        ..lineTo(11, 24)
        ..close(),
      stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(30, 55)
        ..lineTo(44, 69)
        ..lineTo(72, 40),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _AuthShieldWatermark oldDelegate) =>
      oldDelegate.color != color;
}

ButtonStyle authButtonStyle(BuildContext context) => FilledButton.styleFrom(
  backgroundColor: Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF9DE4CD)
      : const Color(0xFF08745A),
  minimumSize: const Size.fromHeight(56),
  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  textStyle: Theme.of(context).textTheme.labelLarge
      ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
);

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
  const AuthField({
    super.key,
    required this.label,
    required this.child,
    this.compact = false,
  });
  final bool compact;
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          fontSize: compact ? 13 : 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      SizedBox(height: compact ? 5 : 7),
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
  String? iconHint,
}) {
  final scheme = Theme.of(context).colorScheme;
  const radius = BorderRadius.all(Radius.circular(10));
  return InputDecoration(
    hintText: hint,
    hintMaxLines: 1,
    hintStyle: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant),
    helperStyle: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
    errorMaxLines: 3,
    helperText: helper,
    helperMaxLines: 3,
    counterText: '',
    filled: true,
    fillColor: scheme.surfaceContainerLow,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    prefixIcon: iconHint == null
        ? Icon(icon, size: 23, color: scheme.onSurfaceVariant)
        : Tooltip(
            message: iconHint,
            child: Icon(icon, size: 23, color: scheme.onSurfaceVariant),
          ),
    prefixIconConstraints: const BoxConstraints(minWidth: 48, minHeight: 54),
    suffixIcon: suffix,
    border: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.outlineVariant),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.outlineVariant),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.outlineVariant),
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
  Widget build(BuildContext context) => const SizedBox(height: 8);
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
