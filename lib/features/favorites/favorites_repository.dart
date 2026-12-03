/// Saved companies with an application status and a private note, kept in
/// the app's SQLite database (table `favorites`), plus the Riverpod state
/// the Favorites tab and the company page share.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Order of the enum is the order of the sections on the Favorites tab.
enum ApplicationStatus { interested, applied, interview, accepted, rejected }

/// Favorite data older than this is refreshed when the tab is opened.
const favoriteStaleAfter = Duration(hours: 24);

/// At most this many favorites are refreshed per visit.
const maxFavoriteRefreshes = 10;

/// Longest note, in characters.
const maxNoteLength = 500;

class Favorite {
  const Favorite({
    required this.company,
    this.status = ApplicationStatus.interested,
    this.note = '',
    required this.statusChangedAt,
    required this.refreshedAt,
  });

  final Company company;
  final ApplicationStatus status;
  final String note;
  final DateTime statusChangedAt;
  final DateTime refreshedAt;

  String get id => company.id;

  Favorite copyWith({
    Company? company,
    ApplicationStatus? status,
    String? note,
    DateTime? statusChangedAt,
    DateTime? refreshedAt,
  }) => Favorite(
    company: company ?? this.company,
    status: status ?? this.status,
    note: note ?? this.note,
    statusChangedAt: statusChangedAt ?? this.statusChangedAt,
    refreshedAt: refreshedAt ?? this.refreshedAt,
  );
}

class FavoritesRepository {
  FavoritesRepository(this.db);

  final Database db;
  Future<void>? _ready;

  Future<void> _ensureTable() => _ready ??= db.execute(
    'CREATE TABLE IF NOT EXISTS favorites('
    'company_id TEXT PRIMARY KEY, company_json TEXT NOT NULL, '
    'status TEXT NOT NULL, note TEXT NOT NULL, '
    'status_changed_at INTEGER NOT NULL, refreshed_at INTEGER NOT NULL)',
  );

  /// All favorites, most recently changed first.
  Future<List<Favorite>> all() async {
    await _ensureTable();
    final rows = await db.query('favorites', orderBy: 'status_changed_at DESC');
    final result = <Favorite>[];
    for (final row in rows) {
      try {
        result.add(_fromRow(row));
      } catch (_) {
        // A row that no longer parses (older app version) is skipped.
      }
    }
    return result;
  }

