import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/search_service.dart';
import 'package:jobstellen/data/sources/arbeitnow_client.dart';
import 'package:jobstellen/data/sources/ausbildungde_client.dart';
import 'package:jobstellen/data/sources/ba_client.dart';
import 'package:jobstellen/data/sources/html_source.dart';
import 'package:jobstellen/data/sources/ihk_client.dart';
import 'package:jobstellen/data/sources/nominatim_client.dart';
import 'package:jobstellen/data/sources/overpass_client.dart';
import 'package:jobstellen/data/sources/website_scraper.dart';
import 'package:jobstellen/data/sources/wikidata_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/professions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _city = CityPoint(name: 'Hamburg', lat: 53.55, lon: 10.0);

Vacancy baVacancy(
  String ref,
  String company, {
  VacancyType type = VacancyType.ausbildung,
  double lat = 53.56,
  double lon = 10.01,
  String? profession,
  DateTime? publishedAt,
}) => Vacancy(
  refId: ref,
  source: SourceKind.ba,
  type: type,
  title: 'Ausbildung $ref',
  profession: profession,
  companyName: company,
  lat: lat,
  lon: lon,
  publishedAt: publishedAt,
  url: 'https://example.org/$ref',
);

Vacancy anVacancy(String ref, String company) => Vacancy(
  refId: 'an:$ref',
  source: SourceKind.arbeitnow,
  type: VacancyType.ausbildung,
  title: 'Ausbildung $ref',
  companyName: company,
  lat: 53.57,
  lon: 10.02,
  url: 'https://arbeitnow.example/$ref',
  description: 'Text',
  detailsLoaded: true,
);

class FakeBa implements BaClient {
  /// Items per type; served in pages of [pageSize].
  Map<VacancyType, List<Vacancy>> items = {};
  Object? searchError;
  final detailsFor = <String>[];
  final searchCalls = <(VacancyType, int)>[];
  int pageSize = 100;
  Set<String> failingDetails = {};
  Set<int> failingPages = {};
  BaDetails detailsResult = const BaDetails(
    description: 'Tarifvertrag und Übernahmegarantie, Vergütung 1.000 €.',
    payGiven: true,
  );

  /// Awaited by every details call when set.
  Completer<void>? detailsGate;

  /// Awaited before a search call when it returns a future.
  Future<void>? Function(String? was, int page)? beforeSearch;
  final searchLog = <(String?, int)>[];

  @override
  Future<BaPage> search({
    String? was,
    required CityPoint city,
    required int radiusKm,
    required VacancyType type,
    int page = 1,
    int size = 100,
  }) async {
    searchCalls.add((type, page));
    searchLog.add((was, page));
    final wait = beforeSearch?.call(was, page);
    if (wait != null) await wait;
    if (searchError != null) throw searchError!;
    if (failingPages.contains(page)) throw Exception('page $page failed');
    final all = items[type] ?? const [];
    final start = (page - 1) * pageSize;
    final slice = start >= all.length
        ? <Vacancy>[]
        : all.sublist(start, (start + pageSize).clamp(0, all.length));
    return BaPage(items: slice, total: all.length);
  }

  @override
  Future<BaDetails> details(String refnr) async {
    detailsFor.add(refnr);
    final gate = detailsGate;
    if (gate != null) await gate.future;
    if (failingDetails.contains(refnr)) throw Exception('details failed');
    return detailsResult;
  }
}

class FakeArbeitnow implements ArbeitnowClient {
  List<Vacancy> result = [];
  Object? error;

  @override
  Future<List<Vacancy>> fetch({
    String? keyword,
    required CityPoint center,
    required int radiusKm,
    required Set<VacancyType> types,
  }) async {
    if (error != null) throw error!;
    return result;
  }
}

class FakeIhk implements IhkClient {
  List<Vacancy> result = [];
  Object? error;
  int calls = 0;

