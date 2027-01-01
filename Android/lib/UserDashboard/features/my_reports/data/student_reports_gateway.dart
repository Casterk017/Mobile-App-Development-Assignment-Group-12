import '../../../app/student_read_status.dart';
import '../../../../Database/database.dart';
import '../models/report_ui_model.dart';

/// Optional live updates; preview/test gateways can remain read-only.
abstract class StudentReportsLiveGateway {
  Future<void> Function() watch(String studentId, void Function() onChanged);
}

abstract class StudentReportsGateway {
  Future<List<ReportUiModel>> load(String studentId);
}

/// Reads through the team's service; never submits reports or changes status.
/// All pages are required before publishing analytics, rather than counting only
/// the most recent page. An interrupted/inconsistent fetch leaves prior data intact.
class SupabaseStudentReportsGateway
    implements
        StudentReportsGateway,
        StudentReportsLiveGateway,
        StudentCachedReads {
  SupabaseStudentReportsGateway({
    ReportService? service,
    this.cache,
    String Function()? currentStudentId,
  }) : _service = service ?? ReportService(),
       _currentStudentId =
           currentStudentId ?? DatabaseConfig.requireCurrentUserId;
  final OfflineCacheService? cache;
  final String Function() _currentStudentId;
  final _readStatus = <String, StudentReadStatus>{};
  @override
  StudentReadStatus readStatusFor(String studentId) =>
      _readStatus[studentId] ?? const StudentReadStatus();
  void _check(String id) {
    if (cache != null && (id.isEmpty || _currentStudentId() != id))
      throw StateError('Report cache session changed.');
  }

  final ReportService _service;

  @override
  Future<void> Function() watch(String studentId, void Function() onChanged) {
    if (DatabaseConfig.requireCurrentUserId() != studentId) {
      throw StateError('Report subscription session changed.');
    }
    final channel = _service.subscribeToMyReports(onChange: (_) => onChanged());
    return () async {
      await channel.unsubscribe();
    };
  }

  Future<List<IncidentReportModel>> _live(String studentId) async {
    final records = <String, IncidentReportModel>{};
    int? total;
    var offset = 0;
    while (true) {
      final page = await _service.getMyReports(limit: 100, offset: offset);
      total ??= page.totalCount;
      if (page.totalCount != total ||
          page.offset != offset ||
          (page.hasMore && page.items.isEmpty)) {
        throw StateError(
          'Report history changed or pagination was incomplete. Retry.',
        );
      }
      for (final record in page.items) {
        if (record.reporterId != studentId || records.containsKey(record.id)) {
          throw StateError(
            'Report ownership or pagination could not be verified.',
          );
        }
        records[record.id] = record;
      }
      if (records.length > total) {
        throw StateError('Report history exceeded its expected total. Retry.');
      }
      if (!page.hasMore) break;
      offset += page.items.length;
    }
    if (records.length != total) {
      throw StateError('Report history was incomplete. Retry.');
    }
    return records.values.toList(growable: false);
  }

  @override
  Future<List<ReportUiModel>> load(String studentId) async {
    _check(studentId);
    try {
      final records = await _live(studentId);
      _check(studentId);
      final stamp = DateTime.now().toUtc();
      if (cache != null) {
        try {
          await cache!.replaceReportsSnapshot(
            studentId,
            records,
            syncedAt: stamp,
          );
        } catch (_) {
          // A full, valid online read remains usable if local disk storage fails.
        }
      }
      _check(studentId);
      _readStatus[studentId] = StudentReadStatus(syncedAt: stamp);
      return records.map(reportForStudent).toList(growable: false);
    } catch (error) {
      _check(studentId);
      if (cache == null || !OfflineCacheService.isOfflineNetworkError(error))
        rethrow;
      final records = <String, IncidentReportModel>{};
      DateTime? stamp;
      var offset = 0;
      while (true) {
        final result = await cache!.getMyReportsPage(
          userId: studentId,
          limit: 100,
          offset: offset,
        );
        _check(studentId);
        if (!result.isFromCache) {
          // Connection recovered: retry a complete authoritative read next time.
          throw StateError(
            'Report connection changed during cached read. Retry.',
          );
        }
        stamp = result.syncedAt;
        for (final record in result.data.items) {
          if (record.reporterId != studentId)
            throw StateError('Wrong cached report owner.');
          records[record.id] = record;
        }
        if (!result.data.hasMore) break;
        if (result.data.items.isEmpty)
          throw StateError('Incomplete cache page.');
        offset += result.data.items.length;
      }
      _readStatus[studentId] = StudentReadStatus(
        offline: true,
        syncedAt: stamp,
        partial: true,
      );
      return records.values.map(reportForStudent).toList(growable: false);
    }
  }
}

ReportStatus _status(DbReportStatus value) => switch (value) {
  DbReportStatus.pending => ReportStatus.pending,
  DbReportStatus.inProgress => ReportStatus.inProgress,
  DbReportStatus.resolved => ReportStatus.resolved,
  DbReportStatus.rejected => ReportStatus.rejected,
};

ReportUiModel reportForStudent(IncidentReportModel record) => ReportUiModel(
  id: record.reportCode,
  databaseId: record.id,
  studentId: record.reporterId!,
  title: record.title,
  categoryKey: record.categoryKey,
  location: record.location,
  description: record.description,
  createdAt: record.createdAt,
  submittedAt: record.submittedAt,
  status: _status(record.status),
  hasAttachment: record.hasAttachment,
  updates: record.updates
      .map(
        (update) => ReportUpdate(
          id: update.id,
          at: update.createdAt,
          status: _status(update.status),
          note: update.note,
        ),
      )
      .toList(growable: false),
);
