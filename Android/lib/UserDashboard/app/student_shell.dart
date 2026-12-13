import 'package:flutter/material.dart';

import '../features/community_chat/view_models/community_chat_view_model.dart';
import '../features/community_chat/views/community_chat_page.dart';
import '../features/community_chat/views/community_chat_rooms_page.dart';
import '../features/dashboard/views/dashboard_page.dart';
import '../features/language_settings/views/settings_page.dart';
import '../features/leaderboard/view_models/leaderboard_view_model.dart';
import '../features/leaderboard/views/leaderboard_page.dart';
import '../features/my_reports/view_models/my_reports_view_model.dart';
import '../features/my_reports/views/my_reports_page.dart';
import 'locale_controller.dart';
import 'app_theme.dart';
import 'theme_controller.dart';
import '../features/profile/models/student_profile_ui_model.dart';
import '../features/dashboard/views/safety_help.dart';
import '../features/my_reports/views/report_details_page.dart';
import '../features/my_reports/widgets/report_history_card.dart';

/// Reusable authenticated landing surface. No authentication or service setup.
/// ViewModels and locale controller are host-owned and are never disposed here.
class StudentShell extends StatefulWidget {
  const StudentShell({
    super.key,
    required this.username,
    required this.localeController,
    required this.reportsViewModel,
    required this.chatViewModel,
    required this.leaderboardViewModel,
    this.themeController,
    this.adminChatViewModel,
    this.onReportIncident,
    this.helpContacts = const [],
    this.onSignOut,
    this.onNameChanged,
    this.profile,
    this.onProfileChanged,
    this.map,
    this.mapBuilder,
  }) : assert(map == null || mapBuilder == null);
  final String username;
  final StudentProfileUiModel? profile;
  final Future<void> Function(StudentProfileUiModel)? onProfileChanged;
  final ThemeController? themeController;
  final VoidCallback? onReportIncident;
  final List<CampusHelpContact> helpContacts;
  final LocaleController localeController;
  final MyReportsViewModel reportsViewModel;
  final CommunityChatViewModel chatViewModel;
  final CommunityChatViewModel? adminChatViewModel;
  final LeaderboardViewModel leaderboardViewModel;
  final Future<void> Function()? onSignOut;

  /// Optional host persistence; without it, name edits last for this session.
  final Future<void> Function(String name)? onNameChanged;
  final Widget? map;
  final WidgetBuilder? mapBuilder;
  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  int _index = 0;
  late String _displayName;
  late StudentProfileUiModel _profile;

  @override
  void initState() {
    super.initState();
    _displayName = widget.username;
    _profile =
        widget.profile ??
        StudentProfileUiModel(displayName: widget.username, studentId: '');
  }

  @override
  void didUpdateWidget(covariant StudentShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.username != widget.username) _displayName = widget.username;
    if (oldWidget.profile != widget.profile && widget.profile != null) {
      _profile = widget.profile!;
    }
  }

  Future<void> _changeName(String name) async {
    await widget.onNameChanged?.call(name);
    if (mounted) {
      setState(() {
        _displayName = name;
        _profile = _profile.copyWith(displayName: name);
      });
    }
  }

  Future<void> _changeProfile(StudentProfileUiModel profile) async {
    if (widget.onProfileChanged != null) {
      await widget.onProfileChanged!(profile);
    } else {
      await widget.onNameChanged?.call(profile.displayName);
    }
    if (mounted) {
      setState(() {
        _profile = profile;
        _displayName = profile.displayName;
      });
    }
  }

  void _navigate(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _index = index);
  }

  void _openSettings() {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentSettingsPage(
          username: _displayName,
          localeController: widget.localeController,
          themeController: widget.themeController,
          helpContacts: widget.helpContacts,
          onSignOut: widget.onSignOut,
          onNameChanged: _changeName,
          profile: _profile,
          onProfileChanged: _changeProfile,
        ),
      ),
    );
  }

  Widget _destination(
    int index,
    String key,
    IconData icon,
    String label,
    bool largeText,
  ) {
    final theme = Theme.of(context);
    final selected = _index == index;
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: InkWell(
          key: ValueKey(key),
          onTap: () => _navigate(index),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 10, 2, 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 21, color: color),
                const SizedBox(height: 5),
                if (!largeText || selected)
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                const SizedBox(height: 5),
                Container(
                  width: 26,
                  height: 3,
                  decoration: BoxDecoration(
                    color: selected ? color : Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    return PopScope<Object?>(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _index != 0) _navigate(0);
      },
      child: Scaffold(
        appBar: _index == 0
            ? null
            : AppBar(
                toolbarHeight: 52,
                title: const CampusBrand(),
                actions: [
                  IconButton(
                    key: const ValueKey('student-settings'),
                    tooltip: s.t('settings'),
                    icon: const Icon(Icons.settings_outlined),
                    onPressed: _openSettings,
                  ),
                  const SizedBox(width: 8),
                ],
              ),
        body: SafeArea(
          top: _index == 0,
          child: IndexedStack(
            index: _index,
            children: [
              ListenableBuilder(
                listenable: widget.reportsViewModel,
                builder: (context, _) {
                  final reports =
                      widget.reportsViewModel.studentReports.toList()..sort(
                        (a, b) => (b.latestUpdate?.at ?? b.displayDate)
                            .compareTo(a.latestUpdate?.at ?? a.displayDate),
                      );
                  return DashboardPage(
                    username: _displayName,
                    onOpenSettings: _openSettings,
                    onReportIncident: widget.onReportIncident,
                    helpContacts: widget.helpContacts,
                    recentReport: reports.isEmpty
                        ? null
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.t('referenceLatestReport'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => _navigate(1),
                                    child: Text(
                                      s.t('referenceViewReports'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              CampusPanel(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: ReportHistoryCard(
                                  report: reports.first,
                                  compact: true,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ReportDetailsPage(
                                        report: reports.first,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                    map: widget.map,
                    mapBuilder: widget.mapBuilder,
                  );
                },
              ),
              MyReportsPage(viewModel: widget.reportsViewModel),
              widget.adminChatViewModel == null
                  ? CommunityChatPage(viewModel: widget.chatViewModel)
                  : CommunityChatRoomsPage(
                      studentGroup: widget.chatViewModel,
                      adminGroup: widget.adminChatViewModel!,
                    ),
              LeaderboardPage(viewModel: widget.leaderboardViewModel),
            ],
          ),
        ),
        bottomNavigationBar: Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _destination(
                    0,
                    'nav-home',
                    Icons.home_outlined,
                    s.t('home'),
                    largeText,
                  ),
                  _destination(
                    1,
                    'nav-reports',
                    Icons.description_outlined,
                    s.t('reports'),
                    largeText,
                  ),
                  _destination(
                    2,
                    'nav-chat',
                    Icons.people_outline,
                    s.t('compactCommunity'),
                    largeText,
                  ),
                  _destination(
                    3,
                    'nav-ranking',
                    Icons.bar_chart_outlined,
                    s.t('ranking'),
                    largeText,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
