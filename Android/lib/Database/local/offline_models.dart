import 'dart:convert';

import '../models/database_models.dart';

/// Wrapper returned by stale-while-revalidate offline cache reads.
///
/// When [isFromCache] is `true`, [data] came from the local SQLite snapshot
/// last synchronized at [syncedAt].
class CachedResult<T> {
  const CachedResult({
    required this.data,
    required this.isFromCache,
    required this.syncedAt,
  });

  final T data;
  final bool isFromCache;
  final DateTime syncedAt;
}

/// Cached student profile combined with the student's last-known monthly and
/// all-time contribution ranks.
class CachedProfileSnapshot {
  const CachedProfileSnapshot({
    required this.profile,
    this.avatarLocalPath,
    this.monthlyRank,
    this.allTimeRank,
    required this.syncedAt,
  });

  final ProfileModel profile;
  final String? avatarLocalPath;
  final LeaderboardRecord? monthlyRank;
  final LeaderboardRecord? allTimeRank;
  final DateTime syncedAt;
}

/// Synchronization state of an offline report draft in `pending_reports`.
enum PendingReportSyncStatus {
  queued('queued'),
  syncing('syncing'),
  failed('failed');

  const PendingReportSyncStatus(this.value);
  final String value;

  static PendingReportSyncStatus fromValue(String raw) => switch (raw) {
    'syncing' => PendingReportSyncStatus.syncing,
    'failed' => PendingReportSyncStatus.failed,
    _ => PendingReportSyncStatus.queued,
  };
}

/// Metadata for a report photo copied into app-private storage for offline sync.
class QueuedPhotoAttachment {
  const QueuedPhotoAttachment({
    required this.localPath,
    required this.fileName,
    this.contentType = 'image/jpeg',
  });

  final String localPath;
  final String fileName;
  final String contentType;

  Map<String, dynamic> toJson() => {
    'local_path': localPath,
    'file_name': fileName,
    'content_type': contentType,
  };

  factory QueuedPhotoAttachment.fromJson(Map<String, dynamic> json) =>
      QueuedPhotoAttachment(
        localPath: json['local_path'] as String,
        fileName: json['file_name'] as String,
        contentType: json['content_type'] as String? ?? 'image/jpeg',
      );

  static String encodeList(List<QueuedPhotoAttachment> items) =>
      jsonEncode(items.map((e) => e.toJson()).toList());

  static List<QueuedPhotoAttachment> decodeList(String rawJson) {
    if (rawJson.trim().isEmpty) return const [];
    final decoded = jsonDecode(rawJson) as List<dynamic>;
    return decoded
        .map((e) => QueuedPhotoAttachment.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

/// Immutable representation of a queued offline report stored in `pending_reports`.
class PendingReportDraft {
  const PendingReportDraft({
    required this.localId,
    required this.reporterId,
    this.pinId,
    required this.categoryKey,
    required this.title,
    required this.location,
    required this.description,
    this.reporterLat,
    this.reporterLng,
    this.capturedGpsAt,
    this.wasInCampusAtCapture,
    required this.photos,
    required this.syncStatus,
    required this.retryCount,
    this.lastError,
    required this.createdAt,
    required this.updatedAt,
  });

  final String localId;
  final String reporterId;
  final String? pinId;
  final String categoryKey;
  final String title;
  final String location;
  final String description;
  final double? reporterLat;
  final double? reporterLng;

  /// Original capture timestamp and client-side bounds check against
  /// `cached_campus_settings`. Helps the UI display original GPS evidence even
  /// if campus bounds change before reconnect flush.
  final DateTime? capturedGpsAt;
  final bool? wasInCampusAtCapture;

  final List<QueuedPhotoAttachment> photos;
  final PendingReportSyncStatus syncStatus;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasAttachment => photos.isNotEmpty;
  bool get needsSubmissionCheck =>
      lastError?.startsWith('submission_uncertain:') ?? false;
  String? get confirmedReportId =>
      lastError?.startsWith('server_accepted:') == true
      ? lastError!.substring('server_accepted:'.length)
      : null;

  factory PendingReportDraft.fromRow(Map<String, Object?> row) =>
      PendingReportDraft(
        localId: row['local_id'] as String,
        reporterId: row['reporter_id'] as String,
        pinId: row['pin_id'] as String?,
        categoryKey: row['category_key'] as String,
        title: row['title'] as String,
        location: row['location'] as String,
        description: row['description'] as String,
        reporterLat: (row['reporter_lat'] as num?)?.toDouble(),
        reporterLng: (row['reporter_lng'] as num?)?.toDouble(),
        capturedGpsAt: row['captured_gps_at'] != null
            ? DateTime.parse(row['captured_gps_at'] as String)
            : null,
        wasInCampusAtCapture: row['was_in_campus_at_capture'] == null
            ? null
            : (row['was_in_campus_at_capture'] as int) == 1,
        photos: List.unmodifiable(
          QueuedPhotoAttachment.decodeList(
            row['local_photo_paths_json'] as String? ?? '[]',
          ),
        ),
        syncStatus: PendingReportSyncStatus.fromValue(
          row['sync_status'] as String? ?? 'queued',
        ),
        retryCount: (row['retry_count'] as num?)?.toInt() ?? 0,
        lastError: row['last_error'] as String?,
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
      );
}

/// Result of attempting to submit a report via `OfflineSyncService`.
class ReportSubmitOutcome {
  const ReportSubmitOutcome._({this.submittedReport, this.queuedDraft});

  const ReportSubmitOutcome.submittedOnline(IncidentReportModel report)
    : this._(submittedReport: report);

  const ReportSubmitOutcome.queuedOffline(PendingReportDraft draft)
    : this._(queuedDraft: draft);

  final IncidentReportModel? submittedReport;
  final PendingReportDraft? queuedDraft;

  bool get isQueuedOffline => queuedDraft != null;
  bool get isSubmittedOnline => submittedReport != null;
}

/// Summary returned after flushing the offline `pending_reports` outbox.
class OutboxFlushSummary {
  const OutboxFlushSummary({
    required this.syncedReports,
    required this.failedDrafts,
    required this.remainingCount,
    this.syncedByLocalId = const {},
  });

  final List<IncidentReportModel> syncedReports;
  final List<PendingReportDraft> failedDrafts;
  final int remainingCount;
  final Map<String, IncidentReportModel> syncedByLocalId;

  bool get hasFailures => failedDrafts.isNotEmpty;
}
