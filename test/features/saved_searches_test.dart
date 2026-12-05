import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/search_service.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';
import 'package:jobstellen/features/saved/saved_searches.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _hamburg = CityPoint(name: 'Hamburg', lat: 53.55, lon: 10);
const _query = SearchQuery(
  keyword: 'Koch',
  city: _hamburg,
  radiusKm: 25,
  types: kAllVacancyTypes,
  includeInitiative: true,
);

Vacancy _v(String refId, {List<String> links = const []}) => Vacancy(
  refId: refId,
  source: SourceKind.ba,
  type: VacancyType.ausbildung,
  title: 'Koch',
  companyName: 'Otto',
  url: 'https://example.org/$refId',
  links: [for (final u in links) VacancyLink(source: SourceKind.ihk, url: u)],
);

SearchOutcome _outcome(List<Vacancy> vacancies) => SearchOutcome(
  withVacancies: [Company(id: 'ba:otto', name: 'Otto', vacancies: vacancies)],
  initiative: const [],
  status: const {},
  canLoadMore: false,
  totalBa: vacancies.length,
  initiativeUnmatched: false,
);

/// Search controller driven by the test: a run is `loading` then `emit`.
class FakeSearch extends SearchNotifier {
  @override
  FutureOr<SearchOutcome?> build() => null;

  void run(SearchQuery q) {
    ref.read(lastQueryProvider.notifier).set(q);
    state = const AsyncLoading();
  }

  void emit(SearchOutcome o) => state = AsyncData(o);
}

void main() {
  sqfliteFfiInit();

  late Database db;
  late SavedSearchRepository repo;
  late ProviderContainer container;

  FakeSearch search() =>
      container.read(searchControllerProvider.notifier) as FakeSearch;
  Set<String> fresh() => container.read(newVacancyKeysProvider);
  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
      await container.read(newVacancyKeysProvider.notifier).idle;
    }
  }

  Future<void> runWith(SearchQuery q, List<Vacancy> vs) async {
    search().run(q);
    await settle();
    search().emit(_outcome(vs));
    await settle();
  }

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    repo = SavedSearchRepository(db);
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        savedSearchRepositoryProvider.overrideWith((ref) async => repo),
        searchControllerProvider.overrideWith(FakeSearch.new),
      ],
    );
    // Keep the tracker alive, as the results screen does.
    container.listen(newVacancyKeysProvider, (_, _) {});
    await container.read(savedSearchesProvider.future);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('first run after saving marks nothing new; the next run marks '
      'vacancies not seen before', () async {
    final saved = await container
        .read(savedSearchesProvider.notifier)
        .save(_query);
    expect(container.read(savedSearchesProvider).value, hasLength(1));

    await runWith(_query, [
      _v('a'),
      _v('b', links: ['https://ihk.de/b']),
    ]);
    expect(fresh(), isEmpty);
    expect(
      await repo.seen(saved.id),
      containsAll(['a', 'b', 'https://ihk.de/b']),
    );
    expect(
      container.read(savedSearchesProvider).value!.single.lastRunAt,
      isNotNull,
    );

    // A posting already seen through another site is not new.
    await runWith(_query, [
      _v('a'),
      _v('b'),
      _v('c'),
      _v('d', links: ['https://ihk.de/b']),
    ]);
    expect(fresh(), {'c', 'https://example.org/c'});

    // Later updates of the same results (refine, load more) keep the
    // markers and add vacancies new to this run.
    search().emit(_outcome([_v('a'), _v('b'), _v('c'), _v('e')]));
    await settle();
    expect(fresh(), containsAll(['c', 'e']));
    expect(fresh().where((k) => !k.startsWith('http')), {'c', 'e'});
    expect(await repo.seen(saved.id), containsAll(['a', 'b', 'c', 'e']));

    // The next run: all of them were shown.
    await runWith(_query, [_v('a'), _v('c'), _v('e')]);
    expect(fresh(), isEmpty);
  });

  test(
    'a matching query counts even with other sources and keyword case',
    () async {
      final saved = await container
          .read(savedSearchesProvider.notifier)
          .save(_query);
      await runWith(_query, [_v('a')]);
      await runWith(
        _query.copyWith(keyword: 'koch', sources: const {SourceKind.ba}),
        [_v('a'), _v('b')],
      );
      expect(fresh(), {'b', 'https://example.org/b'});
      expect(container.read(activeSavedSearchProvider)?.id, saved.id);
    },
  );

  test('saving while results are shown marks them seen', () async {
    await runWith(_query, [_v('a')]);
    expect(container.read(activeSavedSearchProvider), isNull);

    final saved = await container
        .read(savedSearchesProvider.notifier)
        .save(_query);
    await settle();
    expect(container.read(activeSavedSearchProvider)?.id, saved.id);
    expect(await repo.seen(saved.id), containsAll(['a']));
    expect(await repo.seen(saved.id), isNot(contains('b')));
    expect(fresh(), isEmpty);

    // Loaded later in the same session: seen, but not "new".
    search().emit(_outcome([_v('a'), _v('b')]));
    await settle();
    expect(fresh(), isEmpty);
    expect(await repo.seen(saved.id), containsAll(['a', 'b']));

    await runWith(_query, [_v('a'), _v('b'), _v('c')]);
    expect(fresh(), {'c', 'https://example.org/c'});
  });

  test('a search that is not saved writes nothing', () async {
    await container.read(savedSearchesProvider.notifier).save(_query);
    final other = _query.copyWith(radiusKm: 50);
    await runWith(other, [_v('a')]);
    await runWith(other, [_v('a'), _v('b')]);
    expect(fresh(), isEmpty);
    expect(container.read(activeSavedSearchProvider), isNull);
  });

  test('removing the active saved search clears the markers', () async {
    final saved = await container
        .read(savedSearchesProvider.notifier)
        .save(_query);
    await runWith(_query, [_v('a')]);
    await runWith(_query, [_v('a'), _v('b')]);
    expect(fresh(), {'b', 'https://example.org/b'});

    await container.read(savedSearchesProvider.notifier).remove(saved.id);
    expect(fresh(), isEmpty);
    expect(container.read(savedSearchesProvider).value, isEmpty);
    expect(container.read(activeSavedSearchProvider), isNull);
  });

  test('newVacancyCount counts the vacancies of a company that are new', () {
    final c = Company(
      id: 'x',
      name: 'X',
      vacancies: [
        _v('a'),
        _v('b', links: ['u']),
        _v('c'),
      ],
    );
    expect(newVacancyCount(c, {'a', 'u'}), 2);
    expect(newVacancyCount(c, const {}), 0);
  });
}
