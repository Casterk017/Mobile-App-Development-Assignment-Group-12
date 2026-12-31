import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/data/report_device_evidence.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/models/report_evidence.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/view_models/report_submission_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/report_submission/views/report_submission_page.dart';

import 'student_completion_test.dart' show host;
import 'student_chat_ui_test.dart' show tapKey;
import 'student_report_submission_test.dart' show FakeSubmission, fill;

class RecordingImagePicker extends ImagePicker {
  ImageSource? source;
  int? quality, limit;
  double? width, height;
  bool? metadata;
  bool cameraAvailable = true;
  int launches = 0;
  Object? error;
  XFile? image;
  List<XFile> images = [];
  LostDataResponse lost = LostDataResponse.empty();
  @override
  bool supportsImageSource(ImageSource source) =>
      source != ImageSource.camera || cameraAvailable;
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    this.source = source;
    quality = imageQuality;
    width = maxWidth;
    height = maxHeight;
    metadata = requestFullMetadata;
    launches++;
    if (error != null) throw error!;
    return image;
  }

  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async {
    this.limit = limit;
    metadata = requestFullMetadata;
    launches++;
    if (error != null) throw error!;
    return images;
  }

  @override
  Future<LostDataResponse> retrieveLostData() async => lost;
}

class SourcePicker implements ReportMediaPicker, ReportMediaRecovery {
  final sources = <ReportPhotoSource>[];
  final capacities = <int>[];
  List<ReportPhoto> selected = [], interrupted = [];
  Object? error;
  Completer<List<ReportPhoto>>? pending;
  Completer<List<ReportPhoto>>? recovery;
  @override
  Future<List<ReportPhoto>> pick(
    int remaining, {
    ReportPhotoSource source = ReportPhotoSource.gallery,
  }) async {
    sources.add(source);
    capacities.add(remaining);
    if (error != null) throw error!;
    return pending == null ? selected : pending!.future;
  }

  @override
  Future<List<ReportPhoto>> recover(int remaining) async =>
      recovery == null ? interrupted : recovery!.future;
}

Uint8List png() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNg6HABAAFYAM2Vg9d7AAAAAElFTkSuQmCC',
);

