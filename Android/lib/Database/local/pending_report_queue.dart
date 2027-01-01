import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' hide DatabaseException;

import '../database_exception.dart';
import '../services/report_service.dart';
import 'offline_cache_service.dart';
import 'offline_database.dart';
import 'offline_models.dart';

/// Persistent FIFO outbox (`pending_reports`) for incident reports created while
/// offline. Picked images are copied into app-private support storage (never OS
/// temp cache) so attachments survive process restarts until synced or wiped.
class PendingReportQueue {
  PendingReportQueue({
    OfflineDatabase? database,
    OfflineCacheService? cacheService,
    Future<Directory> Function()? storageRootProvider,
    DateTime Function()? clock,
  }) : _database = database ?? OfflineDatabase.instance,
       _cacheService = cacheService ?? OfflineCacheService(database: database),
       _storageRootProvider =
           storageRootProvider ?? getApplicationSupportDirectory,
       _clock = clock ?? DateTime.now;

  final OfflineDatabase _database;
  final OfflineCacheService _cacheService;
  final Future<Directory> Function() _storageRootProvider;
  final DateTime Function() _clock;
  int _localSequence = 0;

  /// Enqueues an offline report draft and copies its attachment bytes into
  /// app-private storage (`<appSupportDir>/pending_report_photos/<localId>/`).
  Future<PendingReportDraft> enqueue({
    required String reporterId,
    String? pinId,
    required String categoryKey,
    required String title,
    required String location,
    required String description,
    double? reporterLat,
    double? reporterLng,
    DateTime? capturedGpsAt,
    List<ReportAttachmentUpload> attachments = const [],
  }) async {
    final now = _clock().toUtc();
    final localId = 'pending-${now.microsecondsSinceEpoch}-${_localSequence++}';
    final persistedPhotos = <QueuedPhotoAttachment>[];

    try {
      if (attachments.isNotEmpty) {
        final root = await _storageRootProvider();
        final draftDir = Directory(
          p.join(root.path, 'pending_report_photos', localId),
        );
        await draftDir.create(recursive: true);

        for (var i = 0; i < attachments.length; i++) {
          final item = attachments[i];
          final safeName = item.fileName.replaceAll(
            RegExp(r'[^a-zA-Z0-9._-]'),
            '_',
          );
          final targetPath = p.join(draftDir.path, '${i}_$safeName');
          await File(targetPath).writeAsBytes(item.bytes, flush: true);
          persistedPhotos.add(
            QueuedPhotoAttachment(
              localPath: targetPath,
              fileName: item.fileName,
              contentType: item.contentType,
            ),
          );
        }
      }

      bool? wasInCampus;
      if (reporterLat != null && reporterLng != null) {
        final cachedBounds = await _cacheService.readCachedCampusBounds();
        if (cachedBounds != null) {
          wasInCampus = cachedBounds.data.contains(reporterLat, reporterLng);
        }
      }

      final nowIso = now.toIso8601String();
      final row = <String, Object?>{
        'local_id': localId,
        'reporter_id': reporterId,
        'pin_id': pinId,
        'category_key': categoryKey,
        'title': title.trim(),
        'location': location.trim(),
        'description': description.trim(),
        'reporter_lat': reporterLat,
        'reporter_lng': reporterLng,
        'captured_gps_at': (reporterLat != null && reporterLng != null)
            ? (capturedGpsAt ?? now).toUtc().toIso8601String()
            : null,
        'was_in_campus_at_capture': wasInCampus == null
            ? null
            : (wasInCampus ? 1 : 0),
        'local_photo_paths_json': QueuedPhotoAttachment.encodeList(
          persistedPhotos,
        ),
        'sync_status': PendingReportSyncStatus.queued.value,
        'retry_count': 0,
        'last_error': null,
        'created_at': nowIso,
        'updated_at': nowIso,
      };

      final db = await _database.open();
      await db.insert(
        'pending_reports',
        row,
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      return PendingReportDraft.fromRow(row);
    } catch (e) {
      await OfflineDatabase.deleteLocalPhotoFiles(
        persistedPhotos.map((photo) => photo.localPath),
      );
      if (e is DatabaseException) rethrow;
      throw DatabaseException(
        code: 'enqueue_pending_report_failed',
        message: 'Could not save offline report draft: $e',
        cause: e,
      );
    }
  }

  /// Lists all pending/failed drafts for [reporterId] in strict FIFO order.
  Future<List<PendingReportDraft>> listForUser(String reporterId) async {
    final db = await _database.open();
    final rows = await db.query(
      'pending_reports',
      where: 'reporter_id = ?',
      whereArgs: [reporterId],
      orderBy: 'created_at ASC',
    );
    return rows.map(PendingReportDraft.fromRow).toList();
  }

  /// Returns a single draft by [localId], or `null` if not found.
  Future<PendingReportDraft?> getById(String localId) async {
    final db = await _database.open();
    final rows = await db.query(
      'pending_reports',
      where: 'local_id = ?',
      whereArgs: [localId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PendingReportDraft.fromRow(rows.first);
  }

  /// Resets rows left in `syncing` (e.g. after an unexpected app kill) back to
  /// `queued` so the next flush picks them up cleanly.
  Future<void> resetStuckSyncing(
    String reporterId, {
    bool requireReview = false,
  }) async {
    final db = await _database.open();
    await db.update(
      'pending_reports',
      {
        'sync_status': requireReview
            ? PendingReportSyncStatus.failed.value
            : PendingReportSyncStatus.queued.value,
        if (requireReview) 'last_error': 'submission_uncertain:app_interrupted',
        'updated_at': _clock().toUtc().toIso8601String(),
      },
      where: 'reporter_id = ? AND sync_status = ?',
      whereArgs: [reporterId, PendingReportSyncStatus.syncing.value],
    );
  }

  /// Explicit user action only, after checking history or correcting a known error.
  Future<void> retryAfterReview(String localId, String reporterId) async {
    final db = await _database.open();
    await db.update(
      'pending_reports',
      {
        'sync_status': PendingReportSyncStatus.queued.value,
        'last_error': null,
        'updated_at': _clock().toUtc().toIso8601String(),
      },
      where: 'local_id = ? AND reporter_id = ? AND sync_status != ?',
      whereArgs: [localId, reporterId, PendingReportSyncStatus.syncing.value],
    );
  }

  /// Marks [localId] as currently uploading to Supabase.
  Future<void> markSyncing(String localId) async {
    final db = await _database.open();
    await db.update(
      'pending_reports',
      {
        'sync_status': PendingReportSyncStatus.syncing.value,
        'updated_at': _clock().toUtc().toIso8601String(),
      },
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  /// Marks [localId] as `failed`, increments `retry_count`, and records [error].
  Future<PendingReportDraft?> markFailed(String localId, String error) async {
    final db = await _database.open();
    await db.rawUpdate(
      '''
      UPDATE pending_reports
      SET sync_status = ?,
          retry_count = retry_count + 1,
          last_error = ?,
          updated_at = ?
      WHERE local_id = ?
      ''',
      [
        PendingReportSyncStatus.failed.value,
        error,
        _clock().toUtc().toIso8601String(),
        localId,
      ],
    );
    return getById(localId);
  }

  /// Deletes [localId] from SQLite and removes its persisted app-private photo
  /// copies from disk.
  Future<void> remove(String localId) async {
    final existing = await getById(localId);
    final db = await _database.open();
    await db.delete(
      'pending_reports',
      where: 'local_id = ?',
      whereArgs: [localId],
    );
    if (existing != null && existing.photos.isNotEmpty) {
      await OfflineDatabase.deleteLocalPhotoFiles(
        existing.photos.map((photo) => photo.localPath),
      );
    }
  }

  /// Removes every queued draft and persisted photo file owned by [reporterId].
  Future<void> clearUserOutbox(String reporterId) async {
    final drafts = await listForUser(reporterId);
    final db = await _database.open();
    await db.delete(
      'pending_reports',
      where: 'reporter_id = ?',
      whereArgs: [reporterId],
    );
    await OfflineDatabase.deleteLocalPhotoFiles(
      drafts.expand((d) => d.photos.map((photo) => photo.localPath)),
    );
  }
}
