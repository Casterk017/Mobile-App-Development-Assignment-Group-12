import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../data/campus_map_repository.dart';
import '../data/models.dart';

enum CampusLocationStatus {
  checking,
  live,
  serviceDisabled,
  denied,
  permanentlyDenied,
  unavailable,
  paused,
}

abstract class CampusLocationSource {
  Future<bool> isEnabled();
  Future<LocationPermission> checkPermission();
  Future<LocationPermission> requestPermission();
  Stream<Position> positions();
  Future<bool> openAppSettings();
  Future<bool> openLocationSettings();
}

class DeviceCampusLocationSource implements CampusLocationSource {
  @override
  Future<bool> isEnabled() => Geolocator.isLocationServiceEnabled();
  @override
  Future<LocationPermission> checkPermission() => Geolocator.checkPermission();
  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();
  @override
  Stream<Position> positions() => Geolocator.getPositionStream();
  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();
  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}

class MapController extends ChangeNotifier {
  MapController({
    CampusMapRepository? repository,
    CampusLocationSource? location,
    bool autoStart = true,
  }) : _repository = repository ?? CampusMapRepository(),
       _location = location ?? DeviceCampusLocationSource() {
    if (autoStart) {
      unawaited(refresh());
      unawaited(startLocation());
    }
  }
  final CampusMapRepository _repository;
  final CampusLocationSource _location;
  CampusMapSnapshot? _snapshot;
  bool isLoading = false;
  bool hasError = false;
  bool _disposed = false;
  bool _refreshRequested = false;
  int _dataGeneration = 0, _locationGeneration = 0;
  CampusLocationStatus locationStatus = CampusLocationStatus.checking;
  StreamSubscription<Position>? _positionStream;
  LatLng? _position;
  bool? isInCampus;
  bool get hasData => _snapshot != null;
  bool get offline => _snapshot?.offline ?? false;
  bool get reportsAvailable => _snapshot?.reportsAvailable ?? false;
  DateTime? get syncedAt => _snapshot?.syncedAt;
  bool get locationEnabled => locationStatus == CampusLocationStatus.live;
  List<BlockPinModel> get pins => _snapshot?.pins ?? const [];
  List<PinReportSummary> get reports => _snapshot?.reports ?? const [];
  LatLngBounds? get bounds => _snapshot == null
      ? null
      : LatLngBounds(
          southwest: LatLng(_snapshot!.bounds.minLat, _snapshot!.bounds.minLng),
          northeast: LatLng(_snapshot!.bounds.maxLat, _snapshot!.bounds.maxLng),
        );

  Future<void> refresh() async {
    if (_disposed) return;
    if (isLoading) {
      _refreshRequested = true;
      return;
    }
    final generation = ++_dataGeneration;
    isLoading = true;
    hasError = false;
    notifyListeners();
    try {
      final snapshot = await _repository.load();
      if (_disposed || generation != _dataGeneration) return;
      _snapshot = snapshot;
      _checkGeofence();
    } catch (_) {
      if (!_disposed && generation == _dataGeneration) hasError = true;
    } finally {
      if (!_disposed && generation == _dataGeneration) {
        isLoading = false;
        notifyListeners();
        if (_refreshRequested) {
          _refreshRequested = false;
          unawaited(refresh());
        }
      }
    }
  }

  bool _locationActive(int generation) =>
      !_disposed && generation == _locationGeneration;
  Future<void> _cancelPositionStream() async {
    final previous = _positionStream;
    _positionStream = null;
    try {
      await previous?.cancel();
    } catch (_) {
      /* Already detached. */
    }
  }

  Future<void> startLocation() async {
    if (_disposed) return;
    final generation = ++_locationGeneration;
    locationStatus = CampusLocationStatus.checking;
    isInCampus = null;
    _position = null;
    notifyListeners();
    await _cancelPositionStream();
    if (!_locationActive(generation)) return;
    try {
      final enabled = await _location.isEnabled();
      if (!_locationActive(generation)) return;
      if (!enabled) {
        locationStatus = CampusLocationStatus.serviceDisabled;
        return;
      }
      var permission = await _location.checkPermission();
      if (!_locationActive(generation)) return;
      if (permission == LocationPermission.denied) {
        permission = await _location.requestPermission();
        if (!_locationActive(generation)) return;
      }
      if (permission == LocationPermission.deniedForever) {
        locationStatus = CampusLocationStatus.permanentlyDenied;
        return;
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        locationStatus = CampusLocationStatus.denied;
        return;
      }
      locationStatus = CampusLocationStatus.live;
      _positionStream = _location.positions().listen(
        (position) {
          if (!_locationActive(generation)) return;
          if (!position.latitude.isFinite ||
              !position.longitude.isFinite ||
              position.latitude.abs() > 90 ||
              position.longitude.abs() > 180) {
            return;
          }
          _position = LatLng(position.latitude, position.longitude);
          _checkGeofence();
          notifyListeners();
        },
        onError: (Object _) {
          if (_locationActive(generation)) {
            locationStatus = CampusLocationStatus.unavailable;
            isInCampus = null;
            notifyListeners();
          }
        },
        onDone: () {
          if (_locationActive(generation)) {
            locationStatus = CampusLocationStatus.unavailable;
            isInCampus = null;
            notifyListeners();
          }
        },
      );
    } catch (_) {
      if (_locationActive(generation)) {
        locationStatus = CampusLocationStatus.unavailable;
      }
    } finally {
      if (_locationActive(generation)) notifyListeners();
    }
  }

  Future<void> openLocationSettings() async {
    if (_disposed) return;
    try {
      if (locationStatus == CampusLocationStatus.serviceDisabled) {
        await _location.openLocationSettings();
      } else {
        await _location.openAppSettings();
      }
    } catch (_) {
      if (!_disposed) {
        locationStatus = CampusLocationStatus.unavailable;
        isInCampus = null;
        notifyListeners();
      }
    }
  }

  void pauseLocation() {
    if (_disposed) return;
    ++_locationGeneration;
    locationStatus = CampusLocationStatus.paused;
    isInCampus = null;
    _position = null;
    unawaited(_cancelPositionStream());
    notifyListeners();
  }

  void _checkGeofence() {
    final position = _position;
    isInCampus = _snapshot == null || position == null || !locationEnabled
        ? null
        : _snapshot!.bounds.contains(position.latitude, position.longitude);
  }

  List<PinReportSummary> getReportsForPin(String pinId) =>
      reports.where((r) => r.pinId == pinId).toList(growable: false);
  @override
  void dispose() {
    _disposed = true;
    ++_dataGeneration;
    ++_locationGeneration;
    unawaited(_cancelPositionStream());
    super.dispose();
  }
}
