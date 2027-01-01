import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding, AppLifecycleState;

import '../../Database/database.dart';
import '../../Map/features/campus_map/data/campus_location_image_cache.dart';
import '../../Database/local/pending_report_queue.dart';
import '../features/my_reports/data/student_reports_gateway.dart';
import '../features/my_reports/models/report_ui_model.dart';

/// Shared Android composition; coordinates the teammate's existing SQLite tools.
class StudentOfflineServices {
  StudentOfflineServices({
    required this.cache,
    required this.queue,
    required this.sync,
    required this.currentUserId,
    this.prepareReferenceData,
    this.locationImages,
  });

  factory StudentOfflineServices.device() {
    String? identity() => DatabaseConfig.client.auth.currentUser?.id;
    final cache = OfflineCacheService(currentUserId: identity);
    final queue = PendingReportQueue(cacheService: cache);
    final pins = PinService();
    bool foreground() {
      final state = WidgetsBinding.instance.lifecycleState;
      return state == null || state == AppLifecycleState.resumed;
    }

    Future<bool> probe() async {
      if (!foreground()) return false;
      try {
        await pins.getCampusBounds().timeout(const Duration(seconds: 8));
        return true;
      } catch (error) {
        if (OfflineCacheService.isOfflineNetworkError(error)) return false;
        rethrow;
      }
    }

    return StudentOfflineServices(
      cache: cache,
      queue: queue,
      sync: OfflineSyncService(
        cacheService: cache,
        pendingQueue: queue,
        safeMode: true,
        currentUserId: identity,
        onlineProbe: probe,
        canSendNow: foreground,
      ),
      currentUserId: identity,
      locationImages: CampusLocationImageCache.instance,
    );
  }
  final OfflineCacheService cache;
  final PendingReportQueue queue;
  final OfflineSyncService sync;
  final String? Function() currentUserId;
  final Future<void> Function()? prepareReferenceData;
  final CampusLocationImageCache? locationImages;

  /// Prepare dropdowns and map locations before the first report is opened.
  Future<void> prepareReferences() async {
    if (prepareReferenceData != null) return prepareReferenceData!();
    await Future.wait([
      cache.getActiveReportCategories(),
      cache.getCampusBounds(),
      cache.getPresetPins().then((saved) {
        if (!saved.isFromCache && locationImages != null) {
          unawaited(
            locationImages!.prefetch(saved.data.expand((p) => p.imageUrls)),
          );
        }
      }),
    ]);
  }
}

class StudentOutboxController extends ChangeNotifier {
  StudentOutboxController({
    required this.studentId,
    required this.services,
    required this.onSynced,
    this.onReconnected,
    Duration pollInterval = const Duration(seconds: 30),
  }) {
    _timer = Timer.periodic(pollInterval, (_) => synchronize());
    unawaited(synchronize());
  }
  final String studentId;
  final StudentOfflineServices services;
  final void Function(List<ReportUiModel>) onSynced;
  final void Function()? onReconnected;
  bool? _wasOnline;
  bool _referencesReady = false;
  Timer? _timer;
  bool _closed = false, _paused = false;
  Future<void>? _operation;
  bool loading = true, busy = false, hasError = false;
  List<PendingReportDraft> drafts = const [];
  bool get active => !_closed && services.currentUserId() == studentId;

  Future<void> reload() async {
    if (!active) return;
    try {
      final rows = await services.queue.listForUser(studentId);
      if (!active) return;
      drafts = List.unmodifiable(rows);
      hasError = false;
    } catch (_) {
      if (active) hasError = true;
    }
    if (active) {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> synchronize() {
    if (!active || _paused) return Future.value();
    return _operation ??= _sync().whenComplete(() => _operation = null);
  }

  Future<void> _sync() async {
    var failed = false;
    busy = true;
    notifyListeners();
    try {
      final online =
          await (services.sync.onlineProbe?.call() ?? Future.value(false));
      if (!active || _paused) return;
      if (online && _wasOnline != true) onReconnected?.call();
      if (!online) _referencesReady = false;
      _wasOnline = online;
      if (online && !_referencesReady) {
        try {
          await services.prepareReferences();
          _referencesReady = true;
        } catch (_) {
          // Retry preparation on the next foreground poll. Do not block outbox.
        }
        if (!active || _paused) return;
      }
      final result = await services.sync.flushPendingReports(studentId);
      if (!active) return;
      if (result.syncedReports.isNotEmpty)
        onSynced(result.syncedReports.map(reportForStudent).toList());
    } catch (_) {
      failed = true;
    } finally {
      if (active) {
        busy = false;
        await reload();
        if (active && failed) {
          hasError = true;
          notifyListeners();
        }
      }
    }
  }

  Future<void> retry(String localId) async {
    if (!active || busy || services.sync.isFlushing(studentId)) return;
    try {
      final row = await services.queue.getById(localId);
      if (!active ||
          row?.reporterId != studentId ||
          row?.confirmedReportId != null)
        return;
      await services.queue.retryAfterReview(localId, studentId);
      await synchronize();
    } catch (_) {
      if (active) {
        hasError = true;
        notifyListeners();
      }
    }
  }

  Future<void> remove(String localId) async {
    if (!active || busy || services.sync.isFlushing(studentId)) return;
    try {
      final row = await services.queue.getById(localId);
      if (!active || row?.reporterId != studentId) return;
      await services.queue.remove(localId);
      await reload();
    } catch (_) {
      if (active) {
        hasError = true;
        notifyListeners();
      }
    }
  }

  void pause() => _paused = true;
  void resume() {
    _paused = false;
    unawaited(synchronize());
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    super.dispose();
  }
}

/// A successful durable local save, deliberately distinct from a server receipt.
class StudentReportQueued implements Exception {
  const StudentReportQueued(this.draft);
  final PendingReportDraft draft;
}
