/// Saved searches and, per search, the vacancies already shown, kept in the
/// app's SQLite database (table `saved_searches`). "Очистить кэш" only
/// clears the `cache` table, so saved searches survive it.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// At most this many saved searches; saving one more drops the oldest.
const maxSavedSearches = 10;

class SavedSearch {
  const SavedSearch({
    required this.id,
    required this.query,
    required this.createdAt,
    this.lastRunAt,
  });

  final String id;
  final SearchQuery query;
  final DateTime createdAt;

  /// When its results were last shown; null before the first run.
  final DateTime? lastRunAt;

  SavedSearch withLastRun(DateTime at) =>
      SavedSearch(id: id, query: query, createdAt: createdAt, lastRunAt: at);
}

String _norm(String? s) => (s ?? '').trim().toLowerCase();

/// Whether [a] and [b] are the same search: keyword, profession, city (name
/// and PLZ), radius, types and the start-year/certificate filters. Sources
/// come from the settings and are not part of it.
bool sameSearch(SearchQuery a, SearchQuery b) =>
    _norm(a.keyword) == _norm(b.keyword) &&
    a.professionId == b.professionId &&
    _norm(a.city.name) == _norm(b.city.name) &&
    _norm(a.city.plz) == _norm(b.city.plz) &&
    a.radiusKm == b.radiusKm &&
    a.types.length == b.types.length &&
    a.types.containsAll(b.types) &&
    a.startYear == b.startYear &&
    a.mySchool == b.mySchool;

/// Keys under which [v] counts as seen: its `refId` and the URL of every
/// other site that publishes it, so a posting seen elsewhere is not new.
Set<String> vacancyKeys(Vacancy v) => {
  v.refId,
  if (v.url.isNotEmpty) v.url,
  for (final l in v.links) l.url,
};

/// Whether none of [v]'s keys is in [seen].
bool isNewVacancyFor(Vacancy v, Set<String> seen) =>
    !vacancyKeys(v).any(seen.contains);

class SavedSearchRepository {
  SavedSearchRepository(this.db);

  final Database db;
  Future<void>? _ready;
  final _random = math.Random();

  Future<void> _ensureTable() => _ready ??= db.execute(
    'CREATE TABLE IF NOT EXISTS saved_searches('
    'id TEXT PRIMARY KEY, query_json TEXT NOT NULL, seen_json TEXT, '
    'created_at INTEGER NOT NULL, last_run_at INTEGER)',
  );

  /// All saved searches, newest first. Rows that no longer parse are
  /// skipped.
  Future<List<SavedSearch>> all() async {
    await _ensureTable();
    final rows = await db.query(
      'saved_searches',
      columns: ['id', 'query_json', 'created_at', 'last_run_at'],
      orderBy: 'created_at DESC',
    );
    final result = <SavedSearch>[];
    for (final row in rows) {
      try {
        final lastRun = row['last_run_at'] as int?;
        result.add(
          SavedSearch(
            id: row['id'] as String,
            query: SearchQuery.fromJson(
              (jsonDecode(row['query_json'] as String) as Map)
                  .cast<String, dynamic>(),
            ),
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              row['created_at'] as int,
            ),
            lastRunAt: lastRun == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(lastRun),
          ),
        );
      } catch (_) {
        // Written by another app version; ignored.
      }
    }
    return result;
  }

  /// Saves [query] (or returns the saved search it equals, see
  /// [sameSearch]). Beyond [maxSavedSearches] the oldest are dropped.
  Future<SavedSearch> save(SearchQuery query, {DateTime? now}) async {
    final existing = await all();
    for (final s in existing) {
      if (sameSearch(s.query, query)) return s;
    }
    final at = now ?? DateTime.now();
    final saved = SavedSearch(
      id:
          '${at.microsecondsSinceEpoch.toRadixString(36)}'
          '-${_random.nextInt(1 << 30).toRadixString(36)}',
      query: query,
      createdAt: at,
    );
    await db.insert('saved_searches', {
      'id': saved.id,
      'query_json': jsonEncode(query.toJson()),
      'seen_json': null,
      'created_at': at.millisecondsSinceEpoch,
      'last_run_at': null,
    });
    final keep = [saved, ...existing].take(maxSavedSearches).map((s) => s.id);
    await db.delete(
      'saved_searches',
      where: 'id NOT IN (${List.filled(keep.length, '?').join(',')})',
      whereArgs: [...keep],
    );
    return saved;
  }

  Future<void> remove(String id) async {
    await _ensureTable();
    await db.delete('saved_searches', where: 'id = ?', whereArgs: [id]);
  }

  /// Keys of the vacancies shown for search [id] so far; null before its
  /// first run (or when it does not exist).
  Future<Set<String>?> seen(String id) async {
    await _ensureTable();
    final rows = await db.query(
      'saved_searches',
      columns: ['seen_json'],
      where: 'id = ?',
      whereArgs: [id],
    );
    final json = rows.firstOrNull?['seen_json'] as String?;
    if (json == null) return null;
    try {
      return {for (final k in jsonDecode(json) as List) k as String};
    } catch (_) {
      return <String>{};
    }
  }

  /// Adds [keys] to the seen set of search [id] and records the run.
  Future<void> markSeen(String id, Set<String> keys, {DateTime? now}) async {
    final before = await seen(id);
    await db.update(
      'saved_searches',
      {
        'seen_json': jsonEncode([...?before, ...keys.difference(before ?? {})]),
        'last_run_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
