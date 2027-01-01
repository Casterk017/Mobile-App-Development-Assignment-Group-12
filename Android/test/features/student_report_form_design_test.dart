import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/models/report_draft.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/view_models/report_submission_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/views/report_submission_page.dart';

import 'student_completion_test.dart' show Picker, Gps;
import 'student_chat_ui_test.dart' show tapKey;
import 'student_report_submission_test.dart' show FakeSubmission, fill;
import 'student_ui_test.dart' show capturePreview;

class DelayedCategories extends FakeSubmission {
  final ready = Completer<List<ReportCategoryOption>>();
  @override
  Future<List<ReportCategoryOption>> categories(String studentId) =>
      ready.future;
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
  testWidgets(
    'category loading stays inside its field and retains the draft without a layout jump',
    (tester) async {
      final gateway = DelayedCategories();
      final vm = ReportSubmissionViewModel(
        studentId: 'account-a',
        gateway: gateway,
        sessionActive: () => true,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: campusTheme(),
          localizationsDelegates: const [CampusStrings.delegate],
          home: ReportSubmissionPage(viewModel: vm),
        ),
      );
      await tester.pump();
      final field = find.byType(DropdownButtonFormField<String>);
      final loading = find.byKey(const ValueKey('report-category-loading'));
      final fieldRect = tester.getRect(field);
      expect(fieldRect.contains(tester.getCenter(loading)), isTrue);
      expect(
        find.descendant(
          of: loading,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('submit-report')))
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const ValueKey('report-title-input')),
        'Retain my title',
      );
      gateway.ready.complete(const [
        ReportCategoryOption('lighting', 'Lighting issue'),
      ]);
      await tester.pumpAndSettle();
      expect(loading, findsNothing);
      expect(find.text('Retain my title'), findsOneWidget);
      expect(tester.getSize(field).height, closeTo(fieldRect.height, .1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final brightness in Brightness.values) {
    for (final language in ['en', 'ms', 'zh']) {
      testWidgets(
        'report form retains evidence and location actions in $brightness $language',
        (tester) async {
          final enlarged = language != 'en';
          tester.view.physicalSize = enlarged
              ? const Size(320, 640)
              : const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = enlarged ? 2 : 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          var locationOpens = 0;
          final gateway = FakeSubmission();
          final vm = ReportSubmissionViewModel(
            studentId: 'account-a',
            gateway: gateway,
            sessionActive: () => true,
            mediaPicker: Picker(),
            locationSource: Gps(),
          );
          await tester.pumpWidget(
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
                home: ReportSubmissionPage(
                  viewModel: vm,
                  pin: const ReportPinSelection(
                    id: 'library-entrance',
                    blockName: 'Library',
                    sectionTitle: 'Entrance',
                  ),
                  onViewLocationDetails: () => locationOpens++,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('report-location-photo-placeholder')),
            findsOneWidget,
          );
          expect(find.byType(Image), findsNothing);
          await tapKey(tester, 'report-location-details');
          expect(locationOpens, 1);
          expect(
            tester
                .widget<FilledButton>(
                  find.byKey(const ValueKey('submit-report')),
                )
                .onPressed,
            isNotNull,
          );
          if (!enlarged) {
            final gpsPanel = find.byKey(const ValueKey('report-gps-panel'));
            final evidencePanel = find.byKey(
              const ValueKey('report-evidence-panel'),
            );
            expect(
              find.descendant(
                of: evidencePanel,
                matching: find.byKey(const ValueKey('capture-report-gps')),
              ),
              findsNothing,
            );
            expect(
              find.descendant(
                of: gpsPanel,
                matching: find.byKey(const ValueKey('add-report-photos')),
              ),
              findsNothing,
            );
            expect(
              tester.getTopLeft(gpsPanel).dy,
              lessThan(tester.getTopLeft(evidencePanel).dy),
            );
          }
          final scroll = find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first;
          if (!enlarged) {
            await fill(tester, manualLocation: false);
            FocusManager.instance.primaryFocus?.unfocus();
            tester.state<ScrollableState>(scroll).position.jumpTo(0);
            await tester.pumpAndSettle();
            await capturePreview(tester, 'incident_form_${brightness.name}');
            // The compact default-size layout must expose all core controls.
            tester.view.physicalSize = const Size(320, 640);
            await tester.pumpAndSettle();
            final gpsRect = tester.getRect(
              find.byKey(const ValueKey('capture-report-gps')),
            );
            final submitRect = tester.getRect(
              find.byKey(const ValueKey('submit-report')),
            );
            expect(gpsRect.top, greaterThanOrEqualTo(0));
            expect(gpsRect.bottom, lessThanOrEqualTo(submitRect.top));
            expect(submitRect.bottom, lessThanOrEqualTo(640));
            tester.view.physicalSize = const Size(390, 844);
            await tester.pumpAndSettle();
          }
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('report-description-input')),
            120,
            scrollable: scroll,
          );
          final location = tester.widget<TextField>(
            find.descendant(
              of: find.byKey(const ValueKey('report-location-input')),
              matching: find.byType(TextField),
            ),
          );
          expect(location.controller!.text, 'Library - Entrance');
          expect(location.readOnly, isTrue);
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('add-report-photos')),
            120,
            scrollable: scroll,
          );
          expect(
            find.byKey(const ValueKey('add-report-photos')),
            findsOneWidget,
          );
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('capture-report-gps')),
            120,
            scrollable: scroll,
          );
          expect(
            find.byKey(const ValueKey('capture-report-gps')),
            findsOneWidget,
          );
          expect(find.byType(Switch), findsNothing);
          expect(
            find.ancestor(
              of: find.byKey(const ValueKey('capture-report-gps')),
              matching: find.byKey(const ValueKey('report-gps-panel')),
            ),
            findsOneWidget,
          );
          expect(
            find.ancestor(
              of: find.byKey(const ValueKey('capture-report-gps')),
              matching: find.byKey(const ValueKey('report-evidence-panel')),
            ),
            findsNothing,
          );
          if (!enlarged) {
            final position = tester.state<ScrollableState>(scroll).position;
            position.jumpTo(position.maxScrollExtent);
            await tester.pumpAndSettle();
            await capturePreview(
              tester,
              'incident_form_evidence_${brightness.name}',
            );
          }
          if (!enlarged) {
            await tapKey(tester, 'report-information');
            expect(
              find.textContaining(
                CampusStrings.translations['photoRequirements']!.first,
              ),
              findsOneWidget,
            );
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          }
          expect(gateway.sent, isEmpty);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
