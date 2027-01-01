import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/data/student_reports_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/navigation/map_external_bridges.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/map_controller.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_preview.dart';
import 'package:mobile_app_development_assignment_group_12/Map/features/campus_map/presentation/campus_map_screen.dart';

import 'student_auth_test.dart' show FakeAuth, student;
import 'student_map_integration_test.dart'
    show FakePins, FakeLocation, repo, pin;
import 'student_report_submission_test.dart' show FakeSubmission, fill;
import 'student_chat_ui_test.dart' show tapKey;

class LiveReports extends FakeSubmission implements StudentReportsLiveGateway {
  void Function()? change;
  int starts = 0, stops = 0;
  @override
  Future<void> Function() watch(String id, void Function() onChanged) {
    starts++;
    change = onChanged;
    return () async {
      stops++;
    };
  }
}

void main() {
  testWidgets(
    'live events refresh history and notify maps; stale events after logout are ignored',
    (tester) async {
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      final gateway = LiveReports();
      await tester.pumpWidget(MyApp(auth: auth, reportsGateway: gateway));
      await tester.pumpAndSettle();
      final host = MapReportHost.of(
        tester.element(find.byKey(const ValueKey('map-report-instruction'))),
      )!;
      var notifications = 0;
      host.reportChanges!.addListener(() => notifications++);
      final before = gateway.reads;
      final stale = gateway.change!;
      stale();
      await tester.pumpAndSettle();
      expect(gateway.reads, before + 1);
      expect(notifications, 1);
      expect(gateway.starts, 1);
      auth.events.add(null);
      await tester.pumpAndSettle();
      final after = gateway.reads;
      expect(gateway.stops, 1);
      stale();
      await tester.pumpAndSettle();
      expect(gateway.reads, after);
      expect(notifications, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'live report subscriptions pause and resume without accepting old callbacks',
    (tester) async {
      final auth = FakeAuth()..restored = student();
      addTearDown(auth.events.close);
      final gateway = LiveReports();
      await tester.pumpWidget(MyApp(auth: auth, reportsGateway: gateway));
      await tester.pumpAndSettle();
      final stale = gateway.change!;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pumpAndSettle();
      }
      expect(gateway.stops, 1);
      final before = gateway.reads;
      stale();
      await tester.pumpAndSettle();
      expect(gateway.reads, before);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pumpAndSettle();
      }
      expect(gateway.starts, 2);
      expect(gateway.reads, greaterThan(before));
      final resumed = gateway.reads;
      stale();
      await tester.pumpAndSettle();
      expect(gateway.reads, resumed);
      gateway.change!();
      await tester.pumpAndSettle();
      expect(gateway.reads, resumed + 1);
      expect(tester.takeException(), isNull);
    },
  );

  for (final fullScreen in [false, true]) {
    testWidgets(
      'successful report from fullScreen=$fullScreen refreshes shared map data',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final auth = FakeAuth()..restored = student();
        addTearDown(auth.events.close);
        final gateway = FakeSubmission();
        await tester.pumpWidget(
          MyApp(
            auth: auth,
            reportsGateway: gateway,
            submissionGateway: gateway,
          ),
        );
        await tester.pumpAndSettle();
        var context = tester.element(
          find.byKey(const ValueKey('map-report-instruction')),
        );
        var changes = 0;
        MapReportHost.of(context)!.reportChanges!.addListener(() => changes++);
        if (fullScreen) {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (context) => Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => MapExternalBridges.openMakeReport(
                      context,
                      pinId: 'server-pin',
                      blockName: 'Library',
                      sectionTitle: 'Entrance',
                      lat: 2,
                      lng: 105,
                    ),
                    child: const Text('Report from map'),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Report from map'));
        } else {
          MapExternalBridges.openMakeReport(
            context,
            pinId: 'server-pin',
            blockName: 'Library',
            sectionTitle: 'Entrance',
            lat: 2,
            lng: 105,
          );
        }
        await tester.pumpAndSettle();
        await fill(tester, manualLocation: false);
        await tapKey(tester, 'submit-report');
        await tapKey(tester, 'confirm-submit-report');
        expect(
          find.byKey(const ValueKey('submitted-report-id')),
          findsOneWidget,
        );
        expect(gateway.sent.single.pinId, 'server-pin');
        expect(gateway.sent.single.location, 'Library - Entrance');
        expect(changes, 1);
        expect(gateway.records, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'fullScreen=$fullScreen listens for report changes and detaches on close',
      (tester) async {
        final changes = ValueNotifier<int>(0);
        addTearDown(changes.dispose);
        final service = FakePins();
        final location = FakeLocation()..enabled = false;
        final controller = MapController(
          repository: repo(service),
          location: location,
          autoStart: false,
        );
        final map = fullScreen
            ? CampusMapScreen(
                controller: controller,
                mapBuilder: (_, vm) => Text('Reports: ${vm.reports.length}'),
              )
            : CampusMapPreview(
                controller: controller,
                mapBuilder: (vm) => Text('Reports: ${vm.reports.length}'),
              );
        await tester.pumpWidget(
          MaterialApp(
            home: MapReportHost(reportChanges: changes, child: map),
          ),
        );
        await tester.pumpAndSettle();
        final before = service.loads;
        changes.value++;
        await tester.pumpAndSettle();
        expect(service.loads, before + 1);
        await tester.pumpWidget(const SizedBox());
        final after = service.loads;
        changes.value++;
        await tester.pumpAndSettle();
        expect(service.loads, after);
        expect(tester.takeException(), isNull);
        await location.stream.close();
      },
    );
  }

  test(
    'map queues a fresh read when an update arrives during an older read',
    () async {
      final service = FakePins()..pending = Completer();
      final location = FakeLocation();
      final controller = MapController(
        repository: repo(service),
        location: location,
        autoStart: false,
      );
      final first = controller.refresh();
      await controller.refresh();
      final pending = service.pending!;
      service.pending = null;
      pending.complete([pin]);
      await first;
      await Future<void>.delayed(Duration.zero);
      expect(service.loads, 2);
      expect(controller.hasError, isFalse);
      controller.dispose();
      await location.stream.close();
    },
  );
}
