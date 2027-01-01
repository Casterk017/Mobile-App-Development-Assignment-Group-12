import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/dashboard/view_models/home_location_controller.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_preview.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_view.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_pin_icon.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/map_controller.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/config/uts_campus_config.dart';

import 'student_map_integration_test.dart'
    show FakePins, FakePosition, FakeLocation, repo;
import 'student_map_camera_bounds_test.dart' show RecordingMapCamera;

class HomeFix extends FakePosition {
  HomeFix(
    super.latitude,
    super.longitude, {
    this.accuracy = 8,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
  @override
  final double accuracy;
  @override
  final DateTime timestamp;
}

class HomeDevice implements HomeLocationDevice {
  LocationPermission granted = LocationPermission.whileInUse;
  LocationPermission requested = LocationPermission.whileInUse;
  bool service = true, fail = false;
  int requests = 0, captures = 0;
  HomeFix fix = HomeFix(2, 105);
  Completer<Position>? pending;
  @override
  Future<LocationPermission> permission() async => granted;
  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return requested;
  }

  @override
  Future<bool> enabled() async => service;
  @override
  Future<Position> capture() async {
    captures++;
    if (fail) throw StateError('GPS unavailable');
    return pending?.future ?? fix;
  }
}

void main() {
  late HomeDevice device;
  late HomeLocationController controller;
  bool? prompted;
  setUp(() {
    prompted = null;
    device = HomeDevice();
    controller = HomeLocationController(
      device: device,
      readPrompted: () async => prompted,
      writePrompted: () async {
        prompted = true;
      },
    );
  });
  tearDown(() => controller.dispose());

  test(
    'first permission request captures exactly once across repeated starts',
    () async {
      device.granted = LocationPermission.denied;
      await Future.wait([controller.start(), controller.start()]);
      await controller.start();
      expect(prompted, isTrue);
      expect(device.requests, 1);
      expect(device.captures, 1);
      expect(controller.position, const LatLng(2, 105));
    },
  );
  test(
    'granted permission captures automatically without another prompt',
    () async {
      prompted = true;
      await controller.start();
      expect(device.requests, 0);
      expect(device.captures, 1);
      expect(controller.status, HomeLocationStatus.ready);
    },
  );
  test('previous denial does not prompt or capture', () async {
    prompted = true;
    device.granted = LocationPermission.denied;
    await controller.start();
    expect(device.requests, 0);
    expect(device.captures, 0);
    expect(controller.status, HomeLocationStatus.denied);
  });
  test('new denial is saved for the next app launch', () async {
    device.granted = LocationPermission.denied;
    device.requested = LocationPermission.denied;
    await controller.start();
    expect(prompted, isTrue);
    final nextLaunch = HomeLocationController(
      device: device,
      readPrompted: () async => prompted,
      writePrompted: () async {},
    );
    addTearDown(nextLaunch.dispose);
    await nextLaunch.start();
    expect(device.requests, 1);
    expect(device.captures, 0);
    expect(nextLaunch.status, HomeLocationStatus.denied);
  });
  test('permanent denial never invokes another permission request', () async {
    device.granted = LocationPermission.deniedForever;
    await controller.start();
    expect(device.requests, 0);
    expect(device.captures, 0);
    expect(controller.status, HomeLocationStatus.denied);
  });
  test('disabled location services fall back without capture', () async {
    device.service = false;
    await controller.start();
    expect(controller.status, HomeLocationStatus.unavailable);
    expect(device.captures, 0);
  });
  test('GPS error leaves no navigation position', () async {
    device.fail = true;
    await controller.start();
    expect(controller.status, HomeLocationStatus.unavailable);
    expect(controller.position, isNull);
  });
  for (final invalid in ['stale', 'inaccurate', 'invalid']) {
    test('$invalid GPS does not zoom to an unreliable fix', () async {
      device.fix = HomeFix(
        invalid == 'invalid' ? 95 : 2,
        105,
        accuracy: invalid == 'inaccurate' ? 1000 : 8,
        timestamp: DateTime.now().subtract(
          Duration(minutes: invalid == 'stale' ? 10 : 0),
        ),
      );
      await controller.start();
      expect(controller.position, isNull);
      expect(controller.status, HomeLocationStatus.unavailable);
    });
  }
  test('disposal ignores an unfinished capture', () async {
    final other = HomeLocationController(
      device: device,
      readPrompted: () async => false,
      writePrompted: () async {},
    );
    device.pending = Completer<Position>();
    final request = other.start();
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    other.dispose();
    device.pending!.complete(HomeFix(2, 105));
    await request;
    expect(other.position, isNull);
  });

  for (final outcome in ['inside', 'outside', 'denied', 'unavailable']) {
    testWidgets('Home $outcome capture keeps map reporting available', (
      tester,
    ) async {
      if (outcome == 'outside') device.fix = HomeFix(20, 120);
      if (outcome == 'denied')
        device.granted = LocationPermission.deniedForever;
      if (outcome == 'unavailable') device.fail = true;
      final legacy = FakeLocation();
      final map = MapController(
        repository: repo(FakePins()),
        location: legacy,
        autoStart: false,
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            CampusStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: LocaleController.supportedLocales,
          home: SizedBox(
            height: 500,
            child: CampusMapPreview(
              controller: map,
              homeLocation: controller,
              mapBuilder: (_) => const Text('Interactive campus pins'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Interactive campus pins'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('home-location-notice')),
        outcome == 'inside' ? findsNothing : findsOneWidget,
      );
      if (outcome != 'inside')
        expect(
          find.textContaining('you can still report an incident.'),
          findsOneWidget,
        );
      if (outcome != 'inside') {
        final message = find.text(
          CampusStrings
              .translations[outcome == 'outside'
                  ? 'homeLocationOutside'
                  : 'homeLocationDenied']!
              .first,
        );
        expect(message, findsOneWidget);
        expect(
          tester.widget<Text>(message).style!.color,
          const Color(0xFF17231F),
        );
        await tester.pump(const Duration(seconds: 4));
        expect(
          find.byKey(const ValueKey('home-location-notice')),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.byKey(const ValueKey('home-location-notice')),
          findsNothing,
        );
      }
      expect(legacy.stream.hasListener, isFalse);
      await map.refresh();
      await tester.pumpAndSettle();
      expect(device.captures, outcome == 'denied' ? 0 : 1);
      expect(find.byKey(const ValueKey('home-location-notice')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await legacy.stream.close();
    });
  }

  testWidgets(
    'Home focuses once near the student without enabling native tracking',
    (tester) async {
      await tester.runAsync(CampusPinIcon.load);
      GoogleMap? native;
      LatLng? focus;
      final camera = RecordingMapCamera();
      Future<void> render() async {
        await tester.pumpWidget(
          MaterialApp(
            home: SizedBox(
              width: 350,
              height: 400,
              child: CampusMapView(
                bounds: UtsCampusConfig.bounds,
                pins: const [],
                preview: true,
                initialFocus: focus,
                mapBuilder: (map) {
                  native = map;
                  return const SizedBox();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await render();
      final overview = native!.initialCameraPosition.zoom;
      native!.onMapCreated!(camera);
      await tester.pumpAndSettle();
      focus = UtsCampusConfig.center;
      await render();
      expect(camera.updates, hasLength(1));
      expect(native!.initialCameraPosition.zoom, greaterThan(overview));
      expect(native!.myLocationEnabled, isFalse);
      expect(native!.myLocationButtonEnabled, isFalse);
      await render();
      expect(camera.updates, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('late GPS never snaps the map back after a student gesture', (
    tester,
  ) async {
    await tester.runAsync(CampusPinIcon.load);
    GoogleMap? native;
    LatLng? focus;
    final camera = RecordingMapCamera();
    Future<void> render() async {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 350,
            height: 400,
            child: CampusMapView(
              bounds: UtsCampusConfig.bounds,
              pins: const [],
              preview: true,
              initialFocus: focus,
              mapBuilder: (map) {
                native = map;
                return const ColoredBox(color: Colors.white);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await render();
    native!.onMapCreated!(camera);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('campus-map-touch-surface')),
      const Offset(25, 0),
    );
    focus = UtsCampusConfig.center;
    await render();
    expect(camera.updates, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
