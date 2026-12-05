/// The user's own data as one JSON bundle for moving it between devices:
/// favorites (status, note), saved searches (with the vacancies already
/// seen), hidden companies, Anschreiben drafts and the sender details.
/// Settings such as language or theme stay per device.
///
/// Merging deletes nothing (except the oldest saved searches beyond the
/// limit of [maxSavedSearches]): both devices end up with the union, and where
/// both have the same item the newer copy wins. Times from the other device
/// that lie in the future are taken as now, so they can't win every later
/// merge.
library;

import 'dart:convert';

import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:jobstellen/features/hidden/hidden_companies.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Bundle format version; a bundle with a higher one is refused.
const syncFormatVersion = 1;

/// The bundle came from a newer app version or is not a Jobstellen bundle.
class SyncFormatError extends FormatException {
  const SyncFormatError(super.message);
}

/// What a merge changed on this device.
class SyncStats {
  const SyncStats({
    this.favorites = 0,
    this.savedSearches = 0,
    this.hidden = 0,
    this.letters = 0,
    this.sender = false,
  });

  /// Favorites added or updated.
  final int favorites;
  final int savedSearches;
  final int hidden;
  final int letters;

  /// Empty sender fields were filled in.
  final bool sender;

  bool get isEmpty =>
      favorites == 0 &&
      savedSearches == 0 &&
      hidden == 0 &&
      letters == 0 &&
      !sender;
}

/// Decoded JSON of a column; null when missing or broken.
Object? _decode(Object? column) {
  if (column is! String) return null;
  try {
    return jsonDecode(column);
  } catch (_) {
    return null;
  }
}

int? _ms(DateTime? d) => d?.millisecondsSinceEpoch;

/// [ms] as a time, at most now.
DateTime? _date(Object? ms) {
  if (ms is! int) return null;
  final now = DateTime.now();
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return d.isAfter(now) ? now : d;
}

/// [ms] (epoch milliseconds), at most [max].
int? _clampMs(Object? ms, DateTime max) => ms is! int
    ? null
    : ms > max.millisecondsSinceEpoch
    ? max.millisecondsSinceEpoch
    : ms;

/// Drafts are kept ten years; an expiry beyond that is from a wrong clock.
const _letterTtl = Duration(days: 3650);

/// Reads and writes bundles against the app database.
class SyncStore {
  SyncStore(this.db);

  final Database db;

  late final _favorites = FavoritesRepository(db);
  late final _saved = SavedSearchRepository(db);
  late final _hidden = HiddenCompaniesRepository(db);

  Future<void> _ensureTables() async {
    // The repositories create their tables on first use.
    await _favorites.all();
    await _saved.all();
    await _hidden.all();
  }

  /// This device's data as a bundle.
  Future<Map<String, Object?>> export(SenderProfile sender) async {
    await _ensureTables();
    final saved = await db.query('saved_searches');
    final letters = await db.query(
      'cache',
      where: 'key LIKE ?',
      whereArgs: ['letter:%'],
    );
    return {
      'format': syncFormatVersion,
      'app': 'jobstellen',
      'favorites': [
        for (final f in await _favorites.all())
          {
            'company': f.company.toJson(),
            'status': f.status.name,
            'note': f.note,
            'statusChangedAt': _ms(f.statusChangedAt),
            'refreshedAt': _ms(f.refreshedAt),
          },
      ],
      'savedSearches': [
        for (final r in saved)
          if (_decode(r['query_json']) case final Map<String, dynamic> q)
            {
              'id': r['id'],
              'query': q,
              'seen': _decode(r['seen_json']),
              'createdAt': r['created_at'],
              'lastRunAt': r['last_run_at'],
            },
      ],
      'hidden': [
        for (final h in await _hidden.all())
          {'id': h.id, 'name': h.name, 'hiddenAt': _ms(h.hiddenAt)},
      ],
      'letters': [
        for (final r in letters)
          if (_decode(r['json']) case final Map<String, dynamic> json)
            {'key': r['key'], 'json': json, 'expiresAt': r['expires_at']},
      ],
      'sender': sender.toJson(),
    };
  }

