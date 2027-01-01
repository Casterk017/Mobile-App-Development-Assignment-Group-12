import '../../../app/student_offline.dart';
import '../../../../Database/database.dart';
import '../../my_reports/data/student_reports_gateway.dart';
import '../../my_reports/models/report_ui_model.dart';
import '../models/report_draft.dart';

abstract class StudentReportSubmissionGateway {
  Future<List<ReportCategoryOption>> categories(String studentId);
  Future<ReportUiModel> submit(String studentId, ReportDraft draft);
}

class SupabaseStudentReportSubmissionGateway
    implements StudentReportSubmissionGateway {
  SupabaseStudentReportSubmissionGateway({
    ReportService? reports,
    CategoryService? categories,
    this.offlineServices,
    String Function()? currentStudentId,
  }) : _reports = reports ?? ReportService(),
       _categories = categories ?? CategoryService(),
       _currentStudentId =
           currentStudentId ?? DatabaseConfig.requireCurrentUserId;
  final StudentOfflineServices? offlineServices;
  final ReportService _reports;
  final CategoryService _categories;
  final String Function() _currentStudentId;
  void _check(String studentId) {
    if (studentId.isEmpty || _currentStudentId() != studentId) {
      throw StateError('Report session ended.');
    }
  }

  @override
  Future<List<ReportCategoryOption>> categories(String studentId) async {
    _check(studentId);
    final rows = offlineServices == null
        ? await _categories.getActiveReportCategories().timeout(
            const Duration(seconds: 20),
          )
        : (await offlineServices!.cache.getActiveReportCategories()).data;
    _check(studentId);
    return List.unmodifiable(
      rows
          .where((row) => row.isActive)
          .map(
            (row) => ReportCategoryOption(row.categoryKey, row.displayLabel),
          ),
    );
  }

  @override
  Future<ReportUiModel> submit(String studentId, ReportDraft draft) async {
    _check(studentId);
    if (!draft.valid) throw ArgumentError('Invalid report draft.');
    // No automatic retries/timeouts around this mutation: a lost response does
    // not prove that the server rejected the report. Do not invent GPS readings.
    if (offlineServices != null) {
      final result = await offlineServices!.sync.submitReportOrQueue(
        reporterId: studentId,
        pinId: draft.pinId,
        categoryKey: draft.categoryKey,
        title: draft.title,
        location: draft.location,
        description: draft.description,
        reporterLat: draft.reporterLocation?.latitude,
        reporterLng: draft.reporterLocation?.longitude,
        capturedGpsAt: draft.reporterLocation?.capturedAt,
        attachments: draft.photos
            .map(
              (p) => ReportAttachmentUpload(
                fileName: p.name,
                bytes: p.bytes,
                contentType: p.contentType!,
              ),
            )
            .toList(),
      );
      _check(studentId);
      if (result.queuedDraft != null)
        throw StudentReportQueued(result.queuedDraft!);
      final saved = result.submittedReport!;
      if (saved.reporterId != studentId)
        throw StateError('Report owner changed.');
      return reportForStudent(saved);
    }
    final record = await _reports.submitReport(
      pinId: draft.pinId,
      categoryKey: draft.categoryKey,
      title: draft.title.trim(),
      location: draft.location.trim(),
      description: draft.description.trim(),
      reporterLat: draft.reporterLocation?.latitude,
      reporterLng: draft.reporterLocation?.longitude,
      attachments: draft.photos
          .map(
            (p) => ReportAttachmentUpload(
              fileName: p.name,
              bytes: p.bytes,
              contentType: p.contentType!,
            ),
          )
          .toList(),
    );
    _check(studentId);
    if (record.reporterId != studentId ||
        record.pinId != draft.pinId ||
        record.categoryKey != draft.categoryKey) {
      throw StateError(
        'Submitted report did not match this student and draft.',
      );
    }
    return reportForStudent(record);
  }
}
