import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/widgets/report_review_photos.dart';

import 'student_completion_test.dart' show host;
import 'student_report_camera_test.dart' show photo;

void main() {
  testWidgets('no thumbnails are shown without photos', (tester) async {
    await tester.pumpWidget(host(const ReportReviewPhotos(photos: [])));
    expect(find.byType(Image), findsNothing);
    expect(find.byType(InkWell), findsNothing);
  });
  for (final size in [const Size(320, 640), const Size(640, 320)]) {
    testWidgets('all five photos can be reviewed at $size with enlarged text', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final photos = List.generate(5, (_) => photo());
      await tester.pumpWidget(
        host(
          AlertDialog(
            content: SingleChildScrollView(
              child: ReportReviewPhotos(photos: photos),
            ),
          ),
          language: 'zh',
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        final thumb = find.byKey(ValueKey('report-review-photo-$i'));
        await tester.ensureVisible(thumb);
        await tester.pumpAndSettle();
        await tester.tap(thumb);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('report-review-full-photo')),
          findsOneWidget,
        );
        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(
          find.byKey(const ValueKey('close-report-review-photo')),
        );
        await tester.pumpAndSettle();
      }
      expect(photos, hasLength(5));
      expect(tester.takeException(), isNull);
    });
  }
}
