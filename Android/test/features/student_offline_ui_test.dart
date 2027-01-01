import 'package:flutter/services.dart';

import 'student_ui_test.dart' show capturePreview;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/Database/local/pending_report_queue.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_offline.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_preferences.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/view_models/my_reports_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/views/my_reports_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/views/report_submission_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/view_models/report_submission_view_model.dart';

import 'student_auth_test.dart' show FakeAuth, student;
import 'student_chat_ui_test.dart' show tapKey;
import 'student_design_test.dart' show press;
import 'student_report_submission_test.dart' show FakeSubmission, fill;

PendingReportDraft pending({bool uncertain = false}) => PendingReportDraft(
  localId: uncertain ? 'local-uncertain' : 'local-queued',
  reporterId: 'account-a',
  categoryKey: 'lighting',
  title: uncertain ? 'Needs checking' : 'Saved light report',
  location: 'Library entrance',
  description: 'The light is broken.',
  photos: const [],
  syncStatus: uncertain
      ? PendingReportSyncStatus.failed
      : PendingReportSyncStatus.queued,
  retryCount: uncertain ? 1 : 0,
  lastError: uncertain ? 'submission_uncertain:check_history' : null,
  createdAt: DateTime(2026, 12, 31, 10, 24),
  updatedAt: DateTime(2026, 12, 31, 10, 24),
);

class MemoryQueue extends PendingReportQueue {
  List<PendingReportDraft> rows = [pending(), pending(uncertain: true)];
  @override
  Future<List<PendingReportDraft>> listForUser(String id) async =>
      rows.where((r) => r.reporterId == id).toList();
  @override
  Future<PendingReportDraft?> getById(String id) async {
    for (final r in rows) {
      if (r.localId == id) return r;
    }
    return null;
  }

  @override
  Future<void> remove(String id) async =>
      rows.removeWhere((r) => r.localId == id);
}

class LocalSync extends OfflineSyncService {
  LocalSync() : super(safeMode: true, onlineProbe: () async => false);
  @override
  Future<OutboxFlushSummary> flushPendingReports(String userId) async =>
      const OutboxFlushSummary(
        syncedReports: [],
        failedDrafts: [],
        remainingCount: 2,
      );
}