  @override
  Future<List<Vacancy>> search({
    String? keyword,
    required CityPoint city,
    required int radiusKm,
  }) async {
    calls++;
    if (error != null) throw error!;
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAusbildungDe implements AusbildungDeClient {
  List<Vacancy> result = [];
  Object? error;
  int calls = 0;

  @override
  Future<List<Vacancy>> search({
    String? keyword,
    required CityPoint city,
    required int radiusKm,
    required Set<VacancyType> types,
  }) async {
    calls++;
    if (error != null) throw error!;
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Vacancy siteVacancy(
  String ref,
  SourceKind source,
  String company,
  String title, {
  VacancyType type = VacancyType.ausbildung,
}) => Vacancy(
  refId: ref,
  source: source,
  type: type,
  title: title,
  companyName: company,
  lat: 53.565,
  lon: 10.015,
  url: 'https://$ref.example/',
);

class FakeOverpass implements OverpassClient {
  List<OsmPlace> result = [];
  Object? error;

  /// When set, `places` waits for it instead of answering at once.
  Completer<List<OsmPlace>>? pending;
  List<OsmTagFilter>? lastFilters;
  CancelToken? lastToken;
  int calls = 0;

  @override
  Future<List<OsmPlace>> places({
    required CityPoint center,
    required int radiusKm,
    List<OsmTagFilter>? filters,
    CancelToken? cancelToken,
  }) async {
    calls++;
    lastFilters = filters;
    lastToken = cancelToken;
    if (error != null) throw error!;
    final p = pending;
    if (p != null) return p.future;
    return result;
  }
}

class FakeNominatim implements NominatimClient {
  List<OsmPlace> result = [];
  Object? error;
  final calls = <List<OsmTagFilter>>[];
  CancelToken? lastToken;

  /// When set, answers [result] (the partial places) only once the token
  /// is cancelled, like a phrase loop cut short by the budget.
  bool untilCancelled = false;

  @override
  Future<List<OsmPlace>> places({
    required CityPoint center,
    required int radiusKm,
    required List<OsmTagFilter> filters,
    bool Function()? cancelled,
    CancelToken? cancelToken,
  }) async {
    calls.add(filters);
    lastToken = cancelToken;
    if (error != null) throw error!;
    if (untilCancelled) await cancelToken!.whenCancel;
    return result;
  }
}

class FakeWikidata implements WikidataClient {
  CompanyInfo? result;
  Object? error;

  @override
  Future<CompanyInfo?> lookup(
    String companyName, {
    required String lang,
  }) async {
    if (error != null) throw error!;
    return result;
  }
}

class FakeScraper implements WebsiteScraper {
  List<Contact> result = [];
  final calls = <Uri>[];

  @override
  Future<List<Contact>> contacts(Uri website) async {
    calls.add(website);
    return result;
  }
}

ProfessionIndex professionIndex() => ProfessionIndex.fromJson([
  {
    'id': 'koch',
    'de': 'Koch/Köchin',
    'ru': 'Повар',
    'osm': [
      {
        'key': 'amenity',
        'values': ['restaurant'],
      },
    ],
  },
  {'id': 'kaufmann', 'de': 'Kaufmann/-frau für Büromanagement', 'ru': 'Офис'},
]);

SearchQuery query({
  String? professionId,
  bool includeInitiative = true,
  Set<VacancyType> types = kAllVacancyTypes,
}) => SearchQuery(
  keyword: 'Koch',
  professionId: professionId,
  city: _city,
  radiusKm: 25,
  types: types,
  includeInitiative: includeInitiative,
);

void main() {
  late CacheStore cache;
  late FakeBa ba;
  late FakeArbeitnow arbeitnow;
  late FakeOverpass overpass;
  late FakeNominatim nominatim;
  late FakeWikidata wikidata;
  late FakeScraper scraper;
  late ProfessionIndex professions;
  late SearchService service;
  late FakeIhk ihk;
  late FakeAusbildungDe adde;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    ihk = FakeIhk();
    adde = FakeAusbildungDe();
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    ba = FakeBa();
    arbeitnow = FakeArbeitnow();
    overpass = FakeOverpass();
    nominatim = FakeNominatim();
    wikidata = FakeWikidata();
    scraper = FakeScraper();
    professions = professionIndex();
    service = SearchService(
      ba: ba,
      arbeitnow: arbeitnow,
      overpass: overpass,
      nominatim: nominatim,
      wikidata: wikidata,
      scraper: scraper,
      professions: professions,
      cache: cache,
    );
  });
  tearDown(() async => cache.db.close());

  ProviderContainer makeContainer({SearchService? withService}) =>
      ProviderContainer.test(
        overrides: [
          if (withService != null)
            searchServiceProvider.overrideWith((ref) => withService),
          cacheStoreProvider.overrideWith((ref) => cache),
          baClientProvider.overrideWith((ref) => ba),
          sharedPreferencesProvider.overrideWithValue(prefs),
          ihkClientProvider.overrideWith((ref) => ihk),
          ausbildungDeClientProvider.overrideWith((ref) => adde),
          azubiClientProvider.overrideWith((ref) => null),
          azubiyoClientProvider.overrideWith((ref) => null),
          careersFeedProvider.overrideWith((ref) => null),
          arbeitnowClientProvider.overrideWith((ref) => arbeitnow),
          overpassClientProvider.overrideWith((ref) => overpass),
          nominatimClientProvider.overrideWith((ref) => nominatim),
          wikidataClientProvider.overrideWith((ref) => wikidata),
          websiteScraperProvider.overrideWith((ref) => scraper),
          professionIndexProvider.overrideWith((ref) => professions),
          contentLangProvider.overrideWithValue('ru'),
        ],
      );

  test('merges sources and splits initiative', () async {
    ba.items = {
      VacancyType.ausbildung: [
        baVacancy('1', 'Bäckerei Schmidt GmbH', profession: 'Bäcker/in'),
        baVacancy('2', 'Bäckerei Schmidt GmbH'),
      ],
      VacancyType.praktikum: [
        baVacancy('3', 'Hafen AG', type: VacancyType.praktikum),
      ],
    };
    arbeitnow.result = [
      anVacancy('x', 'Bäckerei Schmidt'),
      anVacancy('y', 'Neu'),
    ];
    overpass.result = const [
      OsmPlace(id: 'node/1', name: 'Tischlerei Holz', lat: 53.5, lon: 10.1),
    ];

    final out = await service.run(query());

    expect(out.withVacancies.map((c) => c.name).toSet(), {
      'Bäckerei Schmidt GmbH',
      'Hafen AG',
      'Neu',
    });
    final schmidt = out.withVacancies.firstWhere(
      (c) => c.name == 'Bäckerei Schmidt GmbH',
    );
    expect(schmidt.vacancies, hasLength(3));
    expect(schmidt.sources, {SourceKind.ba, SourceKind.arbeitnow});
    expect(out.withVacancies.every((c) => c.score != null), isTrue);
    expect(out.initiative.single.name, 'Tischlerei Holz');
    expect(out.initiative.single.score, isNotNull);
    expect(out.status, {
      SourceKind.ba: SourceStatus.ok,
      SourceKind.arbeitnow: SourceStatus.ok,
      // This service has no IHK / ausbildung.de client.
      SourceKind.ihk: SourceStatus.skipped,
      SourceKind.ausbildungde: SourceStatus.skipped,
      SourceKind.azubi: SourceStatus.skipped,
      SourceKind.azubiyo: SourceStatus.skipped,
      SourceKind.osm: SourceStatus.ok,
    });
    expect(out.totalBa, 3);
    expect(out.canLoadMore, isFalse);
    // No profession with OSM filters: default filters, block collapsed.
    expect(overpass.lastFilters, defaultCompanyFilters);
    expect(out.initiativeUnmatched, isTrue);
    // Learned names are remembered and persisted.
    expect(professions.learned, contains('Bäcker/in'));
    expect(await cache.getJson(learnedProfessionsKey), contains('Bäcker/in'));
  });

  test('prefetches details for top 20 only', () async {
    ba.items = {
      VacancyType.ausbildung: [
        for (var i = 0; i < 30; i++) baVacancy('r$i', 'Firma Nummer $i'),
      ],
    };

    final out = await service.run(query(includeInitiative: false));

    expect(out.withVacancies, hasLength(30));
    expect(ba.detailsFor, hasLength(20));
    expect(ba.detailsFor.toSet(), hasLength(20));
    final loaded = out.withVacancies.where(
      (c) => c.vacancies.single.detailsLoaded,
    );
    expect(loaded, hasLength(20));
    final first = loaded.first.vacancies.single;
    expect(first.payGiven, isTrue);
    expect(first.description, contains('Tarifvertrag'));
    // Details raise the score, so the prefetched companies rank first.
    expect(
      out.withVacancies.take(20).every((c) => c.vacancies.single.detailsLoaded),
      isTrue,
    );
    expect(out.status[SourceKind.osm], SourceStatus.skipped);
  });

  test('failed details call leaves vacancy as is', () async {
    ba.items = {
      VacancyType.ausbildung: [baVacancy('a', 'Alpha'), baVacancy('b', 'Beta')],
    };
    ba.failingDetails = {'a'};

    final out = await service.run(query(includeInitiative: false));

    final alpha = out.withVacancies.firstWhere((c) => c.name == 'Alpha');
    final beta = out.withVacancies.firstWhere((c) => c.name == 'Beta');
    expect(alpha.vacancies.single.detailsLoaded, isFalse);
    expect(alpha.score!.refined, isFalse);
    expect(beta.vacancies.single.detailsLoaded, isTrue);
    expect(beta.score!.refined, isTrue);
  });

  test('overpass failure keeps vacancies, status osm=failed', () async {
    ba.items = {
      VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
    };
    overpass.error = const OverpassUnavailable();

    final out = await service.run(query());

    expect(out.withVacancies.single.name, 'Alpha');
    expect(out.initiative, isEmpty);
    expect(out.status[SourceKind.osm], SourceStatus.failed);
    expect(out.status[SourceKind.ba], SourceStatus.ok);
  });

  test(
    'BA 403 on all versions + arbeitnow ok → results, status ba=failed',
    () async {
      ba.searchError = const BaUnavailable();
      arbeitnow.result = [anVacancy('x', 'Neu')];

      final out = await service.run(query(includeInitiative: false));

      expect(out.withVacancies.single.name, 'Neu');
      expect(out.status[SourceKind.ba], SourceStatus.failed);
      expect(out.status[SourceKind.arbeitnow], SourceStatus.ok);
      expect(out.canLoadMore, isFalse);
      expect(out.totalBa, 0);
    },
  );

  test('all sources fail → throws SearchFailed', () async {
    ba.searchError = const BaUnavailable();
    arbeitnow.error = Exception('down');
    overpass.error = const OverpassUnavailable();

    await expectLater(service.run(query()), throwsA(isA<SearchFailed>()));

    // OSM skipped counts the same as failed.
    await expectLater(
      service.run(query(includeInitiative: false)),
      throwsA(isA<SearchFailed>()),
    );
  });

  test('empty results → empty lists, no throw', () async {
    final out = await service.run(query());

    expect(out.withVacancies, isEmpty);
    expect(out.initiative, isEmpty);
    expect(out.canLoadMore, isFalse);
    expect(out.status.values.toSet(), {SourceStatus.ok, SourceStatus.skipped});
    expect(out.status[SourceKind.ba], SourceStatus.ok);
  });

  test('uses profession OSM filters when professionId has osm', () async {
    final out = await service.run(query(professionId: 'koch'));

    expect(overpass.lastFilters, hasLength(1));
    expect(overpass.lastFilters!.single.key, 'amenity');
    expect(overpass.lastFilters!.single.values, ['restaurant']);
    expect(out.initiativeUnmatched, isFalse);

    // A profession without OSM filters falls back to the defaults.
    final other = await service.run(query(professionId: 'kaufmann'));
    expect(overpass.lastFilters, defaultCompanyFilters);
    expect(other.initiativeUnmatched, isTrue);
  });

  test('pages 1..3 per type, loadMore fetches the next 3', () async {
    ba.pageSize = 10;
    ba.items = {
      VacancyType.ausbildung: [
        for (var i = 0; i < 45; i++) baVacancy('a$i', 'Firma A$i'),
      ],
      VacancyType.praktikum: [
        for (var i = 0; i < 5; i++)
          baVacancy('p$i', 'Firma P$i', type: VacancyType.praktikum),
      ],
    };

    final out = await service.run(query(includeInitiative: false));

    expect(out.withVacancies, hasLength(35));
    expect(out.totalBa, 50);
    expect(out.canLoadMore, isTrue);
    expect(ba.searchCalls.where((c) => c.$1 == VacancyType.praktikum), [
      (VacancyType.praktikum, 1),
    ]);

    ba.searchCalls.clear();
    final more = await service.loadMore();

    expect(ba.searchCalls, [
      (VacancyType.ausbildung, 4),
      (VacancyType.ausbildung, 5),
    ]);
    expect(more.withVacancies, hasLength(50));
    expect(more.canLoadMore, isFalse);
    // Details already loaded in run are not fetched again.
    expect(ba.detailsFor.toSet().length, ba.detailsFor.length);
  });

  test('sortCompanies by date puts undated last', () {
    Company c(String id, DateTime? d) => Company(
      id: id,
      name: id,
      vacancies: [baVacancy(id, id, publishedAt: d)],
    );
    final list = [
      c('undated', null),
      c('old', DateTime(2026, 1, 1)),
      c('new', DateTime(2026, 11, 1)),
    ];

    expect(sortCompanies(list, SortMode.date).map((x) => x.id), [
      'new',
      'old',
      'undated',
    ]);
  });

  test('sortCompanies by rating and distance', () {
    Company c(String id, int total, double? km) => Company(
      id: id,
      name: id,
      distanceKm: km,
      score: ScoreResult(
        total: total,
        parts: const {},
        applicable: const {},
        refined: true,
      ),
    );
    final list = [
      c('a', 50, 9),
      c('b', 70, 20),
      c('c', 50, 3),
      c('d', 10, null),
    ];

    expect(sortCompanies(list, SortMode.rating).map((x) => x.id), [
      'b',
      'c',
      'a',
      'd',
    ]);
    expect(sortCompanies(list, SortMode.distance).map((x) => x.id), [
      'c',
      'a',
      'b',
      'd',
    ]);
  });

  test(
    'refine adds wikidata info and website contacts and sets refined',
    () async {
      ba.items = {
        VacancyType.ausbildung: [
          for (var i = 0; i < 25; i++) baVacancy('r$i', 'Firma $i'),
        ],
      };
      final out = await service.run(query(includeInitiative: false));
      final company = out.withVacancies.last;
      expect(company.vacancies.single.detailsLoaded, isFalse);
      expect(company.score!.refined, isFalse);

      wikidata.result = const CompanyInfo(
        wikidataId: 'Q1',
        description: 'Unternehmen',
        website: 'https://firma.example',
      );
      const scraped = Contact(
        kind: ContactKind.email,
        value: 'ausbildung@firma.example',
        source: ContactSource.website,
      );
      scraper.result = [scraped, scraped];

      final refined = await service.refine(company, lang: 'de');

      expect(refined.info!.wikidataId, 'Q1');
      expect(refined.website, 'https://firma.example');
      expect(scraper.calls.single, Uri.parse('https://firma.example'));
      expect(refined.contacts.where((c) => c == scraped), hasLength(1));
      expect(refined.vacancies.single.detailsLoaded, isTrue);
      expect(refined.score!.refined, isTrue);
      expect(refined.score!.parts[ScoreComponent.known], 10);
      expect(refined.insights, isNotEmpty);
      final cached = await cache.getJson('company:${company.id}');
      expect(
        Company.fromJson(cached as Map<String, dynamic>).info!.wikidataId,
        'Q1',
      );
    },
  );

  test('refine tolerates a wikidata failure', () async {
    wikidata.error = Exception('network');
    const company = Company(id: 'osm:node/1', name: 'Tischlerei');

    final refined = await service.refine(company, lang: 'ru');

    expect(refined.info, isNull);
    expect(scraper.calls, isEmpty);
    expect(refined.score, isNotNull);
  });

  test('loadLearnedProfessions reads the persisted list', () async {
    expect(await loadLearnedProfessions(cache), isEmpty);
    await cache.putJson(learnedProfessionsKey, [
      'A',
      'B',
    ], const Duration(days: 1));
    expect(await loadLearnedProfessions(cache), ['A', 'B']);
  });
  test('providers wire up with overrides', () async {
    final container = makeContainer();
    final controller = container.read(searchControllerProvider.notifier);
    expect(await container.read(searchControllerProvider.future), isNull);

    ba.items = {
      VacancyType.ausbildung: [
        baVacancy('near', 'Nah', lat: 53.551, lon: 10.001),
        baVacancy('far', 'Fern', lat: 53.7, lon: 10.2),
      ],
    };
    ba.failingDetails = {'far'};
    await controller.search(query(includeInitiative: false));
    var out = container.read(searchControllerProvider).requireValue!;
    expect(out.sort, SortMode.rating);
    expect(out.withVacancies.map((c) => c.name), ['Nah', 'Fern']);

    controller.setSort(SortMode.distance);
    out = container.read(searchControllerProvider).requireValue!;
    expect(out.sort, SortMode.distance);
    expect(out.withVacancies.first.name, 'Nah');

    wikidata.result = const CompanyInfo(wikidataId: 'Q7');
    final id = out.withVacancies.first.id;
    final company = await container.read(companyProvider(id).future);
    expect(company!.info!.wikidataId, 'Q7');
    expect((await container.read(companyProvider('missing').future)), isNull);

    ba.searchError = const BaUnavailable();
    arbeitnow.error = Exception('down');
    ihk.error = Exception('down');
    adde.error = Exception('down');
    await controller.search(query(includeInitiative: false));
    expect(container.read(searchControllerProvider).error, isA<SearchFailed>());
  });
  test('loadMore rethrows a page failure when nothing new arrived', () async {
    ba.pageSize = 10;
    ba.items = {
      VacancyType.ausbildung: [
        for (var i = 0; i < 45; i++) baVacancy('a$i', 'Firma A$i'),
      ],
    };
    final out = await service.run(
      query(includeInitiative: false, types: {VacancyType.ausbildung}),
    );
    expect(out.withVacancies, hasLength(30));

    ba.failingPages = {4};
    await expectLater(service.loadMore(), throwsA(isA<Exception>()));

    // The pages stay retryable.
    ba.failingPages = {};
    final more = await service.loadMore();
    expect(more.withVacancies, hasLength(45));
    expect(more.canLoadMore, isFalse);
  });

  test('controller loadMore failure keeps results and rethrows', () async {
    final container = makeContainer();
    final controller = container.read(searchControllerProvider.notifier);
    ba.pageSize = 1;
    ba.items = {
      VacancyType.ausbildung: [
        for (var i = 0; i < 5; i++) baVacancy('a$i', 'Firma A$i'),
      ],
    };
    await controller.search(
      query(includeInitiative: false, types: {VacancyType.ausbildung}),
    );
    final before = container.read(searchControllerProvider).requireValue!;
    expect(before.canLoadMore, isTrue);

    ba.failingPages = {4};
    await expectLater(controller.loadMore(), throwsA(isA<Exception>()));
    final after = container.read(searchControllerProvider);
    expect(after.hasError, isFalse);
    expect(after.requireValue, same(before));
  });

  test(
    'refined company is re-sorted in the list and survives loadMore',
    () async {
      final container = makeContainer();
      final controller = container.read(searchControllerProvider.notifier);
      ba.pageSize = 1;
      ba.items = {
        VacancyType.ausbildung: [
          baVacancy('a', 'Alpha', lat: 53.551, lon: 10.001),
          baVacancy('b', 'Beta', lat: 53.56, lon: 10.01),
          baVacancy('c', 'Gamma', lat: 53.6, lon: 10.05),
          baVacancy('d', 'Delta', lat: 53.61, lon: 10.06),
        ],
      };
      await controller.search(
        query(includeInitiative: false, types: {VacancyType.ausbildung}),
      );
      var out = container.read(searchControllerProvider).requireValue!;
      expect(out.withVacancies.map((c) => c.name), ['Alpha', 'Beta', 'Gamma']);
      final gamma = out.withVacancies.last;

      wikidata.result = const CompanyInfo(
        wikidataId: 'Q9',
        website: 'https://gamma.example',
      );
      scraper.result = const [
        Contact(
          kind: ContactKind.email,
          value: 'jobs@gamma.example',
          source: ContactSource.website,
        ),
      ];
      final refined = await container.read(companyProvider(gamma.id).future);
      expect(refined!.score!.total, greaterThan(gamma.score!.total));

      out = container.read(searchControllerProvider).requireValue!;
      expect(out.withVacancies.first.id, gamma.id);
      expect(out.withVacancies.first.info!.wikidataId, 'Q9');

      await controller.loadMore();
      out = container.read(searchControllerProvider).requireValue!;
      expect(out.withVacancies, hasLength(4));
      final kept = out.withVacancies.first;
      expect(kept.id, gamma.id);
      expect(kept.info!.wikidataId, 'Q9');
      expect(kept.website, 'https://gamma.example');
      expect(kept.contacts.map((c) => c.value), contains('jobs@gamma.example'));
    },
  );

  test('companyProvider reflects a new search', () async {
    final container = makeContainer();
    final controller = container.read(searchControllerProvider.notifier);
    final sub = container.listen(companyProvider('ba:alpha'), (_, _) {});
    ba.items = {
      VacancyType.ausbildung: [baVacancy('a1', 'Alpha')],
    };
    await controller.search(
      query(includeInitiative: false, types: {VacancyType.ausbildung}),
    );
    final first = await container.read(companyProvider('ba:alpha').future);
    expect(first!.vacancies, hasLength(1));

    ba.items = {
      VacancyType.ausbildung: [
        baVacancy('a1', 'Alpha'),
        baVacancy('a2', 'Alpha'),
      ],
    };
    await controller.search(
      query(
        includeInitiative: false,
        types: {VacancyType.ausbildung},
      ).copyWith(radiusKm: 50),
    );
    final second = await container.read(companyProvider('ba:alpha').future);
    expect(second!.vacancies, hasLength(2));
    expect(sub.read().value!.vacancies, hasLength(2));
  });

  group('detail prefetch limits', () {
    test('at most the 5 newest vacancies of a big company', () async {
      final now = DateTime.now();
      ba.items = {
        VacancyType.ausbildung: [
          for (var i = 0; i < 30; i++)
            baVacancy(
              'g$i',
              'Grossfirma',
              publishedAt: now.subtract(Duration(days: 30 - i)),
            ),
        ],
      };

      final out = await service.run(query(includeInitiative: false));

      expect(out.withVacancies.single.vacancies, hasLength(30));
      expect(ba.detailsFor.toSet(), {'g25', 'g26', 'g27', 'g28', 'g29'});
      expect(ba.detailsFor, hasLength(5));
    });

    test('at most 60 detail requests in total', () async {
      ba.items = {
        VacancyType.ausbildung: [
          for (var c = 0; c < 25; c++)
            for (var i = 0; i < 6; i++) baVacancy('c$c-$i', 'Firma $c'),
        ],
      };

      await service.run(query(includeInitiative: false));

      expect(ba.detailsFor, hasLength(60));
      expect(ba.detailsFor.toSet(), hasLength(60));
    });

    test('refine loads at most 15 newest vacancies not loaded yet', () async {
      final now = DateTime.now();
      ba.items = {
        VacancyType.ausbildung: [
          for (var i = 0; i < 30; i++)
            baVacancy(
              'g$i',
              'Grossfirma',
              publishedAt: now.subtract(Duration(days: 30 - i)),
            ),
        ],
      };
      final out = await service.run(query(includeInitiative: false));
      ba.detailsFor.clear();

      final refined = await service.refine(
        out.withVacancies.single,
        lang: 'de',
      );

      expect(ba.detailsFor.toSet(), {for (var i = 10; i < 25; i++) 'g$i'});
      expect(ba.detailsFor, hasLength(15));
      expect(refined.vacancies.where((v) => v.detailsLoaded), hasLength(20));
    });
  });

  group('superseded searches', () {
    test('a new run stops the detail prefetch of the old one', () async {
      ba.items = {
        VacancyType.ausbildung: [
          for (var i = 0; i < 20; i++) baVacancy('old$i', 'Alt $i'),
        ],
      };
      final gate = ba.detailsGate = Completer<void>();
      final first = service.run(query(includeInitiative: false));
      // run() awaits every source before the prefetch starts.
      await pumpEventQueue(times: 200);
      final inFlight = ba.detailsFor.length;
      expect(inFlight, inInclusiveRange(1, 4));

      ba.items = {
        VacancyType.ausbildung: [baVacancy('new0', 'Neu')],
      };
      final second = service.run(query(includeInitiative: false));
      gate.complete();
      await Future.wait([first, second]);

      expect(
        ba.detailsFor.where((r) => r.startsWith('old')),
        hasLength(inFlight),
      );
      expect(ba.detailsFor, contains('new0'));
    });

    test('a new run stops the BA paging of the old one', () async {
      ba.pageSize = 10;
      ba.items = {
        VacancyType.ausbildung: [
          for (var i = 0; i < 45; i++) baVacancy('a$i', 'Firma A$i'),
        ],
      };
      final page2 = Completer<void>();
      ba.beforeSearch = (was, page) =>
          was == 'Koch' && page == 2 ? page2.future : null;
      final first = service.run(
        query(includeInitiative: false, types: {VacancyType.ausbildung}),
      );
      await pumpEventQueue();
      expect(ba.searchLog, [('Koch', 1), ('Koch', 2)]);

      final second = service.run(
        query(
          includeInitiative: false,
          types: {VacancyType.ausbildung},
        ).copyWith(keyword: 'Bäcker'),
      );
      page2.complete();
      await Future.wait([first, second]);

      expect(ba.searchLog.where((e) => e.$1 == 'Koch'), hasLength(2));
      expect(ba.searchLog.where((e) => e.$1 == 'Bäcker'), hasLength(3));
    });
  });

  group('progressive initiative', () {
    late SearchService quick;

    setUp(() {
      quick = SearchService(
        ba: ba,
        arbeitnow: arbeitnow,
        overpass: overpass,
        nominatim: nominatim,
        wikidata: wikidata,
        scraper: scraper,
        professions: professions,
        cache: cache,
        initialOsmWait: const Duration(milliseconds: 50),
      );
    });

    const tischlerei = OsmPlace(
      id: 'node/1',
      name: 'Tischlerei Holz',
      lat: 53.5,
      lon: 10.1,
    );

    test('a fast OSM is part of the first outcome', () async {
      overpass.result = const [tischlerei];

      final out = await quick.run(query());

      expect(out.initiativePending, isFalse);
      expect(out.initiative.single.name, 'Tischlerei Holz');
      expect(out.status[SourceKind.osm], SourceStatus.ok);
      expect(await quick.completeInitiative(), isNull);
    });

    test(
      'run returns before a slow OSM; completeInitiative delivers it',
      () async {
        ba.items = {
          VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
        };
        final osm = overpass.pending = Completer<List<OsmPlace>>();

        final out = await quick.run(query());

        expect(out.withVacancies.single.name, 'Alpha');
        expect(out.initiativePending, isTrue);
        expect(out.initiative, isEmpty);
        expect(out.status[SourceKind.osm], SourceStatus.pending);
        expect(out.status[SourceKind.ba], SourceStatus.ok);

        final later = quick.completeInitiative();
        osm.complete(const [tischlerei]);
        final done = await later;

        expect(done, isNotNull);
        expect(done!.initiativePending, isFalse);
        expect(done.status[SourceKind.osm], SourceStatus.ok);
        expect(done.initiative.single.name, 'Tischlerei Holz');
        expect(done.initiative.single.score, isNotNull);
        expect(done.withVacancies.single.name, 'Alpha');
      },
    );

    test('an OSM failure after the first outcome → osm failed', () async {
      final osm = overpass.pending = Completer<List<OsmPlace>>();
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
      };

      final out = await quick.run(query());
      expect(out.initiativePending, isTrue);

      final later = quick.completeInitiative();
      osm.completeError(const OverpassUnavailable());
      final done = await later;

      expect(done!.initiativePending, isFalse);
      expect(done.status[SourceKind.osm], SourceStatus.failed);
      expect(done.initiative, isEmpty);
      expect(done.withVacancies.single.name, 'Alpha');
    });

    test('OSM slower than the overall budget counts as failed', () async {
      final budgeted = SearchService(
        ba: ba,
        arbeitnow: arbeitnow,
        overpass: overpass,
        nominatim: nominatim,
        wikidata: wikidata,
        scraper: scraper,
        professions: professions,
        cache: cache,
        initialOsmWait: const Duration(milliseconds: 20),
        osmBudget: const Duration(milliseconds: 100),
      );
      overpass.pending = Completer<List<OsmPlace>>();
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
      };

      final out = await budgeted.run(query());
      expect(out.initiativePending, isTrue);
      final done = await budgeted.completeInitiative();

      expect(done!.initiativePending, isFalse);
      expect(done.status[SourceKind.osm], SourceStatus.failed);
    });

    test('a superseded session → completeInitiative returns null', () async {
      final osm = overpass.pending = Completer<List<OsmPlace>>();
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
      };
      final first = await quick.run(query());
      expect(first.initiativePending, isTrue);
      final stale = quick.completeInitiative();

      overpass.pending = null;
      overpass.result = const [tischlerei];
      final second = await quick.run(query(includeInitiative: false));
      osm.complete(const [tischlerei]);

      expect(await stale, isNull);
      expect(second.initiativePending, isFalse);
      expect(second.status[SourceKind.osm], SourceStatus.skipped);
    });

    test('loadMore while pending keeps the initiative coming', () async {
      ba.pageSize = 10;
      ba.items = {
        VacancyType.ausbildung: [
          for (var i = 0; i < 45; i++) baVacancy('a$i', 'Firma A$i'),
        ],
      };
      final osm = overpass.pending = Completer<List<OsmPlace>>();

      final out = await quick.run(query(types: {VacancyType.ausbildung}));
      expect(out.withVacancies, hasLength(30));
      expect(out.initiativePending, isTrue);
      final later = quick.completeInitiative();

      final more = await quick.loadMore();
      expect(more.withVacancies, hasLength(45));
      expect(more.initiativePending, isTrue);
      expect(more.initiative, isEmpty);

      osm.complete(const [tischlerei]);
      final done = await later;
      expect(done!.withVacancies, hasLength(45));
      expect(done.initiative.single.name, 'Tischlerei Holz');
      expect(done.initiativePending, isFalse);
    });

    test('completeInitiative waits for a loadMore in flight', () async {
      ba.pageSize = 10;
      ba.items = {
        VacancyType.ausbildung: [
          for (var i = 0; i < 45; i++) baVacancy('a$i', 'Firma A$i'),
        ],
      };
      final osm = overpass.pending = Completer<List<OsmPlace>>();
      final out = await quick.run(query(types: {VacancyType.ausbildung}));
      expect(out.initiativePending, isTrue);
      final later = quick.completeInitiative();

      final page4 = Completer<void>();
      ba.beforeSearch = (was, page) => page == 4 ? page4.future : null;
      final more = quick.loadMore();
      await pumpEventQueue();
      osm.complete(const [tischlerei]);
      await pumpEventQueue();
      page4.complete();

      expect((await more).withVacancies, hasLength(45));
      final done = await later;
      expect(done!.withVacancies, hasLength(45));
      expect(done.initiative.single.name, 'Tischlerei Holz');
    });

    test('BA and Arbeitnow down: run waits for a slow OSM', () async {
      ba.searchError = const BaUnavailable();
      arbeitnow.error = Exception('down');
      final osm = overpass.pending = Completer<List<OsmPlace>>();
      unawaited(
        Future<void>.delayed(
          const Duration(milliseconds: 150),
          () => osm.complete(const [tischlerei]),
        ),
      );

      final out = await quick.run(query());

      expect(out.initiativePending, isFalse);
      expect(out.initiative.single.name, 'Tischlerei Holz');
      expect(out.status[SourceKind.osm], SourceStatus.ok);
    });
  });

  group('controller: progressive initiative', () {
    const tischlerei = OsmPlace(
      id: 'node/1',
      name: 'Tischlerei Holz',
      lat: 53.5,
      lon: 10.1,
    );

    ProviderContainer progressiveContainer() {
      final quick = SearchService(
        ba: ba,
        arbeitnow: arbeitnow,
        overpass: overpass,
        nominatim: nominatim,
        wikidata: wikidata,
        scraper: scraper,
        professions: professions,
        cache: cache,
        initialOsmWait: const Duration(milliseconds: 20),
      );
      return makeContainer(withService: quick);
    }

    test('first state without initiative, then with it', () async {
      final container = progressiveContainer();
      final controller = container.read(searchControllerProvider.notifier);
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
      };
      final osm = overpass.pending = Completer<List<OsmPlace>>();

      final searching = controller.search(query());
      final first = (await container.read(searchControllerProvider.future))!;
      expect(first.initiativePending, isTrue);
      expect(first.initiative, isEmpty);
      expect(first.withVacancies.single.name, 'Alpha');

      controller.setSort(SortMode.distance);
      osm.complete(const [tischlerei]);
      await searching;

      final done = container.read(searchControllerProvider).requireValue!;
      expect(done.initiativePending, isFalse);
      expect(done.initiative.single.name, 'Tischlerei Holz');
      expect(done.status[SourceKind.osm], SourceStatus.ok);
      expect(done.sort, SortMode.distance);
    });

    test('a newer search drops the late initiative', () async {
      final container = progressiveContainer();
      final controller = container.read(searchControllerProvider.notifier);
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
      };
      final osm = overpass.pending = Completer<List<OsmPlace>>();
      final first = controller.search(query());
      await container.read(searchControllerProvider.future);

      overpass.pending = null;
      ba.items = {
        VacancyType.ausbildung: [baVacancy('2', 'Beta')],
      };
      await controller.search(query(includeInitiative: false));
      osm.complete(const [tischlerei]);
      await first;

      final out = container.read(searchControllerProvider).requireValue!;
      expect(out.withVacancies.single.name, 'Beta');
      expect(out.initiative, isEmpty);
      expect(out.status[SourceKind.osm], SourceStatus.skipped);
    });

    test('a late failure: pending off, osm failed, no error state', () async {
      final container = progressiveContainer();
      final controller = container.read(searchControllerProvider.notifier);
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
      };
      final osm = overpass.pending = Completer<List<OsmPlace>>();
      final searching = controller.search(query());
      await container.read(searchControllerProvider.future);

      osm.completeError(const OverpassUnavailable());
      await searching;

      final state = container.read(searchControllerProvider);
      expect(state.hasError, isFalse);
      expect(state.requireValue!.initiativePending, isFalse);
      expect(state.requireValue!.status[SourceKind.osm], SourceStatus.failed);
      expect(state.requireValue!.withVacancies.single.name, 'Alpha');
    });

    test('a refined company survives the late initiative', () async {
      final container = progressiveContainer();
      final controller = container.read(searchControllerProvider.notifier);
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
      };
      final osm = overpass.pending = Completer<List<OsmPlace>>();
      final searching = controller.search(query());
      final first = (await container.read(searchControllerProvider.future))!;

      wikidata.result = const CompanyInfo(wikidataId: 'Q3');
      final id = first.withVacancies.single.id;
      final refined = await container.read(companyProvider(id).future);
      expect(refined!.info!.wikidataId, 'Q3');

      osm.complete(const [tischlerei]);
      await searching;

      final done = container.read(searchControllerProvider).requireValue!;
      expect(done.initiative.single.name, 'Tischlerei Holz');
      expect(done.withVacancies.single.info!.wikidataId, 'Q3');
    });
  });

  group('Nominatim fallback', () {
    const resto = OsmPlace(
      id: 'node/5',
      name: 'Restaurant Elbe',
      lat: 53.56,
      lon: 10.02,
      categoryKey: 'amenity:restaurant',
    );

    test('Overpass unavailable + profession filters → Nominatim', () async {
      overpass.error = const OverpassUnavailable();
      nominatim.result = const [resto];

      final out = await service.run(query(professionId: 'koch'));

      expect(nominatim.calls.single.single.key, 'amenity');
      expect(nominatim.calls.single.single.values, ['restaurant']);
      expect(out.initiative.single.name, 'Restaurant Elbe');
      expect(out.status[SourceKind.osm], SourceStatus.ok);
      expect(out.initiativeUnmatched, isFalse);
    });

    test('Overpass too slow → Nominatim', () async {
      final quick = SearchService(
        ba: ba,
        arbeitnow: arbeitnow,
        overpass: overpass,
        nominatim: nominatim,
        wikidata: wikidata,
        scraper: scraper,
        professions: professions,
        cache: cache,
        overpassBudget: const Duration(milliseconds: 30),
      );
      overpass.pending = Completer<List<OsmPlace>>();
      nominatim.result = const [resto];

      final out = await quick.run(query(professionId: 'koch'));

      expect(nominatim.calls, hasLength(1));
      expect(out.initiative.single.name, 'Restaurant Elbe');
      // The timed-out Overpass request is aborted, freeing its slot.
      expect(overpass.lastToken!.isCancelled, isTrue);
      expect(nominatim.lastToken!.isCancelled, isFalse);
      overpass.pending!.complete(const []);
    });

    test('budget ends mid-Nominatim: abort, keep the partial places', () async {
      final quick = SearchService(
        ba: ba,
        arbeitnow: arbeitnow,
        overpass: overpass,
        nominatim: nominatim,
        wikidata: wikidata,
        scraper: scraper,
        professions: professions,
        cache: cache,
        initialOsmWait: const Duration(milliseconds: 10),
        overpassBudget: const Duration(milliseconds: 20),
        osmBudget: const Duration(milliseconds: 150),
      );
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
      };
      overpass.pending = Completer<List<OsmPlace>>();
      nominatim.untilCancelled = true;
      nominatim.result = const [resto];

      final out = await quick.run(query(professionId: 'koch'));
      expect(out.initiativePending, isTrue);
      final done = await quick.completeInitiative();

      expect(nominatim.lastToken!.isCancelled, isTrue);
      expect(done!.status[SourceKind.osm], SourceStatus.ok);
      expect(done.initiative.single.name, 'Restaurant Elbe');
      overpass.pending!.complete(const []);
    });

    test('a new search aborts the OSM requests of the old one', () async {
      final quick = SearchService(
        ba: ba,
        arbeitnow: arbeitnow,
        overpass: overpass,
        nominatim: nominatim,
        wikidata: wikidata,
        scraper: scraper,
        professions: professions,
        cache: cache,
        initialOsmWait: const Duration(milliseconds: 10),
      );
      final osm = overpass.pending = Completer<List<OsmPlace>>();
      final first = await quick.run(query(professionId: 'koch'));
      expect(first.initiativePending, isTrue);
      final oldToken = overpass.lastToken!;
      expect(oldToken.isCancelled, isFalse);

      overpass.pending = null;
      await quick.run(query(includeInitiative: false));

      expect(oldToken.isCancelled, isTrue);
      expect(nominatim.calls, isEmpty);
      osm.complete(const []);
    });

    test('default filters: Nominatim is not called', () async {
      overpass.error = const OverpassUnavailable();
      nominatim.result = const [resto];

      final out = await service.run(query());

      expect(nominatim.calls, isEmpty);
      expect(out.initiative, isEmpty);
      expect(out.status[SourceKind.osm], SourceStatus.failed);
    });

    test('Overpass ok: Nominatim is not called', () async {
      overpass.result = const [resto];

      await service.run(query(professionId: 'koch'));

      expect(nominatim.calls, isEmpty);
    });

    test('Nominatim failing too → osm failed, vacancies stay', () async {
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Alpha')],
      };
      overpass.error = const OverpassUnavailable();
      nominatim.error = const NominatimUnavailable();

      final out = await service.run(query(professionId: 'koch'));

      expect(nominatim.calls, hasLength(1));
      expect(out.status[SourceKind.osm], SourceStatus.failed);
      expect(out.withVacancies.single.name, 'Alpha');
    });
  });

  group('contacts from the vacancy text', () {
    const text =
        'Wir bilden aus. Ansprechpartnerin: Frau Anna Müller, '
        'bewerbung@firma.de';

    test('Arbeitnow description', () async {
      arbeitnow.result = [
        const Vacancy(
          refId: 'an:1',
          source: SourceKind.arbeitnow,
          type: VacancyType.ausbildung,
          title: 'Ausbildung',
          companyName: 'Firma',
          lat: 53.56,
          lon: 10.01,
          url: 'https://arbeitnow.example/1',
          description: text,
          detailsLoaded: true,
        ),
      ];

      final out = await service.run(query(includeInitiative: false));
      final c = out.withVacancies.single;

      expect(c.contacts.map((x) => (x.kind, x.value)), [
        (ContactKind.email, 'bewerbung@firma.de'),
        (ContactKind.person, 'Frau Anna Müller'),
      ]);
      expect(
        c.contacts.every((x) => x.source == ContactSource.vacancyText),
        isTrue,
      );
      expect(c.score!.parts[ScoreComponent.transparency], 9);
      expect(c.insights.map((i) => i.key), isNot(contains('no_contact')));
    });

    test('BA details come first, before OSM contacts', () async {
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Firma')],
      };
      ba.detailsResult = const BaDetails(description: text);
      overpass.result = const [
        OsmPlace(
          id: 'node/9',
          name: 'Firma',
          lat: 53.56,
          lon: 10.01,
          email: 'info@firma.de',
          phone: '040 1234567',
        ),
      ];

      final out = await service.run(query());
      final c = out.withVacancies.single;

      expect(c.contacts.first.source, ContactSource.vacancyText);
      expect(c.contacts.first.value, 'bewerbung@firma.de');
      expect(c.contacts.map((x) => x.value), contains('info@firma.de'));
    });
  });

  test('a refined company from the cache is used by a later search', () async {
    ba.items = {
      VacancyType.ausbildung: [
        for (var i = 0; i < 25; i++) baVacancy('r$i', 'Firma $i'),
      ],
    };
    final out = await service.run(query(includeInitiative: false));
    final last = out.withVacancies.last;
    wikidata.result = const CompanyInfo(
      wikidataId: 'Q5',
      website: 'https://firma.example',
    );
    scraper.result = const [
      Contact(
        kind: ContactKind.email,
        value: 'jobs@firma.example',
        source: ContactSource.website,
      ),
    ];
    final refined = await service.refine(last, lang: 'de');

    // A fresh service (e.g. after a restart) reads the cached copy.
    final later = SearchService(
      ba: ba,
      arbeitnow: arbeitnow,
      overpass: overpass,
      nominatim: nominatim,
      wikidata: wikidata,
      scraper: scraper,
      professions: professions,
      cache: cache,
    );
    final again = await later.run(query(includeInitiative: false));
    final c = again.withVacancies.firstWhere((x) => x.id == last.id);

    expect(c.info!.wikidataId, 'Q5');
    expect(c.website, 'https://firma.example');
    expect(c.contacts.map((x) => x.value), contains('jobs@firma.example'));
    expect(c.vacancies.single.detailsLoaded, isTrue);
    expect(c.score!.total, refined.score!.total);
    expect(again.withVacancies.first.id, last.id);
  });

  test('refine outside the search skips the "far" con', () async {
    final far = Company(
      id: 'ba:fern',
      name: 'Fern',
      vacancies: [
        baVacancy('f', 'Fern').copyWith(distanceKm: 90, detailsLoaded: true),
      ],
    );

    final inSearch = await service.refine(far, lang: 'de');
    final outside = await service.refine(far, lang: 'de', inSearch: false);

    expect(inSearch.insights.map((i) => i.key), contains('far'));
    expect(outside.insights.map((i) => i.key), isNot(contains('far')));
  });

  group('more sources', () {
    SearchService withSites({CareersFeed? careers}) => SearchService(
      ba: ba,
      arbeitnow: arbeitnow,
      ihk: ihk,
      ausbildungDe: adde,
      careers: careers,
      overpass: overpass,
      nominatim: nominatim,
      wikidata: wikidata,
      scraper: scraper,
      professions: professions,
      cache: cache,
    );

    test(
      'IHK and ausbildung.de copies of a BA posting become one vacancy',
      () async {
        ba.items = {
          VacancyType.ausbildung: [
            baVacancy(
              '1',
              'Hotel Atlantic GmbH',
            ).copyWith(title: 'Ausbildung zum Koch (m/w/d)'),
          ],
        };
        ihk.result = [
          siteVacancy(
            'ihk:9',
            SourceKind.ihk,
            'Hotel Atlantic',
            'Ausbildung zum Koch 2027 (m/w/d)',
          ),
        ];
        adde.result = [
          siteVacancy(
            'adde:7',
            SourceKind.ausbildungde,
            'Hotel Atlantic GmbH',
            'Ausbildung zum Koch (all genders)',
          ),
        ];
        final out = await withSites().run(query(includeInitiative: false));
        expect(out.withVacancies, hasLength(1));
        final c = out.withVacancies.single;
        expect(c.vacancies, hasLength(1));
        expect(c.vacancies.single.source, SourceKind.ba);
        expect(c.vacancies.single.links.map((l) => l.source).toSet(), {
          SourceKind.ba,
          SourceKind.ihk,
          SourceKind.ausbildungde,
        });
        expect(c.score!.parts[ScoreComponent.hiring], 6);
        expect(out.status[SourceKind.ihk], SourceStatus.ok);
        expect(out.status[SourceKind.ausbildungde], SourceStatus.ok);
      },
    );

    test('a disabled source makes no request and is skipped', () async {
      ihk.result = [
        siteVacancy('ihk:1', SourceKind.ihk, 'Firma', 'Ausbildung Koch'),
      ];
      final out = await withSites().run(
        query(includeInitiative: false)
            .copyWith(sources: {SourceKind.ba, SourceKind.arbeitnow}),
      );
      expect(ihk.calls, 0);
      expect(adde.calls, 0);
      expect(out.status[SourceKind.ihk], SourceStatus.skipped);
      expect(out.status[SourceKind.ausbildungde], SourceStatus.skipped);
    });

    test('no vacancy source in the query means all sources', () async {
      await withSites().run(
        query(includeInitiative: false).copyWith(sources: {SourceKind.osm}),
      );
      expect(ihk.calls, 1);
      expect(adde.calls, 1);
      expect(ba.searchCalls, isNotEmpty);
    });

    test('IHK ParseFailed marks only IHK as failed', () async {
      ihk.error = const ParseFailed('markup changed');
      adde.result = [
        siteVacancy('adde:1', SourceKind.ausbildungde, 'Firma', 'Ausbildung'),
      ];
      final out = await withSites().run(query(includeInitiative: false));
      expect(out.status[SourceKind.ihk], SourceStatus.failed);
      expect(out.status[SourceKind.ausbildungde], SourceStatus.ok);
      expect(out.withVacancies, isNotEmpty);
    });

    test('every vacancy source failing without OSM is SearchFailed', () async {
      ba.searchError = Exception('down');
      arbeitnow.error = Exception('down');
      ihk.error = Exception('down');
      adde.error = Exception('down');
      await expectLater(
        withSites().run(query(includeInitiative: false)),
        throwsA(isA<SearchFailed>()),
      );
    });

    test('IHK results follow the type filter', () async {
      ihk.result = [
        siteVacancy('ihk:1', SourceKind.ihk, 'A', 'Ausbildung Koch'),
        siteVacancy(
          'ihk:2',
          SourceKind.ihk,
          'B',
          'Praktikum Küche',
          type: VacancyType.praktikum,
        ),
      ];
      final out = await withSites().run(
        query(includeInitiative: false, types: {VacancyType.praktikum}),
      );
      final refs = [
        for (final c in out.withVacancies)
          for (final v in c.vacancies) v.refId,
      ];
      expect(refs, contains('ihk:2'));
      expect(refs, isNot(contains('ihk:1')));
    });

    test(
      'refine adds careers postings when enabled, not when disabled',
      () async {
        ba.items = {
          VacancyType.ausbildung: [baVacancy('1', 'Otto GmbH')],
        };
        var feedCalls = 0;
        final svc = withSites(
          careers: (c) async {
            feedCalls++;
            return [
              siteVacancy(
                'cr:personio:5',
                SourceKind.careers,
                c.name,
                'Ausbildung Fachinformatiker (m/w/d)',
              ),
            ];
          },
        );
        final out = await svc.run(query(includeInitiative: false));
        final company = out.withVacancies.single;
        final refined = await svc.refine(company, lang: 'de');
        expect(
          refined.vacancies.map((v) => v.refId),
          contains('cr:personio:5'),
        );
        expect(feedCalls, 1);

        final off = await svc.refine(
          company,
          lang: 'de',
          sources: {SourceKind.ba},
        );
        expect(
          off.vacancies.map((v) => v.refId),
          isNot(contains('cr:personio:5')),
        );
        expect(feedCalls, 1);
      },
    );

    test('notifier uses the enabled sources from the settings', () async {
      final container = makeContainer(withService: withSites());
      addTearDown(container.dispose);
      container
          .read(settingsProvider.notifier)
          .setSourceEnabled(SourceKind.ihk, false);
      container
          .read(settingsProvider.notifier)
          .setSourceEnabled(SourceKind.ausbildungde, false);
      await container
          .read(searchControllerProvider.notifier)
          .search(query(includeInitiative: false));
      expect(ihk.calls, 0);
      expect(adde.calls, 0);
    });
  });

  test('a slow IHK counts as failed after the site budget', () async {
    final slow = Completer<List<Vacancy>>();
    final svc = SearchService(
      ba: ba,
      arbeitnow: arbeitnow,
      ihk: _SlowIhk(slow.future),
      overpass: overpass,
      nominatim: nominatim,
      wikidata: wikidata,
      scraper: scraper,
      professions: professions,
      cache: cache,
      siteBudget: const Duration(milliseconds: 100),
    );
    ba.items = {
      VacancyType.ausbildung: [baVacancy('1', 'Otto GmbH')],
    };
    final watch = Stopwatch()..start();
    final out = await svc.run(query(includeInitiative: false));
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    expect(out.status[SourceKind.ihk], SourceStatus.failed);
    expect(out.withVacancies, hasLength(1));
  });

  test('IHK vacancies do not keep a refined company preliminary', () async {
    final svc = SearchService(
      ba: ba,
      arbeitnow: arbeitnow,
      ihk: ihk,
      overpass: overpass,
      nominatim: nominatim,
      wikidata: wikidata,
      scraper: scraper,
      professions: professions,
      cache: cache,
    );
    ihk.result = [
      siteVacancy('ihk:1', SourceKind.ihk, 'Hotel Atlantic', 'Ausbildung Koch'),
    ];
    final out = await svc.run(query(includeInitiative: false));
    final refined = await svc.refine(out.withVacancies.single, lang: 'de');
    expect(refined.score!.refined, isTrue);
  });

  test('switching company sites off drops their postings on refine', () async {
    ba.items = {
      VacancyType.ausbildung: [baVacancy('1', 'Otto GmbH')],
    };
    final svc = SearchService(
      ba: ba,
      arbeitnow: arbeitnow,
      careers: (c) async => [
        siteVacancy('cr:p:1', SourceKind.careers, c.name, 'Ausbildung IT'),
      ],
      overpass: overpass,
      nominatim: nominatim,
      wikidata: wikidata,
      scraper: scraper,
      professions: professions,
      cache: cache,
    );
    final out = await svc.run(query(includeInitiative: false));
    final withFeed = await svc.refine(out.withVacancies.single, lang: 'de');
    expect(withFeed.vacancies.map((v) => v.refId), contains('cr:p:1'));
    final off = await svc.refine(
      withFeed,
      lang: 'de',
      sources: {SourceKind.ba},
    );
    expect(off.vacancies.map((v) => v.refId), isNot(contains('cr:p:1')));
    final again = await svc.run(
      query(includeInitiative: false).copyWith(sources: {SourceKind.ba}),
    );
    expect(
      again.withVacancies.single.vacancies.map((v) => v.refId),
      isNot(contains('cr:p:1')),
    );
  });

  test(
    'a type-filtered company page keeps every vacancy in the cache',
    () async {
      ba.items = {
        VacancyType.ausbildung: [baVacancy('1', 'Otto GmbH')],
      };
      final svc = SearchService(
        ba: ba,
        arbeitnow: arbeitnow,
        careers: (c) async => [
          siteVacancy(
            'cr:p:1',
            SourceKind.careers,
            c.name,
            'Praktikum IT',
            type: VacancyType.praktikum,
          ),
        ],
        overpass: overpass,
        nominatim: nominatim,
        wikidata: wikidata,
        scraper: scraper,
        professions: professions,
        cache: cache,
      );
      final out = await svc.run(
        query(includeInitiative: false, types: {VacancyType.ausbildung}),
      );
      final c = out.withVacancies.single;
      final page = await svc.refine(c, lang: 'de');
      expect(page.vacancies.map((v) => v.type).toSet(), {
        VacancyType.ausbildung,
      });
      final cached = await svc.cachedCompany(c.id);
      expect(cached!.vacancies.map((v) => v.refId), contains('cr:p:1'));
    },
  );

  group('filters', () {
    test(
      'start year and certificate drop only vacancies known not to fit',
      () async {
        ba.items = {
          VacancyType.ausbildung: [
            baVacancy('a', 'Firma A').copyWith(startDate: DateTime(2027, 8)),
            baVacancy('b', 'Firma B').copyWith(startDate: DateTime(2026, 8)),
            baVacancy('c', 'Firma C'),
          ],
        };
        ba.detailsResult = const BaDetails(
          description: 'Text',
          requiredSchool: SchoolLevel.abitur,
        );
        final out = await service.run(
          query(includeInitiative: false)
              .copyWith(startYear: 2027, mySchool: SchoolLevel.realschule),
        );
        // B starts in 2026; A and C turn out to need Abitur (from details).
        expect(out.withVacancies, isEmpty);

        ba.detailsResult = const BaDetails(description: 'Text');
        final open = await service.run(
          query(includeInitiative: false)
              .copyWith(startYear: 2027, mySchool: SchoolLevel.realschule),
        );
        expect(open.withVacancies.map((c) => c.name).toSet(), {
          'Firma A',
          'Firma C',
        });
      },
    );

    test('no filters leave everything as before', () async {
      ba.items = {
        VacancyType.ausbildung: [
          baVacancy('a', 'Firma A').copyWith(startDate: DateTime(2026, 8)),
        ],
      };
      final out = await service.run(query(includeInitiative: false));
      expect(out.withVacancies, hasLength(1));
    });
  });

  test('replacing drops a company the filters emptied', () {
    final a = Company(id: 'a', name: 'A', vacancies: [baVacancy('1', 'A')]);
    final b = Company(id: 'b', name: 'B', vacancies: [baVacancy('2', 'B')]);
    final out = SearchOutcome(
      withVacancies: [a, b],
      initiative: const [],
      status: const {},
      canLoadMore: false,
      totalBa: 0,
      initiativeUnmatched: false,
    );
    final next = out.replacing(a.copyWith(vacancies: const []));
    expect(next.withVacancies.map((c) => c.id), ['b']);
  });
}

class _SlowIhk extends FakeIhk {
  _SlowIhk(this.wait);
  final Future<List<Vacancy>> wait;

  @override
  Future<List<Vacancy>> search({
    String? keyword,
    required CityPoint city,
    required int radiusKm,
  }) => wait;
}
