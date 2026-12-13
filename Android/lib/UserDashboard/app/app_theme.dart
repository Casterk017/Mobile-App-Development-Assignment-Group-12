import 'package:flutter/material.dart';

abstract final class CampusColors {
  // Emerald accents and restrained mint surfaces for the student interface.
  static const mint = Color(0xFFA9DFCB);
  static const mintSoft = Color(0xFFD4EFE5);
  static const background = Color(0xFFFAFBFA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFEDF3F0);
  static const primary = Color(0xFF075E4E);
  static const ink = Color(0xFF172E27);
  static const muted = Color(0xFF526A61);
  static const outline = Color(0xFFDFE9E5);
}

ThemeData campusTheme({Brightness brightness = Brightness.light}) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        brightness: brightness,
        seedColor: CampusColors.mint,
        primary: dark ? CampusColors.mint : CampusColors.primary,
        secondary: dark ? const Color(0xFFB9CCC0) : CampusColors.primary,
        surface: dark ? const Color(0xFF202923) : CampusColors.surface,
      ).copyWith(
        onPrimary: dark ? const Color(0xFF163B2B) : CampusColors.surface,
        primaryContainer: dark
            ? const Color(0xFF334A3C)
            : CampusColors.mintSoft,
        onPrimaryContainer: dark ? const Color(0xFFE0EDE2) : CampusColors.ink,
        secondaryContainer: dark ? const Color(0xFF3C5547) : CampusColors.mint,
        onSecondaryContainer: dark ? const Color(0xFFE0EDE2) : CampusColors.ink,
        onSurface: dark ? const Color(0xFFE5EBE4) : CampusColors.ink,
        onSurfaceVariant: dark ? const Color(0xFFB8C4B9) : CampusColors.muted,
        surfaceContainerLowest: dark
            ? const Color(0xFF141B16)
            : CampusColors.surface,
        surfaceContainerLow: dark
            ? const Color(0xFF1C241E)
            : CampusColors.surfaceMuted,
        surfaceContainer: dark
            ? const Color(0xFF252F27)
            : CampusColors.surfaceMuted,
        surfaceContainerHigh: dark
            ? const Color(0xFF2C372E)
            : const Color(0xFFE9EDE7),
        surfaceContainerHighest: dark
            ? const Color(0xFF344036)
            : const Color(0xFFE3E9E1),
        outline: dark ? const Color(0xFF7E9080) : const Color(0xFF859488),
        outlineVariant: dark ? const Color(0xFF3E4B40) : CampusColors.outline,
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
        ? const Color(0xFF171F19)
        : CampusColors.background,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF171F19) : CampusColors.background,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'LibreFranklin',
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ),
      headlineSmall: text.headlineSmall?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
      titleLarge: text.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: text.titleMedium?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: text.titleSmall?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: text.bodyLarge?.copyWith(fontSize: 13, height: 1.4),
      bodyMedium: text.bodyMedium?.copyWith(fontSize: 13, height: 1.4),
      bodySmall: text.bodySmall?.copyWith(fontSize: 11, height: 1.4),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 1,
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
      backgroundColor: dark ? scheme.surface : CampusColors.background,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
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
          fontSize: 11,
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
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
  );
}

class StudentHeading extends StatelessWidget {
  const StudentHeading({
    super.key,
    this.eyebrow = '',
    required this.title,
    required this.subtitle,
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
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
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
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}

/// Underlined tabs remain scrollable with translated labels or enlarged text.
class CampusTabs<T> extends StatelessWidget {
  const CampusTabs({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.keys,
  });
  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onSelected;
  final List<Key>? keys;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < values.length; i++)
              Semantics(
                selected: selected == values[i],
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: selected == values[i]
                            ? theme.colorScheme.primary
                            : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                  child: TextButton(
                    key: keys?[i],
                    onPressed: () => onSelected(values[i]),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(96, 48),
                      foregroundColor: selected == values[i]
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                      shape: const RoundedRectangleBorder(),
                      textStyle: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: selected == values[i]
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    child: Text(labels[i]),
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
  const CampusBrand({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        Icons.verified_user_outlined,
        size: 23,
        color: Theme.of(context).colorScheme.primary,
      ),
      const SizedBox(width: 9),
      Flexible(
        child: Text(
          'CampusSafe',
          style: Theme.of(context).textTheme.titleMedium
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
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .025),
          blurRadius: 10,
          offset: const Offset(0, 3),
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