  Future<void> upsert(Favorite f) async {
    await _ensureTable();
    await db.insert('favorites', {
      'company_id': f.id,
      'company_json': jsonEncode(f.company.toJson()),
      'status': f.status.name,
      'note': f.note,
      'status_changed_at': f.statusChangedAt.millisecondsSinceEpoch,
      'refreshed_at': f.refreshedAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> remove(String companyId) async {
    await _ensureTable();
    await db.delete(
      'favorites',
      where: 'company_id = ?',
      whereArgs: [companyId],
    );
  }

  Future<bool> contains(String companyId) async {
    await _ensureTable();
    final rows = await db.query(
      'favorites',
      columns: ['company_id'],
      where: 'company_id = ?',
      whereArgs: [companyId],
    );
    return rows.isNotEmpty;
  }

  static Favorite _fromRow(Map<String, Object?> row) => Favorite(
    company: Company.fromJson(
      (jsonDecode(row['company_json'] as String) as Map)
          .cast<String, dynamic>(),
    ),
    status: ApplicationStatus.values.firstWhere(
      (s) => s.name == row['status'],
      orElse: () => ApplicationStatus.interested,
    ),
    note: row['note'] as String? ?? '',
    statusChangedAt: DateTime.fromMillisecondsSinceEpoch(
      row['status_changed_at'] as int,
    ),
    refreshedAt: DateTime.fromMillisecondsSinceEpoch(
      row['refreshed_at'] as int,
    ),
  );
}

final favoritesRepositoryProvider = FutureProvider<FavoritesRepository>(
  (ref) async =>
      FavoritesRepository((await ref.watch(cacheStoreProvider.future)).db),
  retry: (_, _) => null,
);

/// Re-fetches a company's details (BA, Wikidata, website). Overridable in
/// tests.
typedef FavoriteRefiner = Future<Company> Function(Company company);

final favoriteRefinerProvider = Provider<FavoriteRefiner>(
  (ref) => (company) async {
    final service = await ref.read(searchServiceProvider.future);
    // Favorites come from earlier searches with other centres: no "far".
    return service.refine(
      company,
      lang: ref.read(contentLangProvider),
      inSearch: false,
      sources: ref.read(settingsProvider).enabledSources,
    );
  },
);

/// True while stale favorites are being refreshed.
class FavoritesRefreshing extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final favoritesRefreshingProvider = NotifierProvider<FavoritesRefreshing, bool>(
  FavoritesRefreshing.new,
);

class FavoritesNotifier extends AsyncNotifier<List<Favorite>> {
  bool _refreshing = false;

  Future<FavoritesRepository> get _repo =>
      ref.read(favoritesRepositoryProvider.future);

  @override
  Future<List<Favorite>> build() async =>
      (await ref.watch(favoritesRepositoryProvider.future)).all();

  List<Favorite> get _current => state.value ?? const [];

  Future<void> _put(Favorite f) async {
    final list = [..._current];
    final index = list.indexWhere((x) => x.id == f.id);
    if (index >= 0) {
      list[index] = f;
    } else {
      list.insert(0, f);
    }
    state = AsyncData(list);
    await (await _repo).upsert(f);
  }

  /// Adds [company] as "interested", or removes it when already saved.
  Future<void> toggle(Company company) async {
    if (_current.any((f) => f.id == company.id)) {
      await remove(company.id);
      return;
    }
    final now = DateTime.now();
    await _put(
      Favorite(company: company, statusChangedAt: now, refreshedAt: now),
    );
  }

  /// Stores fresher data of a saved company (status, note and the status
  /// date stay; `refreshedAt` becomes now). No-op when it is not saved.
  Future<void> updateCompany(Company company) async {
    await future;
    final f = _find(company.id);
    if (f == null) return;
    await _put(f.copyWith(company: company, refreshedAt: DateTime.now()));
  }

  Future<void> setStatus(String companyId, ApplicationStatus status) async {
    final f = _find(companyId);
    if (f == null || f.status == status) return;
    await _put(f.copyWith(status: status, statusChangedAt: DateTime.now()));
  }

  Future<void> setNote(String companyId, String note) async {
    final f = _find(companyId);
    if (f == null) return;
    final trimmed = note.trim();
    await _put(
      f.copyWith(
        note: trimmed.length > maxNoteLength
            ? trimmed.substring(0, maxNoteLength)
            : trimmed,
      ),
    );
  }

  Future<void> remove(String companyId) async {
    state = AsyncData([
      for (final f in _current)
        if (f.id != companyId) f,
    ]);
    await (await _repo).remove(companyId);
  }

  /// Puts back a removed favorite unchanged (undo), at its sorted place.
  Future<void> restore(Favorite f) async {
    await _put(f);
    state = AsyncData(
      [..._current]
        ..sort((a, b) => b.statusChangedAt.compareTo(a.statusChangedAt)),
    );
  }

  Favorite? _find(String id) {
    for (final f in _current) {
      if (f.id == id) return f;
    }
    return null;
  }

  /// Refines up to [maxFavoriteRefreshes] favorites whose data is older than
  /// 24 h, one after another. A failure keeps the old data.
  Future<void> refreshStale({DateTime? now}) async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      await future;
      final cutoff = (now ?? DateTime.now()).subtract(favoriteStaleAfter);
      final stale = [..._current.where((f) => f.refreshedAt.isBefore(cutoff))]
        ..sort((a, b) => a.refreshedAt.compareTo(b.refreshedAt));
      if (stale.isEmpty) return;
      final refiner = ref.read(favoriteRefinerProvider);
      ref.read(favoritesRefreshingProvider.notifier).set(true);
      for (final f in stale.take(maxFavoriteRefreshes)) {
        try {
          final company = await refiner(f.company);
          // The favorite may have been removed meanwhile.
          final latest = _find(f.id);
          if (latest == null) continue;
          await _put(
            latest.copyWith(
              company: company,
              refreshedAt: now ?? DateTime.now(),
            ),
          );
        } catch (_) {
          // Keep the old data; it is retried on the next visit.
        }
      }
    } finally {
      _refreshing = false;
      ref.read(favoritesRefreshingProvider.notifier).set(false);
    }
  }
}

final favoritesProvider =
    AsyncNotifierProvider<FavoritesNotifier, List<Favorite>>(
      FavoritesNotifier.new,
      retry: (_, _) => null,
    );

/// Whether the company is saved; false while the list is loading.
final isFavoriteProvider = Provider.family<bool, String>(
  (ref, id) =>
      ref.watch(favoritesProvider).value?.any((f) => f.id == id) ?? false,
);
