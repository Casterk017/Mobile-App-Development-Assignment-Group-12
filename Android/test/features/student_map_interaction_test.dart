import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/config/uts_campus_config.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/data/models.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_view.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_screen.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_pin_icon.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/map_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';

import 'student_map_camera_bounds_test.dart' show RecordingMapCamera;
import 'student_map_integration_test.dart' show FakePins, FakeLocation, repo;

final testPin = BlockPinModel(
  id: 'library',
  blockName: 'Library',
  sectionTitle: 'Entrance',
  description: '',
  lat: UtsCampusConfig.center.latitude,
  lng: UtsCampusConfig.center.longitude,
  imageUrls: [],
);

class InteractiveMap {
  GoogleMap? map;
  final camera = RecordingMapCamera();
  final selected = <String>[];
  Future<void> open(
    WidgetTester tester, {
    bool preview = true,
    double ratio = 1,
  }) async {
    tester.view.physicalSize = Size(390 * ratio, 600 * ratio);
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(CampusPinIcon.load);
    camera.coordinate = ScreenCoordinate(
      x: (150 * ratio).round(),
      y: (150 * ratio).round(),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: campusTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 350,
              height: 300,
              child: CampusMapView(
                preview: preview,
                bounds: UtsCampusConfig.bounds,
                pins: [testPin],
                onPinTap: selected.add,
                mapBuilder: (value) {
                  map = value;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    map!.onMapCreated!(camera);
    await tester.pumpAndSettle();
  }

  Offset point(WidgetTester tester, Offset local) =>
      tester.getTopLeft(
        find.byKey(const ValueKey('campus-map-touch-surface')),
      ) +
      local;
  Future<void> nativePinTap(WidgetTester tester, Offset local) async {
    await tester.tapAt(point(tester, local));
    map!.markers.single.onTap!();
    await tester.pumpAndSettle();
  }
}

void main() {
  for (final preview in [true, false]) {
    testWidgets(
      'only visible pin taps activate selection in preview=$preview',
      (tester) async {
        final fixture = InteractiveMap();
        await fixture.open(tester, preview: preview);
        expect(fixture.map!.onTap, isNull);
        for (final blank in [
          const Offset(
            132,
            130,
          ), // Previously inside the invisible marker padding.
          const Offset(150, 112), // Above the visible head.
          const Offset(
            140,
            149,
          ), // Transparent lower corner of the pin rectangle.
          const Offset(40, 60), // Ordinary map background.
        ]) {
          await fixture.nativePinTap(tester, blank);
          expect(fixture.selected, isEmpty);
        }
        await fixture.nativePinTap(tester, const Offset(150, 130));
        expect(fixture.selected, ['library']);
        // Duplicate native callbacks cannot reuse the last accepted touch.
        fixture.map!.markers.single.onTap!();
        await tester.pumpAndSettle();
        expect(fixture.selected, ['library']);
      },
    );
  }

  testWidgets(
    'pin hit testing converts Android physical pixels to logical pixels',
    (tester) async {
      final fixture = InteractiveMap();
      await fixture.open(tester, ratio: 2.5);
      await fixture.nativePinTap(tester, const Offset(150, 130));
      expect(fixture.selected, ['library']);
      await fixture.nativePinTap(tester, const Offset(132, 130));
      expect(fixture.selected, ['library']);
    },
  );

  testWidgets('drag and pinch never open a report', (tester) async {
    final fixture = InteractiveMap();
    await fixture.open(tester);
    final drag = await tester.startGesture(
      fixture.point(tester, const Offset(150, 130)),
    );
    await drag.moveBy(const Offset(40, 20));
    await drag.up();
    fixture.map!.markers.single.onTap!();
    await tester.pumpAndSettle();
    expect(fixture.selected, isEmpty);
    final first = await tester.startGesture(
      fixture.point(tester, const Offset(140, 130)),
      pointer: 1,
    );
    final second = await tester.startGesture(
      fixture.point(tester, const Offset(160, 130)),
      pointer: 2,
    );
    await first.moveBy(const Offset(-10, 0));
    await second.moveBy(const Offset(10, 0));
    await second.up();
    await first.up();
    fixture.map!.markers.single.onTap!();
    await tester.pumpAndSettle();
    expect(fixture.selected, isEmpty);
    expect(fixture.map!.zoomGesturesEnabled, isTrue);
  });

  testWidgets(
    'preview plus and minus send bounded zoom updates and disable at limits',
    (tester) async {
      final fixture = InteractiveMap();
      await fixture.open(tester);
      final minimum = fixture.map!.minMaxZoomPreference.minZoom!;
      final plus = find.byKey(const ValueKey('preview-zoom-in'));
      final minus = find.byKey(const ValueKey('preview-zoom-out'));
      expect(fixture.map!.zoomControlsEnabled, isFalse);
      expect(tester.widget<IconButton>(minus).onPressed, isNull);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      final first = fixture.camera.updates.single.toJson() as List<Object?>;
      expect(
        (first[1]! as Map<Object?, Object?>)['zoom'],
        closeTo(minimum + 1, .0001),
      );
      expect(tester.widget<IconButton>(minus).onPressed, isNotNull);
      await tester.tap(minus);
      await tester.pumpAndSettle();
      final second = fixture.camera.updates.last.toJson() as List<Object?>;
      expect(
        (second[1]! as Map<Object?, Object?>)['zoom'],
        closeTo(minimum, .0001),
      );
      expect(tester.widget<IconButton>(minus).onPressed, isNull);
      for (
        var i = 0;
        i < 5 && tester.widget<IconButton>(plus).onPressed != null;
        i++
      ) {
        await tester.tap(plus);
        await tester.pumpAndSettle();
      }
      final last = fixture.camera.updates.last.toJson() as List<Object?>;
      expect(
        (last[1]! as Map<Object?, Object?>)['zoom'],
        UtsCampusConfig.maxZoom,
      );
      expect(tester.widget<IconButton>(plus).onPressed, isNull);
      fixture.map!.markers.single.onTap!();
      await tester.pumpAndSettle();
      expect(fixture.selected, isEmpty);
    },
  );

  testWidgets(
    'zoom buttons cannot issue duplicate updates while a zoom is pending',
    (tester) async {
      final fixture = InteractiveMap();
      await fixture.open(tester);
      fixture.camera.pending = Completer<void>();
      await tester.tap(find.byKey(const ValueKey('preview-zoom-in')));
      await tester.pumpAndSettle();
      expect(fixture.camera.updates.length, 1);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('preview-zoom-in')))
            .onPressed,
        isNull,
      );
      fixture.camera.pending!.complete();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('preview-zoom-in')))
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('closing a map cancels a pending verified pin selection', (
    tester,
  ) async {
    final fixture = InteractiveMap();
    await fixture.open(tester);
    fixture.camera.projection = Completer<ScreenCoordinate>();
    await tester.tapAt(fixture.point(tester, const Offset(150, 130)));
    fixture.map!.markers.single.onTap!();
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    fixture.camera.projection!.complete(const ScreenCoordinate(x: 150, y: 150));
    await tester.pumpAndSettle();
    expect(fixture.selected, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 1.8]) {
    testWidgets(
      'full map hint stays below the native map at text scale $scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final location = FakeLocation()..enabled = false;
        final controller = MapController(
          repository: repo(FakePins()),
          location: location,
          autoStart: false,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: campusTheme(),
            home: CampusMapScreen(
              controller: controller,
              mapBuilder: (_, _) => const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final map = tester.getRect(
          find.byKey(const ValueKey('full-campus-map-area')),
        );
        final hint = tester.getRect(
          find.byKey(const ValueKey('map-select-pin-hint')),
        );
        expect(hint.top, greaterThanOrEqualTo(map.bottom));
        expect(map.height, greaterThan(100));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await location.stream.close();
      },
    );
  }
}
