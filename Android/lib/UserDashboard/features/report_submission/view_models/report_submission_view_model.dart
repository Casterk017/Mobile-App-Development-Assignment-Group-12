import '../../../app/student_offline.dart';
import '../../../../Database/database.dart' show PendingReportDraft;

import 'package:flutter/foundation.dart';

import '../../../../Database/database.dart' show DatabaseException;

import '../../my_reports/models/report_ui_model.dart';
import '../data/student_report_submission_gateway.dart';
import '../models/report_draft.dart';
import '../models/report_evidence.dart';
import '../data/report_device_evidence.dart';

class ReportSubmissionViewModel extends ChangeNotifier {
  ReportSubmissionViewModel({
    required this.studentId,
    required this.gateway,
    required this.sessionActive,
    this.onConfirmed,
    this.mediaPicker,
    this.locationSource,
  });
  final ReportMediaPicker? mediaPicker;
  final ReportLocationSource? locationSource;
  final _photos = <ReportPhoto>[];
  List<ReportPhoto> get photos => List.unmodifiable(_photos);
  ReporterLocation? reporterLocation;
  List<ReportPhoto> _recoveredPhotos = const [];
  List<ReportPhoto> get recoveredPhotos => List.unmodifiable(_recoveredPhotos);
  bool recoveringPhotos = false;
  bool pickingPhotos = false, capturingLocation = false;
  String? evidenceError;
  String? locationError;
  int _locationGeneration = 0;
  bool get busy =>
      submitting || pickingPhotos || capturingLocation || recoveringPhotos;
  Future<void> pickPhotos({
    ReportPhotoSource source = ReportPhotoSource.gallery,
  }) async {
    if (!active || busy || mediaPicker == null || confirmed != null || queued != null) return;
    pickingPhotos = true;
    evidenceError = null;
    notifyListeners();
    try {
      final selected = await mediaPicker!.pick(
        ReportPhoto.maxPhotos - _photos.length,
        source: source,
      );
      if (!active) return;
      if (_photos.length + selected.length > ReportPhoto.maxPhotos) {
        throw const ReportEvidenceProblem('photoLimit');
      }
      for (final photo in selected) {
        if (!_photos.any((old) => listEquals(old.bytes, photo.bytes))) {
          _photos.add(photo);
        }
      }
    } catch (error) {
      if (active) {
        evidenceError = error is ReportEvidenceProblem
            ? error.messageKey
            : 'photoPickFailed';
      }
    } finally {
      if (active) {
        pickingPhotos = false;
        notifyListeners();
      }
    }
  }

  /// Recovered photos are shown for review, never silently attached to a new report.
  Future<void> checkRecoveredPhotos() async {
    final picker = mediaPicker;
    if (!active || busy || confirmed != null || picker is! ReportMediaRecovery)
      return;
    recoveringPhotos = true;
    notifyListeners();
    try {
      final recovered = await (picker as ReportMediaRecovery).recover(
        ReportPhoto.maxPhotos - _photos.length,
      );
      if (active) _recoveredPhotos = List.unmodifiable(recovered);
    } catch (error) {
      if (active)
        evidenceError = error is ReportEvidenceProblem
            ? error.messageKey
            : 'photoRecoveryFailed';
    } finally {
      if (active) {
        recoveringPhotos = false;
        notifyListeners();
      }
    }
  }

  void acceptRecoveredPhotos() {
    if (!active || busy || confirmed != null || queued != null) return;
    if (_photos.length + _recoveredPhotos.length > ReportPhoto.maxPhotos) {
      evidenceError = 'photoLimit';
    } else {
      for (final photo in _recoveredPhotos) {
        if (!_photos.any((old) => listEquals(old.bytes, photo.bytes)))
          _photos.add(photo);
      }
      _recoveredPhotos = const [];
      evidenceError = null;
    }
    notifyListeners();
  }

  void discardRecoveredPhotos() {
    if (!active || busy || confirmed != null || queued != null) return;
    _recoveredPhotos = const [];
    notifyListeners();
  }

