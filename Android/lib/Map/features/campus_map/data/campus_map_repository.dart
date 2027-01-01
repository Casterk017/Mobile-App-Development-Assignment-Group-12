import 'dart:async';

import 'package:flutter/foundation.dart';

import 'campus_location_image_cache.dart';

import '../../../../Database/database.dart';
import 'models.dart';

class CampusMapSnapshot {
  const CampusMapSnapshot({
    required this.pins,
    required this.reports,
    required this.bounds,
    this.offline = false,
    this.syncedAt,
    this.reportsAvailable = true,
  });
  final List<BlockPinModel> pins;
  final List<PinReportSummary> reports;
  final CampusBoundsModel bounds;
  final bool offline, reportsAvailable;
  final DateTime? syncedAt;
}

/// Signed-in reads with shared-reference cache only. Personal report summaries
/// are never replaced with the legacy sample map cache.
class CampusMapRepository {
  CampusMapRepository({
    PinService? service,
    String Function()? currentStudentId,
    OfflineCacheService? cache,
  }) : _cache =
           cache ??
           (service == null &&
                   !kIsWeb &&
                   (defaultTargetPlatform == TargetPlatform.android ||
                       defaultTargetPlatform == TargetPlatform.iOS)
               ? OfflineCacheService()
               : null),
       _service = service ?? PinService(),
       _currentStudentId =
           currentStudentId ?? DatabaseConfig.requireCurrentUserId;
  final PinService _service;
  final OfflineCacheService? _cache;
  final String Function() _currentStudentId;

  Future<CampusMapSnapshot> load() async {
    final studentId = _currentStudentId();
    if (studentId.isEmpty) {
      throw StateError('Map requires a signed-in student.');
    }
    var offline = false;
    var reportsAvailable = true;
    DateTime? syncedAt;
    Future<List<PresetPinRecord>> pinsRead() async {
      if (_cache == null) return _service.getPresetPins();
      final saved = await _cache.getPresetPins();
      offline = offline || saved.isFromCache;
      syncedAt = saved.syncedAt;
      return saved.data;
    }

    Future<CampusBoundsModel> boundsRead() async {
      if (_cache == null) return _service.getCampusBounds();
      final saved = await _cache.getCampusBounds();
      offline = offline || saved.isFromCache;
      return saved.data;
    }

    Future<List<PinReportSummaryRecord>> summariesRead() async {
      try {
        return await _service.getPinReportSummaries().timeout(
          const Duration(seconds: 8),
        );
      } catch (error) {
        if (_cache == null || !OfflineCacheService.isOfflineNetworkError(error))
          rethrow;
        offline = true;
        reportsAvailable = false;
        return const [];
      }
    }

    final results = await Future.wait<Object>([
      pinsRead(),
      summariesRead(),
      boundsRead(),
    ]).timeout(const Duration(seconds: 20));
    if (studentId.isEmpty || _currentStudentId() != studentId) {
      throw StateError('Map session changed.');
    }
    final pins = results[0] as List<PresetPinRecord>;
    final reports = results[1] as List<PinReportSummaryRecord>;
    final bounds = results[2] as CampusBoundsModel;
    if (!offline && CampusLocationImageCache.supported) {
      unawaited(
        CampusLocationImageCache.instance.prefetch(
          pins.expand((p) => p.imageUrls),
        ),
      );
    }
    if (![
          bounds.minLat,
          bounds.maxLat,
          bounds.minLng,
          bounds.maxLng,
        ].every((n) => n.isFinite) ||
        bounds.minLat < -90 ||
        bounds.maxLat > 90 ||
        bounds.minLng < -180 ||
        bounds.maxLng > 180 ||
        bounds.minLat >= bounds.maxLat ||
        bounds.minLng >= bounds.maxLng ||
        pins.any(
          (p) =>
              !p.lat.isFinite ||
              !p.lng.isFinite ||
              !bounds.contains(p.lat, p.lng),
        )) {
      throw StateError('Campus map coordinates are invalid.');
    }
    final ids = pins.map((p) => p.id).toSet();
    return CampusMapSnapshot(
      bounds: bounds,
      offline: offline,
      syncedAt: syncedAt,
      reportsAvailable: reportsAvailable,
      pins: List.unmodifiable(
        pins.map(
          (p) => BlockPinModel(
            id: p.id,
            blockName: p.blockName,
            sectionTitle: p.sectionTitle,
            description: p.description,
            lat: p.lat,
            lng: p.lng,
            imageUrls: List.unmodifiable(p.imageUrls),
          ),
        ),
      ),
      reports: List.unmodifiable(
        reports
            .where((r) => ids.contains(r.pinId))
            .map(
              (r) => PinReportSummary(
                id: r.id,
                pinId: r.pinId,
                title: r.title,
                reportedAt: r.reportedAt,
                isSolved: r.isSolved,
                resolvedAt: r.resolvedAt,
              ),
            ),
      ),
    );
  }
}
