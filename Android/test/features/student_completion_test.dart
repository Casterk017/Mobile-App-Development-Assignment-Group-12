import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_recovery.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/widgets/report_evidence_editor.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/sign_in/views/password_recovery_pages.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/models/report_evidence.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/models/report_draft.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/data/report_device_evidence.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/data/student_report_submission_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/view_models/report_submission_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/views/report_submission_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/data/student_attachment_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/widgets/report_attachments_panel.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/dashboard/data/campus_contacts.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/dashboard/views/safety_help.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_screen.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/map_controller.dart';

import 'student_auth_test.dart' show FakeAuth, student;
import 'student_chat_ui_test.dart' show tapKey;
import 'student_report_submission_test.dart'
    show FakeSubmission, SubmissionService, CategoriesService, draft;
import 'student_map_integration_test.dart' show FakePins, FakeLocation, repo;

Uint8List png() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jN90AAAAASUVORK5CYII=',
);

class Picker implements ReportMediaPicker {
  List<ReportPhoto> selection = [];
  bool fail = false;
  Completer<List<ReportPhoto>>? pending;
  @override
  Future<List<ReportPhoto>> pick(
    int remaining, {
    ReportPhotoSource source = ReportPhotoSource.gallery,
  }) async {
    if (fail) throw StateError('picker');
    return pending == null ? selection : pending!.future;
  }
}

class Gps implements ReportLocationSource {
  Object? error;
  Completer<ReporterLocation>? pending;
  @override
  Future<ReporterLocation> capture({bool Function()? active}) async {
    if (error != null) throw error!;
    return pending == null
        ? ReporterLocation(
            latitude: 2.341,
            longitude: 111.845,
            accuracy: 8,
            capturedAt: DateTime.now(),
          )
        : pending!.future;
  }
}

class Recovery implements StudentRecoveryGateway {
  final events = StreamController<bool>.broadcast(sync: true);
  bool pending = false, fail = false;
  int requests = 0, updates = 0;
  void Function()? signedOut;
  Completer<void>? updating;
  @override
  Stream<bool> get recoveryEvents => events.stream;
  Completer<bool>? restoring;
  @override
  Future<bool> restorePending() async =>
      restoring == null ? pending : restoring!.future;
  @override
  Future<void> requestEmail(String email) async {
    requests++;
    if (fail) throw StateError('email');
  }

  @override
  Future<void> updatePassword(String password) async {
    updates++;
    if (fail) throw StateError('reset');
    if (updating != null) await updating!.future;
    pending = false;
    signedOut?.call();
    events.add(false);
  }

  @override
  Future<void> cancel() async {
    pending = false;
    signedOut?.call();
    events.add(false);
  }
}

class Photos implements StudentAttachmentGateway {
  bool fail = false;
  int calls = 0;
  List<Uri> urls = [];
  Completer<List<Uri>>? pending;
  @override
  Future<List<Uri>> load(String studentId, String reportId) async {
    calls++;
    if (fail) throw StateError('storage');
    return pending == null ? urls : pending!.future;
  }
}

class Dialer implements CampusDialer {
  final called = <String>[];
  @override
  Future<void> open(String number) async {
    called.add(number);
  }
}

