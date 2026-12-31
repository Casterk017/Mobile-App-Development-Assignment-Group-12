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
    implements StudentReportsGateway, StudentReportsLiveGateway {
  SupabaseStudentReportsGateway({ReportService? service})
    : _service = service ?? ReportService();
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

  @override
  Future<List<ReportUiModel>> load(String studentId) async {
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
    return records.values.map(reportForStudent).toList(growable: false);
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
