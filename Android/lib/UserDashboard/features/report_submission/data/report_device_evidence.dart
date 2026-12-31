import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';

import '../models/report_evidence.dart';

enum ReportPhotoSource { gallery, camera }

abstract class ReportMediaPicker {
  Future<List<ReportPhoto>> pick(
    int remaining, {
    ReportPhotoSource source = ReportPhotoSource.gallery,
  });
}

/// Android may restart the app while the system camera/picker is open.
abstract class ReportMediaRecovery {
  Future<List<ReportPhoto>> recover(int remaining);
}

class DeviceReportMediaPicker
    implements ReportMediaPicker, ReportMediaRecovery {
  DeviceReportMediaPicker({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();
  final ImagePicker _picker;

  @override
  Future<List<ReportPhoto>> pick(
    int remaining, {
    ReportPhotoSource source = ReportPhotoSource.gallery,
  }) async {
    if (remaining < 1) throw const ReportEvidenceProblem('photoLimit');
    try {
      final List<XFile> selected;
      if (source == ReportPhotoSource.camera) {
        if (!_picker.supportsImageSource(ImageSource.camera)) {
          throw const ReportEvidenceProblem('photoCameraUnavailable');
        }
        final image = await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 2048,
          maxHeight: 2048,
          imageQuality: 90,
          requestFullMetadata: false,
        );
        selected = [if (image != null) image];
      } else if (remaining == 1) {
        final image = await _picker.pickImage(
          source: ImageSource.gallery,
          requestFullMetadata: false,
        );
        selected = [if (image != null) image];
      } else {
        selected = await _picker.pickMultiImage(
          limit: remaining,
          requestFullMetadata: false,
        );
      }
      return await _readPhotos(selected, remaining);
    } on PlatformException catch (error) {
      throw _problem(error);
    }
  }

  @override
  Future<List<ReportPhoto>> recover(int remaining) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android)
      return const [];
    try {
      final response = await _picker.retrieveLostData();
      if (response.isEmpty) return const [];
      if (response.exception case final error?) throw _problem(error);
      return await _readPhotos(
        response.files ?? [if (response.file case final file?) file],
        remaining,
      );
    } on PlatformException catch (error) {
      throw _problem(error);
    }
  }

  Future<List<ReportPhoto>> _readPhotos(
    List<XFile> selected,
    int remaining,
  ) async {
    if (selected.length > remaining)
      throw const ReportEvidenceProblem('photoLimit');
    final result = <ReportPhoto>[];
    for (final image in selected) {
      if (await image.length() > ReportPhoto.maxBytes)
        throw const ReportEvidenceProblem('photoInvalid');
      final bytes = await image.readAsBytes();
      final photo = ReportPhoto(name: image.name, bytes: bytes);
      // Validate the actual content; a renamed file is not sufficient.
      try {
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: 2048,
          targetHeight: 2048,
          allowUpscaling: false,
        );
        try {
          final frame = await codec.getNextFrame();
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      } catch (_) {
        throw const ReportEvidenceProblem('photoInvalid');
      }
      result.add(photo);
    }
    return result;
  }

  ReportEvidenceProblem _problem(PlatformException error) =>
      ReportEvidenceProblem(switch (error.code.toLowerCase()) {
        'camera_access_denied' ||
        'camera_access_denied_without_prompt' ||
        'camera_access_restricted' => 'photoCameraDenied',
        'photo_access_denied' ||
        'photo_access_denied_without_prompt' ||
        'photo_access_restricted' ||
        'storage_access_denied' => 'photoGalleryDenied',
        'no_available_camera' ||
        'camera_unavailable' ||
        'no_camera' => 'photoCameraUnavailable',
        'already_active' => 'photoPickerBusy',
        _ => 'photoPickFailed',
      });
}

abstract class ReportLocationSource {
  Future<ReporterLocation> capture({bool Function()? active});
}

class DeviceReportLocationSource implements ReportLocationSource {
  @override
  Future<ReporterLocation> capture({bool Function()? active}) async {
    void check() {
      if (active != null && !active()) {
        throw const ReportEvidenceProblem('gpsUnavailable');
      }
    }

    check();
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const ReportEvidenceProblem('gpsServiceDisabled');
    }
    check();
    var permission = await Geolocator.checkPermission();
    check();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    check();
    if (permission == LocationPermission.deniedForever) {
      throw const ReportEvidenceProblem('gpsPermanentlyDenied');
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw const ReportEvidenceProblem('gpsDenied');
    }
    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 15),
    );
    check();
    if (position.isMocked) throw const ReportEvidenceProblem('gpsMocked');
    return ReporterLocation(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracy: position.accuracy,
      capturedAt: position.timestamp,
    );
  }
}
