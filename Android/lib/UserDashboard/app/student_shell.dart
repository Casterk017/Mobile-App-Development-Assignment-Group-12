import 'dart:async';

import 'student_offline.dart';
import '../features/profile/data/student_avatar_gateway.dart';
import '../features/profile/models/student_avatar_photo.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'student_preferences.dart';
import '../features/notifications/data/local_notification_service.dart';
import '../features/notifications/data/student_activity_gateway.dart';
import '../features/notifications/models/student_popup_event.dart';
import '../features/notifications/view_models/student_activity_controller.dart';
import '../features/notifications/views/student_notifications_page.dart';
import '../features/notifications/widgets/student_notification_banner.dart';
import '../features/my_reports/views/report_details_page.dart';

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
import 'theme_controller.dart';
import 'student_bottom_navigation.dart';
import '../features/profile/models/student_profile_ui_model.dart';
import '../features/dashboard/views/safety_help.dart';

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
    this.systemNotifier,
    this.popupDuration = const Duration(milliseconds: 4500),
    this.outbox,
  }) : assert(map == null || mapBuilder == null);
  final StudentOutboxController? outbox;
  final String username;
  final bool dataConnected;
  final bool? reportsConnected;
  final bool? rankingConnected;
  final StudentChatSession? chatSession;
  final StudentActivityGateway? activityGateway;
  final StudentPreferences? activityPreferences;
  final StudentSystemNotifier? systemNotifier;
  final Duration popupDuration;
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
  StreamSubscription<StudentPopupEvent>? _popupSubscription;
  StudentPopupEvent? _activePopup;
  Timer? _popupTimer;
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
      _popupSubscription = _activity!.popups.listen(_handlePopupEvent);
      if (widget.systemNotifier != null) {
        unawaited(widget.systemNotifier!.ensurePermission());
      }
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

  void _handlePopupEvent(StudentPopupEvent event) {
    if (!mounted) return;
    _popupTimer?.cancel();
    setState(() => _activePopup = event);
    _popupTimer = Timer(widget.popupDuration, () {
      if (mounted && _activePopup?.id == event.id) {
        setState(() => _activePopup = null);
      }
    });

    final notifier = widget.systemNotifier;
    if (notifier != null) {
      final formatted = formatStudentPopup(event, CampusStrings.of(context));
      unawaited(
        notifier.show(
          id: event.id.hashCode & 0x7fffffff,
          title: formatted.title,
          body: formatted.body,
          payload: event.id,
        ),
      );
    }
  }

  void _dismissPopup() {
    _popupTimer?.cancel();
    if (mounted && _activePopup != null) {
      setState(() => _activePopup = null);
    }
  }

  void _openPopupTarget(StudentPopupEvent event) {
    _dismissPopup();
    if (event.kind == StudentPopupKind.reportUpdate &&
        event.reportNotice != null) {
      final notice = event.reportNotice!;
      _activity?.markNotificationsRead([notice]);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReportDetailsPage(report: notice.report),
        ),
      );
      return;
    }
    if (event.kind == StudentPopupKind.chatMessage) {
      _navigate(2);
    }
  }

  @override
  void dispose() {
    _popupTimer?.cancel();
    unawaited(_popupSubscription?.cancel());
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
        body: Stack(
          children: [
            AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.light,
                statusBarBrightness: Brightness.dark,
              ),
              child: ColoredBox(
                color: DashboardPage.headerStart,
                child: SafeArea(
                  top: true,
                  bottom: false,
                  child: IndexedStack(
                    index: _index,
                    children: [
                      DashboardPage(
                        username: _displayName,
                        avatarUrl: _profile.avatarUrl,
                        onOpenSettings: _openSettings,
                        onOpenNotifications: _activity == null
                            ? null
                            : _openNotifications,
                        unreadNotifications:
                            _activity?.unreadNotifications ?? 0,
                        onOpenMap: widget.onOpenMap == null
                            ? null
                            : () => widget.onOpenMap!(context),
                        helpContacts: widget.helpContacts,
                        map: widget.map,
                        mapBuilder: widget.mapBuilder,
                      ),
                      (widget.reportsConnected ?? widget.dataConnected)
                          ? MyReportsPage(
                              viewModel: widget.reportsViewModel,
                              outbox: widget.outbox,
                            )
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
                          ? LeaderboardPage(
                              viewModel: widget.leaderboardViewModel,
                            )
                          : pending(),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                transitionBuilder: (child, animation) => SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeOut),
                  ),
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: _activePopup == null
                    ? const SizedBox.shrink()
                    : StudentNotificationBanner(
                        key: ValueKey(_activePopup!.id),
                        event: _activePopup!,
                        onTap: () => _openPopupTarget(_activePopup!),
                        onDismiss: _dismissPopup,
                      ),
              ),
            ),
          ],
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
