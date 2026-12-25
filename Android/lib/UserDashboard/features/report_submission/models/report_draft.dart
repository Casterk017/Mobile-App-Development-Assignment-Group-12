import 'report_evidence.dart';

class ReportCategoryOption {
  const ReportCategoryOption(this.key, this.label);
  final String key;
  final String label;
}

/// A selected incident location is not the reporter's GPS position.
class ReportPinSelection {
  const ReportPinSelection({
    required this.id,
    required this.blockName,
    required this.sectionTitle,
  });
  final String id, blockName, sectionTitle;
  String get location => '$blockName - $sectionTitle';
}

class ReportDraft {
  const ReportDraft({
    required this.title,
    required this.categoryKey,
    required this.location,
    required this.description,
    this.pinId,
    this.photos = const [],
    this.reporterLocation,
  });
  final String title, categoryKey, location, description;
  final String? pinId;
  final List<ReportPhoto> photos;
  final ReporterLocation? reporterLocation;
  bool get valid =>
      _valid(title, 120) &&
      _valid(location, 200) &&
      _valid(description, 2000, multiline: true) &&
      RegExp(r'^[a-z0-9_]+$').hasMatch(categoryKey) &&
      photos.length <= ReportPhoto.maxPhotos &&
      photos.every(
        (p) =>
            p.contentType != null &&
            p.bytes.isNotEmpty &&
            p.bytes.length <= ReportPhoto.maxBytes,
      ) &&
      (reporterLocation == null || reporterLocation!.valid);
  static bool _valid(String text, int limit, {bool multiline = false}) =>
      text.trim().isNotEmpty &&
      text.trim().runes.length <= limit &&
      !(multiline
              ? RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]')
              : RegExp(r'[\x00-\x1F\x7F]'))
          .hasMatch(text);
}
