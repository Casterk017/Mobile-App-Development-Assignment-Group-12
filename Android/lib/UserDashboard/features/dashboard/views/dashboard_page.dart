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
    this.onReportIncident,
    this.recentReport,
    this.helpContacts = const [],
    this.map,
    this.mapBuilder,
  }) : assert(map == null || mapBuilder == null);
  final String username;
  final VoidCallback? onReportIncident;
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
              const SizedBox(height: 20),
              Container(
                key: const ValueKey('dashboard-welcome-panel'),
                padding: const EdgeInsets.all(22),
                decoration: const BoxDecoration(
                  color: CampusColors.primary,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(24),
                    bottomRight: Radius.circular(24),
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(14),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t('welcome'),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.username,
                            key: const ValueKey('dashboard-user-name'),
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontSize: 25,
                                  height: 1.15,
                                ),
                          ),
                        ),
                        if (MediaQuery.textScalerOf(context).scale(1) <=
                            1.3) ...[
                          const SizedBox(width: 16),
                          const Icon(
                            Icons.verified_user_outlined,
                            size: 40,
                            color: Colors.white,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const ValueKey('report-incident'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: CampusColors.primary,
                        minimumSize: const Size(double.infinity, 52),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      onPressed:
                          widget.onReportIncident ??
                          () => ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(s.t('reportNotConnected'))),
                          ),
                      child: Row(
                        children: [
                          const Icon(Icons.description_outlined, size: 23),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              s.t('reportIncident'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward, size: 20),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const ValueKey('get-help'),
                onPressed: () =>
                    showSafetyHelp(context, contacts: widget.helpContacts),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  alignment: Alignment.centerLeft,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.support_agent_outlined, size: 22),
                    const SizedBox(width: 12),
                    Expanded(child: Text(s.t('getHelp'))),
                    const Icon(Icons.chevron_right, size: 20),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: math.max(
                  190,
                  math.min(230, constraints.maxHeight * .31),
                ),
                child: CampusMapFrame(
                  map: widget.map,
                  mapBuilder: widget.mapBuilder,
                ),
              ),
              const SizedBox(height: 20),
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
