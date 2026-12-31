import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../notifications/widgets/unread_badge.dart';
import '../../profile/widgets/student_profile_avatar.dart';
import '../widgets/campus_map_frame.dart';
import 'safety_help.dart';

/// Map-first Home. Services and reporting remain owned by the injected map.
class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.username,
    this.onOpenSettings,
    this.onOpenNotifications,
    this.unreadNotifications = 0,
    this.avatarUrl,
    this.onOpenMap,
    this.helpContacts = const [],
    this.map,
    this.mapBuilder,
  }) : assert(map == null || mapBuilder == null);

  final String username;
  final VoidCallback? onOpenNotifications;
  final int unreadNotifications;
  final String? avatarUrl;
  final List<CampusHelpContact> helpContacts;
  final VoidCallback? onOpenSettings, onOpenMap;
  final Widget? map;
  final WidgetBuilder? mapBuilder;

  static const headerStart = Color(0xFF07513F);

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final scroll =
            constraints.maxHeight < 560 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3;
        final content = CustomMultiChildLayout(
          delegate: _HomeLayoutDelegate(),
          children: [
            LayoutId(id: _HomePart.map, child: _mapCanvas(context)),
            LayoutId(id: _HomePart.header, child: _header(context)),
            LayoutId(id: _HomePart.emergency, child: _emergency(context)),
          ],
        );
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: scroll
                ? SingleChildScrollView(
                    key: const ValueKey('home-accessible-scroll'),
                    child: SizedBox(
                      height: math.max(
                        700,
                        constraints.maxHeight * .65 +
                            340 * MediaQuery.textScalerOf(context).scale(1),
                      ),
                      child: content,
                    ),
                  )
                : content,
          ),
        );
      },
    ),
  );

  Widget _header(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final buttonStyle = IconButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: Colors.white.withValues(alpha: .06),
      side: BorderSide(color: Colors.white.withValues(alpha: .35)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      minimumSize: const Size(44, 44),
    );
    return Container(
      key: const ValueKey('home-gradient-header'),
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [headerStart, Color(0xFF098B69)]
              : const [headerStart, Color(0xFF0BA67B)],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
        child: Column(
          children: [
            Row(
              key: const ValueKey('home-brand-row'),
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          color: Colors.white,
                          size: 30,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'CampusSafe',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (onOpenNotifications != null) ...[
                  IconButton.outlined(
                    key: const ValueKey('student-notifications'),
                    onPressed: onOpenNotifications,
                    style: buttonStyle,
                    tooltip: '${s.t("notifications")} ($unreadNotifications)',
                    icon: UnreadBadge(
                      count: unreadNotifications,
                      child: const Icon(
                        Icons.notifications_none_rounded,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                IconButton.outlined(
                  key: const ValueKey('student-settings'),
                  onPressed: onOpenSettings,
                  tooltip: s.t('settings'),
                  style: buttonStyle,
                  icon: const Icon(Icons.settings_outlined, size: 24),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              key: const ValueKey('dashboard-welcome-panel'),
              children: [
                Theme(
                  data: theme.copyWith(
                    colorScheme: theme.colorScheme.copyWith(
                      primaryContainer: Colors.white.withValues(alpha: .22),
                      onPrimaryContainer: Colors.white,
                      outlineVariant: Colors.white.withValues(alpha: .12),
                    ),
                  ),
                  child: StudentProfileAvatar(
                    key: const ValueKey('home-avatar'),
                    name: username,
                    url: avatarUrl,
                    radius: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.t('homeWelcomeBack'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: .92),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        username,
                        key: const ValueKey('dashboard-user-name'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontSize: 22,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapCanvas(BuildContext context) {
    final s = CampusStrings.of(context);
    final colors = Theme.of(context).colorScheme;
    return Stack(
      key: const ValueKey('home-map-canvas'),
      fit: StackFit.expand,
      children: [
        CampusMapFrame(map: map, mapBuilder: mapBuilder, showHeading: false),
        Positioned(
          top: 38,
          left: 12,
          // Reserve the fullscreen touch target, including at enlarged text sizes.
          right: 72,
          child: Align(
            alignment: Alignment.centerLeft,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey('map-report-guide'),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: .96),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .10),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_on,
                      color: Color(0xFFE5252A),
                      size: 18,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        s.t('homeMapInstruction'),
                        key: const ValueKey('map-report-instruction'),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontSize: 11,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (onOpenMap != null)
          Positioned(
            top: 34,
            right: 10,
            child: Material(
              color: colors.surface,
              elevation: 1,
              borderRadius: BorderRadius.circular(12),
              child: IconButton(
                key: const ValueKey('open-campus-map'),
                tooltip: s.t('openCampusMap'),
                style: IconButton.styleFrom(side: BorderSide.none),
                onPressed: onOpenMap,
                icon: Icon(Icons.open_in_full, size: 21, color: colors.primary),
              ),
            ),
          ),
      ],
    );
  }

  Widget _emergency(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        children: [
          TextButton(
            key: const ValueKey('get-help'),
            onPressed: () => showSafetyHelp(context, contacts: helpContacts),
            style: TextButton.styleFrom(
              foregroundColor: colors.error,
              minimumSize: const Size(double.infinity, 72),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.phone_in_talk_outlined,
                    size: 24,
                    color: colors.error,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    CampusStrings.of(context).t('designNeedHelp'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                      color: colors.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 24),
              ],
            ),
          ),
          Divider(height: 1, color: colors.outlineVariant),
        ],
      ),
    );
  }
}

enum _HomePart { map, header, emergency }

/// Paint the map first, extending 26px behind the header's rounded corners.
/// Measure the actual header so long names and larger text stay supported.
class _HomeLayoutDelegate extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final width = BoxConstraints.tightFor(width: size.width);
    final header = layoutChild(_HomePart.header, width);
    final emergency = layoutChild(_HomePart.emergency, width);
    final mapTop = math.max(0.0, header.height - 26);
    layoutChild(
      _HomePart.map,
      BoxConstraints.tight(
        Size(
          size.width,
          math.max(0.0, size.height - emergency.height - mapTop),
        ),
      ),
    );
    positionChild(_HomePart.map, Offset(0, mapTop));
    positionChild(_HomePart.header, Offset.zero);
    positionChild(
      _HomePart.emergency,
      Offset(0, size.height - emergency.height),
    );
  }

  @override
  bool shouldRelayout(_HomeLayoutDelegate oldDelegate) => false;
}