  void removePhoto(ReportPhoto photo) {
    if (!active || busy) return;
    _photos.remove(photo);
    notifyListeners();
  }

  Future<void> captureLocation() async {
    if (!active || busy || locationSource == null || confirmed != null || queued != null) return;
    final generation = ++_locationGeneration;
    capturingLocation = true;
    reporterLocation = null;
    locationError = null;
    notifyListeners();
    try {
      final location = await locationSource!.capture(
        active: () => active && generation == _locationGeneration,
      );
      if (!active || generation != _locationGeneration) return;
      if (!location.valid) throw const ReportEvidenceProblem('gpsUnavailable');
      reporterLocation = location;
    } catch (error) {
      if (active && generation == _locationGeneration) {
        locationError = error is ReportEvidenceProblem
            ? error.messageKey
            : 'gpsUnavailable';
      }
    } finally {
      if (active && generation == _locationGeneration) {
        capturingLocation = false;
        notifyListeners();
      }
    }
  }

  void removeLocation() {
    if (!active || submitting) return;
    ++_locationGeneration;
    reporterLocation = null;
    locationError = null;
    capturingLocation = false;
    notifyListeners();
  }

  final String studentId;
  final StudentReportSubmissionGateway gateway;
  final bool Function() sessionActive;
  final void Function(ReportUiModel report)? onConfirmed;
  List<ReportCategoryOption> categories = const [];
  bool loading = false,
      loadFailed = false,
      submitting = false,
      unconfirmed = false;
  ReportUiModel? confirmed;
  PendingReportDraft? queued;
  bool _disposed = false;
  bool get active => !_disposed && sessionActive();
  Future<void> loadCategories() async {
    if (!active || loading || submitting || confirmed != null || queued != null) return;
    loading = true;
    loadFailed = false;
    notifyListeners();
    try {
      final options = await gateway.categories(studentId);
      if (active) {
        categories = List.unmodifiable(options);
      }
    } catch (_) {
      if (active) loadFailed = true;
    } finally {
      if (active) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> submit(
    ReportDraft draft, {
    bool retryAcknowledged = false,
  }) async {
    if (!active ||
        loading ||
        busy ||
        confirmed != null ||
        queued != null ||
        (unconfirmed && !retryAcknowledged) ||
        !draft.valid ||
        !categories.any((category) => category.key == draft.categoryKey)) {
      return false;
    }
    final location = draft.reporterLocation;
    if (location != null &&
        DateTime.now().difference(location.capturedAt).abs() >
            const Duration(minutes: 5)) {
      locationError = 'gpsExpired';
      notifyListeners();
      return false;
    }
    submitting = true;
    unconfirmed = false;
    notifyListeners();
    try {
      final report = await gateway.submit(studentId, draft);
      if (!active) return false;
      if (report.studentId != studentId ||
          report.submissionState != SubmissionState.submitted) {
        throw StateError('Unexpected report confirmation.');
      }
      confirmed = report;
      onConfirmed?.call(report);
      return true;
    } on StudentReportQueued catch (saved) {
      if (active) {
        queued = saved.draft;
        unconfirmed = false;
      }
      return false;
    } catch (error, stack) {
      if (kDebugMode) {
        // Never log the exception message or payload: they may include report
        // text, account details, attachment paths, or request credentials.
        final rawCode = error is DatabaseException ? error.code : '';
        final code = RegExp(r'^[a-zA-Z0-9_]{1,64}$').hasMatch(rawCode)
            ? rawCode
            : 'unavailable';
        final constraint = error is DatabaseException
            ? RegExp(r'unique constraint "([a-zA-Z0-9_]{1,128})"')
                  .firstMatch(error.message)
                  ?.group(1)
            : null;
        debugPrint(
          '[CampusSafe report] Submission failed: '
          'type=${error.runtimeType}, code=$code, constraint=${constraint ?? 'unavailable'}',
        );
        debugPrintStack(
          label: '[CampusSafe report] Failure location',
          stackTrace: stack,
          maxFrames: 8,
        );
      }
      if (active && confirmed == null) unconfirmed = true;
      return confirmed != null;
    } finally {
      if (active) {
        submitting = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
