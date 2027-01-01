import 'features/community_chat/data/queued_student_chat_gateway.dart';
import 'features/community_chat/data/student_chat_outbox.dart';
import 'features/community_chat/data/student_chat_outbox_store.dart';
import 'features/community_chat/data/supabase_chat_outbox_transport.dart';

// Keep the team's established module entry filename.
// ignore_for_file: file_names

import 'dart:async';

import 'app/student_read_status.dart';
import 'app/student_offline.dart';

import 'features/notifications/data/local_notification_service.dart';
import 'features/notifications/data/student_activity_gateway.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'features/profile/data/student_profile_gateway.dart';
import 'features/profile/data/student_avatar_gateway.dart';
import 'features/profile/models/student_avatar_photo.dart';
import 'features/dashboard/widgets/campus_map_launcher.dart';
import 'features/dashboard/view_models/home_location_controller.dart';
import '../Map/features/campus_map/presentation/campus_map_preview.dart';
import '../Map/features/campus_map/campus_map_entry.dart';
import '../Map/features/campus_map/navigation/map_external_bridges.dart';
import 'features/report_submission/data/student_report_submission_gateway.dart';
import 'features/report_submission/models/report_draft.dart';
import 'features/report_submission/data/report_device_evidence.dart';
import 'features/report_submission/view_models/report_submission_view_model.dart';
import 'features/report_submission/views/report_submission_page.dart';
import 'features/report_submission/widgets/report_location_photo.dart';
import 'features/report_submission/views/report_submission_sheet.dart';
import '../Map/features/campus_map/presentation/pin_details_sheet.dart';
import 'features/my_reports/views/my_reports_page.dart';
import 'features/my_reports/data/student_attachment_gateway.dart';
import 'app/student_recovery.dart';
import 'features/sign_in/views/password_recovery_pages.dart';
import 'features/dashboard/views/safety_help.dart';
import 'features/dashboard/data/campus_contacts.dart';
import 'app/app_theme.dart';
import 'app/student_auth.dart';
import 'features/community_chat/data/student_chat_gateway.dart';
import 'features/community_chat/view_models/student_chat_session.dart';
import 'features/my_reports/data/student_reports_gateway.dart';
import 'features/leaderboard/data/student_leaderboard_gateway.dart';
import 'features/leaderboard/data/student_leaderboard_cache.dart';
import 'features/sign_in/views/sign_up_page.dart';
import 'app/locale_controller.dart';
import 'app/student_shell.dart';
import 'app/theme_controller.dart';
import 'app/student_preferences.dart';
import 'features/sign_in/views/sign_in_page.dart';
import 'features/profile/models/student_profile_ui_model.dart';
import 'features/leaderboard/models/leaderboard_entry_ui_model.dart';
import 'features/community_chat/mock/mock_messages.dart';
import 'features/community_chat/view_models/community_chat_view_model.dart';
import 'features/leaderboard/mock/mock_rankings.dart';
import 'features/leaderboard/view_models/leaderboard_view_model.dart';
import 'features/my_reports/mock/mock_reports.dart';
import 'features/my_reports/view_models/my_reports_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Libre Franklin',
    ], await rootBundle.loadString('assets/fonts/libre_franklin/OFL.txt'));
  });
  StudentPreferences? preferences;
  var initial = const StudentPreferenceSnapshot();
  try {
    preferences = StudentPreferences.device(studentId: demoStudentId);
    initial = await preferences.load();
  } catch (_) {
    // Preference storage is optional; failure must not prevent app startup.
    debugPrint('CampusSafe preferences could not be restored.');
  }
  final offlineServices =
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)
      ? StudentOfflineServices.device()
      : null;
  final offlineCache = offlineServices?.cache;
  final systemNotifier =
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)
      ? LocalNotificationService()
      : null;
  if (systemNotifier != null) {
    unawaited(systemNotifier.initialize());
  }
  StudentAuthGateway? auth;
  try {
    auth = await connectStudentAuth(cache: offlineCache);
  } catch (_) {
    debugPrint('CampusSafe sign-in could not be initialized.');
  }
  runApp(
    MyApp(
      preferences: preferences,
      offlineServices: offlineServices,
      initialPreferences: initial,
      auth: auth,
      reportsGateway: SupabaseStudentReportsGateway(cache: offlineCache),
      leaderboardGateway: SupabaseStudentLeaderboardGateway(
        cache: offlineCache,
        savedLeaderboard: offlineServices == null
            ? null
            : StudentLeaderboardCache.device(),
      ),
      chatGateway: offlineServices == null
          ? SupabaseStudentChatGateway(cache: offlineCache)
          : QueuedStudentChatGateway(
              delegate: SupabaseStudentChatGateway(cache: offlineCache),
              outbox: StudentChatOutbox(
                store: StudentChatOutboxStore(),
                transport: SupabaseChatOutboxTransport(),
                currentUserId: offlineServices.currentUserId,
                onlineProbe: offlineServices.sync.onlineProbe!,
                foreground: () =>
                    WidgetsBinding.instance.lifecycleState == null ||
                    WidgetsBinding.instance.lifecycleState ==
                        AppLifecycleState.resumed,
              ),
            ),
      activityGateway: SupabaseStudentActivityGateway(),
      systemNotifier: systemNotifier,
      profileGateway: SupabaseStudentProfileGateway(cache: offlineCache),
      avatarGateway: SupabaseStudentAvatarGateway(cache: offlineCache),
      avatarPicker: DeviceStudentAvatarPicker(),
      recoveryGateway: auth == null ? null : SupabaseStudentRecoveryGateway(),
      campusMapOpener: CampusMapEntry.openMap,
      homeLocation: HomeLocationController.device(),
      helpContacts: officialCampusContacts(),
      submissionGateway: SupabaseStudentReportSubmissionGateway(
        offlineServices: offlineServices,
      ),
      attachmentGateway: SupabaseStudentAttachmentGateway(),
      reportMediaPicker: DeviceReportMediaPicker(),
      reportLocationSource: DeviceReportLocationSource(),
      connectionUnavailable: auth == null,
    ),
  );
}

