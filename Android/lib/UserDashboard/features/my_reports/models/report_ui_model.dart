import 'package:flutter/material.dart';

enum ReportStatus {
  pending('pending', Color(0xFF825500)),
  inProgress('inProgress', Color(0xFF205DA8)),
  resolved('resolved', Color(0xFF176C50)),
  rejected('rejected', Color(0xFFB3261E));

  const ReportStatus(this.labelKey, this.color);
  final String labelKey;
  final Color color;
  Color displayColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? switch (this) {
          ReportStatus.pending => const Color(0xFFF0CF87),
          ReportStatus.inProgress => const Color(0xFFA9CDFF),
          ReportStatus.resolved => const Color(0xFF9BDDBD),
          ReportStatus.rejected => const Color(0xFFFFB4AB),
        }
      : color;

  Color backgroundColor(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (this) {
      ReportStatus.pending => Color(dark ? 0xFF463A1D : 0xFFFFF4CC),
      ReportStatus.inProgress => Color(dark ? 0xFF203A57 : 0xFFE8F1FF),
      ReportStatus.resolved => Color(dark ? 0xFF203F32 : 0xFFE4F4EA),
      ReportStatus.rejected => Color(dark ? 0xFF512C2E : 0xFFFDE9E7),
    };
  }
}

/// Technical delivery and incident processing are deliberately independent.
enum SubmissionState { submitted, failed, draft }

class ReportUpdate {
  const ReportUpdate({
    required this.at,
    required this.status,
    required this.note,
  });
  final DateTime at;
  final ReportStatus status;
  final String note;
}

/// Read-only presentation contract. The host must supply authorized records.
class ReportUiModel {
  ReportUiModel({
    required this.id,
    this.databaseId,
    required this.studentId,
    required this.title,
    required this.categoryKey,
    required this.location,
    required this.description,
    required this.createdAt,
    this.submittedAt,
    this.status,
    this.submissionState = SubmissionState.submitted,
    this.hasAttachment = false,
    List<ReportUpdate> updates = const [],
  }) : updates = List.unmodifiable(updates) {
    if (submissionState == SubmissionState.submitted &&
        (status == null || submittedAt == null)) {
      throw ArgumentError(
        'Successfully submitted reports require a status and submission time.',
      );
    }
    if (submissionState != SubmissionState.submitted &&
        (status != null || submittedAt != null)) {
      throw ArgumentError(
        'Unsubmitted attempts cannot have processing status or submission time.',
      );
    }
  }

  /// Human-readable report code used in the UI.
  final String id;

  /// Original database UUID, retained separately for future integrations.
  final String? databaseId;
  final String studentId;
  final String title;
  final String categoryKey;
  final String location;
  final String description;
  final DateTime createdAt;
  final DateTime? submittedAt;
  final ReportStatus? status;
  final SubmissionState submissionState;
  final bool hasAttachment;
  final List<ReportUpdate> updates;

  DateTime get displayDate => submittedAt ?? createdAt;
  ReportUpdate? get latestUpdate => updates.isEmpty
      ? null
      : updates.reduce((a, b) => a.at.isAfter(b.at) ? a : b);
}
