import '../features/profile/data/student_avatar_gateway.dart';
import '../features/profile/models/student_avatar_photo.dart';

import 'package:flutter/material.dart';

import 'student_preferences.dart';
import '../features/notifications/data/student_activity_gateway.dart';
import '../features/notifications/view_models/student_activity_controller.dart';
import '../features/notifications/views/student_notifications_page.dart';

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
import 'student_bottom_navigation.dart';
import '../features/profile/models/student_profile_ui_model.dart';
import '../features/dashboard/views/safety_help.dart';
import '../features/my_reports/views/report_details_page.dart';
import '../features/dashboard/widgets/home_recent_report_card.dart';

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
    this.onAvatarChanged,
    this.avatarPicker,
    this.map,
    this.mapBuilder,
    this.onOpenMap,
    this.dataConnected = true,
    this.reportsConnected,
    this.rankingConnected,
    this.chatSession,
    this.activityGateway,
    this.activityPreferences,
  }) : assert(map == null || mapBuilder == null);
  final String username;
  final bool dataConnected;
  final bool? reportsConnected;
  final bool? rankingConnected;
  final StudentChatSession? chatSession;
  final StudentActivityGateway? activityGateway;
  final StudentPreferences? activityPreferences;
  final StudentProfileUiModel? profile;
  final Future<void> Function(StudentProfileUiModel)? onProfileChanged;
  final Future<String?> Function(StudentAvatarPhoto?)? onAvatarChanged;
  final StudentAvatarPicker? avatarPicker;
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
  final ValueChanged<BuildContext>? onOpenMap;
  @override
  State<StudentShell> createState() => StudentShellState();
}

class StudentShellState extends State<StudentShell> {
  void showMyReports() {
    if (mounted) _navigate(1);
  }

  StudentActivityController? _activity;
  int _index = 0;
  late String _displayName;
  late StudentProfileUiModel _profile;

  @override
  void initState() {
    super.initState();
    _displayName = widget.username;
    final gateway = widget.activityGateway;
    final preferences = widget.activityPreferences;
    if (gateway != null && preferences != null) {
      _activity = StudentActivityController(
        studentId: widget.reportsViewModel.currentStudentId,
        reports: widget.reportsViewModel,
        gateway: gateway,
        read: preferences.readString,
        write: preferences.writeString,
      )..addListener(_activityChanged);
    }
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

  void _activityChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _activity?.removeListener(_activityChanged);
    _activity?.dispose();
    super.dispose();
  }

  void _openNotifications() {
    final activity = _activity;
    if (activity == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentNotificationsPage(activity: activity),
      ),
    );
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
          onAvatarChanged: widget.onAvatarChanged == null
              ? null
              : _changeAvatar,
          avatarPicker: widget.avatarPicker,
        ),
      ),
    );
  }

  Future<String?> _changeAvatar(StudentAvatarPhoto? photo) async {
    final url = await widget.onAvatarChanged!(photo);
    if (!mounted) throw StateError('Profile page closed.');
    setState(
      () => _profile = _profile.copyWith(
        avatarUrl: url,
        clearAvatar: url == null,
      ),
    );
    return url;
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
                    avatarUrl: _profile.avatarUrl,
                    onOpenSettings: _openSettings,
                    onOpenNotifications: _activity == null
                        ? null
                        : _openNotifications,
                    unreadNotifications: _activity?.unreadNotifications ?? 0,
                    onOpenMap: widget.onOpenMap == null
                        ? null
                        : () => widget.onOpenMap!(context),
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
                                  HomeRecentReportCard(
                                    report: reports.first,
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ReportDetailsPage(
                                          report: reports.first,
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
                      activity: _activity,
                      active: _index == 2,
                    ),
              (widget.rankingConnected ?? widget.dataConnected)
                  ? LeaderboardPage(viewModel: widget.leaderboardViewModel)
                  : pending(),
            ],
          ),
        ),
        bottomNavigationBar: StudentBottomNavigation(
          selectedIndex: _index,
          unreadChats: _activity?.unreadChats ?? 0,
          onSelected: _navigate,
          labels: [
            s.t('home'),
            s.t('compactReports'),
            s.t('chat'),
            s.t('ranking'),
          ],
        ),
      ),
    );
  }
}
