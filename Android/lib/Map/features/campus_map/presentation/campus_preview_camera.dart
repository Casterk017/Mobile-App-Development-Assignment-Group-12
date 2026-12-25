import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../config/uts_campus_config.dart';

/// North-up preview camera limits in Web Mercator (Google Maps' map projection).
/// Insets the allowed camera centres by half the visible viewport, so a centre
/// inside campus cannot still reveal the surroundings along the frame's edges.
class CampusPreviewCamera {
  CampusPreviewCamera({required this.bounds, required this.viewport});

  final LatLngBounds bounds;
  final Size viewport;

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

  double get _west => _x(bounds.southwest.longitude);
  double get _east => _x(bounds.northeast.longitude);
  double get _north => _y(bounds.northeast.latitude);
  double get _south => _y(bounds.southwest.latitude);

  double get minimumZoom {
    // "Cover" the frame with the campus, rather than fitting the whole campus
    // into the frame with extra surrounding geography. Small slack absorbs
    // native camera rounding at the minimum zoom.
    final scale = math.max(
      viewport.width / (256 * (_east - _west)),
      viewport.height / (256 * (_south - _north)),
    );
    return (math.log(scale) / math.ln2 + .02)
        .clamp(UtsCampusConfig.minZoom, UtsCampusConfig.maxZoom)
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
