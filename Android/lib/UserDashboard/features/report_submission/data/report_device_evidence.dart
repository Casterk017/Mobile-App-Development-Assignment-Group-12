import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';

import '../models/report_evidence.dart';

abstract class ReportMediaPicker {
  Future<List<ReportPhoto>> pick(int remaining);
}

class DeviceReportMediaPicker implements ReportMediaPicker {
  @override
  Future<List<ReportPhoto>> pick(int remaining) async {
    if (remaining < 1) throw const ReportEvidenceProblem('photoLimit');
    final picker = ImagePicker();
    final selected = remaining == 1
        ? [
            if (await picker.pickImage(source: ImageSource.gallery)
                case final image?)
              image,
          ]
        : await picker.pickMultiImage(limit: remaining);
    if (selected.length > remaining) {
      throw const ReportEvidenceProblem('photoLimit');
    }
    final result = <ReportPhoto>[];
    for (final image in selected) {
      if (await image.length() > ReportPhoto.maxBytes) {
        throw const ReportEvidenceProblem('photoInvalid');
      }
      final bytes = await image.readAsBytes();
      final photo = ReportPhoto(name: image.name, bytes: bytes);
      // Verify that the selected file is decodable, not only a renamed extension.
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 2048,
        targetHeight: 2048,
      );
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
      result.add(photo);
    }
    return result;
  }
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
