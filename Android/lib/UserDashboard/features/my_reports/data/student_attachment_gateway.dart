import 'package:flutter/widgets.dart';

import '../../../../Database/database.dart';

abstract class StudentAttachmentGateway {
  Future<List<Uri>> load(String studentId, String reportId);
}

class SupabaseStudentAttachmentGateway implements StudentAttachmentGateway {
  SupabaseStudentAttachmentGateway({
    ReportService? service,
    String Function()? currentStudentId,
  }) : _service = service ?? ReportService(),
       _identity = currentStudentId ?? DatabaseConfig.requireCurrentUserId;
  final ReportService _service;
  final String Function() _identity;
  @override
  Future<List<Uri>> load(String studentId, String reportId) async {
    void check() {
      if (studentId.isEmpty || _identity() != studentId) {
        throw StateError('Attachment session ended.');
      }
    }

    check();
    final report = await _service.getReportById(reportId);
    check();
    if (report == null ||
        report.id != reportId ||
        report.reporterId != studentId) {
      throw StateError('Report is unavailable.');
    }
    final urls = await _service.getAttachmentSignedUrls(
      report.attachmentPaths,
      expiresInSeconds: 300,
    );
    check();
    return List.unmodifiable(
      urls.map((url) {
        final uri = Uri.parse(url);
        if (uri.scheme != 'https' || uri.host.isEmpty) {
          throw StateError('Invalid attachment URL.');
        }
        return uri;
      }),
    );
  }
}

class StudentAttachmentScope extends InheritedWidget {
  const StudentAttachmentScope({
    super.key,
    required super.child,
    this.gateway,
    this.studentId,
  });
  final StudentAttachmentGateway? gateway;
  final String? studentId;
  static StudentAttachmentScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StudentAttachmentScope>();
  @override
  bool updateShouldNotify(StudentAttachmentScope old) =>
      old.gateway != gateway || old.studentId != studentId;
}