class AttachmentService extends ReportService {
  String owner = 'account-a';
  List<String> paths = [];
  int signs = 0;
  @override
  Future<IncidentReportModel?> getReportById(String id) async =>
      IncidentReportModel(
        id: id,
        reportCode: 'UTS-1',
        reporterId: owner,
        categoryKey: 'lighting',
        title: 'Light',
        location: 'Library',
        description: 'Details',
        status: DbReportStatus.pending,
        isGpsVerified: false,
        attachmentPaths: paths,
        createdAt: DateTime(2026),
        submittedAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
  @override
  Future<List<String>> getAttachmentSignedUrls(
    List<String> input, {
    int expiresInSeconds = 3600,
  }) async {
    signs++;
    return input
        .map((_) => 'https://example.test/private/photo?token=temporary')
        .toList();
  }
}

Widget host(Widget child, {String language = 'en'}) => MaterialApp(
  theme: campusTheme(),
  locale: Locale(language),
  supportedLocales: LocaleController.supportedLocales,
  localizationsDelegates: const [
    CampusStrings.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: child),
);
void main() {
  test('photo validation rejects wrong formats and oversized bytes', () {
    expect(
      () => ReportPhoto(name: 'text.jpg', bytes: Uint8List.fromList([1, 2, 3])),
      throwsA(isA<ReportEvidenceProblem>()),
    );
    expect(
      () => ReportPhoto(
        name: 'big.jpg',
        bytes: Uint8List(ReportPhoto.maxBytes + 1),
      ),
      throwsA(isA<ReportEvidenceProblem>()),
    );
    expect(
      ReportPhoto(name: 'photo.png', bytes: png()).contentType,
      'image/png',
    );
  });
  test('picker supports cancellation, duplicate prevention, removal, limits and errors', () async {
    final picker = Picker();
    final vm = ReportSubmissionViewModel(
      studentId: 'account-a',
      gateway: FakeSubmission(),
      sessionActive: () => true,
      mediaPicker: picker,
    );
    addTearDown(vm.dispose);
    await vm.pickPhotos();
    expect(vm.photos, isEmpty);
    picker.selection = [
      ReportPhoto(name: 'a.png', bytes: png()),
      ReportPhoto(name: 'same.png', bytes: png()),
    ];
    await vm.pickPhotos();
    expect(vm.photos.length, 1);
    vm.removePhoto(vm.photos.single);
    expect(vm.photos, isEmpty);
    picker.selection = List.generate(
      6,
      (i) => ReportPhoto(name: '$i.png', bytes: png()),
    );
    await vm.pickPhotos();
    expect(vm.photos, isEmpty);
    expect(vm.evidenceError, 'photoLimit');
    picker.fail = true;
    await vm.pickPhotos();
    expect(vm.evidenceError, 'photoPickFailed');
  });
  test('late photo selection cannot populate a disposed account', () async {
    final picker = Picker()..pending = Completer<List<ReportPhoto>>();
    final vm = ReportSubmissionViewModel(
      studentId: 'account-a',
      gateway: FakeSubmission(),
      sessionActive: () => true,
      mediaPicker: picker,
    );
    final pending = vm.pickPhotos();
    vm.dispose();
    picker.pending!.complete([ReportPhoto(name: 'a.png', bytes: png())]);
    await pending;
    expect(vm.photos, isEmpty);
  });
  test(
    'GPS is optional and denied permission does not prevent submission',
    () async {
      final source = Gps()..error = const ReportEvidenceProblem('gpsDenied');
      final gateway = FakeSubmission();
      final vm = ReportSubmissionViewModel(
        studentId: 'account-a',
        gateway: gateway,
        sessionActive: () => true,
        locationSource: source,
      );
      addTearDown(vm.dispose);
      await vm.loadCategories();
      await vm.captureLocation();
      expect(vm.reporterLocation, isNull);
      expect(vm.locationError, 'gpsDenied');
      expect(await vm.submit(draft), isTrue);
    },
  );
  test(
    'removing GPS cancels a pending capture and stale GPS requires recapture',
    () async {
      final source = Gps()..pending = Completer<ReporterLocation>();
      final vm = ReportSubmissionViewModel(
        studentId: 'account-a',
        gateway: FakeSubmission(),
        sessionActive: () => true,
        locationSource: source,
      );
      addTearDown(vm.dispose);
      await vm.loadCategories();
      final pending = vm.captureLocation();
      vm.removeLocation();
      source.pending!.complete(
        ReporterLocation(
          latitude: 2,
          longitude: 105,
          accuracy: 5,
          capturedAt: DateTime.now(),
        ),
      );
      await pending;
      expect(vm.reporterLocation, isNull);
      final old = ReporterLocation(
        latitude: 2,
        longitude: 105,
        accuracy: 5,
        capturedAt: DateTime.now().subtract(const Duration(minutes: 6)),
      );
      expect(
        await vm.submit(
          ReportDraft(
            title: draft.title,
            categoryKey: draft.categoryKey,
            location: draft.location,
            description: draft.description,
            reporterLocation: old,
          ),
        ),
        isFalse,
      );
      expect(vm.locationError, 'gpsExpired');
    },
  );
  test('upload adapter preserves incident pin separately from reporter GPS and sends actual MIME', () async {
    final service = SubmissionService();
    final gateway = SupabaseStudentReportSubmissionGateway(
      reports: service,
      categories: CategoriesService(),
      currentStudentId: () => 'account-a',
    );
    await gateway.submit(
      'account-a',
      ReportDraft(
        title: draft.title,
        categoryKey: draft.categoryKey,
        location: draft.location,
        description: draft.description,
        pinId: 'library-pin',
        photos: [ReportPhoto(name: 'photo.png', bytes: png())],
        reporterLocation: ReporterLocation(
          latitude: 2.34,
          longitude: 111.84,
          accuracy: 5,
          capturedAt: DateTime.now(),
        ),
      ),
    );
    expect(service.pinId, 'library-pin');
    expect(service.lat, 2.34);
    expect(service.lng, 111.84);
    expect(service.attachmentsCount, 1);
  });
  test(
    'attachment gateway verifies report ownership before signing any URL',
    () async {
      final service = AttachmentService()..paths = ['account-a/photo.png'];
      var id = 'account-a';
      final gateway = SupabaseStudentAttachmentGateway(
        service: service,
        currentStudentId: () => id,
      );
      expect((await gateway.load('account-a', 'r')).length, 1);
      expect(service.signs, 1);
      service.owner = 'other';
      await expectLater(gateway.load('account-a', 'r'), throwsStateError);
      expect(service.signs, 1);
      id = 'other';
      await expectLater(gateway.load('account-a', 'r'), throwsStateError);
    },
  );
  test(
    'recovery requires a recovery session and does not update on normal login',
    () async {
      final gateway = Recovery();
      final controller = StudentRecoveryController(gateway);
      addTearDown(controller.dispose);
      addTearDown(gateway.events.close);
      await controller.restore();
      await expectLater(controller.update('password123'), throwsStateError);
      expect(gateway.updates, 0);
      gateway.events.add(true);
      expect(controller.required, isTrue);
      await controller.update('password123');
      expect(controller.completed, isTrue);
      expect(gateway.updates, 1);
    },
  );
  test(
    'failed reset preserves recovery and permits retry; cancel closes recovery',
    () async {
      final gateway = Recovery()
        ..pending = true
        ..fail = true;
      final controller = StudentRecoveryController(gateway);
      addTearDown(controller.dispose);
      addTearDown(gateway.events.close);
      await controller.restore();
      await expectLater(controller.update('password123'), throwsStateError);
      expect(controller.required, isTrue);
      expect(controller.failed, isTrue);
      gateway.fail = false;
      await controller.cancel();
      expect(controller.required, isFalse);
    },
  );
  testWidgets(
    'forgot password validates email and gives a non-enumerating success message',
    (tester) async {
      final auth = FakeAuth();
      final recovery = Recovery();
      addTearDown(auth.events.close);
      addTearDown(recovery.events.close);
      await tester.pumpWidget(MyApp(auth: auth, recoveryGateway: recovery));
      await tester.pumpAndSettle();
      await tapKey(tester, 'forgot-password');
      await tester.enterText(
        find.byKey(const ValueKey('recovery-email')),
        'not-an-email',
      );
      await tapKey(tester, 'send-recovery-email');
      expect(recovery.requests, 0);
      await tester.enterText(
        find.byKey(const ValueKey('recovery-email')),
        'student@example.test',
      );
      await tapKey(tester, 'send-recovery-email');
      expect(recovery.requests, 1);
      expect(
        find.text(CampusStrings.translations['resetEmailSent']!.first),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'recovery event removes student UI, validates matching passwords and returns to login',
    (tester) async {
      final auth = FakeAuth()..restored = student();
      final recovery = Recovery()..signedOut = () => auth.events.add(null);
      addTearDown(auth.events.close);
      addTearDown(recovery.events.close);
      await tester.pumpWidget(MyApp(auth: auth, recoveryGateway: recovery));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('nav-home')), findsOneWidget);
      recovery.pending = true;
      recovery.events.add(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('nav-home')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('recovery-new-password')),
        'password123',
      );
      await tester.enterText(
        find.byKey(const ValueKey('recovery-confirm-password')),
        'wrong',
      );
      await tapKey(tester, 'save-recovery-password');
      expect(recovery.updates, 0);
      await tester.enterText(
        find.byKey(const ValueKey('recovery-confirm-password')),
        'password123',
      );
      await tapKey(tester, 'save-recovery-password');
      expect(recovery.updates, 1);
      await tapKey(tester, 'recovery-back-login');
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
    },
  );
  testWidgets('media and GPS controls show selection and removal in the form', (
    tester,
  ) async {
    final picker = Picker()
      ..selection = [ReportPhoto(name: 'p.png', bytes: png())];
    final vm = ReportSubmissionViewModel(
      studentId: 'account-a',
      gateway: FakeSubmission(),
      sessionActive: () => true,
      mediaPicker: picker,
      locationSource: Gps(),
    );
    await tester.pumpWidget(host(ReportSubmissionPage(viewModel: vm)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('add-report-photos')),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ReportSubmissionPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tapKey(tester, 'add-report-photos');
    await tapKey(tester, 'report-photo-gallery');
    expect(vm.photos.length, 1);
    await tapKey(tester, 'remove-report-photo-0');
    expect(vm.photos, isEmpty);
    await tapKey(tester, 'capture-report-gps');
    expect(vm.reporterLocation, isNotNull);
    await tapKey(tester, 'remove-report-gps');
    expect(vm.reporterLocation, isNull);
  });
  testWidgets(
    'attachment error retries and pending response is ignored after route disposal',
    (tester) async {
      final gateway = Photos()..fail = true;
      await tester.pumpWidget(
        host(
          StudentAttachmentScope(
            studentId: 'account-a',
            gateway: gateway,
            child: const ReportAttachmentsPanel(reportId: 'r'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('retry-report-photos')), findsOneWidget);
      gateway.fail = false;
      await tapKey(tester, 'retry-report-photos');
      expect(gateway.calls, 2);
      expect(
        find.text(CampusStrings.translations['noAttachment']!.first),
        findsOneWidget,
      );
      gateway.pending = Completer<List<Uri>>();
      await tester.pumpWidget(
        host(
          StudentAttachmentScope(
            studentId: 'account-a',
            gateway: gateway,
            child: const ReportAttachmentsPanel(reportId: 'new'),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      gateway.pending!.complete([]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('photo viewer opens and refreshes a failed private image link', (
    tester,
  ) async {
    final gateway = Photos()..urls = [Uri.parse('https://example.test/photo')];
    await tester.pumpWidget(
      host(
        StudentAttachmentScope(
          studentId: 'account-a',
          gateway: gateway,
          child: const ReportAttachmentsPanel(reportId: 'r'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final photo = find.byKey(const ValueKey('view-report-photo-0'));
    expect(photo, findsOneWidget);
    // The test transport rejects the image; activate the thumbnail outside its retry button.
    tester.widget<InkWell>(photo).onTap!();
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(
      find.text(CampusStrings.translations['refreshPhotos']!.first).last,
    );
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(gateway.calls, 2);
  });
  testWidgets('cold recovery restore hides student navigation until checked', (
    tester,
  ) async {
    final auth = FakeAuth()..restored = student();
    final recovery = Recovery()..restoring = Completer<bool>();
    await tester.pumpWidget(MyApp(auth: auth, recoveryGateway: recovery));
    await tester.pump();
    expect(find.byKey(const ValueKey('nav-home')), findsNothing);
    recovery.restoring!.complete(true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('recovery-new-password')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-home')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await recovery.events.close();
  });
  for (final language in ['en', 'ms', 'zh']) {
    testWidgets(
      'evidence and reset controls fit small screen with enlarged $language text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final vm = ReportSubmissionViewModel(
          studentId: 'account-a',
          gateway: FakeSubmission(),
          sessionActive: () => true,
          mediaPicker: Picker(),
          locationSource: Gps(),
        );
        await tester.pumpWidget(
          host(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.5),
              ),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ReportEvidenceEditor(vm: vm),
                ),
              ),
            ),
            language: language,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final recovery = Recovery()..pending = true;
        final controller = StudentRecoveryController(recovery);
        await controller.restore();
        await tester.pumpWidget(
          host(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.5),
              ),
              child: ResetPasswordPage(controller: controller),
            ),
            language: language,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        vm.dispose();
        controller.dispose();
        await recovery.events.close();
      },
    );
  }
  testWidgets('contact action opens dialer only after explicit confirmation', (
    tester,
  ) async {
    final dialer = Dialer();
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showSafetyHelp(
              context,
              contacts: officialCampusContacts(dialer: dialer),
            ),
            child: const Text('Help'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();
    final danger = tester.widget<Material>(
      find.byKey(const ValueKey('immediate-danger-panel')),
    );
    final colors = Theme.of(
      tester.element(find.byKey(const ValueKey('immediate-danger-panel'))),
    ).colorScheme;
    expect(danger.color, colors.errorContainer);
    expect((danger.shape! as RoundedRectangleBorder).side.color, colors.error);
    await tester.tap(find.text('Malaysia emergency services'));
    await tester.pumpAndSettle();
    expect(dialer.called, isEmpty);
    await tapKey(tester, 'confirm-open-dialer');
    expect(dialer.called, ['999']);
    final demoCall = find.byKey(const ValueKey('call-campus-0000000000'));
    await tester.ensureVisible(demoCall);
    await tester.tap(demoCall);
    await tester.pumpAndSettle();
    expect(
      find.text('Demo number only. No call is available.'),
      findsOneWidget,
    );
    expect(dialer.called, ['999']);
    expect(find.byKey(const ValueKey('confirm-open-dialer')), findsNothing);
    expect(find.textContaining('Office contact published'), findsNothing);
  });
  for (final language in ['en', 'ms', 'zh']) {
    testWidgets('Map localization follows $language and keeps retry usable', (
      tester,
    ) async {
      final source = FakeLocation()..enabled = false;
      final controller = MapController(
        repository: repo(FakePins()),
        location: source,
        autoStart: false,
      );
      await tester.pumpWidget(
        host(
          CampusMapScreen(
            controller: controller,
            mapBuilder: (_, _) => const SizedBox(),
          ),
          language: language,
        ),
      );
      await tester.pumpAndSettle();
      final index = ['en', 'ms', 'zh'].indexOf(language);
      expect(
        find.text(CampusStrings.translations['campusMapTitle']![index]),
        findsOneWidget,
      );
      expect(
        find.text(CampusStrings.translations['mapLocationOff']![index]),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await source.stream.close();
    });
  }
}
