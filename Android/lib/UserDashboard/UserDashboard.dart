// Keep the team's established module entry filename.
// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app/app_theme.dart';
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
  runApp(MyApp(preferences: preferences, initialPreferences: initial));
}

/// Prototype composition only. The team's authenticated app can instead host
/// StudentShell with real display data, ViewModels, and integration callbacks.
class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.preferences,
    this.initialPreferences = const StudentPreferenceSnapshot(),
  });
  final StudentPreferences? preferences;
  final StudentPreferenceSnapshot initialPreferences;
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final LocaleController _locale;
  late final ThemeController _appearance;
  late String _displayName;
  late StudentProfileUiModel _profile;
  final _navigator = GlobalKey<NavigatorState>();
  bool _previewing = false;
  @override
  void initState() {
    super.initState();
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
  }

  Future<void> _saveName(String name) =>
      _saveProfile(_profile.copyWith(displayName: name));
  Future<void> _saveProfile(StudentProfileUiModel profile) async {
    await widget.preferences?.saveProfile(profile);
    if (mounted) {
      setState(() {
        _profile = profile;
        _displayName = profile.displayName;
      });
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
  void dispose() {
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
      home: !_previewing
          ? SignInPage(onPreview: _openPreview)
          : StudentShell(
              username: _displayName,
              onNameChanged: _saveName,
              onSignOut: _closePreview,
              profile: _profile,
              onProfileChanged: _saveProfile,
              localeController: _locale,
              themeController: _appearance,
              reportsViewModel: _reports,
              chatViewModel: _chat,
              adminChatViewModel: _adminChat,
              leaderboardViewModel: _leaderboard,
            ),
    ),
  );
}
