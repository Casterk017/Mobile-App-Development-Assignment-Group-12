import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:sqflite/sqflite.dart' hide DatabaseException;

import '../database_exception.dart';
import '../models/database_models.dart';
import '../services/auth_service.dart';
import '../services/category_service.dart';
import '../services/chat_service.dart';
import '../services/leaderboard_service.dart';
import '../services/pin_service.dart';
import '../services/report_service.dart';
import 'offline_database.dart';
import 'offline_models.dart';

/// Stale-while-revalidate offline read cache backed by `campus_safety_cache.db`.
///
/// Online reads always fetch fresh data from Supabase, upsert into SQLite with
/// `synced_at`, and return `isFromCache = false`. When a transient network error
/// occurs, previously cached SQLite rows are returned with `isFromCache = true`
/// and `syncedAt`. Auth/RLS errors are never masked by stale cache.
class OfflineCacheService {
  OfflineCacheService({
    OfflineDatabase? database,
    AuthService? authService,
    PinService? pinService,
    CategoryService? categoryService,
    ReportService? reportService,
    LeaderboardService? leaderboardService,
    ChatService? chatService,
    this.maxResolvedReports = 20,
    this.maxMessagesPerChannel = 100,
    DateTime Function()? clock,
    this.currentUserId,
  }) : _database = database ?? OfflineDatabase.instance,
       _authService = authService ?? AuthService(),
       _pinService = pinService ?? PinService(),
       _categoryService = categoryService ?? CategoryService(),
       _reportService = reportService ?? ReportService(),
       _leaderboardService = leaderboardService ?? LeaderboardService(),
       _chatService = chatService ?? ChatService(),
       _clock = clock ?? DateTime.now;

  final String? Function()? currentUserId;
  void _checkUser(String id) {
    if (id.isEmpty || (currentUserId != null && currentUserId!() != id)) {
      throw const DatabaseException(
        code: 'cache_scope_denied',
        message: 'Offline account changed.',
      );
    }
  }

  static const _profileScopeError = DatabaseException(
    code: 'cache_scope_denied',
    message: 'Wrong cached profile owner.',
  );
  final OfflineDatabase _database;
  final AuthService _authService;
  final PinService _pinService;
  final CategoryService _categoryService;
  final ReportService _reportService;
  final LeaderboardService _leaderboardService;
  final ChatService _chatService;
  final int maxResolvedReports;
  final int maxMessagesPerChannel;
  final DateTime Function() _clock;

  static const Set<String> _nonNetworkErrorCodes = {
    'unauthenticated',
    '42501',
    'PGRST301',
    'PGRST302',
    'invalid_jwt',
    'invalid_credentials',
    'email_not_confirmed',
    'forbidden',
    'profile_missing',
    'profile_not_found',
    'weak_password',
    'invalid_message',
    'invalid_message_cursor',
    'invalid_display_name',
    'invalid_public_alias',
    'cache_scope_denied',
    'not_initialized',
    'missing_env',
  };

