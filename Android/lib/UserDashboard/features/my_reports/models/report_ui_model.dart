import 'package:flutter/material.dart';

enum ReportStatus {
  pending('pending', Color(0xFF8A5A00)),
  inProgress('inProgress', Color(0xFF1B4F9C)),
  resolved('resolved', Color(0xFF1B5545)),
  rejected('rejected', Color(0xFF9B2C2C));

  const ReportStatus(this.labelKey, this.color);
  final String labelKey;
  final Color color;
  Color displayColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? switch (this) {
          ReportStatus.pending => const Color(0xFFF5C86A),
          ReportStatus.inProgress => const Color(0xFF9CC4FF),
          ReportStatus.resolved => const Color(0xFF9FDBC5),
          ReportStatus.rejected => const Color(0xFFF5A3A3),
        }
      : color;

  Color backgroundColor(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (this) {
      ReportStatus.pending => Color(dark ? 0xFF3B2E10 : 0xFFFFF1D6),
      ReportStatus.inProgress => Color(dark ? 0xFF17304F : 0xFFDCEAFF),
      ReportStatus.resolved => Color(dark ? 0xFF1F4A3C : 0xFFD6F3E7),
      ReportStatus.rejected => Color(dark ? 0xFF4A2323 : 0xFFFDE3E3),
    };
  }
}

/// Technical delivery and incident processing are deliberately independent.
enum SubmissionState { submitted, failed, draft }

class ReportUpdate {
  const ReportUpdate({
    this.id,
    required this.at,
    required this.status,
    required this.note,
  });
  final String? id;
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
