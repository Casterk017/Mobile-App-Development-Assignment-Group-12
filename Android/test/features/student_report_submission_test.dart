import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/navigation/map_external_bridges.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/pin_details_sheet.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/data/models.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/data/student_reports_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/models/report_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/view_models/my_reports_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/data/student_report_submission_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/models/report_draft.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/view_models/report_submission_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/views/report_submission_page.dart';

import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/widgets/report_submission_receipt.dart';

import 'student_auth_test.dart' show FakeAuth, student;
import 'student_chat_ui_test.dart' show tapKey;

const draft = ReportDraft(
  title: 'Broken library light',
  categoryKey: 'lighting',
  location: 'Library entrance',
  description: 'The entrance light is not working.',
);
ReportUiModel report(ReportDraft draft, {String owner = 'account-a'}) =>
    ReportUiModel(
      id: 'UTS-123',
      databaseId: 'server-report',
      studentId: owner,
      title: draft.title,
      categoryKey: draft.categoryKey,
      location: draft.location,
      description: draft.description,
      createdAt: DateTime(2026),
      submittedAt: DateTime(2026),
      status: ReportStatus.pending,
    );

class FakeSubmission
    implements StudentReportSubmissionGateway, StudentReportsGateway {
  final sent = <ReportDraft>[];
  final records = <ReportUiModel>[];
  int reads = 0;
  bool fail = false,
      failCategories = false,
      emptyCategories = false,
      saveBeforeFailure = false;
  Object? submissionError;
  Completer<ReportUiModel>? pending;
  @override
  Future<List<ReportCategoryOption>> categories(String id) async {
    if (failCategories) throw StateError('offline');
    return emptyCategories
        ? []
        : [const ReportCategoryOption('lighting', 'Lighting issue')];
  }

  @override
  Future<ReportUiModel> submit(String id, ReportDraft value) async {
    sent.add(value);
    final row = report(value, owner: id);
    if (saveBeforeFailure) records.add(row);
    if (submissionError != null) throw submissionError!;
    if (fail) throw StateError('response lost');
    if (!saveBeforeFailure) records.add(row);
    return pending == null ? row : pending!.future;
  }

  @override
  Future<List<ReportUiModel>> load(String id) async {
    reads++;
    return List.of(records);
  }
}