/// Composition root: authentication and the explicitly separate UI preview.
class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.preferences,
    this.offlineServices,
    this.auth,
    this.reportsGateway,
    this.leaderboardGateway,
    this.chatGateway,
    this.activityGateway,
    this.systemNotifier,
    this.profileGateway,
    this.avatarGateway,
    this.avatarPicker,
    this.accountPreferences,
    this.campusMapOpener,
    this.homeLocation,
    this.submissionGateway,
    this.reportMediaPicker,
    this.attachmentGateway,
    this.recoveryGateway,
    this.helpContacts = const [],
    this.reportLocationSource,
    this.enablePreview = false,
    this.connectionUnavailable = false,
    this.initialPreferences = const StudentPreferenceSnapshot(),
  });
  final HomeLocationController? homeLocation;
  final StudentOfflineServices? offlineServices;
  final StudentPreferences? preferences;
  final StudentAuthGateway? auth;
  final StudentReportsGateway? reportsGateway;
  final StudentLeaderboardGateway? leaderboardGateway;
  final StudentChatGateway? chatGateway;
  final StudentActivityGateway? activityGateway;
  final StudentSystemNotifier? systemNotifier;
  final StudentProfileGateway? profileGateway;
  final StudentAvatarGateway? avatarGateway;
  final StudentAvatarPicker? avatarPicker;
  final StudentReportSubmissionGateway? submissionGateway;
  final ReportMediaPicker? reportMediaPicker;
  final StudentAttachmentGateway? attachmentGateway;
  final StudentRecoveryGateway? recoveryGateway;
  final List<CampusHelpContact> helpContacts;
  final ReportLocationSource? reportLocationSource;
  final void Function(BuildContext context)? campusMapOpener;
  final StudentPreferences Function(String studentId)? accountPreferences;

  /// Explicit opt-in for isolated design tests; disabled in the running app.
  final bool enablePreview;
  final bool connectionUnavailable;
  final StudentPreferenceSnapshot initialPreferences;
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final LocaleController _locale;
  late final ThemeController _appearance;
  late String _displayName;
  late StudentProfileUiModel _profile;
  final _navigator = GlobalKey<NavigatorState>();
  bool _previewing = false;
  int _profileRevision = 0;
  int? _avatarOperation;
  StudentAuthController? _auth;
  StudentRecoveryController? _recovery;
  _AccountUi? _accountUi;
  _AccountUi? _reportRouteAccount;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _displayName =
        widget.initialPreferences.profile?.displayName ??
        widget.initialPreferences.displayName ??
        'Edmund Chai En Yun';
    _profile =
        widget.initialPreferences.profile ??
        StudentProfileUiModel(
          displayName: _displayName,
          studentId: widget.preferences?.studentId ?? demoStudentId,
        );
    _locale = LocaleController(
      initialLocale: widget.initialPreferences.locale,
      savePreference: widget.preferences?.saveLocale,
    );
    _appearance = ThemeController(
      initialMode: widget.initialPreferences.themeMode,
      savePreference: widget.preferences?.saveTheme,
    );
    if (widget.recoveryGateway case final gateway?) {
      _recovery = StudentRecoveryController(gateway)
        ..addListener(_recoveryChanged);
      unawaited(_recovery!.restore());
    }
    if (widget.auth case final gateway?) {
      _auth = StudentAuthController(gateway)..addListener(_authChanged);
      unawaited(_auth!.restore());
    }
  }

  void _recoveryChanged() {
    if (!mounted) return;
    if (_auth != null) {
      _authChanged();
    } else {
      setState(() {});
    }
    if (_recovery?.restoring == true ||
        _recovery?.required == true ||
        _recovery?.completed == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _navigator.currentState?.popUntil((route) => route.isFirst);
        }
      });
    }
  }

  void _openForgotPassword() {
    final gateway = widget.recoveryGateway;
    if (gateway == null) return;
    _navigator.currentState?.push<void>(
      MaterialPageRoute(
        builder: (_) => ForgotPasswordPage(send: gateway.requestEmail),
      ),
    );
  }

  void _authChanged() {
    if (!mounted) return;
    final account =
        (_recovery?.restoring == true ||
            _recovery?.required == true ||
            _recovery?.busy == true ||
            _recovery?.completed == true ||
            _recovery?.failed == true)
        ? null
        : _auth!.profile;
    if (account?.id != _accountUi?.id) {
      final previousId = _accountUi?.id;
      if (previousId != null &&
          _auth!.profile?.id != previousId &&
          widget.leaderboardGateway is StudentLeaderboardCacheLifecycle) {
        unawaited(
          (widget.leaderboardGateway as StudentLeaderboardCacheLifecycle)
              .clearCached(previousId)
              .catchError((Object _) {}),
        );
      }
      if (previousId != null &&
          _auth!.profile?.id != previousId &&
          widget.chatGateway is QueuedStudentChatGateway) {
        unawaited(
          (widget.chatGateway as QueuedStudentChatGateway).outbox
              .clear(previousId)
              .catchError((Object _) {}),
        );
      }
      ++_profileRevision;
      _avatarOperation = null;
      _accountUi?.dispose();
      _accountUi = account == null
          ? null
          : _AccountUi(
              account.id,
              account.publicAlias,
              reportsGateway: widget.reportsGateway,
              offlineServices: widget.offlineServices,
              leaderboardGateway: widget.leaderboardGateway,
              chatGateway: widget.chatGateway,
            );
      if (_accountUi case final ui?) {
        unawaited(ui.reports.refresh());
        unawaited(ui.leaderboard.refresh());
        ui.startReportUpdates(widget.reportsGateway);
        if (ui.chatSession case final session?) {
          final lifecycle = WidgetsBinding.instance.lifecycleState;
          if (lifecycle == AppLifecycleState.paused ||
              lifecycle == AppLifecycleState.hidden ||
              lifecycle == AppLifecycleState.detached) {
            session.pauseLive();
          }
          unawaited(session.community.refresh());
        }
      }
      _previewing = false;
      _profile = account == null
          ? widget.initialPreferences.profile ??
                StudentProfileUiModel(
                  displayName:
                      widget.initialPreferences.displayName ??
                      'Edmund Chai En Yun',
                  studentId: widget.preferences?.studentId ?? demoStudentId,
                )
          : StudentProfileUiModel(
              displayName: account.displayName,
              studentId: account.id,
              email: account.email,
              avatarUrl: _restoredAvatar(account.id, account.avatarUrl),
            );
      _displayName = _profile.displayName;
      if (account != null) unawaited(_restoreAccountPreferences(account.id));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _navigator.currentState?.popUntil((route) => route.isFirst);
        }
      });
    }
    setState(() {});
  }

  String? _restoredAvatar(String id, String? remoteUrl) {
    final gateway = widget.auth;
    if (gateway is StudentProfileCacheState) {
      final saved = (gateway as StudentProfileCacheState).cachedProfileFor(id);
      if (saved?.isFromCache == true && saved!.data.avatarLocalPath != null) {
        return Uri.file(saved.data.avatarLocalPath!).toString();
      }
    }
    return remoteUrl;
  }

  StudentPreferences _preferencesFor(String id) =>
      widget.accountPreferences?.call(id) ??
      StudentPreferences.device(studentId: id);

  Future<void> _restoreAccountPreferences(String id) async {
    final account = _accountUi;
    final revision = _profileRevision;
    try {
      final saved = await _preferencesFor(id).load();
      if (!mounted ||
          _accountUi != account ||
          _profileRevision != revision ||
          saved.profile == null) {
        return;
      }
      setState(() {
        final local = saved.profile!;
        _profile = StudentProfileUiModel(
          displayName: _profile.displayName,
          studentId: id,
          email: _profile.email,
          avatarUrl: _profile.avatarUrl,
          phone: local.phone,
          programme: local.programme,
        );
        _displayName = _profile.displayName;
      });
    } catch (_) {
      // Optional local profile preferences must not prevent authentication.
    }
  }

  void _openSignup() {
    _navigator.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => SignUpPage(onRegister: _auth!.register),
      ),
    );
  }

  Future<void> _saveName(String name) =>
      _saveProfile(_profile.copyWith(displayName: name));
  Future<void> _saveProfile(StudentProfileUiModel profile) async {
    final account = _accountUi;
    if (profile.studentId != _profile.studentId) {
      throw StateError('Profile identity changed.');
    }
    if (_avatarOperation != null) throw StateError('Photo update in progress.');
    final revision = ++_profileRevision;
    bool active() =>
        mounted && _accountUi == account && _profileRevision == revision;
    var saved = profile.copyWith(
      avatarUrl: _profile.avatarUrl,
      clearAvatar: _profile.avatarUrl == null,
    );
    if (account != null) {
      final gateway = widget.profileGateway;
      if (gateway == null) {
        throw const StudentProfileSaveProblem('profileConnectionRequired');
      }
      if (profile.displayName != _profile.displayName) {
        final record = await gateway.saveName(account.id, profile.displayName);
        if (!active()) throw StateError('Profile session ended.');
        if (record.id != account.id || record.email != _profile.email) {
          throw StateError('Unexpected profile identity.');
        }
        saved = saved.copyWith(displayName: record.displayName);
        // The confirmed account name stays authoritative even if local storage fails.
        setState(() {
          _profile = _profile.copyWith(displayName: record.displayName);
          _displayName = record.displayName;
        });
      }
      if (!active()) throw StateError('Profile session ended.');
      try {
        await _preferencesFor(account.id).saveProfile(saved);
      } catch (_) {
        throw const StudentProfileSaveProblem('profileDeviceSaveError');
      }
    } else {
      await widget.preferences?.saveProfile(saved);
    }
    if (!active()) throw StateError('Profile session ended.');
    setState(() {
      _profile = saved;
      _displayName = saved.displayName;
    });
  }

  Future<String?> Function(StudentAvatarPhoto?)? _avatarCallbackFor(
    _AccountUi? account,
  ) {
    if (account == null || widget.avatarGateway == null) return null;
    return (photo) {
      if (_accountUi != account) throw StateError('Avatar account changed.');
      return _saveAvatar(photo);
    };
  }

  Future<String?> _saveAvatar(StudentAvatarPhoto? photo) async {
    final account = _accountUi;
    final gateway = widget.avatarGateway;
    if (account == null || gateway == null || _avatarOperation != null) {
      throw const StudentAvatarProblem('avatarConnectionRequired');
    }
    final revision = ++_profileRevision;
    _avatarOperation = revision;
    bool active() =>
        mounted && _accountUi == account && _profileRevision == revision;
    try {
      final record = photo == null
          ? await gateway.remove(account.id)
          : await gateway.upload(account.id, photo);
      if (!active()) throw StateError('Avatar session ended.');
      if (record.id != account.id || record.email != _profile.email) {
        throw StateError('Unexpected avatar account.');
      }
      final url = record.avatarUrl;
      final uri = Uri.tryParse(url ?? '');
      if (photo != null &&
          (uri == null ||
              !uri.hasAuthority ||
              (uri.scheme != 'https' && uri.scheme != 'http'))) {
        throw const StudentAvatarProblem('avatarSaveError');
      }
      if (photo == null && url != null)
        throw const StudentAvatarProblem('avatarSaveError');
      setState(
        () => _profile = _profile.copyWith(
          avatarUrl: url,
          clearAvatar: url == null,
        ),
      );
      return url;
    } finally {
      if (_avatarOperation == revision) _avatarOperation = null;
    }
  }

  Future<void> _signOut() async {
    final account = _accountUi;
    final outbox = account?.outbox;
    final chatQueue = widget.chatGateway is QueuedStudentChatGateway
        ? (widget.chatGateway as QueuedStudentChatGateway).outbox
        : null;
    if (outbox != null) {
      if ((chatQueue?.busy ?? false) ||
          outbox.busy ||
          outbox.services.sync.isFlushing(account!.id)) {
        final context = _navigator.currentContext;
        if (context != null)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(CampusStrings.of(context).t('offlineWaitForSync')),
            ),
          );
        return;
      }
      outbox.pause();
      chatQueue?.pause();
      try {
        await outbox.reload();
        await chatQueue?.reload();
        if (!mounted || _accountUi != account) return;
        if (outbox.hasError || (chatQueue?.storageError ?? false)) {
          outbox.resume();
          chatQueue?.resume();
          throw StateError('Outbox could not be checked.');
        }
        final queuedChatCount = chatQueue?.pendingCount ?? 0;
        if (outbox.drafts.isNotEmpty || queuedChatCount > 0) {
          final context = _navigator.currentContext!;
          final s = CampusStrings.of(context);
          final discard = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(
                s.t(
                  queuedChatCount > 0
                      ? 'chatQueueSignOutTitle'
                      : 'offlineSignOutTitle',
                ),
              ),
              content: Text(
                [
                  if (outbox.drafts.isNotEmpty)
                    '${outbox.drafts.length} ${s.t('offlineSignOutBody')}',
                  if (queuedChatCount > 0)
                    '$queuedChatCount ${s.t('chatQueueSignOutBody')}',
                ].join('\n\n'),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(s.t('cancel')),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(s.t('signOut')),
                ),
              ],
            ),
          );
          if (discard != true) {
            outbox.resume();
            chatQueue?.resume();
            return;
          }
        }
        if (!mounted || _accountUi != account) return;
        await _auth!.signOut();
      } catch (_) {
        if (_accountUi == account) {
          outbox.resume();
          chatQueue?.resume();
        }
        rethrow;
      }
    } else {
      await _auth!.signOut();
    }
  }

  Future<void> _openReport([MapReportLocation? location]) async {
    final account = _accountUi;
    final gateway = widget.submissionGateway;
    final navigator = _navigator.currentState;
    if (!mounted ||
        account == null ||
        gateway == null ||
        navigator == null ||
        _reportRouteAccount == account) {
      return;
    }
    _reportRouteAccount = account;
    bool active() => mounted && _accountUi == account;
    final vm = ReportSubmissionViewModel(
      studentId: account.id,
      gateway: gateway,
      mediaPicker: widget.reportMediaPicker,
      locationSource: widget.reportLocationSource,
      sessionActive: active,
      onConfirmed: (report) {
        if (!active()) return;
        account.reports.addSubmittedReport(report);
        unawaited(account.reports.refresh());
        account.reportChanges.value++;
      },
    );
    try {
      final result = await showReportSubmissionSheet(
        context: navigator.context,
        builder: (scrollController) => ReportSubmissionPage(
          scrollController: scrollController,
          asSheet: true,
          locationPhoto: location == null
              ? null
              : reportLocationPhotoFor(
                  location.pinId,
                  locationLabel: location.blockName,
                  imageUrls: location.details?.imageUrls ?? const [],
                ),
          onViewLocationDetails: location?.details == null
              ? null
              : () {
                  showModalBottomSheet<void>(
                    context: navigator.context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    showDragHandle: true,
                    constraints: BoxConstraints(
                      maxWidth: 640,
                      maxHeight:
                          MediaQuery.sizeOf(navigator.context).height * .85,
                    ),
                    builder: (_) => SingleChildScrollView(
                      child: PinDetailsSheet(
                        pin: location!.details!,
                        reports: const [],
                        reportCount: 0,
                        showActions: false,
                      ),
                    ),
                  );
                },
          viewModel: vm,
          pin: location == null
              ? null
              : ReportPinSelection(
                  id: location.pinId,
                  blockName: location.blockName,
                  sectionTitle: location.sectionTitle,
                ),
          onCheckHistory: () async {
            await account.reports.refresh();
            if (!active()) return;
            account.reports.clearFilters();
            await navigator.push<void>(
              MaterialPageRoute(
                builder: (context) => Scaffold(
                  appBar: AppBar(
                    title: Text(CampusStrings.of(context).t('reports')),
                  ),
                  body: SafeArea(
                    child: MyReportsPage(viewModel: account.reports),
                  ),
                ),
              ),
            );
          },
        ),
      );
      if (!active() || result?.viewReports != true) return;
      account.reports.clearFilters();
      navigator.popUntil((route) => route.isFirst);
      account.shellKey.currentState?.showMyReports();
    } finally {
      if (_reportRouteAccount == account) _reportRouteAccount = null;
      if (active()) unawaited(account.outbox?.reload());
    }
  }

  void _openPreview() {
    _chat.replaceMessages(mockStudentGroupMessages());
    _adminChat.replaceMessages(mockAdminGroupMessages());
    _reports.clearFilters();
    _leaderboard.setPeriod(RankingPeriod.monthly);
    setState(() => _previewing = true);
  }

  Future<void> _closePreview() async {
    _navigator.currentState?.popUntil((route) => route.isFirst);
    if (mounted) setState(() => _previewing = false);
  }

  final _reports = MyReportsViewModel(
    currentStudentId: demoStudentId,
    reports: mockReports(),
  );
  final _chat = CommunityChatViewModel(
    currentStudentId: demoStudentId,
    currentAlias: 'You',
    messages: mockStudentGroupMessages(),
  );
  final _adminChat = CommunityChatViewModel(
    currentStudentId: demoStudentId,
    currentAlias: 'You',
    messages: mockAdminGroupMessages(),
  );
  final _leaderboard = LeaderboardViewModel(
    currentStudentId: demoStudentId,
    rankings: mockRankings(),
    month: DateTime(2026, 11),
  );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _accountUi?.outbox?.resume();
      _accountUi?.chatSession?.resumeLive();
      _accountUi?.startReportUpdates(widget.reportsGateway);
      _accountUi?.reportDataChanged();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _accountUi?.outbox?.pause();
      _accountUi?.chatSession?.pauseLive();
      _accountUi?.stopReportUpdates();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recovery?.removeListener(_recoveryChanged);
    _recovery?.dispose();
    _auth?.removeListener(_authChanged);
    _auth?.dispose();
    _accountUi?.dispose();
    widget.homeLocation?.dispose();
    _locale.dispose();
    _appearance.dispose();
    _reports.dispose();
    _chat.dispose();
    _adminChat.dispose();
    _leaderboard.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_locale, _appearance]),
    builder: (context, _) => MaterialApp(
      title: 'CampusSafe',
      navigatorKey: _navigator,
      builder: (context, child) => StudentAttachmentScope(
        studentId: _accountUi?.id,
        gateway: widget.attachmentGateway,
        child: MapReportHost(
          reportChanges: _accountUi?.reportChanges,
          onReport: _accountUi == null || widget.submissionGateway == null
              ? null
              : (location) => unawaited(_openReport(location)),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      debugShowCheckedModeBanner: false,
      theme: campusTheme(),
      darkTheme: campusTheme(brightness: Brightness.dark),
      themeMode: _appearance.mode,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        overscroll: false,
        physics: const ClampingScrollPhysics(),
      ),
      locale: _locale.locale,
      supportedLocales: LocaleController.supportedLocales,
      localizationsDelegates: const [
        CampusStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home:
          _recovery?.required == true ||
              _recovery?.busy == true ||
              _recovery?.completed == true
          ? ResetPasswordPage(controller: _recovery!)
          : _recovery?.failed == true
          ? Scaffold(
              body: Center(
                child: Builder(
                  builder: (context) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(CampusStrings.of(context).t('recoveryUpdateFailed')),
                      TextButton(
                        onPressed: _recovery!.restore,
                        child: Text(CampusStrings.of(context).t('retry')),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : _auth?.restoring == true || _recovery?.restoring == true
          ? Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(CampusStrings.of(context).t('restoringSession')),
                    ],
                  ),
                ),
              ),
            )
          : _auth?.restoreFailed == true && !_previewing
          ? Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          CampusStrings.of(context).t('sessionRestoreFailed'),
                          textAlign: TextAlign.center,
                        ),
                        FilledButton(
                          onPressed: _auth!.restore,
                          child: Text(CampusStrings.of(context).t('retry')),
                        ),
                        if (widget.enablePreview)
                          TextButton(
                            onPressed: _openPreview,
                            child: Text(
                              CampusStrings.of(context).t('previewDashboard'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : !_previewing && _accountUi == null
          ? SignInPage(
              onPreview: widget.enablePreview ? _openPreview : null,
              onSignIn: _auth?.signIn,
              emailOnly: _auth != null,
              onCreateAccount: _auth == null ? null : _openSignup,
              onForgotPassword: widget.recoveryGateway == null
                  ? null
                  : _openForgotPassword,
              connectionUnavailable: widget.connectionUnavailable,
            )
          : StudentShell(
              key: _accountUi?.shellKey ?? const ValueKey('preview'),
              dataConnected: _accountUi == null,
              outbox: _accountUi?.outbox,
              reportsConnected:
                  _accountUi == null || widget.reportsGateway != null,
              chatSession: _accountUi?.chatSession,
              activityGateway: _accountUi == null
                  ? null
                  : widget.activityGateway,
              activityPreferences:
                  _accountUi == null || widget.activityGateway == null
                  ? null
                  : _preferencesFor(_accountUi!.id),
              systemNotifier: _accountUi == null ? null : widget.systemNotifier,
              rankingConnected:
                  _accountUi == null || widget.leaderboardGateway != null,
              onOpenMap: _accountUi == null ? null : widget.campusMapOpener,
              mapBuilder: _accountUi == null || widget.campusMapOpener == null
                  ? null
                  : (context) {
                      final account = _accountUi;
                      return CampusMapLauncher(
                        showExpandControl: false,
                        preview: CampusMapPreview(
                          homeLocation: widget.homeLocation,
                        ),
                        onOpen: () {
                          if (mounted &&
                              account != null &&
                              account == _accountUi) {
                            widget.campusMapOpener!(context);
                          }
                        },
                      );
                    },
              helpContacts: widget.helpContacts,
              username: _displayName,
              onNameChanged: _saveName,
              onSignOut: _accountUi == null ? _closePreview : _signOut,
              profile: _profile,
              avatarPicker: widget.avatarPicker,
              onAvatarChanged: _avatarCallbackFor(_accountUi),
              onProfileChanged: _saveProfile,
              localeController: _locale,
              themeController: _appearance,
              reportsViewModel: _accountUi?.reports ?? _reports,
              chatViewModel: _accountUi?.chat ?? _chat,
              adminChatViewModel: _accountUi?.adminChat ?? _adminChat,
              leaderboardViewModel: _accountUi?.leaderboard ?? _leaderboard,
            ),
    ),
  );
}

/// Until those services are integrated, a real session never receives demo data.
class _AccountUi {
  _AccountUi(
    this.id,
    String alias, {
    StudentReportsGateway? reportsGateway,
    StudentOfflineServices? offlineServices,
    StudentLeaderboardGateway? leaderboardGateway,
    StudentChatGateway? chatGateway,
  }) : chatSession = chatGateway == null
           ? null
           : StudentChatSession(
               studentId: id,
               alias: alias,
               gateway: chatGateway,
             ),
       reports = MyReportsViewModel(
         currentStudentId: id,
         reports: const [],
         readStatus: reportsGateway is StudentCachedReads
             ? () => (reportsGateway as StudentCachedReads).readStatusFor(id)
             : null,
         loadReports: reportsGateway == null
             ? null
             : () => reportsGateway.load(id),
       ),
       chat = CommunityChatViewModel(
         currentStudentId: id,
         currentAlias: alias,
         messages: const [],
       ),
       adminChat = CommunityChatViewModel(
         currentStudentId: id,
         currentAlias: alias,
         messages: const [],
       ),
       leaderboard = LeaderboardViewModel(
         currentStudentId: id,
         rankings: const {},
         loadSnapshot: leaderboardGateway == null
             ? null
             : () => leaderboardGateway.load(id),
       ) {
    if (offlineServices != null) {
      outbox = StudentOutboxController(
        studentId: id,
        services: offlineServices,
        onReconnected: () {
          if (_disposed) return;
          reportDataChanged();
          chatSession?.reconnect();
          unawaited(chatSession?.community.refresh());
          for (final room
              in chatSession?.departments.values ??
                  <CommunityChatViewModel>[]) {
            unawaited(room.refresh());
          }
        },
        onSynced: (saved) {
          if (_disposed) return;
          for (final report in saved) {
            reports.addSubmittedReport(report);
          }
          reportDataChanged();
          unawaited(chatSession?.community.refresh());
        },
      );
    }
  }
  StudentOutboxController? outbox;
  final reportChanges = ValueNotifier<int>(0);
  Future<void> Function()? _cancelReportUpdates;
  bool _disposed = false;
  int _reportWatchGeneration = 0;
  bool _reportStarting = false;
  Future<void> _reportCancellation = Future<void>.value();

  void reportDataChanged() {
    if (_disposed) return;
    unawaited(reports.refresh());
    unawaited(leaderboard.refresh());
    reportChanges.value++;
  }

  void startReportUpdates(StudentReportsGateway? gateway) {
    if (_disposed ||
        _reportStarting ||
        _cancelReportUpdates != null ||
        gateway is! StudentReportsLiveGateway)
      return;
    final generation = ++_reportWatchGeneration;
    _reportStarting = true;
    unawaited(
      _startReportUpdates(gateway as StudentReportsLiveGateway, generation),
    );
  }

  Future<void> _startReportUpdates(
    StudentReportsLiveGateway gateway,
    int generation,
  ) async {
    await _reportCancellation;
    if (_disposed || generation != _reportWatchGeneration) return;
    try {
      _cancelReportUpdates = gateway.watch(id, () {
        if (!_disposed && generation == _reportWatchGeneration)
          reportDataChanged();
      });
    } catch (_) {
      // Refresh and local submission updates remain available if live setup fails.
    } finally {
      if (generation == _reportWatchGeneration) _reportStarting = false;
    }
  }

  void stopReportUpdates() {
    ++_reportWatchGeneration;
    _reportStarting = false;
    final cancel = _cancelReportUpdates;
    _cancelReportUpdates = null;
    if (cancel != null) _reportCancellation = _cancelSafely(cancel);
  }

  Future<void> _cancelSafely(Future<void> Function() cancel) async {
    try {
      await cancel();
    } catch (_) {
      /* Already disconnected. */
    }
  }

  final String id;
  final shellKey = GlobalKey<StudentShellState>();
  final StudentChatSession? chatSession;
  final MyReportsViewModel reports;
  final CommunityChatViewModel chat;
  final CommunityChatViewModel adminChat;
  final LeaderboardViewModel leaderboard;
  void dispose() {
    _disposed = true;
    outbox?.dispose();
    stopReportUpdates();
    reportChanges.dispose();
    chatSession?.dispose();
    reports.dispose();
    chat.dispose();
    adminChat.dispose();
    leaderboard.dispose();
  }
}