void main() {
  setUpAll(() async {
    final font = FontLoader('LibreFranklin');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      font.addFont(
        rootBundle.load(
          'assets/fonts/libre_franklin/LibreFranklin-$weight.ttf',
        ),
      );
    }
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  late MemoryQueue queue;
  late StudentOfflineServices services;
  setUp(() {
    queue = MemoryQueue();
    services = StudentOfflineServices(
      cache: OfflineCacheService(),
      queue: queue,
      sync: LocalSync(),
      currentUserId: () => 'account-a',
    );
  });
  Widget host(Widget page, String language, Brightness brightness) =>
      RepaintBoundary(
        key: const ValueKey('student-preview'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: campusTheme(brightness: brightness),
          locale: Locale(language),
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: const [
            CampusStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: page),
        ),
      );

  testWidgets(
    'long offline outbox is lazy and sync preserves scroll position',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      queue.rows = List.generate(
        40,
        (index) => PendingReportDraft(
          localId: 'scroll-$index',
          reporterId: 'account-a',
          categoryKey: 'lighting',
          title: 'Saved report $index',
          location: 'Library entrance',
          description: 'The light is broken.',
          photos: const [],
          syncStatus: PendingReportSyncStatus.queued,
          retryCount: 0,
          createdAt: DateTime(2027, 1, 1),
          updatedAt: DateTime(2027, 1, 1),
        ),
      );
      final controller = StudentOutboxController(
        studentId: 'account-a',
        services: services,
        onSynced: (_) {},
        pollInterval: const Duration(hours: 1),
      );
      final vm = MyReportsViewModel(currentStudentId: 'account-a', reports: []);
      addTearDown(controller.dispose);
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        host(
          MyReportsPage(viewModel: vm, outbox: controller),
          'en',
          Brightness.dark,
        ),
      );
      await tester.pumpAndSettle();
      final cards = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith('outbox-card-'),
      );
      expect(cards.evaluate().length, lessThan(10));
      expect(find.text('Saved report 39'), findsNothing);
      final scroll = find.byKey(const ValueKey('my-reports-scroll'));
      final scrollable = find
          .descendant(of: scroll, matching: find.byType(Scrollable))
          .first;
      await tester.drag(scroll, const Offset(0, -650));
      await tester.pumpAndSettle();
      final position = tester.state<ScrollableState>(scrollable).position;
      final offset = position.pixels;
      expect(offset, greaterThan(0));
      await controller.reload();
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(offset, 0.1));
      await tester.scrollUntilVisible(
        find.text('Saved report 39'),
        550,
        scrollable: scrollable,
        maxScrolls: 60,
      );
      await tester.pumpAndSettle();
      expect(find.text('Saved report 39'), findsOneWidget);
      expect(cards.evaluate().length, lessThan(10));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final language in ['en', 'ms', 'zh']) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'offline report list keeps queued reports outside totals in $language $brightness',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 1.6;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final controller = StudentOutboxController(
            studentId: 'account-a',
            services: services,
            onSynced: (_) {},
            pollInterval: const Duration(hours: 1),
          );
          final vm = MyReportsViewModel(
            currentStudentId: 'account-a',
            reports: const [],
            offline: true,
            lastUpdated: DateTime(2027, 1, 1, 10, 42),
          );
          addTearDown(controller.dispose);
          addTearDown(vm.dispose);
          await tester.pumpWidget(
            host(
              MyReportsPage(viewModel: vm, outbox: controller),
              language,
              brightness,
            ),
          );
          await tester.pumpAndSettle();
          final panel = find.byKey(const ValueKey('student-report-outbox'));
          await tester.ensureVisible(panel);
          await tester.pumpAndSettle();
          expect(panel, findsOneWidget);
          expect(vm.submittedReports, isEmpty);
          expect(vm.resolutionPercentage, isNull);
          expect(controller.drafts, hasLength(2));
          final saved = find.text('Saved light report');
          await tester.ensureVisible(saved);
          await tester.pumpAndSettle();
          await tester.tap(saved);
          await tester.pumpAndSettle();
          expect(find.text('The light is broken.'), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'queued report cards retain safe review and removal actions in $brightness',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = StudentOutboxController(
          studentId: 'account-a',
          services: services,
          onSynced: (_) {},
          pollInterval: const Duration(hours: 1),
        );
        final vm = MyReportsViewModel(
          currentStudentId: 'account-a',
          reports: [],
          offline: true,
        );
        addTearDown(controller.dispose);
        addTearDown(vm.dispose);
        await tester.pumpWidget(
          host(
            MyReportsPage(viewModel: vm, outbox: controller),
            'en',
            brightness,
          ),
        );
        await tester.pumpAndSettle();
        final review = find.byKey(
          const ValueKey('outbox-review-local-uncertain'),
        );
        await tester.ensureVisible(review);
        await tester.pumpAndSettle();
        await tester.tap(review);
        await tester.pumpAndSettle();
        expect(
          find.text(CampusStrings.translations['offlineRetryTitle']!.first),
          findsOneWidget,
        );
        expect(
          find.text(CampusStrings.translations['offlineRetryUncertain']!.first),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(queue.rows, hasLength(2));
        final menu = find.byKey(const ValueKey('outbox-actions-local-queued'));
        await tester.ensureVisible(menu);
        await tester.pumpAndSettle();
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(CampusStrings.translations['offlineRemove']!.first),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(CampusStrings.translations['offlineRemoveTitle']!.first),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(queue.rows, hasLength(2));
        expect(vm.submittedReports, isEmpty);
        expect(tester.takeException(), isNull);
        tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byKey(const ValueKey('my-reports-scroll')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await capturePreview(tester, 'queued_report_cards_${brightness.name}');
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'offline save has its own receipt and does not fabricate a report number',
    (tester) async {
      final gateway = FakeSubmission()
        ..submissionError = StudentReportQueued(pending());
      final vm = ReportSubmissionViewModel(
        studentId: 'account-a',
        gateway: gateway,
        sessionActive: () => true,
      );
      await tester.pumpWidget(
        host(ReportSubmissionPage(viewModel: vm), 'en', Brightness.light),
      );
      await tester.pumpAndSettle();
      await fill(tester);
      await press(tester, 'submit-report');
      await press(tester, 'confirm-submit-report');
      expect(find.text('Saved on this device'), findsOneWidget);
      expect(find.byKey(const ValueKey('queued-view-reports')), findsOneWidget);
      expect(find.byKey(const ValueKey('submitted-report-id')), findsNothing);
      expect(vm.confirmed, isNull);
      expect(vm.unconfirmed, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'sign-out warns about unsent reports and cancel preserves the session',
    (tester) async {
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          offlineServices: services,
          accountPreferences: (id) => StudentPreferences(
            studentId: id,
            readString: (_) async => null,
            writeString: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tapKey(tester, 'student-settings');
      await tester.ensureVisible(find.text('Sign out').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out').last);
      await tester.pumpAndSettle();
      await tapKey(tester, 'confirm-sign-out');
      expect(find.text('Unsent reports on this device'), findsOneWidget);
      expect(auth.logouts, 0);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(auth.logouts, 0);
      expect(queue.rows, hasLength(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
