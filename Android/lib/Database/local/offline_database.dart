import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'offline_models.dart';

/// SQLite persistence host (`campus_safety_cache.db`) for student offline caching
/// and the pending report outbox.
///
/// Supabase remains the authority for auth roles, RLS, `is_gps_verified`,
/// `contribution_events`, and signed photo URLs.
class OfflineDatabase {
  OfflineDatabase._internal([this._databaseFactory, this._databasePath]);

  /// Creates an isolated database instance (useful for FFI tests).
  factory OfflineDatabase.custom({
    DatabaseFactory? databaseFactory,
    String? databasePath,
  }) => OfflineDatabase._internal(databaseFactory, databasePath);

  /// Default shared singleton instance used by mobile services.
  static final OfflineDatabase instance = OfflineDatabase._internal();

  static const String databaseFileName = 'campus_safety_cache.db';
  static const int schemaVersion = 2;

  final DatabaseFactory? _databaseFactory;
  final String? _databasePath;
  Database? _db;
  Future<Database>? _opening;

  /// Whether this SQLite database connection is currently open.
  bool get isOpen => _db?.isOpen ?? false;

  /// Opens (or returns the already-open) SQLite database with foreign keys enabled.
  Future<Database> open() async {
    final existing = _db;
    if (existing != null && existing.isOpen) return existing;
    final inFlight = _opening;
    if (inFlight != null) return inFlight;

    final future = _openInternal();
    _opening = future;
    try {
      final db = await future;
      _db = db;
      return db;
    } finally {
      _opening = null;
    }
  }

