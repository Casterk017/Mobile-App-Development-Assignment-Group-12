import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/models/report_evidence.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/view_models/report_submission_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/widgets/report_location_editor.dart';

import 'student_completion_test.dart' show Gps, Picker, host;
import 'student_report_submission_test.dart' show FakeSubmission;

void main() {
  late Gps source;
  late ReportSubmissionViewModel vm;
  setUp(() {
    source = Gps();
    vm = ReportSubmissionViewModel(
      studentId: 'account-a',
      gateway: FakeSubmission(),
      sessionActive: () => true,
      locationSource: source,
      mediaPicker: Picker()..fail = true,
    );
  });
  tearDown(() => vm.dispose());

  Future<void> mount(WidgetTester tester) => tester.pumpWidget(
    host(
      ListenableBuilder(
        listenable: vm,
        builder: (context, _) => ReportLocationEditor(vm: vm),
      ),
    ),
  );
  Finder action(String key) => find.byKey(ValueKey(key));

  testWidgets('GPS action loads, attaches and removes the actual capture', (
    tester,
  ) async {
    source.pending = Completer<ReporterLocation>();
    await mount(tester);
    await tester.tap(action('capture-report-gps'));
    await tester.pump();
    expect(find.text('Getting location...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(action('capture-report-gps'), findsNothing);
    final fix = ReporterLocation(
      latitude: 2.341,
      longitude: 111.845,
      accuracy: 8,
      capturedAt: DateTime.now(),
    );
    source.pending!.complete(fix);
    await tester.pumpAndSettle();
    expect(find.text('Location attached'), findsOneWidget);
    expect(vm.reporterLocation, same(fix));
    await tester.tap(action('remove-report-gps'));
    await tester.pumpAndSettle();
    expect(vm.reporterLocation, isNull);
    expect(find.text('Get location'), findsOneWidget);
  });

  testWidgets('cancel ignores a late capture and permission error can retry', (
    tester,
  ) async {
    source.pending = Completer<ReporterLocation>();
    await mount(tester);
    await tester.tap(action('capture-report-gps'));
    await tester.pump();
    await tester.tap(action('remove-report-gps'));
    await tester.pump();
    source.pending!.complete(
      ReporterLocation(
        latitude: 2,
        longitude: 111,
        accuracy: 8,
        capturedAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();
    expect(vm.reporterLocation, isNull);
    source.pending = null;
    source.error = const ReportEvidenceProblem('gpsDenied');
    await tester.tap(action('capture-report-gps'));
    await tester.pumpAndSettle();
    expect(action('report-gps-error'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(vm.evidenceError, isNull);
    source.error = null;
    await tester.tap(action('capture-report-gps'));
    await tester.pumpAndSettle();
    expect(action('report-gps-error'), findsNothing);
    expect(find.text('Location attached'), findsOneWidget);
  });

  test(
    'photo actions preserve GPS errors and GPS actions preserve photo errors',
    () async {
      source.error = const ReportEvidenceProblem('gpsDenied');
      await vm.captureLocation();
      await vm.pickPhotos();
      expect(vm.locationError, 'gpsDenied');
      expect(vm.evidenceError, 'photoPickFailed');
      source.error = null;
      await vm.captureLocation();
      expect(vm.locationError, isNull);
      expect(vm.evidenceError, 'photoPickFailed');
      vm.removeLocation();
      expect(vm.evidenceError, 'photoPickFailed');
    },
  );
}