  /// Merges [bundle] into this device. Returns what changed and the merged
  /// sender (to store in the settings when [SyncStats.sender] is true).
  Future<(SyncStats, SenderProfile)> merge(
    Map<String, Object?> bundle,
    SenderProfile sender,
  ) async {
    if (bundle['app'] != 'jobstellen') {
      throw const SyncFormatError('not a Jobstellen bundle');
    }
    final format = bundle['format'];
    if (format is! int || format > syncFormatVersion) {
      throw const SyncFormatError('bundle from a newer app version');
    }
    await _ensureTables();
    final favorites = await _mergeFavorites(_list(bundle['favorites']));
    final saved = await _mergeSaved(_list(bundle['savedSearches']));
    final hidden = await _mergeHidden(_list(bundle['hidden']));
    final letters = await _mergeLetters(_list(bundle['letters']));
    final mergedSender = mergeSender(
      sender,
      bundle['sender'] is Map
          ? SenderProfile.fromJson(
              (bundle['sender'] as Map).cast<String, dynamic>(),
            )
          : const SenderProfile(),
    );
    return (
      SyncStats(
        favorites: favorites,
        savedSearches: saved,
        hidden: hidden,
        letters: letters,
        sender: mergedSender != sender,
      ),
      mergedSender,
    );
  }

  static List<Map<String, Object?>> _list(Object? v) => [
    if (v is List)
      for (final e in v)
        if (e is Map) e.cast<String, Object?>(),
  ];

  Future<int> _mergeFavorites(List<Map<String, Object?>> incoming) async {
    final local = {for (final f in await _favorites.all()) f.id: f};
    var changed = 0;
    for (final j in incoming) {
      final Favorite theirs;
      try {
        theirs = Favorite(
          company: Company.fromJson(
            (j['company'] as Map).cast<String, dynamic>(),
          ),
          status: ApplicationStatus.values.firstWhere(
            (s) => s.name == j['status'],
            orElse: () => ApplicationStatus.interested,
          ),
          note: j['note'] as String? ?? '',
          statusChangedAt: _date(j['statusChangedAt'])!,
          refreshedAt: _date(j['refreshedAt'])!,
        );
      } catch (_) {
        continue; // written by another version: skipped
      }
      final mine = local[theirs.id];
      final merged = mine == null ? theirs : mergeFavorite(mine, theirs);
      if (mine != null && _sameFavorite(mine, merged)) continue;
      await _favorites.upsert(merged);
      changed++;
    }
    return changed;
  }

  static bool _sameFavorite(Favorite a, Favorite b) =>
      a.status == b.status &&
      a.note == b.note &&
      a.statusChangedAt == b.statusChangedAt &&
      a.refreshedAt == b.refreshedAt;