  Future<Database> _openInternal() async {
    final factory = _databaseFactory ?? databaseFactory;
    final resolvedPath =
        _databasePath ?? p.join(await factory.getDatabasesPath(), databaseFileName);

    return factory.openDatabase(
      resolvedPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE cached_profile ADD COLUMN avatar_url TEXT');
      await db.execute(
        'ALTER TABLE cached_profile ADD COLUMN avatar_local_path TEXT',
      );
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE cached_profile (
        user_id TEXT PRIMARY KEY,
        email TEXT NOT NULL,
        display_name TEXT NOT NULL,
        public_alias TEXT NOT NULL,
        role TEXT NOT NULL CHECK (role = 'user'),
        avatar_url TEXT,
        avatar_local_path TEXT,
        monthly_rank INTEGER,
        monthly_points INTEGER,
        monthly_verified_contributions INTEGER,
        all_time_rank INTEGER,
        all_time_points INTEGER,
        all_time_verified_contributions INTEGER,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        synced_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE cached_campus_settings (
        id TEXT PRIMARY KEY CHECK (id = 'default'),
        min_lat REAL NOT NULL,
        max_lat REAL NOT NULL,
        min_lng REAL NOT NULL,
        max_lng REAL NOT NULL,
        updated_at TEXT NOT NULL,
        synced_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE cached_pins (
        id TEXT PRIMARY KEY,
        block_name TEXT NOT NULL,
        section_title TEXT NOT NULL,
        description TEXT NOT NULL,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        image_urls_json TEXT NOT NULL DEFAULT '[]',
        synced_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE cached_categories (
        category_key TEXT PRIMARY KEY,
        display_label TEXT NOT NULL,
        department TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        synced_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE cached_reports (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        report_code TEXT NOT NULL,
        pin_id TEXT,
        category_key TEXT NOT NULL,
        title TEXT NOT NULL,
        location TEXT NOT NULL,
        description TEXT NOT NULL,
        status TEXT NOT NULL,
        reporter_lat REAL,
        reporter_lng REAL,
        is_gps_verified INTEGER NOT NULL DEFAULT 0,
        attachment_paths_json TEXT NOT NULL DEFAULT '[]',
        resolved_by TEXT,
        created_at TEXT NOT NULL,
        submitted_at TEXT NOT NULL,
        resolved_at TEXT,
        updated_at TEXT NOT NULL,
        synced_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_cached_reports_user_created
      ON cached_reports(user_id, created_at DESC)
    ''');

    await db.execute('''
      CREATE TABLE cached_report_updates (
        id TEXT PRIMARY KEY,
        report_id TEXT NOT NULL REFERENCES cached_reports(id) ON DELETE CASCADE,
        actor_id TEXT,
        status TEXT NOT NULL,
        note TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_cached_report_updates_report
      ON cached_report_updates(report_id, created_at ASC)
    ''');

    await db.execute('''
      CREATE TABLE cached_messages (
        id TEXT PRIMARY KEY,
        owner_user_id TEXT NOT NULL,
        channel_id TEXT NOT NULL,
        channel_type TEXT NOT NULL CHECK (channel_type IN ('community', 'user_admin')),
        department TEXT,
        sender_id TEXT,
        sender_alias TEXT NOT NULL,
        sender_role TEXT NOT NULL,
        body TEXT NOT NULL,
        sent_at TEXT NOT NULL,
        synced_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_cached_messages_owner_channel_sent
      ON cached_messages(owner_user_id, channel_id, sent_at DESC)
    ''');

    await db.execute('''
      CREATE TABLE pending_reports (
        local_id TEXT PRIMARY KEY,
        reporter_id TEXT NOT NULL,
        pin_id TEXT,
        category_key TEXT NOT NULL,
        title TEXT NOT NULL,
        location TEXT NOT NULL,
        description TEXT NOT NULL,
        reporter_lat REAL,
        reporter_lng REAL,
        captured_gps_at TEXT,
        was_in_campus_at_capture INTEGER,
        local_photo_paths_json TEXT NOT NULL DEFAULT '[]',
        sync_status TEXT NOT NULL DEFAULT 'queued'
          CHECK (sync_status IN ('queued', 'syncing', 'failed')),
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_pending_reports_reporter_created
      ON pending_reports(reporter_id, created_at ASC)
    ''');
  }

  /// Wipes all user-owned SQLite tables for [userId] (`cached_profile`,
  /// `cached_reports` + cascaded `cached_report_updates`, `cached_messages`,
  /// and `pending_reports`) AND deletes any persisted local photo copies on disk.
  ///
  /// Non-personal campus reference tables (`cached_pins`, `cached_campus_settings`,
  /// `cached_categories`) are intentionally preserved.
  Future<void> clearUserOwnedTables(String userId) async {
    final db = await open();
    final photoRows = await db.query(
      'pending_reports',
      columns: ['local_photo_paths_json'],
      where: 'reporter_id = ?',
      whereArgs: [userId],
    );
    final profileAvatarRows = await db.query(
      'cached_profile',
      columns: ['avatar_local_path'],
      where: 'user_id = ? AND avatar_local_path IS NOT NULL',
      whereArgs: [userId],
    );

    final photoPaths = <String>[];
    for (final row in photoRows) {
      final raw = row['local_photo_paths_json'] as String? ?? '[]';
      for (final item in QueuedPhotoAttachment.decodeList(raw)) {
        photoPaths.add(item.localPath);
      }
    }
    for (final row in profileAvatarRows) {
      final path = row['avatar_local_path'] as String?;
      if (path != null && path.isNotEmpty) {
        photoPaths.add(path);
      }
    }

    await db.transaction((txn) async {
      await txn.delete('cached_profile', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('cached_reports', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete(
        'cached_messages',
        where: 'owner_user_id = ?',
        whereArgs: [userId],
      );
      await txn.delete(
        'pending_reports',
        where: 'reporter_id = ?',
        whereArgs: [userId],
      );
    });

    await deleteLocalPhotoFiles(photoPaths);
  }

  /// Convenience hook called by `AuthService.signOut()` so shared test devices
  /// automatically wipe user data without opening SQLite in unit tests where
  /// the local cache is unused.
  static Future<void> clearUserCacheIfOpen(String? userId) async {
    if (userId == null || userId.isEmpty) return;
    if (!instance.isOpen) return;
    await instance.clearUserOwnedTables(userId);
  }

  /// Wipes every table in `campus_safety_cache.db` and removes queued photo files.
  Future<void> clearAllTables() async {
    final db = await open();
    final photoRows = await db.query(
      'pending_reports',
      columns: ['local_photo_paths_json'],
    );
    final profileAvatarRows = await db.query(
      'cached_profile',
      columns: ['avatar_local_path'],
      where: 'avatar_local_path IS NOT NULL',
    );
    final photoPaths = <String>[];
    for (final row in photoRows) {
      final raw = row['local_photo_paths_json'] as String? ?? '[]';
      for (final item in QueuedPhotoAttachment.decodeList(raw)) {
        photoPaths.add(item.localPath);
      }
    }
    for (final row in profileAvatarRows) {
      final path = row['avatar_local_path'] as String?;
      if (path != null && path.isNotEmpty) {
        photoPaths.add(path);
      }
    }

    await db.transaction((txn) async {
      await txn.delete('cached_report_updates');
      await txn.delete('cached_reports');
      await txn.delete('cached_messages');
      await txn.delete('pending_reports');
      await txn.delete('cached_profile');
      await txn.delete('cached_pins');
      await txn.delete('cached_categories');
      await txn.delete('cached_campus_settings');
    });

    await deleteLocalPhotoFiles(photoPaths);
  }

  /// Safely deletes persisted photo files and prunes their empty parent draft folder.
  static Future<void> deleteLocalPhotoFiles(Iterable<String> filePaths) async {
    final parentDirs = <String>{};
    for (final path in filePaths) {
      if (path.isEmpty) continue;
      try {
        final file = File(path);
        parentDirs.add(file.parent.path);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {
        // Best-effort local file cleanup.
      }
    }
    for (final dirPath in parentDirs) {
      try {
        final dir = Directory(dirPath);
        if (await dir.exists() && await dir.list().isEmpty) {
          await dir.delete();
        }
      } catch (_) {
        // Best-effort directory cleanup.
      }
    }
  }

  /// Closes the SQLite database connection if currently open.
  Future<void> close() async {
    final current = _db;
    _db = null;
    if (current != null && current.isOpen) {
      await current.close();
    }
  }
}
