import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/pending_chat_message.dart';

/// Separate student-owned SQLite queue; does not alter the shared cache schema.
class StudentChatOutboxStore {
  StudentChatOutboxStore({DatabaseFactory? factory, String? path})
    : _factory = factory,
      _path = path;
  final DatabaseFactory? _factory;
  final String? _path;
  Future<Database>? _opening;
  Future<Database> _open() => _opening ??= _create();
  Future<Database> _create() async {
    final factory = _factory ?? databaseFactory;
    try {
      return await factory.openDatabase(
        _path ??
            p.join(await factory.getDatabasesPath(), 'student_chat_outbox.db'),
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE pending_messages (id TEXT PRIMARY KEY, owner TEXT NOT NULL, created_at TEXT NOT NULL, payload TEXT NOT NULL)',
            );
            await db.execute(
              'CREATE INDEX pending_messages_owner ON pending_messages(owner, created_at)',
            );
          },
        ),
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<List<PendingChatMessage>> load(String owner) async {
    final db = await _open();
    final rows = await db.query(
      'pending_messages',
      where: 'owner = ?',
      whereArgs: [owner],
      orderBy: 'created_at ASC, id ASC',
    );
    return rows.map((r) {
      final message = PendingChatMessage.fromJson(
        jsonDecode(r['payload'] as String) as Map<String, dynamic>,
      );
      if (message.owner != owner || message.id != r['id'])
        throw const FormatException('Wrong queued-message owner.');
      return message;
    }).toList();
  }

  Future<void> save(PendingChatMessage message) async {
    final db = await _open();
    await db.insert('pending_messages', {
      'id': message.id,
      'owner': message.owner,
      'created_at': message.createdAt.toUtc().toIso8601String(),
      'payload': jsonEncode(message.toJson()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> remove(String owner, String id) async {
    await (await _open()).delete(
      'pending_messages',
      where: 'owner = ? AND id = ?',
      whereArgs: [owner, id],
    );
  }

  Future<void> clear(String owner) async {
    await (await _open()).delete(
      'pending_messages',
      where: 'owner = ?',
      whereArgs: [owner],
    );
  }

  Future<void> close() async {
    final opened = _opening;
    _opening = null;
    if (opened != null) await (await opened).close();
  }
}
