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
    this.safeMode = false,
    this.currentUserId,
    this.onlineProbe,
    this.canSendNow,
  }) : _reportService = reportService ?? ReportService(),
       _cacheService = cacheService ?? OfflineCacheService(),
       _pendingQueue = pendingQueue ?? PendingReportQueue();

  /// Opt-in guarded workflow; legacy callers retain the original API behavior.
  final bool safeMode;
  final String? Function()? currentUserId;
  final Future<bool> Function()? onlineProbe;
  final bool Function()? canSendNow;
  void _check(String id) {
    if (id.isEmpty || (currentUserId != null && currentUserId!() != id)) {
      throw const DatabaseException(
        code: 'unauthenticated',
        message: 'Offline report account changed.',
      );
    }
  }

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
    _check(reporterId);
    if (safeMode) {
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
      _check(reporterId);
      final summary = await flushPendingReports(reporterId);
      _check(reporterId);
      final submitted = summary.syncedByLocalId[draft.localId];
      if (submitted != null)
        return ReportSubmitOutcome.submittedOnline(submitted);
      final pending = await _pendingQueue.getById(draft.localId);
      _check(reporterId);
      if (pending == null || pending.reporterId != reporterId)
        throw const DatabaseException(
          code: 'cache_scope_denied',
          message: 'Queued report account changed.',
        );
      return ReportSubmitOutcome.queuedOffline(pending);
    }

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
    void release() {
      if (identical(_inFlightFlushes[userId], future))
        _inFlightFlushes.remove(userId);
    }

    future.then(
      (_) => release(),
      onError: (Object _, StackTrace __) => release(),
    );
    return future;
  }

  Future<OutboxFlushSummary> _flushInternal(String userId) async {
    if (safeMode) return _flushSafe(userId);
    _check(userId);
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

  Future<OutboxFlushSummary> _flushSafe(String userId) async {
    _check(userId);
    await _pendingQueue.resetStuckSyncing(userId, requireReview: true);
    _check(userId);
    final synced = <IncidentReportModel>[];
    final byLocal = <String, IncidentReportModel>{};
    final failures = <PendingReportDraft>[];
    final drafts = await _pendingQueue.listForUser(userId);
    if (drafts.isEmpty)
      return const OutboxFlushSummary(
        syncedReports: [],
        failedDrafts: [],
        remainingCount: 0,
      );
    final canSend = onlineProbe != null && await onlineProbe!();
    _check(userId);
    for (final draft in drafts) {
      _check(userId);
      if (!canSend || !(canSendNow?.call() ?? true)) break;
      final accepted = draft.confirmedReportId;
      if (accepted != null) {
        try {
          final record = await _reportService.getReportById(accepted);
          _check(userId);
          if (record == null || record.reporterId != userId) continue;
          await _cacheService.upsertCachedReport(userId, record);
          _check(userId);
          await _pendingQueue.remove(draft.localId);
          synced.add(record);
          byLocal[draft.localId] = record;
        } catch (_) {
          _check(userId);
        }
        continue;
      }
      // No automatic retry after any attempted/uncertain failed mutation.
      if (draft.syncStatus != PendingReportSyncStatus.queued) continue;
      List<ReportAttachmentUpload> uploads;
      try {
        uploads = await _readDraftPhotos(draft);
      } catch (_) {
        _check(userId);
        final failed = await _pendingQueue.markFailed(
          draft.localId,
          'local_photos_unavailable',
        );
        if (failed != null) failures.add(failed);
        continue;
      }
      _check(userId);
      await _pendingQueue.markSyncing(draft.localId);
      _check(userId);
      IncidentReportModel record;
      try {
        record = await _reportService.submitReport(
          pinId: draft.pinId,
          categoryKey: draft.categoryKey,
          title: draft.title,
          location: draft.location,
          description: draft.description,
          reporterLat: draft.reporterLat,
          reporterLng: draft.reporterLng,
          attachments: uploads,
        );
        _check(userId);
        if (record.reporterId != userId)
          throw const DatabaseException(
            code: 'cache_scope_denied',
            message: 'Report owner changed.',
          );
      } catch (error) {
        _check(userId);
        // A lost response does not prove the server rejected the insert.
        final failed = await _pendingQueue.markFailed(
          draft.localId,
          'submission_uncertain:check_history',
        );
        if (failed != null) failures.add(failed);
        if (OfflineCacheService.isOfflineNetworkError(error)) break;
        continue;
      }
      synced.add(record);
      byLocal[draft.localId] = record;
      // The server acknowledgement remains a success even if local cleanup fails.
      try {
        await _pendingQueue.markFailed(
          draft.localId,
          'server_accepted:${record.id}',
        );
        _check(userId);
        await _cacheService.upsertCachedReport(userId, record);
        _check(userId);
        await _pendingQueue.remove(draft.localId);
      } catch (_) {
        _check(userId);
      }
    }
    _check(userId);
    final remaining = await _pendingQueue.listForUser(userId);
    return OutboxFlushSummary(
      syncedReports: List.unmodifiable(synced),
      failedDrafts: List.unmodifiable(failures),
      remainingCount: remaining.length,
      syncedByLocalId: Map.unmodifiable(byLocal),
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
          message:
              'Queued photo file "${photo.fileName}" is no longer available.',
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
