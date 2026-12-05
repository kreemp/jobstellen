/// Companies the user hid: they no longer appear in search results. Kept in
/// the app's SQLite database (table `hidden_companies`), which "clear cache"
/// does not touch.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/search_service.dart';
import 'package:jobstellen/domain/merge.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class HiddenCompany {
  const HiddenCompany({
    required this.id,
    required this.name,
    required this.hiddenAt,
  });

  final String id;
  final String name;
  final DateTime hiddenAt;
}

/// Name key that finds the same company in another source ("Otto GmbH &
/// Co. KG" and "Otto" give "otto"), as the result merge does; empty for an
/// employer without a name.
String hiddenNameKey(String name) =>
    name.trim() == unknownEmployerName ? '' : normalizeCompanyName(name);

String _source(String id) {
  final i = id.indexOf(':');
  return i < 0 ? id : id.substring(0, i);
}

/// Whether [c] is one of [hidden]: the same id, or the same name key from
/// another source (BA, other job sites and OpenStreetMap give one company
/// different ids). Within one source different ids are different companies,
/// and nameless employers never match by name.
bool isHiddenCompany(Company c, Iterable<HiddenCompany> hidden) {
  if (hidden.isEmpty) return false;
  if (hidden.any((h) => h.id == c.id)) return true;
  final key = hiddenNameKey(c.name);
  if (key.length < 3 || c.id.contains(':ref:')) return false;
  final source = _source(c.id);
  return hidden.any(
    (h) =>
        _source(h.id) != source &&
        !h.id.contains(':ref:') &&
        hiddenNameKey(h.name) == key,
  );
}

/// [o] without the [hidden] companies; [o] itself when none is in it.
SearchOutcome withoutHidden(SearchOutcome o, List<HiddenCompany> hidden) {
  if (hidden.isEmpty) return o;
  bool keep(Company c) => !isHiddenCompany(c, hidden);
  if (o.withVacancies.every(keep) && o.initiative.every(keep)) return o;
  return o.where(keep);
}

class HiddenCompaniesRepository {
  HiddenCompaniesRepository(this.db);

  final Database db;
  Future<void>? _ready;

  Future<void> _ensureTable() => _ready ??= db.execute(
    'CREATE TABLE IF NOT EXISTS hidden_companies('
    'company_id TEXT PRIMARY KEY, name TEXT NOT NULL, '
    'hidden_at INTEGER NOT NULL)',
  );

  /// All hidden companies, most recently hidden first.
  Future<List<HiddenCompany>> all() async {
    await _ensureTable();
    final rows = await db.query('hidden_companies', orderBy: 'hidden_at DESC');
    return [
      for (final r in rows)
        HiddenCompany(
          id: r['company_id'] as String,
          name: r['name'] as String,
          hiddenAt: DateTime.fromMillisecondsSinceEpoch(r['hidden_at'] as int),
        ),
    ];
  }

  Future<void> put(HiddenCompany h) async {
    await _ensureTable();
    await db.insert('hidden_companies', {
      'company_id': h.id,
      'name': h.name,
      'hidden_at': h.hiddenAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> remove(String id) async {
    await _ensureTable();
    await db.delete(
      'hidden_companies',
      where: 'company_id = ?',
      whereArgs: [id],
    );
  }
}

final hiddenCompaniesRepositoryProvider =
    FutureProvider<HiddenCompaniesRepository>(
      (ref) async => HiddenCompaniesRepository(
        (await ref.watch(cacheStoreProvider.future)).db,
      ),
      retry: (_, _) => null,
    );

class HiddenCompaniesNotifier extends AsyncNotifier<List<HiddenCompany>> {
  Future<HiddenCompaniesRepository> get _repo =>
      ref.read(hiddenCompaniesRepositoryProvider.future);

  @override
  Future<List<HiddenCompany>> build() async =>
      (await ref.watch(hiddenCompaniesRepositoryProvider.future)).all();

  List<HiddenCompany> get _current => state.value ?? const [];

  /// Hides [c]; returns the entry (for undo).
  Future<HiddenCompany> hide(Company c) async {
    await future;
    final h = HiddenCompany(id: c.id, name: c.name, hiddenAt: DateTime.now());
    state = AsyncData([
      h,
      for (final x in _current)
        if (x.id != h.id) x,
    ]);
    await (await _repo).put(h);
    return h;
  }

  /// Shows the company again.
  Future<void> unhide(String id) async {
    await future;
    state = AsyncData([
      for (final x in _current)
        if (x.id != id) x,
    ]);
    await (await _repo).remove(id);
  }

  /// Puts back an entry removed by [unhide] (undo).
  Future<void> restore(HiddenCompany h) async {
    await future;
    state = AsyncData(
      [
        h,
        for (final x in _current)
          if (x.id != h.id) x,
      ]..sort((a, b) => b.hiddenAt.compareTo(a.hiddenAt)),
    );
    await (await _repo).put(h);
  }
}

final hiddenCompaniesProvider =
    AsyncNotifierProvider<HiddenCompaniesNotifier, List<HiddenCompany>>(
      HiddenCompaniesNotifier.new,
      retry: (_, _) => null,
    );

/// Hidden companies; empty while loading or on a database error.
final hiddenListProvider = Provider<List<HiddenCompany>>(
  (ref) => ref.watch(hiddenCompaniesProvider).value ?? const [],
);
