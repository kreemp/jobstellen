/// Riverpod state of the saved searches: the list on the search screen, the
/// saved search the current results belong to, and which of the shown
/// vacancies are "new" since its last run.
///
/// "New" is computed only when the user runs a search: when the results of
/// a saved search arrive, every vacancy none of whose keys was seen before
/// is marked, then all shown keys are added to the seen set. The markers
/// stay for the rest of that session (load more, refine) and go with the
/// next run.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/search_service.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';

final savedSearchRepositoryProvider = FutureProvider<SavedSearchRepository>(
  (ref) async =>
      SavedSearchRepository((await ref.watch(cacheStoreProvider.future)).db),
  retry: (_, _) => null,
);

class SavedSearchesNotifier extends AsyncNotifier<List<SavedSearch>> {
  Future<SavedSearchRepository> get _repo =>
      ref.read(savedSearchRepositoryProvider.future);

  @override
  FutureOr<List<SavedSearch>> build() async =>
      (await ref.watch(savedSearchRepositoryProvider.future)).all();

  /// Saves [query] (no duplicate when an equal one is saved). When its
  /// results are on screen they count as seen.
  Future<SavedSearch> save(SearchQuery query) async {
    final repo = await _repo;
    final saved = await repo.save(query);
    state = AsyncData(await repo.all());
    await ref.read(newVacancyKeysProvider.notifier)._onSaved(saved, repo);
    return saved;
  }

  Future<void> remove(String id) async {
    state = AsyncData([
      for (final s in state.value ?? const <SavedSearch>[])
        if (s.id != id) s,
    ]);
    ref.read(newVacancyKeysProvider.notifier)._onRemoved(id);
    await (await _repo).remove(id);
  }

  void _ran(String id, DateTime at) {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([
      for (final s in list) s.id == id ? s.withLastRun(at) : s,
    ]);
  }
}

final savedSearchesProvider =
    AsyncNotifierProvider<SavedSearchesNotifier, List<SavedSearch>>(
      SavedSearchesNotifier.new,
      retry: (_, _) => null,
    );

/// The saved search equal to the latest query, if any.
final activeSavedSearchProvider = Provider<SavedSearch?>((ref) {
  final q = ref.watch(lastQueryProvider);
  final list = ref.watch(savedSearchesProvider).value;
  if (q == null || list == null) return null;
  for (final s in list) {
    if (sameSearch(s.query, q)) return s;
  }
  return null;
});

/// The saved search a results session belongs to and what it had seen
/// before; [seen] is null when nothing counts as new this session.
class _Baseline {
  const _Baseline(this.id, this.repo, this.seen);

  final String id;
  final SavedSearchRepository repo;
  final Set<String>? seen;
}

/// Keys (see [vacancyKeys]) of the vacancies shown as "new" in the current
/// results. Listens to the search controller; watch it to keep it alive.
class NewVacanciesNotifier extends Notifier<Set<String>> {
  int _session = 0;
  Future<_Baseline?>? _baseline;
  String? _activeId;
  final _written = <String>{};
  Future<void> _queue = Future.value();

  /// Completes when the updates queued so far are applied.
  @visibleForTesting
  Future<void> get idle => _queue;

  /// Applies [outcome] after the updates queued before it.
  Future<void> _enqueue(int session, SearchOutcome outcome) =>
      _queue = _queue.then((_) => _apply(session, outcome)).catchError((_) {});

  @override
  Set<String> build() {
    ref.listen(searchControllerProvider, (_, next) => _onResults(next));
    final current = ref.read(searchControllerProvider);
    if (!current.isLoading && current.hasValue) {
      scheduleMicrotask(() => _onResults(current));
    }
    return const {};
  }

  void _onResults(AsyncValue<SearchOutcome?> next) {
    if (next.isLoading) {
      _session++;
      _baseline = null;
      _activeId = null;
      _written.clear();
      if (state.isNotEmpty) state = const {};
      return;
    }
    final outcome = next.value;
    if (next.hasError || outcome == null) return;
    unawaited(_enqueue(_session, outcome));
  }

  Future<_Baseline?> _load() async {
    try {
      final q = ref.read(lastQueryProvider);
      if (q == null) return null;
      final list = await ref.read(savedSearchesProvider.future);
      SavedSearch? match;
      for (final s in list) {
        if (sameSearch(s.query, q)) match = s;
      }
      if (match == null) return null;
      final repo = await ref.read(savedSearchRepositoryProvider.future);
      return _Baseline(match.id, repo, await repo.seen(match.id));
    } catch (_) {
      // No database (or a broken one): no markers.
      return null;
    }
  }

  Future<void> _apply(int session, SearchOutcome outcome) async {
    final b = await (_baseline ??= _load());
    if (b == null || session != _session) return;
    _activeId = b.id;
    final vacancies = [
      for (final c in [...outcome.withVacancies, ...outcome.initiative])
        ...c.vacancies,
    ];
    final seen = b.seen;
    if (seen != null) {
      final fresh = {
        for (final v in vacancies)
          if (isNewVacancyFor(v, seen)) ...vacancyKeys(v),
      };
      if (!state.containsAll(fresh)) state = {...state, ...fresh};
    }
    final unwritten = {for (final v in vacancies) ...vacancyKeys(v)}
        .difference(_written);
    if (unwritten.isEmpty && _written.isNotEmpty) return;
    _written.addAll(unwritten);
    final now = DateTime.now();
    try {
      await b.repo.markSeen(b.id, unwritten, now: now);
    } catch (_) {
      return;
    }
    if (ref.mounted) ref.read(savedSearchesProvider.notifier)._ran(b.id, now);
  }

  /// [saved] was just saved: when its results are on screen, they are seen
  /// (and nothing is new for the rest of this session).
  Future<void> _onSaved(SavedSearch saved, SavedSearchRepository repo) async {
    final q = ref.read(lastQueryProvider);
    if (q == null || !sameSearch(saved.query, q)) return;
    _baseline = Future.value(_Baseline(saved.id, repo, null));
    _written.clear();
    final current = ref.read(searchControllerProvider);
    if (current.isLoading || current.hasError) return;
    final outcome = current.value;
    if (outcome != null) await _enqueue(_session, outcome);
  }

  void _onRemoved(String id) {
    if (_activeId != id) return;
    _baseline = Future.value(null);
    _activeId = null;
    if (state.isNotEmpty) state = const {};
  }
}

final newVacancyKeysProvider =
    NotifierProvider<NewVacanciesNotifier, Set<String>>(
      NewVacanciesNotifier.new,
    );

/// How many vacancies of [c] are in [newKeys].
int newVacancyCount(Company c, Set<String> newKeys) {
  if (newKeys.isEmpty) return 0;
  return c.vacancies.where((v) => vacancyKeys(v).any(newKeys.contains)).length;
}

/// Whether [v] is shown as "new" (watches the markers). For the vacancy
/// tile of the company page.
bool isNewVacancy(WidgetRef ref, Vacancy v) {
  final keys = ref.watch(newVacancyKeysProvider);
  return keys.isNotEmpty && vacancyKeys(v).any(keys.contains);
}