  Future<int> _mergeSaved(List<Map<String, Object?>> incoming) async {
    final rows = await db.query('saved_searches');
    final local = <({String id, SearchQuery query, Map<String, Object?> row})>[
      for (final r in rows)
        if (_query(_decode(r['query_json'])) case final q?)
          (id: r['id'] as String, query: q, row: r),
    ];
    final changed = <String>{};
    for (final j in incoming) {
      final query = _query(j['query']);
      final now = DateTime.now();
      final created = _clampMs(j['createdAt'], now);
      if (query == null || created == null) continue;
      final seen = j['seen'] is List
          ? {for (final k in j['seen'] as List) '$k'}
          : null;
      final lastRun = _clampMs(j['lastRunAt'], now);
      final match = local.where((l) => sameSearch(l.query, query)).firstOrNull;
      if (match == null) {
        final id = j['id'] is String ? j['id'] as String : '$created';
        await db.insert('saved_searches', {
          'id': id,
          'query_json': jsonEncode(query.toJson()),
          'seen_json': seen == null ? null : jsonEncode(seen.toList()),
          'created_at': created,
          'last_run_at': lastRun,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        local.add((id: id, query: query, row: const {}));
        changed.add(id);
        continue;
      }
      final r = match.row;
      final mySeenJson = _decode(r['seen_json']);
      final mySeen = mySeenJson is List
          ? {for (final k in mySeenJson) '$k'}
          : null;
      final unionSeen = mySeen == null && seen == null
          ? null
          : {...?mySeen, ...?seen};
      final myRun = r['last_run_at'] as int?;
      final run = myRun == null
          ? lastRun
          : (lastRun == null || myRun >= lastRun ? myRun : lastRun);
      final seenGrew =
          unionSeen != null && unionSeen.length != (mySeen?.length ?? -1);
      if (!seenGrew && run == myRun) continue;
      await db.update(
        'saved_searches',
        {
          'seen_json': unionSeen == null
              ? null
              : jsonEncode(unionSeen.toList()),
          'last_run_at': run,
        },
        where: 'id = ?',
        whereArgs: [match.id],
      );
      changed.add(match.id);
    }
    // Keep the newest maxSavedSearches.
    final all = await db.query(
      'saved_searches',
      columns: ['id'],
      orderBy: 'created_at DESC',
    );
    if (all.length > maxSavedSearches) {
      final drop = [for (final r in all.skip(maxSavedSearches)) r['id']];
      await db.delete(
        'saved_searches',
        where: 'id IN (${List.filled(drop.length, '?').join(',')})',
        whereArgs: drop,
      );
      changed.removeAll(drop);
    }
    return changed.length;
  }

  static SearchQuery? _query(Object? j) {
    try {
      return SearchQuery.fromJson((j as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  Future<int> _mergeHidden(List<Map<String, Object?>> incoming) async {
    final local = {for (final h in await _hidden.all()) h.id};
    var changed = 0;
    for (final j in incoming) {
      final id = j['id'], name = j['name'], at = _date(j['hiddenAt']);
      if (id is! String || name is! String || at == null) continue;
      if (local.contains(id)) continue;
      await _hidden.put(HiddenCompany(id: id, name: name, hiddenAt: at));
      local.add(id);
      changed++;
    }
    return changed;
  }

  /// Drafts are cache rows `letter:<companyId>` that expire ten years after
  /// they were saved: the later expiry is the newer draft.
  Future<int> _mergeLetters(List<Map<String, Object?>> incoming) async {
    var changed = 0;
    for (final j in incoming) {
      final key = j['key'], json = j['json'];
      final expires = _clampMs(j['expiresAt'], DateTime.now().add(_letterTtl));
      if (key is! String || !key.startsWith('letter:') || expires == null) {
        continue;
      }
      if (json is! Map) continue;
      final rows = await db.query(
        'cache',
        columns: ['expires_at'],
        where: 'key = ?',
        whereArgs: [key],
      );
      final mine = rows.firstOrNull?['expires_at'] as int?;
      if (mine != null && mine >= expires) continue;
      await db.insert('cache', {
        'key': key,
        'json': jsonEncode(json),
        'expires_at': expires,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      changed++;
    }
    return changed;
  }
}

/// Status and note from the copy whose status changed last; company data
/// from the copy refreshed last.
Favorite mergeFavorite(Favorite mine, Favorite theirs) {
  final status = theirs.statusChangedAt.isAfter(mine.statusChangedAt)
      ? theirs
      : mine;
  final data = theirs.refreshedAt.isAfter(mine.refreshedAt) ? theirs : mine;
  return Favorite(
    company: data.company,
    refreshedAt: data.refreshedAt,
    status: status.status,
    note: status.note,
    statusChangedAt: status.statusChangedAt,
  );
}

/// [mine] with its empty fields filled from [theirs].
SenderProfile mergeSender(SenderProfile mine, SenderProfile theirs) {
  String pick(String a, String b) => a.trim().isEmpty ? b : a;
  return SenderProfile(
    name: pick(mine.name, theirs.name),
    street: pick(mine.street, theirs.street),
    plzCity: pick(mine.plzCity, theirs.plzCity),
    phone: pick(mine.phone, theirs.phone),
    email: pick(mine.email, theirs.email),
  );
}
