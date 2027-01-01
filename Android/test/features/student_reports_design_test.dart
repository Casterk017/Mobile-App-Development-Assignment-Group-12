import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/models/report_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/view_models/my_reports_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/views/my_reports_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/mock/mock_reports.dart';

import 'student_design_test.dart' show DesignFixture, press;
import 'student_ui_test.dart' show capturePreview;

List<ReportUiModel> examples() => [
  for (var i = 0; i < 4; i++)
    ReportUiModel(
      id: 'UTS-012${3 - i}',
      studentId: demoStudentId,
      title: [
        'Broken walkway light',
        'Overflowing bin',
        'Damaged handrail',
        'Leaking sink',
      ][i],
      location: [
        'Library entrance',
        'Cafeteria',
        'Academic block',
        'Student centre',
      ][i],
      categoryKey: i == 1 ? 'environment' : 'facilities',
      description: 'Details provided by the student.',
      createdAt: DateTime(2026, 12, 31 - i, 10, 24),
      submittedAt: DateTime(2026, 12, 31 - i, 10, 24),
      status: ReportStatus.values[i],
      hasAttachment: i == 0,
      updates: [
        ReportUpdate(
          at: DateTime(2026, 12, 31, 11 + i, 10),
          status: ReportStatus.values[i],
          note: [
            'Awaiting review',
            'Assigned to the department',
            'Repair completed',
            'Duplicate of an existing report',
          ][i],
        ),
      ],
    ),
];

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

  test('status counts ignore the selected status but respect student, search, date and category', () {
    final vm = MyReportsViewModel(
      currentStudentId: demoStudentId,
      reports: [
        ...examples(),
        ReportUiModel(
          id: 'failed',
          studentId: demoStudentId,
          title: 'Not delivered',
          categoryKey: 'facilities',
          location: 'Library entrance',
          description: '',
          createdAt: DateTime(2026, 12, 31),
          submissionState: SubmissionState.failed,
        ),
        ReportUiModel(
          id: 'private',
          studentId: 'other-student',
          title: 'Private report',
          categoryKey: 'facilities',
          location: 'Library entrance',
          description: '',
          createdAt: DateTime(2026, 12, 31),
          submittedAt: DateTime(2026, 12, 31),
          status: ReportStatus.resolved,
        ),
      ],
    );
    addTearDown(vm.dispose);
    expect(vm.submittedReports.length, 4);
    expect(vm.resolutionPercentage, 25);
    vm.setStatus(ReportStatus.pending);
    expect(vm.visibleReports.single.id, 'UTS-0123');
    expect(vm.statusFilterReports.length, 5);
    expect(
      vm.statusFilterReports
          .where((r) => r.status == ReportStatus.resolved)
          .length,
      1,
    );
    vm.setQuery('  LIBRARY ENTRANCE  ');
    expect(vm.visibleReports.single.id, 'UTS-0123');
    expect(vm.statusFilterReports.map((r) => r.id), ['UTS-0123', 'failed']);
    vm.clearFilters();
    vm.setCategory('environment');
    expect(vm.statusFilterReports.single.id, 'UTS-0122');
    vm.clearFilters();
    vm.setDateRange(
      DateTimeRange(start: DateTime(2026, 12, 30), end: DateTime(2026, 12, 30)),
    );
    expect(vm.statusFilterReports.single.id, 'UTS-0122');
    vm.clearFilters();
    vm.setQuery('Not delivered');
    expect(vm.submittedReports, isEmpty);
    expect(vm.resolutionPercentage, isNull);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'new report tabs, status choices, categories and location search work in dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final fixture = DesignFixture();
        addTearDown(fixture.dispose);
        fixture.reports.replaceReports(examples());
        await fixture.appearance.select(
          dark ? ThemeMode.dark : ThemeMode.light,
        );
        await tester.pumpWidget(fixture.app);
        await tester.pumpAndSettle();
        await press(tester, 'nav-reports');
        expect(find.byKey(const ValueKey('report-search')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('report-submission-summary')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('status-summary-pending')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('reports-compact-summary')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('report-update-time-UTS-0123')),
          findsOneWidget,
        );
        await capturePreview(
          tester,
          'redesigned_reports_history_${dark ? "dark" : "light"}',
        );
        await press(tester, 'quick-status-pending');
        expect(fixture.reports.visibleReports.single.id, 'UTS-0123');
        final inProgress = find.byKey(
          const ValueKey('quick-status-inProgress'),
        );
        expect(
          find.descendant(of: inProgress, matching: find.text('In Progress')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: inProgress, matching: find.text('1')),
          findsOneWidget,
        );
        await press(tester, 'quick-status-all');
        await tester.tap(find.text('Overview'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('report-resolution-rate')),
          findsOneWidget,
        );
        expect(find.text('25%'), findsOneWidget);
        final categoryBar = tester.widget<LinearProgressIndicator>(
          find.descendant(
            of: find.byKey(const ValueKey('category-summary-facilities')),
            matching: find.byType(LinearProgressIndicator),
          ),
        );
        expect(categoryBar.value, .75);
        await capturePreview(
          tester,
          'redesigned_reports_overview_${dark ? "dark" : "light"}',
        );
        expect(
          find.byKey(const ValueKey('overview-resolution-info')),
          findsNothing,
        );
        expect(find.textContaining('submitted \u00d7 100'), findsNothing);
        await press(tester, 'overview-category-null');
        await tester.tap(find.text('Facilities').last);
        await tester.pumpAndSettle();
        expect(fixture.reports.submittedReports.length, 3);
        expect(fixture.reports.count(ReportStatus.resolved), 1);
        await press(tester, 'clear-report-filters');
        await press(tester, 'overview-view-history');
        await tester.enterText(
          find.byKey(const ValueKey('report-search')),
          'Library entrance',
        );
        await tester.pumpAndSettle();
        expect(fixture.reports.visibleReports.single.id, 'UTS-0123');
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final language in ['en', 'ms', 'zh']) {
    for (final dark in [false, true]) {
      testWidgets(
        'both report tabs support enlarged $language text in dark=$dark',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 1.8;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final fixture = DesignFixture(language: language);
          addTearDown(fixture.dispose);
          fixture.reports.replaceReports(examples());
          await fixture.appearance.select(
            dark ? ThemeMode.dark : ThemeMode.light,
          );
          await tester.pumpWidget(fixture.app);
          await tester.pumpAndSettle();
          await press(tester, 'nav-reports');
          await press(tester, 'report-filters');
          await press(tester, 'filter-status-pending');
          await press(tester, 'done-report-filters');
          final s = CampusStrings.of(
            tester.element(find.byType(MyReportsPage)),
          );
          final overview = find.text(s.t('overview'));
          final vertical = find
              .descendant(
                of: find.byType(MyReportsPage),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is Scrollable &&
                      widget.axisDirection == AxisDirection.down,
                ),
              )
              .first;
          tester.state<ScrollableState>(vertical).position.jumpTo(0);
          await tester.pumpAndSettle();
          await tester.ensureVisible(overview);
          await tester.tap(overview);
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('overview-view-history')),
            150,
            scrollable: vertical,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await press(tester, 'overview-view-history');
          expect(find.byKey(const ValueKey('report-search')), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
