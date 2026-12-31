import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_preferences.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_pin_icon.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/data/models.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_view.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/pin_details_sheet.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/navigation/map_external_bridges.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/views/report_submission_page.dart';

import 'student_auth_test.dart' show FakeAuth, student;
import 'student_report_submission_test.dart'
    show FakeSubmission, fill, openReportFromPin;
import 'student_chat_ui_test.dart' show tapKey;
import 'student_map_camera_bounds_test.dart' show RecordingMapCamera;

BlockPinModel place(String id, double lng) => BlockPinModel(
  id: id,
  blockName: 'Library $id',
  sectionTitle: 'Entrance',
  description: 'Location $id',
  lat: 2.3415,
  lng: lng,
  imageUrls: [],
);

void main() {
  for (final preview in [true, false]) {
    testWidgets(
      'satellite ${preview ? "Home" : "full"} map keeps every pin separate and unlabeled',
      (tester) async {
        tester.view.physicalSize = const Size(390, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.runAsync(CampusPinIcon.load);
        GoogleMap? map;
        String? selected;
        final pins = [
          place('b', 111.846),
          place('a', 111.8464),
          place('c', 111.846),
        ];
        await tester.pumpWidget(
          MaterialApp(
            home: SizedBox(
              height: 300,
              child: CampusMapView(
                bounds: LatLngBounds(
                  southwest: const LatLng(2.34, 111.8415),
                  northeast: const LatLng(2.3428, 111.8505),
                ),
                pins: pins,
                preview: preview,
                onPinTap: (id) => selected = id,
                mapBuilder: (value) {
                  map = value;
                  return const SizedBox();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();
        map!.onMapCreated!(RecordingMapCamera());
        await tester.pumpAndSettle();
        expect(map!.mapType, MapType.satellite);
        expect(map!.markers.length, pins.length);
        expect(map!.clusterManagers, isEmpty);
        expect(map!.circles, isEmpty);
        expect(map!.markers.map((m) => m.markerId.value).toList(), [
          'b',
          'a',
          'c',
        ]);
        for (final pin in pins) {
          final marker = map!.markers.singleWhere(
            (m) => m.markerId.value == pin.id,
          );
          expect(marker.position, LatLng(pin.lat, pin.lng));
          expect(marker.infoWindow, InfoWindow.noText);
          expect(marker.icon, isA<BytesMapBitmap>());
          expect(marker.anchor, const Offset(.5, 1));
          await tester.tapAt(
            tester.getTopLeft(
                  find.byKey(const ValueKey('campus-map-touch-surface')),
                ) +
                const Offset(150, 130),
          );
          marker.onTap!();
          await tester.pumpAndSettle();
          expect(selected, pin.id);
          expect(find.text('Choose a location'), findsNothing);
        }
        expect(map!.zoomGesturesEnabled, isTrue);
        expect(map!.scrollGesturesEnabled, isTrue);
        expect(map!.zoomControlsEnabled, !preview);
        if (preview)
          expect(find.byKey(const ValueKey('preview-zoom-in')), findsOneWidget);
        final recognizer = map!.gestureRecognizers.single.constructor();
        expect(recognizer, isA<EagerGestureRecognizer>());
        recognizer.dispose();
      },
    );
  }

  testWidgets(
    'report banner and popup share admin images after replacement and removal',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      final gateway = FakeSubmission();
      await tester.pumpWidget(
        MyApp(auth: auth, submissionGateway: gateway, reportsGateway: gateway),
      );
      await tester.pumpAndSettle();
      String imageUrl(Image image) {
        final provider = image.image;
        return (provider is ResizeImage
                ? provider.imageProvider as NetworkImage
                : provider as NetworkImage)
            .url;
      }

      for (final urls in <List<String>>[
        [
          'https://example.test/pin-images/main/original.jpg',
          'https://example.test/pin-images/main/second.jpg',
        ],
        ['https://example.test/pin-images/main/replaced.jpg'],
        [],
      ]) {
        // Each selection represents the latest pin returned by a map refresh.
        final pin = BlockPinModel(
          id: 'pin_main_entrance',
          blockName: 'UTS Main Entrance',
          sectionTitle: 'Entrance',
          description: 'The main entrance.',
          lat: 2.34125,
          lng: 111.842444,
          imageUrls: urls,
        );
        final context = tester.element(
          find.byKey(const ValueKey('map-report-instruction')),
        );
        MapReportHost.of(context)!.onReport!(
          MapReportLocation(
            pinId: pin.id,
            blockName: pin.blockName,
            sectionTitle: pin.sectionTitle,
            lat: pin.lat,
            lng: pin.lng,
            details: pin,
          ),
        );
        await tester.pumpAndSettle();
        final banner = find.byKey(
          const ValueKey('report-location-photo-pin_main_entrance'),
        );
        if (urls.isEmpty) {
          expect(banner, findsNothing);
          expect(
            find.byKey(const ValueKey('report-location-photo-placeholder')),
            findsOneWidget,
          );
        } else {
          expect(imageUrl(tester.widget<Image>(banner)), urls.first);
          await tapKey(tester, 'report-location-details');
          final popupImages = find.descendant(
            of: find.byType(PinDetailsSheet),
            matching: find.byType(Image),
          );
          expect(
            imageUrl(tester.widgetList<Image>(popupImages).first),
            urls.first,
          );
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        expect(gateway.sent, isEmpty);
        await tapKey(tester, 'close-report-sheet');
        expect(find.byType(ReportSubmissionPage), findsNothing);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Home location opens protected report sheet, retains draft and submits selected pin',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      final gateway = FakeSubmission();
      await tester.pumpWidget(
        MyApp(auth: auth, submissionGateway: gateway, reportsGateway: gateway),
      );
      await tester.pumpAndSettle();
      final context = tester.element(
        find.byKey(const ValueKey('map-report-instruction')),
      );
      final pin = place('selected-pin', 111.846);
      MapReportHost.of(context)!.onReport!(
        MapReportLocation(
          pinId: pin.id,
          blockName: pin.blockName,
          sectionTitle: pin.sectionTitle,
          lat: pin.lat,
          lng: pin.lng,
          details: pin,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('report-location-input')),
            )
            .controller!
            .text,
        'Library selected-pin - Entrance',
      );
      await tester.enterText(
        find.byKey(const ValueKey('report-title-input')),
        'Keep my draft',
      );
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byType(ReportSubmissionPage), findsOneWidget);
      await tapKey(tester, 'close-report-sheet');
      expect(find.byKey(const ValueKey('discard-report')), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('report-title-input')),
            )
            .controller!
            .text,
        'Keep my draft',
      );
      await tapKey(tester, 'report-location-details');
      expect(find.text('Location selected-pin'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await fill(tester, manualLocation: false);
      await tapKey(tester, 'submit-report');
      expect(gateway.sent, isEmpty);
      await tapKey(tester, 'confirm-submit-report');
      expect(gateway.sent.single.pinId, 'selected-pin');
      expect(gateway.sent.single.reporterLocation, isNull);
      await tapKey(tester, 'submitted-view-reports');
      expect(find.byType(ReportSubmissionPage), findsNothing);
      expect(find.text('Pending'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
  for (final language in ['en', 'ms', 'zh']) {
    testWidgets('report sheet remains usable above keyboard in $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          submissionGateway: FakeSubmission(),
          initialPreferences: StudentPreferenceSnapshot(
            locale: Locale(language),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await openReportFromPin(tester);
      await tester.enterText(
        find.byKey(const ValueKey('report-title-input')),
        'Draft text',
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      final submit = find.byKey(const ValueKey('submit-report'));
      expect(tester.getBottomRight(submit).dy, lessThanOrEqualTo(380));
      expect(tester.getTopLeft(submit).dy, greaterThan(0));
      final formScroll = find
          .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('report-description-input')),
        140,
        scrollable: formScroll,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('report-title-input')),
        -140,
        scrollable: formScroll,
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('report-title-input')),
            )
            .controller!
            .text,
        'Draft text',
      );
    });
  }
}
