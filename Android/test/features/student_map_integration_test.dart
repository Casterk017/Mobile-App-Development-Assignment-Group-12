import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/data/campus_map_repository.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/map_controller.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_screen.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';

import 'student_auth_test.dart' show FakeAuth, student;
import 'student_chat_ui_test.dart' show tapKey;

const pin = PresetPinRecord(
  id: 'server-pin',
  blockName: 'Library',
  sectionTitle: 'Study area',
  description: 'Campus library',
  lat: 2,
  lng: 105,
  imageUrls: [],
);

class FakePins extends PinService {
  bool fail = false;
  int loads = 0;
  List<PresetPinRecord> pins = [pin];
  Completer<List<PresetPinRecord>>? pending;
  CampusBoundsModel bounds = CampusBoundsModel(
    minLat: 0,
    maxLat: 10,
    minLng: 100,
    maxLng: 110,
    updatedAt: DateTime(2026),
  );
  @override
  Future<List<PresetPinRecord>> getPresetPins() async {
    loads++;
    if (fail) throw StateError('offline');
    return pending == null ? pins : pending!.future;
  }

  @override
  Future<List<PinReportSummaryRecord>> getPinReportSummaries({
    String? pinId,
  }) async => [
    PinReportSummaryRecord(
      id: 'report',
      pinId: 'server-pin',
      title: 'Broken light',
      reportedAt: DateTime(2026),
      isSolved: false,
    ),
    PinReportSummaryRecord(
      id: 'unrelated',
      pinId: 'missing-pin',
      title: 'Unrelated',
      reportedAt: DateTime(2026),
      isSolved: false,
    ),
  ];
  @override
  Future<CampusBoundsModel> getCampusBounds() async => bounds;
}

class FakePosition implements Position {
  FakePosition(this.latitude, this.longitude);
  @override
  final double latitude;
  @override
  final double longitude;
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class FakeLocation implements CampusLocationSource {
  FakeLocation() {
    stream = StreamController<Position>.broadcast(
      sync: true,
      onCancel: () {
        cancellations++;
      },
    );
  }
  late final StreamController<Position> stream;
  bool enabled = true;
  bool fail = false;
  int requests = 0, cancellations = 0;
  LocationPermission permission = LocationPermission.whileInUse;
  Completer<LocationPermission>? pendingPermission;
  @override
  Future<bool> isEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async =>
      pendingPermission == null ? permission : pendingPermission!.future;
  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return permission;
  }

  @override
  Stream<Position> positions() {
    if (fail) throw StateError('GPS');
    return stream.stream;
  }

  @override
  Future<bool> openAppSettings() async => true;
  @override
  Future<bool> openLocationSettings() async => true;
}

CampusMapRepository repo(FakePins service, {String Function()? identity}) =>
    CampusMapRepository(
      service: service,
      currentStudentId: identity ?? () => 'account-a',
    );