  /// Returns `true` only when [error] represents a transient connectivity or
  /// timeout failure suitable for offline cache fallback or report queueing.
  static bool isOfflineNetworkError(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is HttpException) {
      return true;
    }
    if (error is DatabaseException) {
      if (_nonNetworkErrorCodes.contains(error.code)) return false;
      if (error.code == 'network_offline') return true;
      final cause = error.cause;
      if (cause != null && cause != error && isOfflineNetworkError(cause)) {
        return true;
      }
      final msg = error.message.toLowerCase();
      return msg.contains('socketexception') ||
          msg.contains('failed host lookup') ||
          msg.contains('network is unreachable') ||
          msg.contains('connection refused') ||
          msg.contains('connection reset') ||
          msg.contains('connection closed') ||
          msg.contains('clientexception') ||
          msg.contains('timeoutexception') ||
          msg.contains('timed out') ||
          msg.contains('handshakeexception') ||
          msg.contains('no address associated with hostname');
    }
    final raw = error.toString().toLowerCase();
    return raw.contains('socketexception') ||
        raw.contains('failed host lookup') ||
        raw.contains('network is unreachable') ||
        raw.contains('clientexception') ||
        raw.contains('timed out');
  }

  // --------------------------------------------------------------------------
  // 1. Student Profile & Contribution Rank Snapshot
  // --------------------------------------------------------------------------

  Future<CachedResult<CachedProfileSnapshot>> getProfileAndRanks(
    String userId,
  ) async {
    _checkUser(userId);
    try {
      final profile = await _authService.getCurrentProfile().timeout(
        const Duration(seconds: 8),
      );
      _checkUser(userId);
      if (profile != null && profile.id != userId) throw _profileScopeError;
      if (profile == null) {
        throw const DatabaseException(
          code: 'profile_not_found',
          message: 'Signed-in profile was not found.',
        );
      }

      final syncedAt = _clock().toUtc();
      // Scope guard: only cache student ('user') profiles.
      if (profile.role != UserRole.user) {
        return CachedResult(
          data: CachedProfileSnapshot(profile: profile, syncedAt: syncedAt),
          isFromCache: false,
          syncedAt: syncedAt,
        );
      }

      LeaderboardRecord? monthlyRank;
      LeaderboardRecord? allTimeRank;
      try {
        final ranks = await Future.wait<LeaderboardRecord?>([
          _leaderboardService.getMyStudentRank(DbRankingPeriod.monthly),
          _leaderboardService.getMyStudentRank(DbRankingPeriod.allTime),
        ]).timeout(const Duration(seconds: 4));
        monthlyRank = ranks[0];
        allTimeRank = ranks[1];
      } catch (_) {
        // Rank lookup failure must not block returning a valid profile.
      }

      final db = await _database.open();
      String? preservedLocalAvatarPath;
      String? staleLocalAvatarPath;
      final existingRows = await db.query(
        'cached_profile',
        columns: ['avatar_url', 'avatar_local_path'],
        where: 'user_id = ?',
        whereArgs: [profile.id],
        limit: 1,
      );
      if (existingRows.isNotEmpty) {
        final prevUrl = existingRows.first['avatar_url'] as String?;
        final prevLocal = existingRows.first['avatar_local_path'] as String?;
        if (prevLocal != null && prevLocal.isNotEmpty) {
          if (prevUrl == profile.avatarUrl && profile.avatarUrl != null) {
            preservedLocalAvatarPath = prevLocal;
          } else {
            staleLocalAvatarPath = prevLocal;
          }
        }
      }

      _checkUser(userId);
      final snapshot = CachedProfileSnapshot(
        profile: profile,
        avatarLocalPath: preservedLocalAvatarPath,
        monthlyRank: monthlyRank,
        allTimeRank: allTimeRank,
        syncedAt: syncedAt,
      );

      await db.transaction((txn) async {
        _checkUser(userId);
        await txn.insert('cached_profile', {
          'user_id': profile.id,
          'email': profile.email,
          'display_name': profile.displayName,
          'public_alias': profile.publicAlias,
          'role': profile.role.value,
          'avatar_url': profile.avatarUrl,
          'avatar_local_path': preservedLocalAvatarPath,
          'monthly_rank': monthlyRank?.rank,
          'monthly_points': monthlyRank?.points,
          'monthly_verified_contributions': monthlyRank?.verifiedContributions,
          'all_time_rank': allTimeRank?.rank,
          'all_time_points': allTimeRank?.points,
          'all_time_verified_contributions': allTimeRank?.verifiedContributions,
          'created_at': profile.createdAt.toUtc().toIso8601String(),
          'updated_at': profile.updatedAt.toUtc().toIso8601String(),
          'synced_at': syncedAt.toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        _checkUser(userId);
      });

      if (staleLocalAvatarPath != null) {
        await OfflineDatabase.deleteLocalPhotoFiles([staleLocalAvatarPath]);
      }

      return CachedResult(
        data: snapshot,
        isFromCache: false,
        syncedAt: syncedAt,
      );
    } catch (e) {
      if (!isOfflineNetworkError(e)) rethrow;
      final db = await _database.open();
      final rows = await db.query(
        'cached_profile',
        where: 'user_id = ?',
        whereArgs: [userId],
        limit: 1,
      );
      if (rows.isEmpty) rethrow;
      _checkUser(userId);
      final snapshot = _profileSnapshotFromRow(rows.first);
      return CachedResult(
        data: snapshot,
        isFromCache: true,
        syncedAt: snapshot.syncedAt,
      );
    }
  }

  /// Applies an already-confirmed profile response without reverting local ranks.
  Future<void> updateCachedStudentProfile(ProfileModel profile) async {
    _checkUser(profile.id);
    if (profile.role != UserRole.user) throw _profileScopeError;
    final db = await _database.open();
    _checkUser(profile.id);
    final values = {
      'user_id': profile.id,
      'email': profile.email,
      'display_name': profile.displayName,
      'public_alias': profile.publicAlias,
      'role': profile.role.value,
      'avatar_url': profile.avatarUrl,
      'created_at': profile.createdAt.toUtc().toIso8601String(),
      'updated_at': profile.updatedAt.toUtc().toIso8601String(),
      'synced_at': _clock().toUtc().toIso8601String(),
    };
    String? replacedPhoto;
    await db.transaction((txn) async {
      _checkUser(profile.id);
      final old = await txn.query(
        'cached_profile',
        columns: ['avatar_url', 'avatar_local_path'],
        where: 'user_id = ?',
        whereArgs: [profile.id],
        limit: 1,
      );
      if (old.isEmpty) {
        await txn.insert('cached_profile', values);
      } else {
        await txn.update(
          'cached_profile',
          values,
          where: 'user_id = ?',
          whereArgs: [profile.id],
        );
        if (old.single['avatar_url'] != profile.avatarUrl) {
          replacedPhoto = old.single['avatar_local_path'] as String?;
          await txn.update(
            'cached_profile',
            {'avatar_local_path': null},
            where: 'user_id = ?',
            whereArgs: [profile.id],
          );
        }
      }
      _checkUser(profile.id);
    });
    if (replacedPhoto != null) {
      try {
        final file = File(replacedPhoto!);
        if (await file.exists()) await file.delete();
      } catch (_) {
        // The confirmed profile update remains valid if old-file cleanup fails.
      }
    }
  }

  /// Immediately updates the cached profile avatar URL and optional local
  /// file copy in SQLite (e.g., right after calling `AuthService.uploadProfileAvatar`
  /// or `removeProfileAvatar`). Cleans up any replaced local avatar file.
  Future<void> updateCachedProfileAvatar({
    required String userId,
    String? avatarUrl,
    String? avatarLocalPath,
  }) async {
    _checkUser(userId);
    final db = await _database.open();
    final existing = await db.query(
      'cached_profile',
      columns: ['avatar_local_path'],
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (existing.isEmpty) return;

    _checkUser(userId);
    final prevLocal = existing.first['avatar_local_path'] as String?;
    final cleanUrl = avatarUrl?.trim();
    final cleanLocal = avatarLocalPath?.trim();
    final nowIso = _clock().toUtc().toIso8601String();

    await db.update(
      'cached_profile',
      {
        'avatar_url': (cleanUrl == null || cleanUrl.isEmpty) ? null : cleanUrl,
        'avatar_local_path': (cleanLocal == null || cleanLocal.isEmpty)
            ? null
            : cleanLocal,
        'updated_at': nowIso,
        'synced_at': nowIso,
      },
      where: 'user_id = ?',
      whereArgs: [userId],
    );

    if (prevLocal != null && prevLocal.isNotEmpty && prevLocal != cleanLocal) {
      await OfflineDatabase.deleteLocalPhotoFiles([prevLocal]);
    }
  }

  // --------------------------------------------------------------------------
  // 2. UTS Campus GPS Bounds (`cached_campus_settings`)
  // --------------------------------------------------------------------------

  Future<CachedResult<CampusBoundsModel>> getCampusBounds() async {
    try {
      final bounds = await _pinService.getCampusBounds().timeout(
        const Duration(seconds: 8),
      );
      final syncedAt = _clock().toUtc();
      final db = await _database.open();
      await db.insert('cached_campus_settings', {
        'id': 'default',
        'min_lat': bounds.minLat,
        'max_lat': bounds.maxLat,
        'min_lng': bounds.minLng,
        'max_lng': bounds.maxLng,
        'updated_at': bounds.updatedAt.toUtc().toIso8601String(),
        'synced_at': syncedAt.toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return CachedResult(data: bounds, isFromCache: false, syncedAt: syncedAt);
    } catch (e) {
      if (!isOfflineNetworkError(e)) rethrow;
      final cached = await readCachedCampusBounds();
      if (cached == null) rethrow;
      return cached;
    }
  }

  /// Reads the last cached UTS campus bounds directly from SQLite (or `null` if
  /// not cached yet). Used by `PendingReportQueue` to record capture-time bounds.
  Future<CachedResult<CampusBoundsModel>?> readCachedCampusBounds() async {
    final db = await _database.open();
    final rows = await db.query(
      'cached_campus_settings',
      where: 'id = ?',
      whereArgs: ['default'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final syncedAt = DateTime.parse(row['synced_at'] as String);
    return CachedResult(
      data: CampusBoundsModel(
        minLat: (row['min_lat'] as num).toDouble(),
        maxLat: (row['max_lat'] as num).toDouble(),
        minLng: (row['min_lng'] as num).toDouble(),
        maxLng: (row['max_lng'] as num).toDouble(),
        updatedAt: DateTime.parse(row['updated_at'] as String),
      ),
      isFromCache: true,
      syncedAt: syncedAt,
    );
  }

  // --------------------------------------------------------------------------
  // 3. Campus Map Preset Pins (`cached_pins`)
  // --------------------------------------------------------------------------

  Future<CachedResult<List<PresetPinRecord>>> getPresetPins() async {
    try {
      final pins = await _pinService.getPresetPins().timeout(
        const Duration(seconds: 8),
      );
      final syncedAt = _clock().toUtc();
      final syncedIso = syncedAt.toIso8601String();
      final db = await _database.open();
      await db.transaction((txn) async {
        await txn.delete('cached_pins');
        for (final pin in pins) {
          await txn.insert('cached_pins', {
            'id': pin.id,
            'block_name': pin.blockName,
            'section_title': pin.sectionTitle,
            'description': pin.description,
            'lat': pin.lat,
            'lng': pin.lng,
            'image_urls_json': jsonEncode(pin.imageUrls),
            'synced_at': syncedIso,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
      return CachedResult(
        data: List.unmodifiable(pins),
        isFromCache: false,
        syncedAt: syncedAt,
      );
    } catch (e) {
      if (!isOfflineNetworkError(e)) rethrow;
      final db = await _database.open();
      final rows = await db.query('cached_pins', orderBy: 'block_name ASC');
      if (rows.isEmpty) rethrow;
      final syncedAt = DateTime.parse(rows.first['synced_at'] as String);
      final pins = rows
          .map(
            (row) => PresetPinRecord(
              id: row['id'] as String,
              blockName: row['block_name'] as String,
              sectionTitle: row['section_title'] as String,
              description: row['description'] as String,
              lat: (row['lat'] as num).toDouble(),
              lng: (row['lng'] as num).toDouble(),
              imageUrls: List<String>.from(
                jsonDecode(row['image_urls_json'] as String? ?? '[]') as List,
              ),
            ),
          )
          .toList();
      return CachedResult(
        data: List.unmodifiable(pins),
        isFromCache: true,
        syncedAt: syncedAt,
      );
    }
  }

  // --------------------------------------------------------------------------
  // 4. Active Report Categories (`cached_categories`)
  // --------------------------------------------------------------------------

  Future<CachedResult<List<CategoryMappingModel>>>
  getActiveReportCategories() async {
    try {
      final categories = await _categoryService
          .getActiveReportCategories()
          .timeout(const Duration(seconds: 8));
      final syncedAt = _clock().toUtc();
      final syncedIso = syncedAt.toIso8601String();
      final db = await _database.open();
      await db.transaction((txn) async {
        await txn.delete('cached_categories');
        for (final item in categories) {
          await txn.insert('cached_categories', {
            'category_key': item.categoryKey,
            'display_label': item.displayLabel,
            'department': item.department.value,
            'is_active': item.isActive ? 1 : 0,
            'created_at': item.createdAt.toUtc().toIso8601String(),
            'synced_at': syncedIso,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
      return CachedResult(
        data: List.unmodifiable(categories),
        isFromCache: false,
        syncedAt: syncedAt,
      );
    } catch (e) {
      if (!isOfflineNetworkError(e)) rethrow;
      final db = await _database.open();
      final rows = await db.query(
        'cached_categories',
        where: 'is_active = 1',
        orderBy: 'display_label ASC',
      );
      if (rows.isEmpty) rethrow;
      final syncedAt = DateTime.parse(rows.first['synced_at'] as String);
      final categories = rows
          .map(
            (row) => CategoryMappingModel(
              categoryKey: row['category_key'] as String,
              displayLabel: row['display_label'] as String,
              department:
                  AdminDepartment.fromNullable(row['department'] as String?) ??
                  AdminDepartment.facilities,
              isActive: (row['is_active'] as int) == 1,
              createdAt: DateTime.parse(row['created_at'] as String),
            ),
          )
          .toList();
      return CachedResult(
        data: List.unmodifiable(categories),
        isFromCache: true,
        syncedAt: syncedAt,
      );
    }
  }

  // --------------------------------------------------------------------------
  // 5. User Reports & Audit Timeline (`cached_reports`, `cached_report_updates`)
  // --------------------------------------------------------------------------

  Future<CachedResult<PaginatedResult<IncidentReportModel>>> getMyReportsPage({
    required String userId,
    int limit = 10,
    int offset = 0,
    DbReportStatus? status,
    String? categoryKey,
    String? search,
  }) async {
    _checkUser(userId);
    final safeLimit = limit.clamp(1, 100);
    final safeOffset = offset < 0 ? 0 : offset;

    try {
      final page = await _reportService.getMyReports(
        limit: safeLimit,
        offset: safeOffset,
        status: status,
        categoryKey: categoryKey,
        search: search,
      );
      final syncedAt = _clock().toUtc();
      await upsertCachedReports(userId, page.items, syncedAt: syncedAt);
      return CachedResult(data: page, isFromCache: false, syncedAt: syncedAt);
    } catch (e) {
      _checkUser(userId);
      if (!isOfflineNetworkError(e)) rethrow;
      final cached = await _readCachedReportsPage(
        userId: userId,
        limit: safeLimit,
        offset: safeOffset,
        status: status,
        categoryKey: categoryKey,
        search: search,
      );
      if (cached == null) rethrow;
      return cached;
    }
  }

  /// Upserts a single confirmed server report and its timeline into SQLite.
  Future<void> upsertCachedReport(
    String userId,
    IncidentReportModel report, {
    DateTime? syncedAt,
  }) => upsertCachedReports(userId, [report], syncedAt: syncedAt);

  /// Upserts server reports & timeline updates and prunes old resolved/rejected
  /// rows beyond [maxResolvedReports] while retaining all unresolved reports.
  Future<void> upsertCachedReports(
    String userId,
    List<IncidentReportModel> reports, {
    DateTime? syncedAt,
  }) async {
    _checkUser(userId);
    if (reports.any((r) => r.reporterId != userId)) throw _profileScopeError;
    if (reports.isEmpty) return;
    final stamp = (syncedAt ?? _clock()).toUtc().toIso8601String();
    final db = await _database.open();
    await db.transaction((txn) async {
      _checkUser(userId);
      for (final report in reports) {
        await txn.insert('cached_reports', {
          'id': report.id,
          'user_id': userId,
          'report_code': report.reportCode,
          'pin_id': report.pinId,
          'category_key': report.categoryKey,
          'title': report.title,
          'location': report.location,
          'description': report.description,
          'status': report.status.value,
          'reporter_lat': report.reporterLat,
          'reporter_lng': report.reporterLng,
          'is_gps_verified': report.isGpsVerified ? 1 : 0,
          'attachment_paths_json': jsonEncode(report.attachmentPaths),
          'resolved_by': report.resolvedBy,
          'created_at': report.createdAt.toUtc().toIso8601String(),
          'submitted_at': report.submittedAt.toUtc().toIso8601String(),
          'resolved_at': report.resolvedAt?.toUtc().toIso8601String(),
          'updated_at': report.updatedAt.toUtc().toIso8601String(),
          'synced_at': stamp,
        }, conflictAlgorithm: ConflictAlgorithm.replace);

        await txn.delete(
          'cached_report_updates',
          where: 'report_id = ?',
          whereArgs: [report.id],
        );
        for (final update in report.updates) {
          await txn.insert('cached_report_updates', {
            'id': update.id,
            'report_id': update.reportId,
            'actor_id': update.actorId,
            'status': update.status.value,
            'note': update.note,
            'created_at': update.createdAt.toUtc().toIso8601String(),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }

      // Prune old resolved/rejected reports past retention cap while keeping
      // every pending/in_progress report intact. ON DELETE CASCADE cleans updates.
      await txn.rawDelete(
        '''
        DELETE FROM cached_reports
        WHERE user_id = ?
          AND status IN ('resolved', 'rejected')
          AND id NOT IN (
            SELECT id FROM cached_reports
            WHERE user_id = ?
              AND status IN ('resolved', 'rejected')
            ORDER BY created_at DESC
            LIMIT ?
          )
        ''',
        [userId, userId, maxResolvedReports],
      );
      _checkUser(userId);
    });
  }

  Future<CachedResult<PaginatedResult<IncidentReportModel>>?>
  _readCachedReportsPage({
    required String userId,
    required int limit,
    required int offset,
    DbReportStatus? status,
    String? categoryKey,
    String? search,
  }) async {
    final db = await _database.open();
    final anyRows = await db.query(
      'cached_reports',
      columns: ['synced_at'],
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'synced_at DESC',
      limit: 1,
    );
    if (anyRows.isEmpty) return null;
    _checkUser(userId);
    final latestSyncedAt = DateTime.parse(anyRows.first['synced_at'] as String);

    final whereParts = <String>['user_id = ?'];
    final whereArgs = <Object?>[userId];
    if (status != null) {
      whereParts.add('status = ?');
      whereArgs.add(status.value);
    }
    if (categoryKey != null && categoryKey.trim().isNotEmpty) {
      whereParts.add('category_key = ?');
      whereArgs.add(categoryKey.trim());
    }
    if (search != null && search.trim().isNotEmpty) {
      final term = '%${search.trim().toLowerCase()}%';
      whereParts.add('(LOWER(title) LIKE ? OR LOWER(report_code) LIKE ?)');
      whereArgs
        ..add(term)
        ..add(term);
    }

    final whereClause = whereParts.join(' AND ');
    final countResult = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM cached_reports WHERE $whereClause',
      whereArgs,
    );
    final totalCount = (countResult.first['cnt'] as num?)?.toInt() ?? 0;

    final rows = await db.query(
      'cached_reports',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );

    final reportIds = rows.map((r) => r['id'] as String).toList();
    final updatesByReport = <String, List<ReportUpdateRecord>>{};
    if (reportIds.isNotEmpty) {
      final placeholders = List.filled(reportIds.length, '?').join(', ');
      final updateRows = await db.query(
        'cached_report_updates',
        where: 'report_id IN ($placeholders)',
        whereArgs: reportIds,
        orderBy: 'created_at ASC',
      );
      for (final row in updateRows) {
        final update = ReportUpdateRecord(
          id: row['id'] as String,
          reportId: row['report_id'] as String,
          actorId: row['actor_id'] as String?,
          status: DbReportStatus.fromValue(row['status'] as String),
          note: row['note'] as String,
          createdAt: DateTime.parse(row['created_at'] as String),
        );
        (updatesByReport[update.reportId] ??= []).add(update);
      }
    }

    final items = rows
        .map(
          (row) => IncidentReportModel(
            id: row['id'] as String,
            reportCode: row['report_code'] as String,
            reporterId: row['user_id'] as String,
            pinId: row['pin_id'] as String?,
            categoryKey: row['category_key'] as String,
            title: row['title'] as String,
            location: row['location'] as String,
            description: row['description'] as String,
            status: DbReportStatus.fromValue(row['status'] as String),
            reporterLat: (row['reporter_lat'] as num?)?.toDouble(),
            reporterLng: (row['reporter_lng'] as num?)?.toDouble(),
            isGpsVerified: (row['is_gps_verified'] as int) == 1,
            attachmentPaths: List<String>.from(
              jsonDecode(row['attachment_paths_json'] as String? ?? '[]')
                  as List,
            ),
            resolvedBy: row['resolved_by'] as String?,
            createdAt: DateTime.parse(row['created_at'] as String),
            submittedAt: DateTime.parse(row['submitted_at'] as String),
            resolvedAt: row['resolved_at'] != null
                ? DateTime.parse(row['resolved_at'] as String)
                : null,
            updatedAt: DateTime.parse(row['updated_at'] as String),
            updates: List.unmodifiable(
              updatesByReport[row['id'] as String] ?? const [],
            ),
          ),
        )
        .toList();

    return CachedResult(
      data: PaginatedResult<IncidentReportModel>(
        items: items,
        totalCount: totalCount,
        hasMore: (offset + items.length) < totalCount,
        limit: limit,
        offset: offset,
      ),
      isFromCache: true,
      syncedAt: latestSyncedAt,
    );
  }

  // --------------------------------------------------------------------------
  // 6. Chat Messages (`cached_messages` — community & user_admin ONLY)
  // --------------------------------------------------------------------------

  Future<CachedResult<List<ChatMessageRecord>>> getChannelMessages({
    required String userId,
    required String channelId,
    required ChatChannelType channelType,
    AdminDepartment? department,
    int limit = 50,
  }) async {
    // Scope guard: never cache admin_super_admin staff channels on student devices.
    if (channelType == ChatChannelType.adminSuperAdmin) {
      throw const DatabaseException(
        code: 'cache_scope_denied',
        message:
            'Staff-only channels cannot be cached in the student database.',
      );
    }

    _checkUser(userId);
    final safeLimit = limit.clamp(1, maxMessagesPerChannel);
    try {
      final messages = await _chatService
          .getMessages(channelId, limit: safeLimit)
          .timeout(const Duration(seconds: 8));
      _checkUser(userId);
      if (messages.any((m) => m.channelId != channelId))
        throw _profileScopeError;
      final syncedAt = _clock().toUtc();
      final stamp = syncedAt.toIso8601String();
      final db = await _database.open();
      await db.transaction((txn) async {
        _checkUser(userId);
        // This is the latest-page cache, not a permanent message archive.
        // Replacing it removes messages deleted or hidden by server moderation.
        await txn.delete(
          'cached_messages',
          where: 'owner_user_id = ? AND channel_id = ?',
          whereArgs: [userId, channelId],
        );
        for (final msg in messages) {
          await txn.insert('cached_messages', {
            'id': msg.id,
            'owner_user_id': userId,
            'channel_id': msg.channelId,
            'channel_type': channelType.value,
            'department': department?.value,
            'sender_id': msg.senderId,
            'sender_alias': msg.senderAlias,
            'sender_role': msg.senderRole.value,
            'body': msg.body,
            'sent_at': msg.sentAt.toUtc().toIso8601String(),
            'synced_at': stamp,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }

        // Cap retention to latest N messages per (owner_user_id, channel_id).
        await txn.rawDelete(
          '''
          DELETE FROM cached_messages
          WHERE owner_user_id = ?
            AND channel_id = ?
            AND id NOT IN (
              SELECT id FROM cached_messages
              WHERE owner_user_id = ?
                AND channel_id = ?
              ORDER BY sent_at DESC, id DESC
              LIMIT ?
            )
          ''',
          [userId, channelId, userId, channelId, maxMessagesPerChannel],
        );
        _checkUser(userId);
      });

      return CachedResult(
        data: List.unmodifiable(messages),
        isFromCache: false,
        syncedAt: syncedAt,
      );
    } catch (e) {
      if (!isOfflineNetworkError(e)) rethrow;
      final db = await _database.open();
      final rows = await db.query(
        'cached_messages',
        where: 'owner_user_id = ? AND channel_id = ?',
        whereArgs: [userId, channelId],
        orderBy: 'sent_at DESC, id DESC',
        limit: safeLimit,
      );
      if (rows.isEmpty) rethrow;
      _checkUser(userId);
      final syncedAt = DateTime.parse(rows.first['synced_at'] as String);
      final messages = rows.reversed
          .map(
            (row) => ChatMessageRecord(
              id: row['id'] as String,
              channelId: row['channel_id'] as String,
              senderId: row['sender_id'] as String?,
              senderAlias: row['sender_alias'] as String,
              senderRole: UserRole.fromValue(row['sender_role'] as String),
              body: row['body'] as String,
              sentAt: DateTime.parse(row['sent_at'] as String),
            ),
          )
          .toList();
      return CachedResult(
        data: List.unmodifiable(messages),
        isFromCache: true,
        syncedAt: syncedAt,
      );
    }
  }

  // --------------------------------------------------------------------------
  // 7. Session & Privacy Hygiene
  // --------------------------------------------------------------------------

  /// Call only after a complete, owner-validated server history read.
  Future<void> replaceReportsSnapshot(
    String userId,
    List<IncidentReportModel> reports, {
    DateTime? syncedAt,
  }) async {
    _checkUser(userId);
    if (reports.any((r) => r.reporterId != userId)) throw _profileScopeError;
    await upsertCachedReports(userId, reports, syncedAt: syncedAt);
    _checkUser(userId);
    final db = await _database.open();
    final ids = reports.map((r) => r.id).toList();
    await db.transaction((txn) async {
      _checkUser(userId);
      final existing = await txn.query(
        'cached_reports',
        columns: ['id'],
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      final allowed = ids.toSet();
      for (final row in existing) {
        if (!allowed.contains(row['id']))
          await txn.delete(
            'cached_reports',
            where: 'user_id = ? AND id = ?',
            whereArgs: [userId, row['id']],
          );
      }
      _checkUser(userId);
    });
  }

  Future<String?> cachedChannelId(
    String userId,
    ChatChannelType type, {
    AdminDepartment? department,
  }) async {
    _checkUser(userId);
    if (type == ChatChannelType.adminSuperAdmin) throw _profileScopeError;
    final db = await _database.open();
    final rows = await db.query(
      'cached_messages',
      distinct: true,
      columns: ['channel_id'],
      where:
          'owner_user_id = ? AND channel_type = ?${department == null ? '' : ' AND department = ?'}',
      whereArgs: [userId, type.value, if (department != null) department.value],
      limit: 2,
    );
    _checkUser(userId);
    if (rows.length > 1) throw _profileScopeError;
    return rows.isEmpty ? null : rows.single['channel_id'] as String;
  }

  Future<void> removeCachedMessage(String userId, String messageId) async {
    _checkUser(userId);
    final db = await _database.open();
    _checkUser(userId);
    await db.delete(
      'cached_messages',
      where: 'owner_user_id = ? AND id = ?',
      whereArgs: [userId, messageId],
    );
  }

  Future<void> removeCachedSender(String userId, String senderId) async {
    _checkUser(userId);
    final db = await _database.open();
    _checkUser(userId);
    await db.delete(
      'cached_messages',
      where: 'owner_user_id = ? AND sender_id = ?',
      whereArgs: [userId, senderId],
    );
  }

  /// Wipes all user-owned SQLite data and queued photo files for [userId].
  Future<void> clearUserData(String userId) =>
      _database.clearUserOwnedTables(userId);

  /// Wipes every cached table and queued photo file in `campus_safety_cache.db`.
  Future<void> clearAllCache() => _database.clearAllTables();

  CachedProfileSnapshot _profileSnapshotFromRow(Map<String, Object?> row) {
    final userId = row['user_id'] as String;
    final publicAlias = row['public_alias'] as String;
    final avatarUrl = row['avatar_url'] as String?;
    final avatarLocalPath = row['avatar_local_path'] as String?;
    final profile = ProfileModel(
      id: userId,
      email: row['email'] as String,
      displayName: row['display_name'] as String,
      publicAlias: publicAlias,
      role: UserRole.fromValue(row['role'] as String),
      avatarUrl: avatarUrl,
      createdAt: DateTime.parse(row['created_at'] as String),
      updatedAt: DateTime.parse(row['updated_at'] as String),
    );

    final monthlyRankVal = row['monthly_rank'] as num?;
    final allTimeRankVal = row['all_time_rank'] as num?;

    return CachedProfileSnapshot(
      profile: profile,
      avatarLocalPath: avatarLocalPath,
      monthlyRank: monthlyRankVal == null
          ? null
          : LeaderboardRecord(
              profileId: userId,
              rank: monthlyRankVal.toInt(),
              publicAlias: publicAlias,
              avatarUrl: avatarUrl,
              points: (row['monthly_points'] as num?)?.toInt() ?? 0,
              verifiedContributions:
                  (row['monthly_verified_contributions'] as num?)?.toInt() ?? 0,
            ),
      allTimeRank: allTimeRankVal == null
          ? null
          : LeaderboardRecord(
              profileId: userId,
              rank: allTimeRankVal.toInt(),
              publicAlias: publicAlias,
              avatarUrl: avatarUrl,
              points: (row['all_time_points'] as num?)?.toInt() ?? 0,
              verifiedContributions:
                  (row['all_time_verified_contributions'] as num?)?.toInt() ??
                  0,
            ),
      syncedAt: DateTime.parse(row['synced_at'] as String),
    );
  }
}
