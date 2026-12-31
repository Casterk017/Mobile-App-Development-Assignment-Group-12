import 'dart:io';

import '../database_exception.dart';
import '../models/database_models.dart';
import '../services/report_service.dart';
import 'offline_cache_service.dart';
import 'offline_models.dart';
import 'pending_report_queue.dart';

/// Coordinates online-first report submission with automatic offline queueing
/// and locked FIFO reconnect flushing.
class OfflineSyncService {
  OfflineSyncService({
    ReportService? reportService,
    OfflineCacheService? cacheService,
    PendingReportQueue? pendingQueue,
  }) : _reportService = reportService ?? ReportService(),
       _cacheService = cacheService ?? OfflineCacheService(),
       _pendingQueue = pendingQueue ?? PendingReportQueue();

  final ReportService _reportService;
  final OfflineCacheService _cacheService;
  final PendingReportQueue _pendingQueue;

  final Map<String, Future<OutboxFlushSummary>> _inFlightFlushes = {};

  /// Whether an outbox flush is currently running for [userId].
  bool isFlushing(String userId) => _inFlightFlushes.containsKey(userId);

  /// Submits a report online when connected; if a transient network error
  /// occurs, persists the draft + photos into `pending_reports` and returns
  /// [ReportSubmitOutcome.queuedOffline].
  ///
  /// Auth, RLS, or validation errors are rethrown immediately without queueing.
  Future<ReportSubmitOutcome> submitReportOrQueue({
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
    try {
      final submitted = await _reportService.submitReport(
        pinId: pinId,
        categoryKey: categoryKey,
        title: title,
        location: location,
        description: description,
        reporterLat: reporterLat,
        reporterLng: reporterLng,
        attachments: attachments,
      );
      await _cacheService.upsertCachedReport(reporterId, submitted);
      return ReportSubmitOutcome.submittedOnline(submitted);
    } catch (e) {
      if (!OfflineCacheService.isOfflineNetworkError(e)) rethrow;
      final draft = await _pendingQueue.enqueue(
        reporterId: reporterId,
        pinId: pinId,
        categoryKey: categoryKey,
        title: title,
        location: location,
        description: description,
        reporterLat: reporterLat,
        reporterLng: reporterLng,
        capturedGpsAt: capturedGpsAt,
        attachments: attachments,
      );
      return ReportSubmitOutcome.queuedOffline(draft);
    }
  }

  /// Acquires a per-user in-flight lock and flushes `pending_reports` in FIFO
  /// order. Concurrent reconnect calls share the active flush future and never
  /// duplicate submissions.
  Future<OutboxFlushSummary> flushPendingReports(String userId) {
    final existing = _inFlightFlushes[userId];
    if (existing != null) return existing;

    final future = _flushInternal(userId);
    _inFlightFlushes[userId] = future;
    future.whenComplete(() {
      if (identical(_inFlightFlushes[userId], future)) {
        _inFlightFlushes.remove(userId);
      }
    });
    return future;
  }

  Future<OutboxFlushSummary> _flushInternal(String userId) async {
    await _pendingQueue.resetStuckSyncing(userId);
    final drafts = await _pendingQueue.listForUser(userId);
    final syncedReports = <IncidentReportModel>[];
    final failedDrafts = <PendingReportDraft>[];

    for (final draft in drafts) {
      await _pendingQueue.markSyncing(draft.localId);
      try {
        final uploads = await _readDraftPhotos(draft);
        final serverReport = await _reportService.submitReport(
          pinId: draft.pinId,
          categoryKey: draft.categoryKey,
          title: draft.title,
          location: draft.location,
          description: draft.description,
          reporterLat: draft.reporterLat,
          reporterLng: draft.reporterLng,
          attachments: uploads,
        );

        await _cacheService.upsertCachedReport(userId, serverReport);
        await _pendingQueue.remove(draft.localId);
        syncedReports.add(serverReport);
      } catch (e) {
        final message = e is DatabaseException ? e.message : e.toString();
        final updated = await _pendingQueue.markFailed(draft.localId, message);
        if (updated != null) {
          failedDrafts.add(updated);
        }
        // If connectivity dropped again mid-flush, pause remaining FIFO items.
        if (OfflineCacheService.isOfflineNetworkError(e)) {
          break;
        }
      }
    }

    final remaining = await _pendingQueue.listForUser(userId);
    return OutboxFlushSummary(
      syncedReports: List.unmodifiable(syncedReports),
      failedDrafts: List.unmodifiable(failedDrafts),
      remainingCount: remaining.length,
    );
  }

  Future<List<ReportAttachmentUpload>> _readDraftPhotos(
    PendingReportDraft draft,
  ) async {
    final uploads = <ReportAttachmentUpload>[];
    for (final photo in draft.photos) {
      final file = File(photo.localPath);
      if (!await file.exists()) {
        throw DatabaseException(
          code: 'missing_queued_photo',
          message: 'Queued photo file "${photo.fileName}" is no longer available.',
        );
      }
      final bytes = await file.readAsBytes();
      uploads.add(
        ReportAttachmentUpload(
          fileName: photo.fileName,
          bytes: bytes,
          contentType: photo.contentType,
        ),
      );
    }
    return uploads;
  }
}