Future<void> flush() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('repository uses server data, configured bounds and only matching privacy-safe summaries', () async {
    final snapshot = await repo(FakePins()).load();
    expect(snapshot.pins.single.id, 'server-pin');
    expect(snapshot.reports.single.id, 'report');
    expect(snapshot.bounds.minLng, 100);
  });
  test(
    'empty data stays empty and failed reads never fall back to prototype data',
    () async {
      final service = FakePins()..pins = [];
      expect((await repo(service).load()).pins, isEmpty);
      service.fail = true;
      await expectLater(repo(service).load(), throwsStateError);
    },
  );
  test('repository drops a response when signed-in identity changes', () async {
    var identity = 'account-a';
    final service = FakePins()..pending = Completer<List<PresetPinRecord>>();
    final pending = repo(service, identity: () => identity).load();
    identity = 'account-b';
    service.pending!.complete([pin]);
    await expectLater(pending, throwsStateError);
  });
  test('rejects malformed bounds before creating a native map', () async {
    final service = FakePins()
      ..bounds = CampusBoundsModel(
        minLat: 10,
        maxLat: 0,
        minLng: 100,
        maxLng: 110,
        updatedAt: DateTime(2026),
      );
    await expectLater(repo(service).load(), throwsStateError);
  });
  test('controller uses configured geofence, handles stream errors, pauses and resumes', () async {
    final source = FakeLocation();
    final controller = MapController(
      repository: repo(FakePins()),
      location: source,
      autoStart: false,
    );
    addTearDown(controller.dispose);
    addTearDown(source.stream.close);
    await controller.refresh();
    await controller.startLocation();
    expect(controller.isInCampus, isNull);
    source.stream.add(FakePosition(2, 105));
    expect(controller.isInCampus, isTrue);
    source.stream.add(FakePosition(15, 105));
    expect(controller.isInCampus, isFalse);
    source.stream.addError(StateError('GPS'));
    expect(controller.locationEnabled, isFalse);
    expect(controller.isInCampus, isNull);
    controller.pauseLocation();
    await flush();
    expect(source.cancellations, 1);
    await controller.startLocation();
    source.stream.add(FakePosition(2, 105));
    expect(controller.isInCampus, isTrue);
  });
  for (final permission in [
    LocationPermission.denied,
    LocationPermission.deniedForever,
  ]) {
    test(
      'permission $permission leaves campus data available without GPS',
      () async {
        final source = FakeLocation()..permission = permission;
        final controller = MapController(
          repository: repo(FakePins()),
          location: source,
          autoStart: false,
        );
        addTearDown(controller.dispose);
        addTearDown(source.stream.close);
        await controller.refresh();
        await controller.startLocation();
        expect(controller.pins.length, 1);
        expect(controller.locationEnabled, isFalse);
        expect(source.stream.hasListener, isFalse);
        expect(
          source.requests,
          permission == LocationPermission.denied ? 1 : 0,
        );
      },
    );
  }
  test('closing map during permission check never requests permission or starts tracking', () async {
    final source = FakeLocation()
      ..pendingPermission = Completer<LocationPermission>();
    final controller = MapController(
      repository: repo(FakePins()),
      location: source,
      autoStart: false,
    );
    final pending = controller.startLocation();
    await flush();
    controller.dispose();
    source.pendingPermission!.complete(LocationPermission.denied);
    await pending;
    expect(source.requests, 0);
    expect(source.stream.hasListener, isFalse);
    await source.stream.close();
  });
  test('closing during data loading ignores late completion', () async {
    final service = FakePins()..pending = Completer<List<PresetPinRecord>>();
    final controller = MapController(
      repository: repo(service),
      autoStart: false,
    );
    final pending = controller.refresh();
    controller.dispose();
    service.pending!.complete([pin]);
    await pending;
    expect(controller.hasData, isFalse);
  });
  testWidgets(
    'screen shows retry and last-loaded error states without prototype controls',
    (tester) async {
      final service = FakePins()..fail = true;
      final source = FakeLocation()..enabled = false;
      final controller = MapController(
        repository: repo(service),
        location: source,
        autoStart: false,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CampusMapScreen(
            controller: controller,
            mapBuilder: (_, vm) =>
                Center(child: Text('Server pins: ${vm.pins.length}')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('retry-campus-map')), findsOneWidget);
      expect(find.byKey(const ValueKey('map-select-pin-hint')), findsNothing);
      service.fail = false;
      await tapKey(tester, 'retry-campus-map');
      expect(find.text('Server pins: 1'), findsOneWidget);
      expect(find.text('Select a red pin'), findsOneWidget);
      expect(find.textContaining('Location is switched off'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      service.fail = true;
      await tapKey(tester, 'refresh-campus-map');
      expect(find.textContaining('Showing last loaded data'), findsOneWidget);
      expect(find.text('Server pins: 1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await source.stream.close();
    },
  );
  testWidgets(
    'dashboard opens the full map from expand and logout closes its route',
    (tester) async {
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      var opens = 0;
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          campusMapOpener: (context) {
            opens++;
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('Map route')),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(opens, 0);
      await tapKey(tester, 'open-campus-map');
      expect(opens, 1);
      expect(find.text('Map route'), findsOneWidget);
      auth.events.add(null);
      await tester.pumpAndSettle();
      expect(find.text('Map route'), findsNothing);
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
    },
  );
}
