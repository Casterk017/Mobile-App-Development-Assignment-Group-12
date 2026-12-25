import 'package:flutter/material.dart';

import '../features/community_chat/view_models/community_chat_view_model.dart';
import '../features/community_chat/view_models/student_chat_session.dart';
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
    this.helpContacts = const [],
    this.onSignOut,
    this.onNameChanged,
    this.profile,
    this.onProfileChanged,
    this.map,
    this.mapBuilder,
    this.dataConnected = true,
    this.reportsConnected,
    this.rankingConnected,
    this.chatSession,
  }) : assert(map == null || mapBuilder == null);
  final String username;
  final bool dataConnected;
  final bool? reportsConnected;
  final bool? rankingConnected;
  final StudentChatSession? chatSession;
  final StudentProfileUiModel? profile;
  final Future<void> Function(StudentProfileUiModel)? onProfileChanged;
  final ThemeController? themeController;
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
  State<StudentShell> createState() => StudentShellState();
}

class StudentShellState extends State<StudentShell> {
  void showMyReports() {
    if (mounted) _navigate(1);
  }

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
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 17,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? theme.colorScheme.primaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: color),
                ),
                const SizedBox(height: 4),
                if (!largeText || selected)
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: color,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
    Widget pending() => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(s.t('authFeaturePending'), textAlign: TextAlign.center),
      ),
    );
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    return PopScope<Object?>(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _index != 0) _navigate(0);
      },
      child: Scaffold(
        body: SafeArea(
          top: true,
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
                  final vm = widget.reportsViewModel;
                  final Widget? reportState = vm.loading && !vm.hasData
                      ? StudentStatePanel(
                          icon: Icons.description_outlined,
                          title: s.t('loadReports'),
                          message: '',
                          loading: true,
                        )
                      : vm.hasError && !vm.hasData
                      ? StudentStatePanel(
                          icon: Icons.cloud_off_outlined,
                          title: s.t('loadError'),
                          message: s.t('tryAgain'),
                          action: s.t('retry'),
                          onAction: vm.refresh,
                        )
                      : null;
                  return DashboardPage(
                    username: _displayName,
                    onOpenSettings: _openSettings,
                    helpContacts: widget.helpContacts,
                    recentReport:
                        reportState ??
                        (reports.isEmpty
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
                              )),
                    map: widget.map,
                    mapBuilder: widget.mapBuilder,
                  );
                },
              ),
              (widget.reportsConnected ?? widget.dataConnected)
                  ? MyReportsPage(viewModel: widget.reportsViewModel)
                  : pending(),
              !widget.dataConnected && widget.chatSession == null
                  ? pending()
                  : widget.adminChatViewModel == null
                  ? CommunityChatPage(viewModel: widget.chatViewModel)
                  : CommunityChatRoomsPage(
                      studentGroup: widget.chatViewModel,
                      adminGroup: widget.adminChatViewModel!,
                      session: widget.chatSession,
                      active: _index == 2,
                    ),
              (widget.rankingConnected ?? widget.dataConnected)
                  ? LeaderboardPage(viewModel: widget.leaderboardViewModel)
                  : pending(),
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
                    s.t('compactReports'),
                    largeText,
                  ),
                  _destination(
                    2,
                    'nav-chat',
                    Icons.chat_bubble_outline,
                    s.t('chat'),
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
