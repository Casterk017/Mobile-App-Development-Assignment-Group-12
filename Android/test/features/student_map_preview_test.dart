import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_pin_icon.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_preview.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_view.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_screen.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/map_controller.dart';

import 'student_map_integration_test.dart'
    show FakePins, FakeLocation, FakePosition, repo;

import 'student_map_camera_bounds_test.dart' show RecordingMapCamera;

void main() {
  testWidgets('Home preview uses signed-in pins and never starts GPS', (
    tester,
  ) async {
    final service = FakePins();
    final location = FakeLocation();
    final controller = MapController(
      repository: repo(service),
      location: location,
      autoStart: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          height: 300,
          child: CampusMapPreview(
            controller: controller,
            mapBuilder: (vm) => Text('Pin: ${vm.pins.single.id}'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pin: server-pin'), findsOneWidget);
    expect(location.requests, 0);
    expect(location.stream.hasListener, isFalse);
    expect(controller.locationEnabled, isFalse);
    await tester.pumpWidget(const SizedBox());
    await location.stream.close();
  });

  testWidgets(
    'failed Home preview does not invent a campus illustration or pins',
    (tester) async {
      final location = FakeLocation();
      final controller = MapController(
        repository: repo(FakePins()..fail = true),
        location: location,
        autoStart: false,
      );
      await tester.pumpWidget(
        MaterialApp(home: CampusMapPreview(controller: controller)),
      );
      await tester.pumpAndSettle();
      expect(controller.pins, isEmpty);
      expect(controller.hasError, isTrue);
      expect(find.byType(GoogleMap), findsNothing);
      expect(find.byIcon(Icons.map_outlined), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await location.stream.close();
    },
  );

  testWidgets(
    'real satellite map shares individual pins, coordinates and pin actions',
    (tester) async {
      tester.view.physicalSize = const Size(390, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final location = FakeLocation();
      final controller = MapController(
        repository: repo(FakePins()),
        location: location,
        autoStart: false,
      );
      await controller.refresh();
      await tester.runAsync(CampusPinIcon.load);
      GoogleMap? configuration;
      String? tapped;
      await tester.pumpWidget(
        MaterialApp(
          home: CampusMapView(
            bounds: controller.bounds!,
            pins: controller.pins,
            preview: true,
            locationEnabled: true,
            onPinTap: (id) => tapped = id,
            mapBuilder: (map) {
              configuration = map;
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(configuration!.mapType, MapType.satellite);
      expect(configuration!.liteModeEnabled, isFalse);
      expect(configuration!.myLocationEnabled, isFalse);
      expect(configuration!.scrollGesturesEnabled, isTrue);
      final marker = configuration!.markers.single;
      expect(marker.position, const LatLng(2, 105));
      expect(marker.icon, isA<BytesMapBitmap>());
      expect(marker.anchor, const Offset(.5, 1));
      configuration!.onMapCreated!(RecordingMapCamera());
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getTopLeft(
              find.byKey(const ValueKey('campus-map-touch-surface')),
            ) +
            const Offset(150, 130),
      );
      marker.onTap!();
      await tester.pumpAndSettle();
      expect(tapped, 'server-pin');
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await location.stream.close();
    },
  );

  testWidgets('outside-campus GPS no longer covers map with a warning', (
    tester,
  ) async {
    final location = FakeLocation();
    final controller = MapController(
      repository: repo(FakePins()),
      location: location,
      autoStart: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CampusMapScreen(
          controller: controller,
          mapBuilder: (_, _) => const Text('Real map'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    location.stream.add(FakePosition(15, 105));
    await tester.pumpAndSettle();
    expect(controller.isInCampus, isFalse);
    expect(find.textContaining('campus area'), findsNothing);
    expect(find.text('Real map'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await location.stream.close();
  });
}