class SubmissionService extends ReportService {
  String? pinId, categoryKey, title, location, description;
  double? lat, lng;
  int attachmentsCount = -1;
  int calls = 0;
  @override
  Future<IncidentReportModel> submitReport({
    String? pinId,
    required String categoryKey,
    required String title,
    required String location,
    required String description,
    double? reporterLat,
    double? reporterLng,
    List<ReportAttachmentUpload> attachments = const [],
  }) async {
    calls++;
    this.pinId = pinId;
    this.categoryKey = categoryKey;
    this.title = title;
    this.location = location;
    this.description = description;
    lat = reporterLat;
    lng = reporterLng;
    attachmentsCount = attachments.length;
    return IncidentReportModel(
      id: 'server-report',
      reportCode: 'UTS-123',
      reporterId: 'account-a',
      pinId: pinId,
      categoryKey: categoryKey,
      title: title,
      location: location,
      description: description,
      status: DbReportStatus.pending,
      isGpsVerified: false,
      attachmentPaths: [],
      createdAt: DateTime(2026),
      submittedAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
  }
}

class CategoriesService extends CategoryService {
  @override
  Future<List<CategoryMappingModel>> getActiveReportCategories() async => [
    CategoryMappingModel(
      categoryKey: 'lighting',
      createdAt: DateTime(2026),
      displayLabel: 'Lighting issue',
      department: AdminDepartment.facilities,
      isActive: true,
    ),
    CategoryMappingModel(
      categoryKey: 'inactive',
      createdAt: DateTime(2026),
      displayLabel: 'Disabled',
      department: AdminDepartment.facilities,
      isActive: false,
    ),
  ];
}

Future<void> openReportFromPin(WidgetTester tester) async {
  final context = tester.element(
    find.byKey(const ValueKey('map-report-instruction')),
  );
  MapReportHost.of(context)!.onReport!(
    const MapReportLocation(
      pinId: 'test-pin',
      blockName: 'Library',
      sectionTitle: 'Entrance',
      lat: 2.3415,
      lng: 111.846,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> fill(WidgetTester tester, {bool manualLocation = true}) async {
  await tester.enterText(
    find.byKey(const ValueKey('report-title-input')),
    draft.title,
  );
  final category = find.byType(DropdownButtonFormField<String>);
  await tester.ensureVisible(category);
  await tester.tap(category);
  await tester.pumpAndSettle();
  await tester.tap(
    find
        .text(CampusStrings.translations['lighting']?.first ?? 'Lighting issue')
        .last,
  );
  await tester.pumpAndSettle();
  if (manualLocation &&
      !tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const ValueKey('report-location-input')),
              matching: find.byType(TextField),
            ),
          )
          .readOnly) {
    await tester.enterText(
      find.byKey(const ValueKey('report-location-input')),
      draft.location,
    );
  }
  await tester.enterText(
    find.byKey(const ValueKey('report-description-input')),
    draft.description,
  );
}

void main() {
  test('service adapter loads active categories and submits selected pin without invented GPS or attachments', () async {
    final service = SubmissionService();
    var identity = 'account-a';
    final gateway = SupabaseStudentReportSubmissionGateway(
      reports: service,
      categories: CategoriesService(),
      currentStudentId: () => identity,
    );
    expect((await gateway.categories('account-a')).map((c) => c.key), [
      'lighting',
    ]);
    const selected = ReportDraft(
      title: '  Light  ',
      categoryKey: 'lighting',
      location: ' Library ',
      description: ' Broken light ',
      pinId: 'server-pin',
    );
    final saved = await gateway.submit('account-a', selected);
    expect(service.title, 'Light');
    expect(service.pinId, 'server-pin');
    expect(service.lat, isNull);
    expect(service.lng, isNull);
    expect(service.attachmentsCount, 0);
    expect(saved.status, ReportStatus.pending);
    expect(saved.id, 'UTS-123');
    identity = 'account-b';
    await expectLater(gateway.submit('account-a', selected), throwsStateError);
    expect(service.calls, 1);
  });
  test(
    'validates schema lengths and does not submit unknown categories',
    () async {
      final gateway = FakeSubmission();
      final vm = ReportSubmissionViewModel(
        studentId: 'account-a',
        gateway: gateway,
        sessionActive: () => true,
      );
      addTearDown(vm.dispose);
      await vm.loadCategories();
      expect(
        await vm.submit(
          ReportDraft(
            title: 'x' * 121,
            categoryKey: 'lighting',
            location: 'Library',
            description: 'detail',
          ),
        ),
        isFalse,
      );
      expect(
        await vm.submit(
          const ReportDraft(
            title: 'Title',
            categoryKey: 'missing',
            location: 'Library',
            description: 'detail',
          ),
        ),
        isFalse,
      );
      expect(
        await vm.submit(
          const ReportDraft(
            title: 'Title',
            categoryKey: 'lighting',
            location: 'Library',
            description: 'Bad\u0000text',
          ),
        ),
        isFalse,
      );
      expect(gateway.sent, isEmpty);
    },
  );
  test(
    'double tap and repeated submit after confirmation cause only one mutation',
    () async {
      final gateway = FakeSubmission()..pending = Completer<ReportUiModel>();
      final vm = ReportSubmissionViewModel(
        studentId: 'account-a',
        gateway: gateway,
        sessionActive: () => true,
      );
      addTearDown(vm.dispose);
      await vm.loadCategories();
      final pending = vm.submit(draft);
      expect(await vm.submit(draft), isFalse);
      expect(gateway.sent.length, 1);
      gateway.pending!.complete(report(draft));
      expect(await pending, isTrue);
      expect(await vm.submit(draft), isFalse);
      expect(gateway.sent.length, 1);
    },
  );
  test('uncertain response never auto-retries or creates a failed processing status', () async {
    final gateway = FakeSubmission()..fail = true;
    final vm = ReportSubmissionViewModel(
      studentId: 'account-a',
      gateway: gateway,
      sessionActive: () => true,
    );
    addTearDown(vm.dispose);
    await vm.loadCategories();
    expect(await vm.submit(draft), isFalse);
    expect(vm.unconfirmed, isTrue);
    expect(vm.confirmed, isNull);
    expect(await vm.submit(draft), isFalse);
    expect(gateway.sent.length, 1);
    gateway.fail = false;
    expect(await vm.submit(draft, retryAcknowledged: true), isTrue);
    expect(gateway.sent.length, 2);
  });
  test(
    'submission diagnostics expose the database code without private payloads',
    () async {
      final messages = <String>[];
      final original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) messages.add(message);
      };
      addTearDown(() => debugPrint = original);
      final gateway = FakeSubmission()
        ..submissionError = const DatabaseException(
          code: '42501',
          message: 'private-report-text and private-account-details',
        );
      final vm = ReportSubmissionViewModel(
        studentId: 'account-a',
        gateway: gateway,
        sessionActive: () => true,
      );
      addTearDown(vm.dispose);
      await vm.loadCategories();
      expect(await vm.submit(draft), isFalse);
      expect(vm.unconfirmed, isTrue);
      final output = messages.join('\n');
      expect(output, contains('code=42501'));
      expect(output, isNot(contains('private-report-text')));
      expect(output, isNot(contains(draft.description)));
      expect(gateway.sent, hasLength(1));
    },
  );
  test('logout during submission drops confirmation and callbacks', () async {
    var active = true;
    var callbacks = 0;
    final gateway = FakeSubmission()..pending = Completer<ReportUiModel>();
    final vm = ReportSubmissionViewModel(
      studentId: 'account-a',
      gateway: gateway,
      sessionActive: () => active,
      onConfirmed: (_) => callbacks++,
    );
    addTearDown(vm.dispose);
    await vm.loadCategories();
    final pending = vm.submit(draft);
    active = false;
    gateway.pending!.complete(report(draft));
    expect(await pending, isFalse);
    expect(vm.confirmed, isNull);
    expect(callbacks, 0);
  });
  test('stale history reads preserve a newly confirmed report and queue a fresh read', () async {
    final initial = Completer<List<ReportUiModel>>();
    var reads = 0;
    final vm = MyReportsViewModel(
      currentStudentId: 'account-a',
      reports: [],
      loadReports: () async {
        if (++reads == 1) return initial.future;
        return [report(draft)];
      },
    );
    addTearDown(vm.dispose);
    final pending = vm.refresh();
    vm.addSubmittedReport(report(draft));
    await vm.refresh();
    initial.complete([]);
    await pending;
    await Future<void>.delayed(Duration.zero);
    expect(reads, 2);
    expect(vm.studentReports.single.id, 'UTS-123');
    expect(vm.count(ReportStatus.pending), 1);
  });
  testWidgets(
    'Home validates and confirms once, shows receipt, then refreshes My Reports',
    (tester) async {
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      final gateway = FakeSubmission();
      await tester.pumpWidget(
        MyApp(auth: auth, submissionGateway: gateway, reportsGateway: gateway),
      );
      await tester.pumpAndSettle();
      await openReportFromPin(tester);
      await tapKey(tester, 'submit-report');
      expect(gateway.sent, isEmpty);
      expect(find.text('This field is required.'), findsWidgets);
      await fill(tester);
      await tapKey(tester, 'submit-report');
      expect(gateway.sent, isEmpty);
      await tapKey(tester, 'confirm-submit-report');
      expect(gateway.sent.length, 1);
      expect(find.byKey(const ValueKey('submitted-report-id')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('submitted-report-time')),
        findsOneWidget,
      );
      expect(find.text('Your report has been received.'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('submitted-view-reports')),
        160,
        scrollable: find
            .descendant(
              of: find.byType(ReportSubmissionReceipt),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('View my reports'), findsOneWidget);
      await tapKey(tester, 'submitted-view-reports');
      expect(find.byType(ReportSubmissionPage), findsNothing);
      expect(find.text('Pending'), findsWidgets);
      expect(gateway.reads, greaterThanOrEqualTo(2));
    },
  );
  testWidgets(
    'map pin Report uses the same form with a selected location and no placeholder',
    (tester) async {
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      final gateway = FakeSubmission();
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          submissionGateway: gateway,
          reportsGateway: gateway,
          campusMapOpener: (context) {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      key: const ValueKey('test-pin'),
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        builder: (_) => PinDetailsSheet(
                          pin: BlockPinModel(
                            id: 'server-pin',
                            blockName: 'Library',
                            sectionTitle: 'Entrance',
                            description: 'Library entrance',
                            lat: 2,
                            lng: 105,
                            imageUrls: [],
                          ),
                          reportCount: 0,
                          reports: [],
                        ),
                      ),
                      child: const Text('Pin'),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      await tapKey(tester, 'open-campus-map');
      await tapKey(tester, 'test-pin');
      await tester.tap(find.byKey(const ValueKey('map-report-here')));
      await tester.pumpAndSettle();
      expect(find.text('Make Report (Placeholder)'), findsNothing);
      expect(find.byType(ReportSubmissionPage), findsOneWidget);
      final location = tester.widget<TextFormField>(
        find.byKey(const ValueKey('report-location-input')),
      );
      expect(location.controller!.text, 'Library - Entrance');
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: find.byKey(const ValueKey('report-location-input')),
                matching: find.byType(TextField),
              ),
            )
            .readOnly,
        isTrue,
      );
      await fill(tester, manualLocation: false);
      await tapKey(tester, 'submit-report');
      await tapKey(tester, 'confirm-submit-report');
      expect(gateway.sent.single.pinId, 'server-pin');
      expect(gateway.sent.single.location, 'Library - Entrance');
    },
  );
  testWidgets(
    'uncertain submission keeps draft and history check finds server-saved report without another send',
    (tester) async {
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      final gateway = FakeSubmission()
        ..fail = true
        ..saveBeforeFailure = true;
      await tester.pumpWidget(
        MyApp(auth: auth, submissionGateway: gateway, reportsGateway: gateway),
      );
      await tester.pumpAndSettle();
      await openReportFromPin(tester);
      await fill(tester);
      await tapKey(tester, 'submit-report');
      await tapKey(tester, 'confirm-submit-report');
      expect(
        find.text(
          CampusStrings.translations['reportSubmissionUnconfirmed']!.first,
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('report-title-input')),
            )
            .controller!
            .text,
        draft.title,
      );
      await tapKey(tester, 'check-report-history');
      expect(find.text('Pending'), findsWidgets);
      expect(gateway.sent.length, 1);
    },
  );
  testWidgets(
    'dirty back requires confirmation and canceling submission retains fields',
    (tester) async {
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      final gateway = FakeSubmission();
      await tester.pumpWidget(MyApp(auth: auth, submissionGateway: gateway));
      await tester.pumpAndSettle();
      await openReportFromPin(tester);
      await fill(tester);
      await tapKey(tester, 'submit-report');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(gateway.sent, isEmpty);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('discard-report')), findsOneWidget);
      await tapKey(tester, 'discard-report');
      expect(find.byType(ReportSubmissionPage), findsNothing);
    },
  );
  testWidgets('category error can retry and empty categories disable submit', (
    tester,
  ) async {
    final auth = FakeAuth()..restored = student();
    addTearDown(auth.events.close);
    final gateway = FakeSubmission()..failCategories = true;
    await tester.pumpWidget(MyApp(auth: auth, submissionGateway: gateway));
    await tester.pumpAndSettle();
    await openReportFromPin(tester);
    expect(
      find.byKey(const ValueKey('retry-report-categories')),
      findsOneWidget,
    );
    gateway.failCategories = false;
    gateway.emptyCategories = true;
    await tapKey(tester, 'retry-report-categories');
    final submit = tester.widget<FilledButton>(
      find.byKey(const ValueKey('submit-report')),
    );
    expect(submit.onPressed, isNull);
  });
  for (final language in ['en', 'ms', 'zh']) {
    testWidgets('form supports small screens, large text and $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final gateway = FakeSubmission();
      final vm = ReportSubmissionViewModel(
        studentId: 'account-a',
        gateway: gateway,
        sessionActive: () => true,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: campusTheme(brightness: Brightness.dark),
          locale: Locale(language),
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: const [
            CampusStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: ReportSubmissionPage(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('submit-report')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ReportSubmissionPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
  for (final brightness in Brightness.values) {
    for (final language in ['en', 'ms', 'zh']) {
      testWidgets('receipt supports $brightness $language and enlarged text', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        var views = 0, done = 0;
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
              body: ReportSubmissionReceipt(
                report: report(draft),
                onViewReports: () => views++,
                onDone: () => done++,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('UTS-123'), findsOneWidget);
        expect(find.text(draft.location), findsOneWidget);
        expect(
          find.byKey(const ValueKey('submitted-report-time')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('submitted-done')),
          200,
          scrollable: find
              .descendant(
                of: find.byType(ReportSubmissionReceipt),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tapKey(tester, 'submitted-view-reports');
        await tapKey(tester, 'submitted-done');
        expect(views, 1);
        expect(done, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets('standalone map bridge retains its unconnected fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => MapExternalBridges.openMakeReport(
                context,
                pinId: 'p',
                blockName: 'Library',
                sectionTitle: 'Entry',
                lat: 2,
                lng: 105,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Make Report (Placeholder)'), findsOneWidget);
  });
}
