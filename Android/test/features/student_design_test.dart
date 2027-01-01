import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_shell.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/theme_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/dashboard/widgets/campus_map_launcher.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/mock/mock_reports.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/models/report_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/view_models/my_reports_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/mock/mock_messages.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/view_models/community_chat_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/mock/mock_rankings.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/view_models/leaderboard_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/sign_in/views/sign_in_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/sign_in/views/sign_up_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/sign_in/views/password_recovery_pages.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_recovery.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/profile/views/edit_profile_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/profile/models/student_profile_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/language_settings/views/language_settings_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/views/report_submission_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/view_models/report_submission_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/views/report_details_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/dashboard/views/safety_help.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/dashboard/views/dashboard_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/dashboard/data/campus_contacts.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/data/models.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/pin_details_sheet.dart';

import 'student_completion_test.dart' show Picker, Gps, Recovery, Dialer;
import 'student_report_submission_test.dart' show FakeSubmission, fill;
import 'student_ui_test.dart' show capturePreview;

class DesignFixture {
  DesignFixture({String language = 'en'})
    : locale = LocaleController(initialLocale: Locale(language));
  final LocaleController locale;
  final appearance = ThemeController(initialMode: ThemeMode.light);
  final reports = MyReportsViewModel(
    currentStudentId: demoStudentId,
    reports: mockReports(),
  );
  final chat = CommunityChatViewModel(
    currentStudentId: demoStudentId,
    currentAlias: 'Alex',
    messages: mockMessages(),
  );
  final support = CommunityChatViewModel(
    currentStudentId: demoStudentId,
    currentAlias: 'Alex',
    messages: [],
  );
  final ranking = LeaderboardViewModel(
    currentStudentId: demoStudentId,
    rankings: mockRankings(),
  );
  int mapOpens = 0;
  Widget get app => RepaintBoundary(
    key: const ValueKey('student-preview'),
    child: ListenableBuilder(
      listenable: Listenable.merge([locale, appearance]),
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: campusTheme(),
        darkTheme: campusTheme(brightness: Brightness.dark),
        themeMode: appearance.mode,
        locale: locale.locale,
        supportedLocales: LocaleController.supportedLocales,
        localizationsDelegates: const [
          CampusStrings.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: StudentShell(
          username: 'Alex Tan',
          localeController: locale,
          themeController: appearance,
          reportsViewModel: reports,
          chatViewModel: chat,
          adminChatViewModel: support,
          leaderboardViewModel: ranking,
          onOpenMap: (_) => mapOpens++,
          mapBuilder: (_) => CampusMapLauncher(
            showExpandControl: false,
            onOpen: () => mapOpens++,
            preview: const ColoredBox(color: Color(0xFFE1EDE4)),
          ),
        ),
      ),
    ),
  );
  void dispose() {
    locale.dispose();
    appearance.dispose();
    reports.dispose();
    chat.dispose();
    support.dispose();
    ranking.dispose();
  }
}

