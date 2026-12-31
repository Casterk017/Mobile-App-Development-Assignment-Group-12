import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/config/uts_campus_config.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_view.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_pin_icon.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_preview_camera.dart';

class RecordingMapCamera implements GoogleMapController {
  final updates = <CameraUpdate>[];
  ScreenCoordinate coordinate = const ScreenCoordinate(x: 150, y: 150);
  Completer<ScreenCoordinate>? projection;
  @override
  Future<ScreenCoordinate> getScreenCoordinate(LatLng location) async =>
      projection == null ? coordinate : await projection!.future;

  Completer<void>? pending;
  @override
  Future<void> moveCamera(CameraUpdate update) {
    updates.add(update);
    return pending?.future ?? Future<void>.value();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

// Independently measure the visible rectangle in projected map pixels.
Offset project(LatLng location, double zoom) {
  final world = 256 * math.pow(2, zoom);
  final latitude = location.latitude * math.pi / 180;
  return Offset(
    (location.longitude + 180) / 360 * world,
    (1 - math.log(math.tan(math.pi / 4 + latitude / 2)) / math.pi) / 2 * world,
  );
}

void expectInsideCampus(CameraPosition position, Size viewport) {
  final center = project(position.target, position.zoom);
  final nw = project(
    LatLng(
      UtsCampusConfig.northEast.latitude,
      UtsCampusConfig.southWest.longitude,
    ),
    position.zoom,
  );
  final se = project(
    LatLng(
      UtsCampusConfig.southWest.latitude,
      UtsCampusConfig.northEast.longitude,
    ),
    position.zoom,
  );
  const rounding = .00001;
  expect(
    center.dx - viewport.width / 2,
    greaterThanOrEqualTo(nw.dx - rounding),
  );
  expect(center.dx + viewport.width / 2, lessThanOrEqualTo(se.dx + rounding));
  expect(
    center.dy - viewport.height / 2,
    greaterThanOrEqualTo(nw.dy - rounding),
  );
  expect(center.dy + viewport.height / 2, lessThanOrEqualTo(se.dy + rounding));
}

void main() {
  for (final viewport in [
    const Size(280, 260),
    const Size(350, 340),
    const Size(1060, 340),
  ]) {
    test('preview visible edges stay inside campus at $viewport', () {
      final area = CampusPreviewCamera(
        bounds: UtsCampusConfig.bounds,
        viewport: viewport,
      );
      expectInsideCampus(area.initialPosition, viewport);
      final targets = [
        UtsCampusConfig.center,
        const LatLng(2.32, 111.82),
        const LatLng(2.32, 111.87),
        const LatLng(2.36, 111.82),
        const LatLng(2.36, 111.87),
      ];
      for (final zoom in [0.0, area.minimumZoom, 19.0, 25.0]) {
        for (final target in targets) {
          final safe = area.constrain(
            CameraPosition(target: target, zoom: zoom, bearing: 40, tilt: 30),
          );
          expectInsideCampus(safe, viewport);
          expect(
            safe.zoom,
            inInclusiveRange(area.minimumZoom, UtsCampusConfig.maxZoom),
          );
          expect(safe.bearing, 0);
          expect(safe.tilt, 0);
        }
      }
    });
  }

  testWidgets('preview constrains native moves, zooms and resized viewports', (
    tester,
  ) async {
    await tester.runAsync(CampusPinIcon.load);
    GoogleMap? map;
    var width = 350.0, height = 300.0;
    Future<void> render() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: width,
              height: height,
              child: CampusMapView(
                bounds: UtsCampusConfig.bounds,
                pins: const [],
                preview: true,
                mapBuilder: (value) {
                  map = value;
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await render();
    final area = CampusPreviewCamera(
      bounds: UtsCampusConfig.bounds,
      viewport: Size(width, height),
    );
    expect(
      map!.minMaxZoomPreference.minZoom,
      closeTo(area.minimumZoom, .000001),
    );
    expect(map!.zoomGesturesEnabled, isTrue);
    expect(map!.scrollGesturesEnabled, isTrue);
    final camera = RecordingMapCamera();
    map!.onMapCreated!(camera);
    const outside = CameraPosition(target: LatLng(2.36, 111.87), zoom: 0);
    map!.onCameraMoveStarted!();
    map!.onCameraMove!(outside);
    await tester.pumpAndSettle();
    expect(camera.updates, isEmpty);
    map!.onCameraIdle!();
    await tester.pumpAndSettle();
    expect(
      camera.updates.single.toJson(),
      CameraUpdate.newCameraPosition(area.constrain(outside)).toJson(),
    );

    final initialTargets = map!.cameraTargetBounds.bounds!;
    map!.onCameraMove!(
      CameraPosition(target: UtsCampusConfig.center, zoom: 20),
    );
    map!.onCameraIdle!();
    await tester.pumpAndSettle();
    final zoomedTargets = map!.cameraTargetBounds.bounds!;
    expect(
      zoomedTargets.southwest.latitude,
      lessThan(initialTargets.southwest.latitude),
    );
    expect(
      zoomedTargets.northeast.longitude,
      greaterThan(initialTargets.northeast.longitude),
    );

    width = 600;
    height = 340;
    await render();
    final resized = CampusPreviewCamera(
      bounds: UtsCampusConfig.bounds,
      viewport: Size(width, height),
    );
    expect(
      map!.minMaxZoomPreference.minZoom,
      closeTo(resized.minimumZoom, .000001),
    );
    expect(map!.cameraTargetBounds.bounds, resized.targetBounds(20));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'preview never corrects an active drag even after an older update finishes',
    (tester) async {
      await tester.runAsync(CampusPinIcon.load);
      GoogleMap? map;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 350,
              height: 300,
              child: CampusMapView(
                bounds: UtsCampusConfig.bounds,
                pins: const [],
                preview: true,
                mapBuilder: (value) {
                  map = value;
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final camera = RecordingMapCamera()..pending = Completer<void>();
      map!.onMapCreated!(camera);
      map!.onCameraMove!(
        const CameraPosition(target: LatLng(2.36, 111.87), zoom: 19),
      );
      map!.onCameraIdle!();
      map!.onCameraMoveStarted!();
      map!.onCameraMove!(
        const CameraPosition(target: LatLng(2.32, 111.82), zoom: 19),
      );
      expect(camera.updates.length, 1);
      final pending = camera.pending!;
      camera.pending = null;
      pending.complete();
      await tester.pumpAndSettle();
      expect(camera.updates.length, 1);
      map!.onCameraIdle!();
      await tester.pumpAndSettle();
      final area = CampusPreviewCamera(
        bounds: UtsCampusConfig.bounds,
        viewport: const Size(350, 300),
      );
      expect(camera.updates.length, 2);
      expect(
        camera.updates.last.toJson(),
        CameraUpdate.newCameraPosition(
          area.constrain(
            const CameraPosition(target: LatLng(2.32, 111.82), zoom: 19),
          ),
        ).toJson(),
      );
    },
  );

  testWidgets(
    'full-screen camera keeps its existing bounds, zoom and gestures',
    (tester) async {
      await tester.runAsync(CampusPinIcon.load);
      GoogleMap? map;
      await tester.pumpWidget(
        MaterialApp(
          home: CampusMapView(
            bounds: UtsCampusConfig.bounds,
            pins: const [],
            mapBuilder: (value) {
              map = value;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(map!.cameraTargetBounds.bounds, UtsCampusConfig.bounds);
      expect(map!.initialCameraPosition.zoom, 17);
      expect(map!.minMaxZoomPreference.minZoom, UtsCampusConfig.minZoom);
      expect(map!.minMaxZoomPreference.maxZoom, UtsCampusConfig.maxZoom);
      expect(map!.onCameraMove, isNull);
      expect(map!.onCameraIdle, isNull);
      expect(map!.zoomGesturesEnabled, isTrue);
      expect(map!.scrollGesturesEnabled, isTrue);
      expect(map!.rotateGesturesEnabled, isTrue);
    },
  );
}
