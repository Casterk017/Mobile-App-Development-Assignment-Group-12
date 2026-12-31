import 'package:flutter/material.dart';

/// Values mirrored from AdminDashboard/theme.css in the team's admin branch.
abstract final class CampusColors {
  static const mint = Color(0xFFBFEBdd);
  static const mintSoft = Color(0xFFDFF5EC);
  static const background = Color(0xFFF0FAF6);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFF6FCF9);
  static const primary = Color(0xFF246B57);
  static const ink = Color(0xFF1C3D33);
  static const muted = Color(0xFF5A756B);
  static const outline = Color(0xFFCCE6DC);
  static const darkBackground = Color(0xFF10221B);
  static const darkSurface = Color(0xFF182C26);
  static const darkSurfaceMuted = Color(0xFF1D342D);
  static const darkMint = Color(0xFF284D40);
  static const darkPrimary = Color(0xFF9FDBC5);
  static const darkInk = Color(0xFFE3F2EB);
  static const darkMuted = Color(0xFFB1C9BD);
  static const darkOutline = Color(0xFF3A5649);

  static LinearGradient heroGradient(BuildContext context) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: Theme.of(context).brightness == Brightness.dark
        ? const [Color(0xFF1F5B4A), Color(0xFF2C7F69)]
        : const [primary, Color(0xFF3A9B80)],
  );

  static BoxDecoration heroDecoration(
    BuildContext context, {
    double radius = 16,
  }) => BoxDecoration(
    gradient: heroGradient(context),
    borderRadius: BorderRadius.circular(radius),
  );
}

/// Admin hero: emerald/teal diagonal gradient with the same upper-right glow.
class CampusHero extends StatelessWidget {
  const CampusHero({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  @override
  Widget build(BuildContext context) => Container(
    decoration: CampusColors.heroDecoration(context, radius: radius),
    child: Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: RadialGradient(
          center: const Alignment(.8, -1),
          radius: 1.1,
          colors: [
            Colors.white.withValues(alpha: .22),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, .75],
        ),
      ),
      child: IconTheme(
        data: const IconThemeData(color: Colors.white),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: child,
        ),
      ),
    ),
  );
}

ThemeData campusTheme({Brightness brightness = Brightness.light}) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        brightness: brightness,
        seedColor: CampusColors.primary,
      ).copyWith(
        primary: dark ? CampusColors.darkPrimary : CampusColors.primary,
        onPrimary: dark ? CampusColors.darkBackground : Colors.white,
        secondary: dark ? CampusColors.darkPrimary : CampusColors.primary,
        onSecondary: dark ? CampusColors.darkBackground : Colors.white,
        primaryContainer: dark ? CampusColors.darkMint : CampusColors.mintSoft,
        onPrimaryContainer: dark ? CampusColors.darkInk : CampusColors.ink,
        secondaryContainer: dark ? CampusColors.darkMint : CampusColors.mint,
        onSecondaryContainer: dark ? CampusColors.darkInk : CampusColors.ink,
        surface: dark ? CampusColors.darkSurface : CampusColors.surface,
        onSurface: dark ? CampusColors.darkInk : CampusColors.ink,
        onSurfaceVariant: dark ? CampusColors.darkMuted : CampusColors.muted,
        surfaceContainerLowest: dark
            ? CampusColors.darkBackground
            : CampusColors.surface,
        surfaceContainerLow: dark
            ? CampusColors.darkSurfaceMuted
            : CampusColors.surfaceMuted,
        surfaceContainer: dark
            ? CampusColors.darkSurface
            : CampusColors.surfaceMuted,
        surfaceContainerHigh: dark
            ? CampusColors.darkSurfaceMuted
            : CampusColors.mintSoft,
        surfaceContainerHighest: dark
            ? CampusColors.darkMint
            : CampusColors.mintSoft,
        outline: dark ? CampusColors.darkOutline : CampusColors.outline,
        outlineVariant: dark ? CampusColors.darkOutline : CampusColors.outline,
        error: dark ? const Color(0xFFF2A29C) : const Color(0xFFB3261E),
        onError: dark ? const Color(0xFF4A2323) : Colors.white,
        errorContainer: dark
            ? const Color(0xFF4A2323)
            : const Color(0xFFFDE3E3),
        onErrorContainer: dark
            ? const Color(0xFFF5A3A3)
            : const Color(0xFF9B2C2C),
      );
  final text = ThemeData(brightness: brightness).textTheme.apply(
    fontFamily: 'LibreFranklin',
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'LibreFranklin',
    brightness: brightness,
    scaffoldBackgroundColor: dark
        ? CampusColors.darkBackground
        : CampusColors.background,
    appBarTheme: AppBarTheme(
      backgroundColor: dark
          ? CampusColors.darkBackground
          : CampusColors.background,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'LibreFranklin',
        fontSize: 23,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontSize: 25,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ),
      headlineSmall: text.headlineSmall?.copyWith(
        fontSize: 23,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: text.titleMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: text.titleSmall?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 13.5, height: 1.45),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 13.5, height: 1.45),
      bodySmall: text.bodySmall?.copyWith(fontSize: 12, height: 1.4),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      shadowColor: Colors.black.withValues(alpha: .06),
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'LibreFranklin',
          fontSize: 11.5,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.primary,
      minLeadingWidth: 24,
      titleTextStyle: text.bodyMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: text.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: text.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
  );
}

