import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum HomeLocationStatus { idle, checking, ready, denied, unavailable }

/// A single device-local navigation fix per app launch, never report evidence.
abstract interface class HomeLocationDevice {
  Future<LocationPermission> permission();
  Future<LocationPermission> requestPermission();
  Future<bool> enabled();
  Future<Position> capture();
}

class GeolocatorHomeLocationDevice implements HomeLocationDevice {
  @override
  Future<LocationPermission> permission() => Geolocator.checkPermission();
  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();
  @override
  Future<bool> enabled() => Geolocator.isLocationServiceEnabled();
  @override
  Future<Position> capture() => Geolocator.getCurrentPosition(
    desiredAccuracy: LocationAccuracy.high,
    timeLimit: const Duration(seconds: 15),
  );
}

class HomeLocationController extends ChangeNotifier {
  HomeLocationController({
    required this.device,
    required this.readPrompted,
    required this.writePrompted,
  });

  factory HomeLocationController.device() {
    final preferences = SharedPreferencesAsync();
    const key = 'campussafe.location.permissionPrompted';
    return HomeLocationController(
      device: GeolocatorHomeLocationDevice(),
      readPrompted: () => preferences.getBool(key),
      writePrompted: () => preferences.setBool(key, true),
    );
  }

  final HomeLocationDevice device;
  final Future<bool?> Function() readPrompted;
  final Future<void> Function() writePrompted;
  HomeLocationStatus status = HomeLocationStatus.idle;
  LatLng? position;
  Future<void>? _capture;
  bool _disposed = false;

  Future<void> start() {
    if (_disposed) return Future<void>.value();
    return _capture ??= _captureOnce();
  }

  Future<void> _captureOnce() async {
    status = HomeLocationStatus.checking;
    notifyListeners();
    try {
      var permission = await device.permission();
      if (_disposed) return;
      if (permission == LocationPermission.denied) {
        // A previous denial is respected; the user can change OS settings later.
        final prompted = await readPrompted();
        if (_disposed) return;
        if (prompted != true) {
          // Persist before opening the OS prompt, so restarts do not nag users.
          await writePrompted();
          if (_disposed) return;
          permission = await device.requestPermission();
          if (_disposed) return;
        }
      }
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        status = HomeLocationStatus.denied;
        return;
      }
      final enabled = await device.enabled();
      if (_disposed) return;
      if (!enabled) {
        status = HomeLocationStatus.unavailable;
        return;
      }
      final fix = await device.capture().timeout(const Duration(seconds: 18));
      if (_disposed) return;
      if (!fix.latitude.isFinite ||
          !fix.longitude.isFinite ||
          fix.latitude.abs() > 90 ||
          fix.longitude.abs() > 180 ||
          !fix.accuracy.isFinite ||
          fix.accuracy < 0 ||
          fix.accuracy > 100 ||
          DateTime.now().difference(fix.timestamp).abs() >
              const Duration(minutes: 2)) {
        status = HomeLocationStatus.unavailable;
        return;
      }
      position = LatLng(fix.latitude, fix.longitude);
      status = HomeLocationStatus.ready;
    } catch (_) {
      if (!_disposed) status = HomeLocationStatus.unavailable;
    } finally {
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    position = null;
    super.dispose();
  }
}
