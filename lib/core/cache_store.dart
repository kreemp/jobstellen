import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class CacheStore {
  CacheStore._(this.db);

  final Database db;

  static bool get _useFfi => !(Platform.isAndroid || Platform.isIOS);

  static Future<CacheStore> open({String? path}) async {
    final DatabaseFactory factory;
    if (_useFfi) {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
    } else {
      factory = sqflite.databaseFactory;
    }
    final dbPath = path ?? '${await factory.getDatabasesPath()}/jobstellen.db';
    final db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE cache(key TEXT PRIMARY KEY, json TEXT, expires_at INTEGER)',
        ),
      ),
    );
    // Expired rows are otherwise only removed when their own key is read.
    await db.delete(
      'cache',
      where: 'expires_at <= ?',
      whereArgs: [DateTime.now().millisecondsSinceEpoch],
    );
    return CacheStore._(db);
  }

  Future<Object?> getJson(String key) async {
    final rows = await db.query('cache', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    final expires = rows.first['expires_at'] as int;
    if (expires <= DateTime.now().millisecondsSinceEpoch) {
      await db.delete('cache', where: 'key = ?', whereArgs: [key]);
      return null;
    }
    return jsonDecode(rows.first['json'] as String);
  }

  /// The unexpired values of [keys] (missing keys are left out), in as few
  /// queries as possible.
  Future<Map<String, Object?>> getJsonMany(Iterable<String> keys) async {
    final all = keys.toSet().toList();
    final now = DateTime.now().millisecondsSinceEpoch;
    final out = <String, Object?>{};
    const chunk = 500; // below SQLite's bound-parameter limit
    for (var i = 0; i < all.length; i += chunk) {
      final part = all.sublist(i, math.min(i + chunk, all.length));
      final rows = await db.query(
        'cache',
        columns: ['key', 'json'],
        where:
            'key IN (${List.filled(part.length, '?').join(',')}) '
            'AND expires_at > ?',
        whereArgs: [...part, now],
      );
      for (final r in rows) {
        out[r['key'] as String] = jsonDecode(r['json'] as String);
      }
    }
    return out;
  }

  Future<void> putJson(String key, Object json, Duration ttl) async {
    await db.insert('cache', {
      'key': key,
      'json': jsonEncode(json),
      'expires_at': DateTime.now().add(ttl).millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Empties the cache; saved Anschreiben drafts (`letter:`) are kept.
  Future<void> clear() =>
      db.delete('cache', where: 'key NOT LIKE ?', whereArgs: ['letter:%']);
}
