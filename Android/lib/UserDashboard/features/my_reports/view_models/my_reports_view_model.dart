import '../../../app/student_read_status.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateTimeRange;

import '../models/report_ui_model.dart';

enum ReportSort { newest, oldest }

class MyReportsViewModel extends ChangeNotifier {
  MyReportsViewModel({
    required this.currentStudentId,
    required List<ReportUiModel> reports,
    this.loadReports,
    DateTime? lastUpdated,
    bool offline = false,
    this.readStatus,
    bool initialLoading = false,
    bool initialError = false,
  }) : _offline = offline,
       _lastUpdated = lastUpdated,
       _reports = List.of(reports),
       _loading = initialLoading,
       _hasError = initialError;

  final String currentStudentId;
  DateTime? _lastUpdated;
  DateTime? get lastUpdated => readStatus?.call().syncedAt ?? _lastUpdated;
  final bool _offline;
  final StudentReadStatus Function()? readStatus;
  bool get offline => readStatus?.call().offline ?? _offline;
  bool get partialOfflineHistory =>
      offline && (readStatus?.call().partial ?? false);
  final Future<List<ReportUiModel>> Function()? loadReports;
  List<ReportUiModel> _reports;
  bool _loading;
  bool _hasError;
  bool _disposed = false;
  bool _refreshRequested = false;
  final _confirmedDuringRead = <String, ReportUiModel>{};
  ReportStatus? _status;
  String? _category;
  String _query = '';
  String get query => _query;
  bool get hasData => studentReports.isNotEmpty;
  List<ReportUiModel> get studentReports =>
      List.unmodifiable(_reports.where((r) => r.studentId == currentStudentId));
  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  DateTimeRange? _dateRange;
  ReportSort _sort = ReportSort.newest;

  int get activeFilterCount =>
      (_status == null ? 0 : 1) +
      (_category == null ? 0 : 1) +
      (_dateRange == null ? 0 : 1) +
      (_query.trim().isEmpty ? 0 : 1) +
      (_sort == ReportSort.newest ? 0 : 1);
  bool get loading => _loading;
  bool get hasError => _hasError;
  ReportStatus? get status => _status;
  String? get category => _category;
  DateTimeRange? get dateRange => _dateRange;
  ReportSort get sort => _sort;
  List<String> get categories =>
      (_reports
          .where((r) => r.studentId == currentStudentId)
          .map((r) => r.categoryKey)
          .toSet()
          .toList()
        ..sort());

  bool _matchesFilters(ReportUiModel r, {bool includeStatus = true}) {
    if (r.studentId != currentStudentId) return false;
    final query = _query.trim().toLowerCase();
    if (query.isNotEmpty &&
        !('${r.id} ${r.title} ${r.location}'.toLowerCase().contains(query))) {
      return false;
    }
    if (includeStatus && _status != null && r.status != _status) return false;
    if (_category != null && r.categoryKey != _category) return false;
    final range = _dateRange;
    if (range != null) {
      final local = r.displayDate.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      if (day.isBefore(range.start) || day.isAfter(range.end)) return false;
    }
    return true;
  }

  /// Status chip counts retain date/category/search filters, but not the
  /// selected status itself, so the other choices never misleadingly show zero.
  List<ReportUiModel> get statusFilterReports => List.unmodifiable(
    _reports.where((r) => _matchesFilters(r, includeStatus: false)),
  );

  List<ReportUiModel> get visibleReports {
    final result = _reports.where((r) => _matchesFilters(r)).toList();
    result.sort(
      (a, b) => _sort == ReportSort.newest
          ? b.displayDate.compareTo(a.displayDate)
          : a.displayDate.compareTo(b.displayDate),
    );
    return List.unmodifiable(result);
  }

  List<ReportUiModel> get submittedReports => visibleReports
      .where((r) => r.submissionState == SubmissionState.submitted)
      .toList();
  int count(ReportStatus value) =>
      submittedReports.where((r) => r.status == value).length;
  double? get resolutionPercentage => submittedReports.isEmpty
      ? null
      : count(ReportStatus.resolved) / submittedReports.length * 100;

  void setStatus(ReportStatus? value) {
    _status = value;
    notifyListeners();
  }

  void setCategory(String? value) {
    _category = value;
    notifyListeners();
  }

  void setSort(ReportSort value) {
    _sort = value;
    notifyListeners();
  }

  void setDateRange(DateTimeRange? value) {
    _dateRange = value == null
        ? null
        : DateTimeRange(
            start: DateTime(
              value.start.year,
              value.start.month,
              value.start.day,
            ),
            end: DateTime(value.end.year, value.end.month, value.end.day),
          );
    notifyListeners();
  }

  void clearFilters() {
    _query = '';
    _status = null;
    _category = null;
    _dateRange = null;
    _sort = ReportSort.newest;
    notifyListeners();
  }

  /// Host-driven replacement; widgets never change incident status themselves.
  void replaceReports(List<ReportUiModel> reports) {
    _reports = List.of(reports);
    _hasError = false;
    notifyListeners();
  }

  /// Add only server-confirmed records. A history read started before submission
  /// must not overwrite the new record when its stale response finishes.
  void addSubmittedReport(ReportUiModel report) {
    if (_disposed ||
        report.studentId != currentStudentId ||
        report.submissionState != SubmissionState.submitted) {
      return;
    }
    final key = report.databaseId ?? report.id;
    if (_loading) _confirmedDuringRead[key] = report;
    _reports = [
      for (final old in _reports)
        if ((old.databaseId ?? old.id) != key) old,
      report,
    ];
    notifyListeners();
  }

  Future<void> refresh() async {
    if (_disposed || loadReports == null) return;
    if (_loading) {
      _refreshRequested = true;
      return;
    }
    _confirmedDuringRead.clear();
    _loading = true;
    _hasError = false;
    notifyListeners();
    try {
      final records = await loadReports!();
      if (!_disposed) {
        _reports = {
          for (final record in records)
            (record.databaseId ?? record.id): record,
          ..._confirmedDuringRead,
        }.values.toList();
        _lastUpdated = DateTime.now();
      }
    } catch (_) {
      if (!_disposed) _hasError = true;
    } finally {
      if (!_disposed) {
        _loading = false;
        _confirmedDuringRead.clear();
        notifyListeners();
        if (_refreshRequested) {
          _refreshRequested = false;
          unawaited(refresh());
        }
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
