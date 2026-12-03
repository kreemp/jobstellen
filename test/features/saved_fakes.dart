import 'dart:async';

import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';
import 'package:jobstellen/features/saved/saved_searches.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// In-memory [SavedSearchRepository] for widget tests (no SQLite).
class FakeSavedRepo implements SavedSearchRepository {
  FakeSavedRepo([List<SavedSearch> initial = const []]) : items = [...initial];

  final List<SavedSearch> items;
  final Map<String, Set<String>> seenSets = {};
  int _next = 0;

  @override
  Database get db => throw UnimplementedError();

  @override
  Future<List<SavedSearch>> all() async => [...items];

  @override
  Future<SavedSearch> save(SearchQuery query, {DateTime? now}) async {
    for (final s in items) {
      if (sameSearch(s.query, query)) return s;
    }
    final saved = SavedSearch(
      id: 'saved-${_next++}',
      query: query,
      createdAt: now ?? DateTime(2026, 12, 3),
    );
    items.insert(0, saved);
    if (items.length > maxSavedSearches) items.removeLast();
    return saved;
  }

  @override
  Future<void> remove(String id) async {
    items.removeWhere((s) => s.id == id);
    seenSets.remove(id);
  }

  @override
  Future<Set<String>?> seen(String id) async => seenSets[id];

  @override
  Future<void> markSeen(String id, Set<String> keys, {DateTime? now}) async {
    if (!items.any((s) => s.id == id)) return;
    seenSets[id] = {...?seenSets[id], ...keys};
  }
}

/// Saved searches that are loaded from the first frame on (no async
/// rebuild), backed by [repo].
class SyncSavedSearches extends SavedSearchesNotifier {
  SyncSavedSearches(this.repo);

  final FakeSavedRepo repo;

  @override
  FutureOr<List<SavedSearch>> build() => [...repo.items];
}
