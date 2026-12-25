import 'package:flutter/foundation.dart';

class ReportPhoto {
  ReportPhoto({required this.name, required Uint8List bytes})
    : bytes = Uint8List.fromList(bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes || contentType == null) {
      throw const ReportEvidenceProblem('photoInvalid');
    }
  }
  static const maxBytes = 10 * 1024 * 1024;
  static const maxPhotos = 5;
  final String name;
  final Uint8List bytes;
  String? get contentType {
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255) {
      return 'image/jpeg';
    }
    if (bytes.length >= 8 &&
        listEquals(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10])) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }
    return null;
  }
}

class ReporterLocation {
  const ReporterLocation({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.capturedAt,
  });
  final double latitude, longitude, accuracy;
  final DateTime capturedAt;
  bool get valid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude.abs() <= 90 &&
      longitude.abs() <= 180 &&
      accuracy.isFinite &&
      accuracy >= 0;
}

class ReportEvidenceProblem implements Exception {
  const ReportEvidenceProblem(this.messageKey);
  final String messageKey;
}
