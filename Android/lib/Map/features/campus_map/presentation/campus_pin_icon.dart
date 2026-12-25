import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Classic red pin with no invisible touch padding around the 20 x 30dp art.
class CampusPinIcon {
  static const width = 20.0;
  static const height = 30.0;
  static Future<BitmapDescriptor>? _cached;
  static Future<BitmapDescriptor> load() => _cached ??= _render();

  /// Shared drawing/hit geometry. Map taps outside this silhouette do nothing.
  static Path get shape => Path()
    ..moveTo(10, 30)
    ..cubicTo(7, 25, 0, 16, 0, 10)
    ..cubicTo(0, 4.48, 4.48, 0, 10, 0)
    ..cubicTo(15.52, 0, 20, 4.48, 20, 10)
    ..cubicTo(20, 16, 13, 25, 10, 30)
    ..close();

  static bool contains(Offset position) => shape.contains(position);

  static Future<BitmapDescriptor> _render() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(3);
    canvas.drawPath(
      shape,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          const Offset(20, 30),
          [
            const Color(0xFFF45145),
            const Color(0xFFEA4335),
            const Color(0xFFD93025),
          ],
          [0, .55, 1],
        ),
    );
    canvas.drawCircle(
      const Offset(10, 10),
      4,
      Paint()..color = const Color(0xFFB3261E),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(60, 90);
    picture.dispose();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Pin image unavailable.');
      return BitmapDescriptor.bytes(
        bytes.buffer.asUint8List(),
        width: width,
        height: height,
      );
    } finally {
      image.dispose();
    }
  }
}
