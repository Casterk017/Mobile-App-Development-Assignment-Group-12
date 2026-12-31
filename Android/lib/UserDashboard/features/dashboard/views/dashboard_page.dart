import 'dart:math' as math;

import '../../notifications/widgets/unread_badge.dart';

import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../widgets/campus_map_frame.dart';
import 'safety_help.dart';
import '../../profile/widgets/student_profile_avatar.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.username,
    this.onOpenSettings,
    this.onOpenNotifications,
    this.unreadNotifications = 0,
    this.avatarUrl,
    this.onOpenMap,
    this.recentReport,
    this.helpContacts = const [],
    this.map,
    this.mapBuilder,
  }) : assert(map == null || mapBuilder == null);
  final String username;
  final VoidCallback? onOpenNotifications;
  final int unreadNotifications;
  final String? avatarUrl;
  final Widget? recentReport;
  final List<CampusHelpContact> helpContacts;
  final VoidCallback? onOpenSettings, onOpenMap;
  final Widget? map;
  final WidgetBuilder? mapBuilder;
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final emergencyFill = dark
        ? const Color(0xFF342320)
        : const Color(0xFFFFF1F0);
    final emergencyBorder = dark
        ? const Color(0xFF624039)
        : const Color(0xFFF2CBC7);
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            children: [
              Row(
                children: [
                  const Expanded(child: CampusBrand()),
                  if (widget.onOpenNotifications != null) ...[
                    IconButton.outlined(
                      key: const ValueKey('student-notifications'),
                      onPressed: widget.onOpenNotifications,
                      style: IconButton.styleFrom(
                        side: BorderSide(color: colors.outlineVariant),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      tooltip:
                          '${s.t("notifications")} (${widget.unreadNotifications})',
                      icon: UnreadBadge(
                        count: widget.unreadNotifications,
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  IconButton.outlined(
                    key: const ValueKey('student-settings'),
                    onPressed: widget.onOpenSettings,
                    tooltip: s.t('settings'),
                    style: IconButton.styleFrom(
                      side: BorderSide(color: colors.outlineVariant),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.settings_outlined, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                key: const ValueKey('dashboard-welcome-panel'),
                width: double.infinity,
                child: Row(
                  children: [
                    StudentProfileAvatar(
                      key: const ValueKey('home-avatar'),
                      name: widget.username,
                      url: widget.avatarUrl,
                      radius: 21,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.t('homeWelcomeBack'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.username,
                            key: const ValueKey('dashboard-user-name'),
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 21,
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
              const SizedBox(height: 16),
              CampusPanel(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 6, 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.t('map'),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (widget.onOpenMap != null)
                            IconButton.outlined(
                              key: const ValueKey('open-campus-map'),
                              tooltip: s.t('openCampusMap'),
                              onPressed: widget.onOpenMap,
                              style: IconButton.styleFrom(
                                side: BorderSide(color: colors.outlineVariant),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.open_in_full, size: 18),
                            )
                          else
                            const SizedBox(height: 42),
                        ],
                      ),
                    ),
                    Container(
                      key: const ValueKey('map-report-guide'),
                      margin: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on,
                            color: Color(0xFFE5252A),
                            size: 19,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              s.t('homeMapInstruction'),
                              key: const ValueKey('map-report-instruction'),
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(16),
                      ),
                      child: SizedBox(
                        height: math.max(
                          250,
                          math.min(325, constraints.maxHeight * .44),
                        ),
                        child: CampusMapFrame(
                          map: widget.map,
                          mapBuilder: widget.mapBuilder,
                          showHeading: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: emergencyFill,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: emergencyBorder),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    children: [
                      Positioned(
                        top: 0,
                        left: 0,
                        bottom: 0,
                        child: ColoredBox(
                          color: colors.error,
                          child: const SizedBox(width: 3),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('get-help'),
                        onPressed: () => showSafetyHelp(
                          context,
                          contacts: widget.helpContacts,
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: colors.error,
                          iconColor: colors.error,
                          minimumSize: const Size(48, 60),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 17,
                              backgroundColor: colors.error.withValues(
                                alpha: .12,
                              ),
                              child: Icon(
                                Icons.phone_in_talk_outlined,
                                color: colors.error,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.t('designNeedHelp'),
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: colors.error,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    s.t('homeEmergencyContacts'),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.error,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, size: 20),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.recentReport case final report?) ...[
                const SizedBox(height: 12),
                report,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
