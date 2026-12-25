import '../../../../Database/database.dart';
import 'models.dart';

class CampusMapSnapshot {
  const CampusMapSnapshot({
    required this.pins,
    required this.reports,
    required this.bounds,
  });
  final List<BlockPinModel> pins;
  final List<PinReportSummary> reports;
  final CampusBoundsModel bounds;
}

/// Signed-in reads only. The legacy sample source/cache is deliberately unused:
/// its report rows are not separated by account and must never be a live fallback.
class CampusMapRepository {
  CampusMapRepository({
    PinService? service,
    String Function()? currentStudentId,
  }) : _service = service ?? PinService(),
       _currentStudentId =
           currentStudentId ?? DatabaseConfig.requireCurrentUserId;
  final PinService _service;
  final String Function() _currentStudentId;

  Future<CampusMapSnapshot> load() async {
    final studentId = _currentStudentId();
    if (studentId.isEmpty) {
      throw StateError('Map requires a signed-in student.');
    }
    final results = await Future.wait<Object>([
      _service.getPresetPins(),
      _service.getPinReportSummaries(),
      _service.getCampusBounds(),
    ]).timeout(const Duration(seconds: 20));
    if (studentId.isEmpty || _currentStudentId() != studentId) {
      throw StateError('Map session changed.');
    }
    final pins = results[0] as List<PresetPinRecord>;
    final reports = results[1] as List<PinReportSummaryRecord>;
    final bounds = results[2] as CampusBoundsModel;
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
