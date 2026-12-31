import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../config/uts_campus_config.dart';

/// North-up preview camera limits in Web Mercator (Google Maps' map projection).
/// Fits the campus and its pins on opening, with room for markers and controls.
/// At overview zoom some surrounding imagery is visible; panning remains bounded.
class CampusPreviewCamera {
  CampusPreviewCamera({
    required this.bounds,
    required this.viewport,
    this.pins = const [],
  });

  final LatLngBounds bounds;
  final Size viewport;
  final List<LatLng> pins;

  static const horizontalPadding = 36.0;
  static const verticalPadding = 80.0;

  Iterable<LatLng> get _points sync* {
    yield bounds.southwest;
    yield bounds.northeast;
    yield* pins.where(
      (point) => point.latitude.isFinite && point.longitude.isFinite,
    );
  }

  static double _x(double longitude) => (longitude + 180) / 360;
  static double _y(double latitude) {
    final sine = math.sin(
      latitude.clamp(-85.05112878, 85.05112878) * math.pi / 180,
    );
    return .5 - math.log((1 + sine) / (1 - sine)) / (4 * math.pi);
  }

  static double _longitude(double x) => x * 360 - 180;
  static double _latitude(double y) {
    final value = math.pi * (1 - 2 * y);
    return math.atan((math.exp(value) - math.exp(-value)) / 2) * 180 / math.pi;
  }

  double get _west =>
      _points.map((point) => _x(point.longitude)).reduce(math.min);
  double get _east =>
      _points.map((point) => _x(point.longitude)).reduce(math.max);
  double get _north =>
      _points.map((point) => _y(point.latitude)).reduce(math.min);
  double get _south =>
      _points.map((point) => _y(point.latitude)).reduce(math.max);

  double get minimumZoom {
    // Fit both dimensions rather than enlarging the campus to cover the frame.
    // The Home-only minimum can be lower than the full-screen map's minimum.
    final usableWidth = math.max(1.0, viewport.width - 2 * horizontalPadding);
    final usableHeight = math.max(1.0, viewport.height - 2 * verticalPadding);
    final scale = math.min(
      usableWidth / (256 * math.max(1e-12, _east - _west)),
      usableHeight / (256 * math.max(1e-12, _south - _north)),
    );
    return (math.log(scale) / math.ln2 - .02)
        .clamp(0.0, UtsCampusConfig.maxZoom)
        .toDouble();
  }

  CameraPosition get initialPosition => CameraPosition(
    target: LatLng(
      _latitude((_north + _south) / 2),
      _longitude((_west + _east) / 2),
    ),
    zoom: minimumZoom,
  );

  LatLngBounds targetBounds(double zoom) {
    final world =
        256 * math.pow(2, zoom.clamp(minimumZoom, UtsCampusConfig.maxZoom));
    final halfWidth = math.min(
      viewport.width / (2 * world),
      (_east - _west) / 2,
    );
    final halfHeight = math.min(
      viewport.height / (2 * world),
      (_south - _north) / 2,
    );
    return LatLngBounds(
      southwest: LatLng(
        _latitude(_south - halfHeight),
        _longitude(_west + halfWidth),
      ),
      northeast: LatLng(
        _latitude(_north + halfHeight),
        _longitude(_east - halfWidth),
      ),
    );
  }

  CameraPosition constrain(CameraPosition position) {
    final zoom = position.zoom
        .clamp(minimumZoom, UtsCampusConfig.maxZoom)
        .toDouble();
    final targets = targetBounds(zoom);
    return CameraPosition(
      target: LatLng(
        position.target.latitude
            .clamp(targets.southwest.latitude, targets.northeast.latitude)
            .toDouble(),
        position.target.longitude
            .clamp(targets.southwest.longitude, targets.northeast.longitude)
            .toDouble(),
      ),
      zoom: zoom,
    );
  }
}