Future<void> press(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final fonts = FontLoader('LibreFranklin');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(
        rootBundle.load(
          'assets/fonts/libre_franklin/LibreFranklin-$weight.ttf',
        ),
      );
    }
    await fonts.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final language in ['en', 'ms', 'zh']) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'Emergency sheet supports enlarged $language text in $brightness',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 1.8;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final dialer = Dialer();
          await tester.pumpWidget(
            MaterialApp(
              theme: campusTheme(brightness: brightness),
              locale: Locale(language),
              supportedLocales: LocaleController.supportedLocales,
              localizationsDelegates: const [
                CampusStrings.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showSafetyHelp(
                      context,
                      contacts: officialCampusContacts(dialer: dialer),
                    ),
                    child: const Text('Help'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Help'));
          await tester.pumpAndSettle();
          expect(find.text('Number pending'), findsNothing);
          expect(
            find.byKey(const ValueKey('emergency-safety-guidance')),
            findsOneWidget,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey('emergency-open-dialer')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('emergency-open-dialer')));
          await tester.pumpAndSettle();
          expect(dialer.called, isEmpty);
          expect(
            find.byKey(const ValueKey('confirm-open-dialer')),
            findsOneWidget,
          );
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(const ValueKey('emergency-safety-guidance')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('close-emergency-help')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('emergency-help-scroll')),
            findsNothing,
          );
          expect(dialer.called, isEmpty);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  for (final brightness in Brightness.values) {
    testWidgets('Home actions and map stay reachable in $brightness', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var notifications = 0;
      var settings = 0;
      var mapOpens = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: campusTheme(brightness: brightness),
          localizationsDelegates: const [
            CampusStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: DashboardPage(
              username: 'Edmund Chai En Yun',
              onOpenNotifications: () => notifications++,
              unreadNotifications: 2,
              onOpenSettings: () => settings++,
              onOpenMap: () => mapOpens++,
              map: const ColoredBox(color: Color(0xFFCEDDD3)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Edmund Chai En Yun'), findsOneWidget);
      final canvas = tester.getRect(
        find.byKey(const ValueKey('home-map-canvas')),
      );
      final emergency = tester.getRect(find.byKey(const ValueKey('get-help')));
      expect(canvas.height, greaterThan(450));
      final header = tester.getRect(
        find.byKey(const ValueKey('home-gradient-header')),
      );
      final profile = tester.getRect(
        find.byKey(const ValueKey('home-profile-section')),
      );
      expect(profile.top, greaterThanOrEqualTo(header.bottom));
      expect(profile.height, lessThanOrEqualTo(64));
      expect(canvas.top, greaterThanOrEqualTo(profile.bottom));
      expect(
        tester.widget(find.byKey(const ValueKey('get-help'))),
        isA<OutlinedButton>(),
      );
      expect(canvas.bottom, lessThanOrEqualTo(emergency.top));
      expect(emergency.bottom, lessThanOrEqualTo(844));
      await press(tester, 'student-notifications');
      await press(tester, 'student-settings');
      await press(tester, 'open-campus-map');
      expect([notifications, settings, mapOpens], [1, 1, 1]);
      await press(tester, 'get-help');
      expect(
        find.text(
          'Verified campus contact details have not been supplied yet.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'approved screens retain map callback, tab state and dark appearance',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = DesignFixture();
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app);
      await tester.pumpAndSettle();
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('dashboard-welcome-panel')))
            .dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('map-report-instruction')))
              .dy,
        ),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('campus-map-interactive')))
            .height,
        greaterThan(400),
      );
      expect(
        tester.widget(find.byKey(const ValueKey('dashboard-welcome-panel'))),
        isA<Row>(),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-brand-row')),
          matching: find.byIcon(Icons.verified_user_outlined),
        ),
        findsOneWidget,
      );
      expect(find.text('Report an incident'), findsNothing);
      expect(find.text('Tap a red pin to report'), findsOneWidget);
      expect(find.byKey(const ValueKey('map-report-guide')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('map-report-guide'))).height,
        lessThan(60),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('get-help'))).height,
        lessThan(85),
      );
      expect(find.text('View emergency contacts'), findsNothing);
      expect(find.text('Latest report'), findsNothing);
      expect(find.text('Campus map'), findsNothing);
      expect(find.text('Emergency help'), findsOneWidget);
      final guide = tester.getRect(
        find.byKey(const ValueKey('map-report-guide')),
      );
      final expand = tester.getRect(
        find.byKey(const ValueKey('open-campus-map')),
      );
      expect(guide.overlaps(expand), isFalse);
      expect(guide.height, lessThan(36));
      await capturePreview(tester, 'approved_home');
      await press(tester, 'open-campus-map');
      expect(fixture.mapOpens, 1);
      await press(tester, 'nav-reports');
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      await capturePreview(tester, 'approved_reports_overview');
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      await capturePreview(tester, 'approved_reports_history');
      await press(tester, 'report-filters');
      await capturePreview(tester, 'approved_report_filters');
      await press(tester, 'done-report-filters');
      await press(tester, 'nav-chat');
      await capturePreview(tester, 'approved_chat_home');
      await press(tester, 'student-group-tab');
      await capturePreview(tester, 'approved_community');
      await press(tester, 'back-to-chat-list');
      await press(tester, 'nav-ranking');
      await capturePreview(tester, 'approved_ranking');
      await press(tester, 'nav-home');
      await tester.ensureVisible(
        find.byKey(const ValueKey('student-settings')),
      );
      await press(tester, 'student-settings');
      await capturePreview(tester, 'approved_settings');
      await press(tester, 'appearance-settings');
      await press(tester, 'theme-dark');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await capturePreview(tester, 'approved_home_dark');
      await press(tester, 'nav-chat');
      await capturePreview(tester, 'approved_chat_home_dark');
      await press(tester, 'student-group-tab');
      await capturePreview(tester, 'approved_chat_dark');
      expect(
        Theme.of(tester.element(find.byKey(const ValueKey('chat-input'))))
            .brightness,
        Brightness.dark,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'secondary pages preserve evidence, review, recovery and contact actions',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> open(Widget page) async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('student-preview'),
            child: MaterialApp(
              key: UniqueKey(),
              debugShowCheckedModeBanner: false,
              theme: campusTheme(),
              localizationsDelegates: const [
                CampusStrings.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    key: const ValueKey('open-design-page'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(builder: (_) => page),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await press(tester, 'open-design-page');
      }

      await open(SignInPage(onCreateAccount: () {}, onForgotPassword: () {}));
      await capturePreview(tester, 'approved_sign_in');
      await open(
        SignUpPage(
          onRegister: ({
            required email,
            required password,
            required displayName,
            required publicAlias,
          }) async => false,
        ),
      );
      await capturePreview(tester, 'approved_sign_up');
      await open(ForgotPasswordPage(send: (_) async {}));
      await capturePreview(tester, 'approved_forgot_password');
      final recovery = Recovery()..pending = true;
      final controller = StudentRecoveryController(recovery);
      await controller.restore();
      await open(ResetPasswordPage(controller: controller));
      await capturePreview(tester, 'approved_reset_password');
      await open(
        EditProfilePage(
          profile: const StudentProfileUiModel(
            displayName: 'Alex Tan',
            studentId: 'A2301456',
            email: 'alex@example.test',
          ),
        ),
      );
      await capturePreview(tester, 'approved_edit_profile');
      final locale = LocaleController();
      await open(LanguageSettingsPage(controller: locale));
      await capturePreview(tester, 'approved_language');
      await open(ReportDetailsPage(report: mockReports().first));
      await capturePreview(tester, 'approved_report_details');
      final gateway = FakeSubmission();
      final vm = ReportSubmissionViewModel(
        studentId: 'account-a',
        gateway: gateway,
        sessionActive: () => true,
        mediaPicker: Picker(),
        locationSource: Gps(),
      );
      await open(ReportSubmissionPage(viewModel: vm));
      await capturePreview(tester, 'approved_report_form');
      expect(
        tester.getBottomRight(find.byKey(const ValueKey('submit-report'))).dy,
        lessThanOrEqualTo(844),
      );
      await fill(tester);
      await press(tester, 'submit-report');
      await capturePreview(tester, 'approved_report_review');
      expect(gateway.sent, isEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(gateway.sent, isEmpty);
      expect(vm.reporterLocation, isNull);
      await press(tester, 'submit-report');
      await press(tester, 'confirm-submit-report');
      expect(gateway.sent.length, 1);
      await capturePreview(tester, 'approved_report_receipt');

      await open(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-contacts-sheet'),
              onPressed: () => showSafetyHelp(
                context,
                contacts: officialCampusContacts(dialer: Dialer()),
              ),
              child: const Text('Help'),
            ),
          ),
        ),
      );
      await press(tester, 'open-contacts-sheet');
      await capturePreview(tester, 'approved_safety_contacts');
      await tester.tap(find.byKey(const ValueKey('close-emergency-help')));
      await tester.pumpAndSettle();
      await open(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-place-sheet'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => SingleChildScrollView(
                  child: PinDetailsSheet(
                    pin: BlockPinModel(
                      id: 'p',
                      blockName: 'Block B',
                      sectionTitle: 'Library walkway',
                      description: 'Public walkway beside the library.',
                      lat: 2.341,
                      lng: 111.846,
                      imageUrls: [],
                    ),
                    reportCount: 0,
                    reports: [],
                  ),
                ),
              ),
              child: const Text('Place'),
            ),
          ),
        ),
      );
      await press(tester, 'open-place-sheet');
      await capturePreview(tester, 'approved_place_details');
      await tester.tap(find.byKey(const ValueKey('view-place-reports')));
      await tester.pumpAndSettle();
      await capturePreview(tester, 'approved_place_reports');
      expect(find.byType(PinDetailsSheet), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await recovery.events.close();
      locale.dispose();
    },
  );
  for (final language in ['en', 'ms', 'zh']) {
    testWidgets(
      'filter sheet remains usable with enlarged $language text on a small phone',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final fixture = DesignFixture(language: language);
        addTearDown(fixture.dispose);
        await tester.pumpWidget(fixture.app);
        await tester.pumpAndSettle();
        await press(tester, 'nav-reports');
        await press(tester, 'report-filters');
        await press(tester, 'filter-status-pending');
        await press(tester, 'done-report-filters');
        expect(fixture.reports.status, ReportStatus.pending);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
