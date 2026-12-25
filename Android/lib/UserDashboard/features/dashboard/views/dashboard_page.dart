import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../widgets/campus_map_frame.dart';
import 'safety_help.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.username,
    this.onOpenSettings,
    this.recentReport,
    this.helpContacts = const [],
    this.map,
    this.mapBuilder,
  }) : assert(map == null || mapBuilder == null);
  final String username;
  final Widget? recentReport;
  final List<CampusHelpContact> helpContacts;
  final VoidCallback? onOpenSettings;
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
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            children: [
              Row(
                children: [
                  const Expanded(child: CampusBrand()),
                  IconButton(
                    key: const ValueKey('student-settings'),
                    onPressed: widget.onOpenSettings,
                    tooltip: s.t('settings'),
                    icon: const Icon(Icons.settings_outlined, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                key: const ValueKey('dashboard-welcome-panel'),
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t('welcome'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.username,
                      key: const ValueKey('dashboard-user-name'),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                key: const ValueKey('map-report-guide'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.primary),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.location_on, color: colors.error, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.t('mapReportHeading'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s.t('mapReportInstruction'),
                            key: const ValueKey('map-report-instruction'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: math.max(
                  260,
                  math.min(340, constraints.maxHeight * .43),
                ),
                child: CampusMapFrame(
                  map: widget.map,
                  mapBuilder: widget.mapBuilder,
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                key: const ValueKey('get-help'),
                onPressed: () =>
                    showSafetyHelp(context, contacts: widget.helpContacts),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: colors.errorContainer,
                  foregroundColor: colors.error,
                  iconColor: colors.error,
                  alignment: Alignment.centerLeft,
                  side: BorderSide(color: colors.error, width: 1.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.emergency_outlined, size: 22),
                    const SizedBox(width: 12),
                    Expanded(child: Text(s.t('designNeedHelp'))),
                    const Icon(Icons.chevron_right, size: 20),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (widget.recentReport case final report?) ...[
                report,
                const SizedBox(height: 20),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
