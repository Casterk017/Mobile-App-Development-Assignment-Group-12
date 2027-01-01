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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const ValueKey('home-gradient-header'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [headerStart, Color(0xFF098B69)]
                  : const [headerStart, Color(0xFF0BA67B)],
            ),
          ),
          child: Row(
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
        ),
        Padding(
          key: const ValueKey('home-profile-section'),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            key: const ValueKey('dashboard-welcome-panel'),
            children: [
              StudentProfileAvatar(
                key: const ValueKey('home-avatar'),
                name: username,
                url: avatarUrl,
                radius: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.t('homeWelcomeBack'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      username,
                      key: const ValueKey('dashboard-user-name'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 18,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _mapCanvas(BuildContext context) {
    final s = CampusStrings.of(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          key: const ValueKey('home-map-canvas'),
          fit: StackFit.expand,
          children: [
            CampusMapFrame(
              map: map,
              mapBuilder: mapBuilder,
              showHeading: false,
            ),
            Positioned(
              top: 12,
              left: 12,
              // Reserve the fullscreen touch target, including at enlarged text sizes.
              right: 72,
              child: Align(
                alignment: Alignment.centerLeft,
                child: IgnorePointer(
                  child: Container(
                    key: const ValueKey('map-report-guide'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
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
                top: 8,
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
                    icon: Icon(
                      Icons.open_in_full,
                      size: 21,
                      color: colors.primary,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _emergency(BuildContext context) {
    final theme = Theme.of(context);
    const urgentRed = Color(0xFFB91C1C);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: OutlinedButton(
        key: const ValueKey('get-help'),
        onPressed: () => showSafetyHelp(context, contacts: helpContacts),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: urgentRed,
          side: const BorderSide(color: urgentRed),
          minimumSize: const Size(double.infinity, 60),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.phone_in_talk_outlined,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                CampusStrings.of(context).t('designNeedHelp'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 16,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, size: 24, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

enum _HomePart { map, header, emergency }

/// The compact brand/profile header leaves the remaining height to the map.
/// Measure the actual header so long names and larger text stay supported.
class _HomeLayoutDelegate extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final width = BoxConstraints.tightFor(width: size.width);
    final header = layoutChild(_HomePart.header, width);
    final emergency = layoutChild(_HomePart.emergency, width);
    final mapTop = header.height + 2;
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
