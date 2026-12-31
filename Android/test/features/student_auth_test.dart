import 'dart:async';
import 'dart:convert';

import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/data/student_leaderboard_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/models/leaderboard_entry_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/views/leaderboard_page.dart';

import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/data/student_reports_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/models/report_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/views/my_reports_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/views/report_details_page.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/language_settings/views/settings_page.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_auth.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/sign_in/views/sign_up_page.dart';

ProfileModel student({UserRole role = UserRole.user}) => ProfileModel(
  id: 'account-a',
  email: 'student@example.test',
  displayName: 'Test Student',
  publicAlias: 'Campus Owl',
  role: role,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class FakeAuth implements StudentAuthGateway {
  final events = StreamController<void>.broadcast(sync: true);
  ProfileModel? restored;
  ProfileModel? registered;
  ProfileModel login = student();
  Object? restoreError;
  Object? loginError;
  Object? logoutError;
  Completer<ProfileModel?>? pendingRestore;
  int logins = 0;
  int logouts = 0;
  int registrations = 0;
  @override
  Stream<void> get signedOut => events.stream;
  @override
  Future<ProfileModel?> restore() async {
    if (restoreError != null) throw restoreError!;
    return pendingRestore == null ? restored : await pendingRestore!.future;
  }

  @override
  Future<ProfileModel> signIn(String email, String password) async {
    logins++;
    if (loginError != null) throw loginError!;
    return login;
  }

  @override
  Future<ProfileModel?> register({
    required String email,
    required String password,
    required String displayName,
    required String publicAlias,
  }) async {
    registrations++;
    return registered;
  }

  @override
  Future<void> signOut() async {
    logouts++;
    if (logoutError != null) throw logoutError!;
    events.add(null);
  }
}

class FakeReports implements StudentReportsGateway {
  int calls = 0;
  bool fail = false;
  @override
  Future<List<ReportUiModel>> load(String studentId) async {
    calls++;
    if (fail) throw StateError('offline');
    return [
      ReportUiModel(
        id: 'CS-TEST-1',
        databaseId: 'uuid-1',
        studentId: studentId,
        title: 'Library light',
        categoryKey: 'parking',
        location: 'Library',
        description: 'A reported concern',
        createdAt: DateTime(2026),
        submittedAt: DateTime(2026),
        status: ReportStatus.resolved,
        hasAttachment: true,
        updates: [
          ReportUpdate(
            at: DateTime(2026),
            status: ReportStatus.resolved,
            note: 'Checked and resolved',
          ),
        ],
      ),
    ];
  }
}

class FakeRankings implements StudentLeaderboardGateway {
  bool fail = false;
  int calls = 0;
  @override
  Future<LeaderboardSnapshot> load(String studentId) async {
    calls++;
    if (fail) throw StateError('offline');
    LeaderboardEntryUiModel mine(int rank) => LeaderboardEntryUiModel(
      studentId: studentId,
      rank: rank,
      alias: 'Campus Owl',
      points: 123,
      verifiedContributions: 7,
    );
    return LeaderboardSnapshot(
      rankings: {
        for (final period in RankingPeriod.values)
          period: [
            const LeaderboardEntryUiModel(
              studentId: 'leader',
              rank: 1,
              alias: 'Public Alias',
              points: 500,
              verifiedContributions: 20,
            ),
          ],
      },
      currentStudentEntries: {
        RankingPeriod.monthly: mine(42),
        RankingPeriod.allTime: mine(24),
      },
    );
  }
}

Future<void> enter(WidgetTester tester, String key, String text) async {
  final field = find.byKey(ValueKey(key));
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late FakeAuth gateway;
  late StudentAuthController controller;
  setUp(() {
    gateway = FakeAuth();
    controller = StudentAuthController(gateway);
  });
  tearDown(() async {
    controller.dispose();
    await gateway.events.close();
  });

  test(
    'confirmation signup does not create an authenticated UI session',
    () async {
      final needsEmail = await controller.register(
        email: 'a@example.test',
        password: 'password1',
        displayName: 'Student',
        publicAlias: 'Owl',
      );
      expect(needsEmail, isTrue);
      expect(controller.profile, isNull);
    },
  );
  test('auto-confirm signup accepts the student profile', () async {
    gateway.registered = student();
    expect(
      await controller.register(
        email: 'a@example.test',
        password: 'password1',
        displayName: 'Student',
        publicAlias: 'Owl',
      ),
      isFalse,
    );
    expect(controller.profile?.id, 'account-a');
  });
  test('restores a student session and handles server sign-out', () async {
    gateway.restored = student();
    await controller.restore();
    expect(controller.profile?.id, 'account-a');
    gateway.events.add(null);
    expect(controller.profile, isNull);
  });
  test('failed restore offers retry and succeeds on retry', () async {
    gateway.restoreError = Exception('offline');
    await controller.restore();
    expect(controller.restoreFailed, isTrue);
    gateway.restoreError = null;
    gateway.restored = student();
    await controller.restore();
    expect(controller.restoreFailed, isFalse);
    expect(controller.profile?.id, 'account-a');
  });
  test('invalid credentials do not enter dashboard', () async {
    gateway.loginError = const DatabaseException(
      code: 'invalid_credentials',
      message: 'private server details',
    );
    await expectLater(
      controller.signIn('a@example.test', 'wrong'),
      throwsA(isA<DatabaseException>()),
    );
    expect(controller.profile, isNull);
    expect(authErrorKey(gateway.loginError!), 'authInvalidCredentials');
  });
  test('admin account is signed out and rejected', () async {
    gateway.login = student(role: UserRole.admin);
    await expectLater(
      controller.signIn('a@example.test', 'password1'),
      throwsA(isA<StudentAuthProblem>()),
    );
    expect(controller.profile, isNull);
    expect(gateway.logouts, 1);
  });
  test('failed logout retains identity, successful logout clears it', () async {
    await controller.restore();
    await controller.signIn('a@example.test', 'password1');
    gateway.logoutError = Exception('offline');
    await expectLater(controller.signOut(), throwsException);
    expect(controller.profile, isNotNull);
    gateway.logoutError = null;
    await controller.signOut();
    expect(controller.profile, isNull);
  });
  test('late restore cannot restore an account after logout', () async {
    gateway.pendingRestore = Completer<ProfileModel?>();
    final restoration = controller.restore();
    await controller.signOut();
    gateway.pendingRestore!.complete(student());
    await restoration;
    expect(controller.profile, isNull);
  });
  test('late sign-in result is ignored after disposal', () async {
    final other = StudentAuthController(gateway);
    final login = other.signIn('a@example.test', 'password1');
    other.dispose();
    await login;
    expect(other.profile, isNull);
  });
  test('only public client key formats pass the configuration guard', () {
    String token(String role) =>
        'header.${base64Url.encode(utf8.encode(jsonEncode({'role': role})))}.signature';
    expect(
      isPublicStudentKey('sb_publishable_example_public_client_key'),
      isTrue,
    );
    expect(isPublicStudentKey(token('anon')), isTrue);
    expect(isPublicStudentKey(token('service_role')), isFalse);
    expect(isPublicStudentKey('sb_secret_private_key'), isFalse);
    expect(isPublicStudentKey('malformed'), isFalse);
  });
  test('authentication messages have all three translations', () {
    for (final key in [
      'authSetupRequired',
      'authConfirmEmail',
      'authInvalidCredentials',
      'authRateLimited',
      'authProfileMissing',
      'studentAccountRequired',
      'signupFailed',
      'confirmationTitle',
      'confirmationBody',
      'passwordTooShort',
      'passwordMismatch',
      'authFeaturePending',
    ]) {
      expect(CampusStrings.translations[key]?.length, 3);
    }
  });

  testWidgets(
    'signup validates fields then displays confirmation and returns to login',
    (tester) async {
      await tester.pumpWidget(MyApp(auth: gateway));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const ValueKey('create-account')));
      await tapVisible(tester, find.byKey(const ValueKey('signup-submit')));
      expect(gateway.registrations, 0);
      await enter(tester, 'signup-name', 'Test Student');
      await enter(tester, 'signup-alias', 'Campus Owl');
      await enter(tester, 'signup-email', 'student@example.test');
      await enter(tester, 'signup-password', 'password1');
      await enter(tester, 'signup-confirm', 'wrong');
      await tapVisible(tester, find.byKey(const ValueKey('signup-submit')));
      expect(find.text('Passwords must match.'), findsOneWidget);
      expect(gateway.registrations, 0);
      await enter(tester, 'signup-confirm', 'password1');
      await tapVisible(tester, find.byKey(const ValueKey('signup-submit')));
      expect(gateway.registrations, 1);
      expect(find.text('Check your email'), findsOneWidget);
      expect(find.byKey(const ValueKey('nav-home')), findsNothing);
      await tapVisible(tester, find.byKey(const ValueKey('back-to-login')));
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'real login shows account identity and no demo reports, logout returns to login',
    (tester) async {
      await tester.pumpWidget(MyApp(auth: gateway));
      await tester.pumpAndSettle();
      await enter(tester, 'login-identifier', 'student@example.test');
      await enter(tester, 'login-password', 'password1');
      await tapVisible(tester, find.byKey(const ValueKey('login-submit')));
      expect(find.text('Test Student'), findsOneWidget);
      expect(find.text('Edmund Chai En Yun'), findsNothing);
      await tapVisible(tester, find.byKey(const ValueKey('nav-chat')));
      expect(
        find.text(CampusStrings.translations['authFeaturePending']!.first),
        findsOneWidget,
      );
      await tapVisible(tester, find.byKey(const ValueKey('nav-home')));
      await tapVisible(tester, find.byKey(const ValueKey('student-settings')));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings-sign-out')),
        180,
        scrollable: find
            .descendant(
              of: find.byType(StudentSettingsPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tapVisible(tester, find.text('Sign out'));
      await tester.tap(find.byKey(const ValueKey('confirm-sign-out')));
      await tester.pumpAndSettle();
      expect(gateway.logouts, 1);
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
      expect(find.text('Test Student'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('real login screen has no testing bypass', (tester) async {
    await tester.pumpWidget(MyApp(auth: gateway));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('preview-dashboard')), findsNothing);
    expect(find.byKey(const ValueKey('nav-home')), findsNothing);
    expect(gateway.logins, 0);
    expect(gateway.registrations, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'auto-confirm signup dismisses signup route and opens dashboard',
    (tester) async {
      gateway.registered = student();
      await tester.pumpWidget(MyApp(auth: gateway));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const ValueKey('create-account')));
      await enter(tester, 'signup-name', 'Test Student');
      await enter(tester, 'signup-alias', 'Campus Owl');
      await enter(tester, 'signup-email', 'student@example.test');
      await enter(tester, 'signup-password', 'password1');
      await enter(tester, 'signup-confirm', 'password1');
      await tapVisible(tester, find.byKey(const ValueKey('signup-submit')));
      expect(find.text('Test Student'), findsOneWidget);
      expect(find.byType(SignUpPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('invalid email is rejected before calling the service', (
    tester,
  ) async {
    await tester.pumpWidget(MyApp(auth: gateway));
    await tester.pumpAndSettle();
    await enter(tester, 'login-identifier', 'not-an-email');
    await enter(tester, 'login-password', 'password1');
    await tapVisible(tester, find.byKey(const ValueKey('login-submit')));
    expect(gateway.logins, 0);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets(
    'server sign-out closes settings and removes the account identity',
    (tester) async {
      gateway.restored = student();
      await tester.pumpWidget(MyApp(auth: gateway));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const ValueKey('nav-home')));
      await tapVisible(tester, find.byKey(const ValueKey('student-settings')));
      gateway.events.add(null);
      await tester.pumpAndSettle();
      expect(find.byType(StudentSettingsPage), findsNothing);
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
      expect(find.text('Test Student'), findsNothing);
    },
  );

  for (final language in ['en', 'ms', 'zh']) {
    testWidgets(
      'signup supports small screens and enlarged text in $language',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: LocaleController.supportedLocales,
            localizationsDelegates: const [
              CampusStrings.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.8)),
              child: child!,
            ),
            home: SignUpPage(
              onRegister: ({
                required email,
                required password,
                required displayName,
                required publicAlias,
              }) async => true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const ValueKey('signup-submit')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'authenticated reports load, open details, refresh, and clear on logout',
    (tester) async {
      gateway.restored = student();
      final reports = FakeReports();
      await tester.pumpWidget(MyApp(auth: gateway, reportsGateway: reports));
      await tester.pumpAndSettle();
      expect(reports.calls, 1);
      await tapVisible(tester, find.byKey(const ValueKey('nav-reports')));
      expect(find.byType(MyReportsPage), findsOneWidget);
      expect(find.text('Library light'), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('refresh-my-reports')),
      );
      expect(reports.calls, 2);
      await tapVisible(tester, find.text('Library light'));
      expect(find.byType(ReportDetailsPage), findsOneWidget);
      expect(find.text('CS-TEST-1'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Checked and resolved'),
        180,
        scrollable: find
            .descendant(
              of: find.byType(ReportDetailsPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Checked and resolved'), findsOneWidget);
      gateway.events.add(null);
      await tester.pumpAndSettle();
      expect(find.byType(ReportDetailsPage), findsNothing);
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
      expect(find.text('Library light'), findsNothing);
    },
  );

  testWidgets(
    'report load failure shows retry and recovers without mock data',
    (tester) async {
      gateway.restored = student();
      final reports = FakeReports()..fail = true;
      await tester.pumpWidget(MyApp(auth: gateway, reportsGateway: reports));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const ValueKey('nav-reports')));
      expect(find.text('Unable to load this information'), findsOneWidget);
      reports.fail = false;
      await tapVisible(
        tester,
        find.text(CampusStrings.translations['retry']!.first),
      );
      expect(reports.calls, 2);
      expect(find.text('Library light'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Ranking displays both periods, own rank outside Top 20, and refreshes',
    (tester) async {
      gateway.restored = student();
      final ranking = FakeRankings();
      await tester.pumpWidget(
        MyApp(auth: gateway, leaderboardGateway: ranking),
      );
      await tester.pumpAndSettle();
      expect(ranking.calls, 1);
      await tapVisible(tester, find.byKey(const ValueKey('nav-ranking')));
      expect(find.byType(LeaderboardPage), findsOneWidget);
      expect(find.textContaining('#42'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('leaderboard-podium')),
          matching: find.text('Public Alias'),
        ),
        findsOneWidget,
      );
      await tapVisible(
        tester,
        find.text(CampusStrings.translations['allTime']!.first),
      );
      expect(find.textContaining('#24'), findsOneWidget);
      // The taller podium can scroll the brand/refresh row out of the viewport.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('refresh-ranking')),
        -100,
        scrollable: find
            .descendant(
              of: find.byType(LeaderboardPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tapVisible(tester, find.byKey(const ValueKey('refresh-ranking')));
      expect(ranking.calls, 2);
      gateway.events.add(null);
      await tester.pumpAndSettle();
      expect(find.byType(LeaderboardPage), findsNothing);
      expect(find.text('Public Alias'), findsNothing);
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Ranking error retries through the service without showing demo scores',
    (tester) async {
      gateway.restored = student();
      final ranking = FakeRankings()..fail = true;
      await tester.pumpWidget(
        MyApp(auth: gateway, leaderboardGateway: ranking),
      );
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const ValueKey('nav-ranking')));
      expect(find.text('Unable to load this information'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('current-student-ranking')),
        findsNothing,
      );
      ranking.fail = false;
      await tapVisible(
        tester,
        find.text(CampusStrings.translations['retry']!.first),
      );
      expect(ranking.calls, 2);
      expect(find.textContaining('#42'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