class StudentHeading extends StatelessWidget {
  const StudentHeading({
    super.key,
    this.eyebrow = '',
    required this.title,
    this.subtitle = '',
  });
  final String eyebrow;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow.isNotEmpty) ...[
          Text(
            eyebrow,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    ),
  );
}

class StudentStatePanel extends StatelessWidget {
  const StudentStatePanel({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
    this.loading = false,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  final bool loading;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            CircularProgressIndicator(semanticsLabel: title)
          else
            Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
          ],
          if (action != null && onAction != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}

/// Segmented controls expand when possible and scroll with enlarged text.
class CampusTabs<T> extends StatelessWidget {
  const CampusTabs({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.keys,
    this.compact = false,
  });
  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onSelected;
  final List<Key>? keys;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final scroll =
            MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
            constraints.maxWidth < values.length * (compact ? 78 : 108);
        Widget item(int i) => Semantics(
          selected: selected == values[i],
          child: TextButton(
            key: keys?[i],
            onPressed: () => onSelected(values[i]),
            style: TextButton.styleFrom(
              minimumSize: const Size(96, 44),
              backgroundColor: selected == values[i]
                  ? theme.colorScheme.primary
                  : Colors.transparent,
              foregroundColor: selected == values[i]
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.onSurfaceVariant,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 8 : 16,
                vertical: 8,
              ),
              textStyle:
                  (compact
                          ? theme.textTheme.labelSmall
                          : theme.textTheme.labelLarge)
                      ?.copyWith(
                        fontWeight: selected == values[i]
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
            ),
            child: Text(labels[i], textAlign: TextAlign.center),
          ),
        );
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outlineVariant),
            borderRadius: BorderRadius.circular(28),
            color: theme.colorScheme.surface,
          ),
          child: scroll
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [for (var i = 0; i < values.length; i++) item(i)],
                  ),
                )
              : Row(
                  children: [
                    for (var i = 0; i < values.length; i++)
                      Expanded(child: item(i)),
                  ],
                ),
        );
      },
    );
  }
}

/// A single, accessible sheet treatment for lists and informational content.
Future<T?> showCampusSheet<T>({
  required BuildContext context,
  required String title,
  required Widget child,
  Widget? footer,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * .85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(sheetContext).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: MaterialLocalizations.of(sheetContext)
                          .closeButtonTooltip,
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
              ),
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: child,
                ),
              ),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: footer,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Static loading placeholders avoid unnecessary animation on slower devices.
class CampusLoadingRows extends StatelessWidget {
  const CampusLoadingRows({super.key, required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget bar(double width) => FractionallySizedBox(
      widthFactor: width,
      alignment: Alignment.centerLeft,
      child: Container(
        height: 10,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    );
    return Semantics(
      label: label,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: CampusPanel(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            bar(i == 1 ? 0.6 : 0.8),
                            const SizedBox(height: 10),
                            bar(.45),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class CampusBrand extends StatelessWidget {
  const CampusBrand({super.key, this.showMark = true});
  final bool showMark;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (showMark) ...[
        Icon(
          Icons.verified_user_outlined,
          size: 23,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 9),
      ],
      Flexible(
        child: Text(
          'CampusSafe',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

/// Reusable surface treatment for the approved student UI.
class CampusPanel extends StatelessWidget {
  const CampusPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Theme.of(context).colorScheme.surface,
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color:
              (Theme.of(context).brightness == Brightness.dark
                      ? Colors.black
                      : CampusColors.ink)
                  .withValues(alpha: .04),
          blurRadius: 18,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class CampusIconTile extends StatelessWidget {
  const CampusIconTile(this.icon, {super.key, this.size = 36});
  final IconData icon;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Icon(
      icon,
      size: size * .58,
      color: Theme.of(context).colorScheme.primary,
    ),
  );
}