ReportPhoto photo() => ReportPhoto(name: 'camera.png', bytes: png());
ReportSubmissionViewModel model(
  SourcePicker picker, {
  FakeSubmission? gateway,
  bool Function()? active,
}) => ReportSubmissionViewModel(
  studentId: 'account-a',
  gateway: gateway ?? FakeSubmission(),
  sessionActive: active ?? () => true,
  mediaPicker: picker,
);
Matcher problem(String key) => isA<ReportEvidenceProblem>().having(
  (e) => e.messageKey,
  'message key',
  key,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('device adapter launches the real camera API and validates its returned photo', () async {
    final picker = RecordingImagePicker()
      ..image = XFile.fromData(png(), name: 'camera.png');
    final photos = await DeviceReportMediaPicker(picker: picker)
        .pick(5, source: ReportPhotoSource.camera);
    expect(picker.source, ImageSource.camera);
    expect(picker.quality, 90);
    expect(picker.width, 2048);
    expect(picker.height, 2048);
    expect(picker.metadata, isFalse);
    expect(photos.single.contentType, 'image/png');
    expect(photos.single.bytes, png());
  });
  test('gallery respects remaining capacity and uses single selection for the final slot', () async {
    final picker = RecordingImagePicker()
      ..images = [XFile.fromData(png(), name: 'gallery.png')];
    final adapter = DeviceReportMediaPicker(picker: picker);
    expect(await adapter.pick(3), hasLength(1));
    expect(picker.limit, 3);
    expect(picker.metadata, isFalse);
    picker.image = picker.images.single;
    expect(await adapter.pick(1), hasLength(1));
    expect(picker.source, ImageSource.gallery);
  });
  test(
    'camera cancellation and gallery cancellation return no photos',
    () async {
      final adapter = DeviceReportMediaPicker(picker: RecordingImagePicker());
      expect(await adapter.pick(2, source: ReportPhotoSource.camera), isEmpty);
      expect(await adapter.pick(2), isEmpty);
    },
  );
  for (final entry in {
    'camera_access_denied': 'photoCameraDenied',
    'camera_access_denied_without_prompt': 'photoCameraDenied',
    'camera_access_restricted': 'photoCameraDenied',
    'photo_access_denied': 'photoGalleryDenied',
    'photo_access_denied_without_prompt': 'photoGalleryDenied',
    'no_available_camera': 'photoCameraUnavailable',
    'already_active': 'photoPickerBusy',
  }.entries) {
    test('platform error ${entry.key} shows a useful error', () async {
      final picker = RecordingImagePicker()
        ..error = PlatformException(code: entry.key);
      await expectLater(
        DeviceReportMediaPicker(picker: picker)
            .pick(2, source: ReportPhotoSource.camera),
        throwsA(problem(entry.value)),
      );
    });
  }
  test('missing camera and full attachments never launch a picker', () async {
    final picker = RecordingImagePicker()..cameraAvailable = false;
    final adapter = DeviceReportMediaPicker(picker: picker);
    await expectLater(
      adapter.pick(2, source: ReportPhotoSource.camera),
      throwsA(problem('photoCameraUnavailable')),
    );
    await expectLater(adapter.pick(0), throwsA(problem('photoLimit')));
    expect(picker.launches, 0);
  });
  test('oversized, corrupt and excess returned files are rejected', () async {
    final picker = RecordingImagePicker();
    final adapter = DeviceReportMediaPicker(picker: picker);
    picker.image = XFile.fromData(
      Uint8List(ReportPhoto.maxBytes + 1),
      name: 'large.jpg',
    );
    await expectLater(adapter.pick(1), throwsA(problem('photoInvalid')));
    picker.image = XFile.fromData(
      Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 1]),
      name: 'corrupt.png',
    );
    await expectLater(adapter.pick(1), throwsA(problem('photoInvalid')));
    picker.images = List.generate(
      3,
      (_) => XFile.fromData(png(), name: 'extra.png'),
    );
    await expectLater(adapter.pick(2), throwsA(problem('photoLimit')));
  });
  test(
    'Android lost photos are decoded and surfaced for explicit review',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final picker = RecordingImagePicker()
        ..lost = LostDataResponse(
          files: [XFile.fromData(png(), name: 'recovered.png')],
        );
      final recovered = await DeviceReportMediaPicker(picker: picker)
          .recover(5);
      expect(recovered.single.bytes, png());
      expect(recovered.single.contentType, 'image/png');
      picker.lost = LostDataResponse(
        exception: PlatformException(code: 'camera_access_denied'),
      );
      await expectLater(
        DeviceReportMediaPicker(picker: picker).recover(5),
        throwsA(problem('photoCameraDenied')),
      );
    },
  );
  test('recovered images are never attached without confirmation and can be discarded', () async {
    final picker = SourcePicker()..interrupted = [photo()];
    final vm = model(picker);
    addTearDown(vm.dispose);
    await vm.checkRecoveredPhotos();
    expect(vm.photos, isEmpty);
    expect(vm.recoveredPhotos, hasLength(1));
    vm.discardRecoveredPhotos();
    expect(vm.recoveredPhotos, isEmpty);
    await vm.checkRecoveredPhotos();
    vm.acceptRecoveredPhotos();
    expect(vm.photos, hasLength(1));
    expect(vm.recoveredPhotos, isEmpty);
  });
  test('duplicate launches, cancellation and a late camera response do not alter a signed-out account', () async {
    var active = true;
    final picker = SourcePicker()..pending = Completer<List<ReportPhoto>>();
    final vm = model(picker, active: () => active);
    addTearDown(vm.dispose);
    final request = vm.pickPhotos(source: ReportPhotoSource.camera);
    await vm.pickPhotos(source: ReportPhotoSource.gallery);
    expect(picker.sources, [ReportPhotoSource.camera]);
    active = false;
    picker.pending!.complete([photo()]);
    await request;
    expect(vm.photos, isEmpty);
  });
  test('late recovery cannot populate a disposed report', () async {
    final picker = SourcePicker()..recovery = Completer<List<ReportPhoto>>();
    final vm = model(picker);
    final request = vm.checkRecoveredPhotos();
    vm.dispose();
    picker.recovery!.complete([photo()]);
    await request;
    expect(vm.recoveredPhotos, isEmpty);
  });
  testWidgets(
    'camera choice adds a removable attachment and submits its bytes through the report gateway',
    (tester) async {
      final picker = SourcePicker()..selected = [photo()];
      final gateway = FakeSubmission();
      final vm = model(picker, gateway: gateway);
      await tester.pumpWidget(host(ReportSubmissionPage(viewModel: vm)));
      await tester.pumpAndSettle();
      await tapKey(tester, 'add-report-photos');
      expect(
        find.byKey(const ValueKey('report-photo-gallery')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('report-photo-camera')), findsOneWidget);
      expect(picker.sources, isEmpty);
      await tapKey(tester, 'report-photo-camera');
      expect(picker.sources, [ReportPhotoSource.camera]);
      expect(
        find.byKey(const ValueKey('remove-report-photo-0')),
        findsOneWidget,
      );
      await fill(tester);
      await tapKey(tester, 'submit-report');
      expect(
        find.byKey(const ValueKey('report-review-photo-0')),
        findsOneWidget,
      );
      expect(gateway.sent, isEmpty);
      await tapKey(tester, 'report-review-photo-0');
      final image = tester.widget<Image>(
        find.byKey(const ValueKey('report-review-full-photo')),
      );
      expect((image.image as MemoryImage).bytes, png());
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(gateway.sent, isEmpty);
      await tapKey(tester, 'close-report-review-photo');
      expect(
        find.byKey(const ValueKey('confirm-submit-report')),
        findsOneWidget,
      );
      await tapKey(tester, 'confirm-submit-report');
      expect(gateway.sent.single.photos.single.bytes, png());
      expect(vm.confirmed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'cancelling the source popup preserves the report and launches nothing',
    (tester) async {
      final picker = SourcePicker();
      final vm = model(picker);
      await tester.pumpWidget(host(ReportSubmissionPage(viewModel: vm)));
      await tester.pumpAndSettle();
      await fill(tester);
      await tapKey(tester, 'add-report-photos');
      await tapKey(tester, 'cancel-report-photo-source');
      expect(picker.sources, isEmpty);
      expect(vm.photos, isEmpty);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('report-title-input')),
            )
            .controller!
            .text,
        'Broken library light',
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'camera denial keeps the draft and students can retry using the gallery',
    (tester) async {
      final picker = SourcePicker()
        ..error = const ReportEvidenceProblem('photoCameraDenied');
      final vm = model(picker);
      await tester.pumpWidget(host(ReportSubmissionPage(viewModel: vm)));
      await tester.pumpAndSettle();
      await fill(tester);
      await tapKey(tester, 'add-report-photos');
      await tapKey(tester, 'report-photo-camera');
      expect(
        find.text(CampusStrings.translations['photoCameraDenied']!.first),
        findsOneWidget,
      );
      expect(vm.photos, isEmpty);
      picker.error = null;
      picker.selected = [photo()];
      await tapKey(tester, 'add-report-photos');
      await tapKey(tester, 'report-photo-gallery');
      expect(vm.photos, hasLength(1));
      expect(vm.evidenceError, isNull);
      expect(picker.sources, [
        ReportPhotoSource.camera,
        ReportPhotoSource.gallery,
      ]);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('recovered photo preview requires an explicit attach action', (
    tester,
  ) async {
    final picker = SourcePicker()..interrupted = [photo()];
    final vm = model(picker);
    await tester.pumpWidget(host(ReportSubmissionPage(viewModel: vm)));
    await tester.pumpAndSettle();
    expect(vm.photos, isEmpty);
    await tapKey(tester, 'accept-recovered-report-photos');
    expect(vm.photos, hasLength(1));
    expect(
      find.byKey(const ValueKey('accept-recovered-report-photos')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('remove-report-photo-0')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final language in ['en', 'ms', 'zh']) {
    testWidgets(
      'photo source options remain usable with large $language text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final picker = SourcePicker();
        await tester.pumpWidget(
          host(
            ReportSubmissionPage(viewModel: model(picker)),
            language: language,
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('add-report-photos')),
          140,
          scrollable: find
              .descendant(
                of: find.byType(ReportSubmissionPage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tapKey(tester, 'add-report-photos');
        await tapKey(tester, 'report-photo-camera');
        expect(picker.sources, [ReportPhotoSource.camera]);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
