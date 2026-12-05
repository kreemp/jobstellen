import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _hamburg = CityPoint(name: 'Hamburg', plz: '20095', lat: 53.55, lon: 10);

SearchQuery query({
  String? keyword = 'Koch',
  String? professionId,
  CityPoint city = _hamburg,
  int radiusKm = 25,
  Set<VacancyType> types = kAllVacancyTypes,
  int? startYear,
  SchoolLevel? mySchool,
  Set<SourceKind> sources = kAllSources,
}) => SearchQuery(
  keyword: keyword,
  professionId: professionId,
  city: city,
  radiusKm: radiusKm,
  types: types,
  includeInitiative: true,
  sources: sources,
  startYear: startYear,
  mySchool: mySchool,
);

Vacancy vacancy(
  String refId, {
  List<VacancyLink> links = const [],
  String? url,
}) => Vacancy(
  refId: refId,
  source: SourceKind.ba,
  type: VacancyType.ausbildung,
  title: 'Koch',
  companyName: 'Otto',
  url: url ?? 'https://example.org/$refId',
  links: links,
);

void main() {
  sqfliteFfiInit();

  late Database db;
  late SavedSearchRepository repo;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    repo = SavedSearchRepository(db);
  });
  tearDown(() => db.close());

  group('sameSearch', () {
    test('equal on keyword, profession, city, radius, types, filters', () {
      expect(sameSearch(query(), query()), isTrue);
      // Keyword case and spacing do not matter; sources are not identity.
      expect(
        sameSearch(
          query(keyword: ' koch '),
          query(sources: const {SourceKind.ba}),
        ),
        isTrue,
      );
      // Coordinates of the same city may differ (GPS vs. suggestion).
      expect(
        sameSearch(
          query(),
          query(city: _hamburg.copyWith(lat: 53.56, lon: 10.01)),
        ),
        isTrue,
      );
    });

    test('differs on any identity field', () {
      final base = query();
      expect(sameSearch(base, query(keyword: 'Bäcker')), isFalse);
      expect(sameSearch(base, query(keyword: null)), isFalse);
      expect(sameSearch(base, query(professionId: 'koch')), isFalse);
      expect(
        sameSearch(base, query(city: _hamburg.copyWith(name: 'Köln'))),
        isFalse,
      );
      expect(
        sameSearch(base, query(city: _hamburg.copyWith(plz: '22041'))),
        isFalse,
      );
      expect(sameSearch(base, query(radiusKm: 50)), isFalse);
      expect(sameSearch(base, query(types: {VacancyType.praktikum})), isFalse);
      expect(sameSearch(base, query(startYear: 2027)), isFalse);
      expect(
        sameSearch(base, query(mySchool: SchoolLevel.realschule)),
        isFalse,
      );
    });
  });

  test('a single-site posting seen before stays seen after a merge', () {
    // Seen as an IHK-only ad, later merged under a BA copy whose links
    // carry the IHK url.
    final ihkOnly = vacancy('ihk:5', url: 'https://ihk.de/5');
    final merged = vacancy(
      'ba:123',
      url: 'https://ba.de/123',
      links: const [
        VacancyLink(source: SourceKind.ba, url: 'https://ba.de/123'),
        VacancyLink(source: SourceKind.ihk, url: 'https://ihk.de/5'),
      ],
    );
    expect(isNewVacancyFor(merged, vacancyKeys(ihkOnly)), isFalse);
  });

  test('vacancyKeys: refId plus every link url', () {
    final v = vacancy(
      'ba:1',
      links: const [
        VacancyLink(source: SourceKind.ihk, url: 'https://ihk.de/1'),
        VacancyLink(source: SourceKind.ausbildungde, url: 'https://a.de/1'),
      ],
    );
    expect(vacancyKeys(v), {
      'ba:1',
      'https://example.org/ba:1',
      'https://ihk.de/1',
      'https://a.de/1',
    });
  });

  test('isNewVacancyFor: new only when none of its keys was seen', () {
    final v = vacancy(
      'ba:1',
      links: const [
        VacancyLink(source: SourceKind.ihk, url: 'https://ihk.de/1'),
      ],
    );
    expect(isNewVacancyFor(v, {}), isTrue);
    expect(isNewVacancyFor(v, {'ba:2'}), isTrue);
    // Seen earlier through another site.
    expect(isNewVacancyFor(v, {'https://ihk.de/1'}), isFalse);
    expect(isNewVacancyFor(v, {'ba:1'}), isFalse);
  });

  test('save then all; saving the same search again keeps one', () async {
    final at = DateTime(2026, 12, 1, 10);
    final a = await repo.save(query(startYear: 2027), now: at);
    expect(a.query.startYear, 2027);
    expect(a.createdAt, at);
    expect(a.lastRunAt, isNull);

    final again = await repo.save(
      query(keyword: 'KOCH', startYear: 2027),
      now: at.add(const Duration(hours: 1)),
    );
    expect(again.id, a.id);

    final all = await repo.all();
    expect(all, hasLength(1));
    expect(all.single.id, a.id);
    expect(all.single.query.keyword, 'Koch');
    expect(all.single.query.city.plz, '20095');
  });

  test('all: newest first; at most 10, the oldest is dropped', () async {
    final start = DateTime(2026, 12, 1);
    for (var i = 0; i < 11; i++) {
      await repo.save(
        query(radiusKm: 5 + i * 5),
        now: start.add(Duration(minutes: i)),
      );
    }
    final all = await repo.all();
    expect(all, hasLength(maxSavedSearches));
    expect(all.first.query.radiusKm, 55);
    expect(all.last.query.radiusKm, 10);
    expect(all.any((s) => s.query.radiusKm == 5), isFalse);
  });

  test('remove deletes the search', () async {
    final a = await repo.save(query());
    final b = await repo.save(query(radiusKm: 50));
    await repo.remove(a.id);
    expect((await repo.all()).map((s) => s.id), [b.id]);
    expect(await repo.seen(a.id), isNull);
  });

  test('seen is null before the first run; markSeen adds keys and sets '
      'the last run', () async {
    final s = await repo.save(query());
    expect(await repo.seen(s.id), isNull);

    final run1 = DateTime(2026, 12, 2, 9);
    await repo.markSeen(s.id, {'ba:1', 'ba:2'}, now: run1);
    expect(await repo.seen(s.id), {'ba:1', 'ba:2'});
    expect((await repo.all()).single.lastRunAt, run1);

    // Keys are added, never forgotten: a posting that went away and came
    // back is not "new".
    await repo.markSeen(s.id, {'ba:3'}, now: run1.add(const Duration(days: 1)));
    expect(await repo.seen(s.id), {'ba:1', 'ba:2', 'ba:3'});

    // Empty set marks the search as run.
    final t = await repo.save(query(radiusKm: 50));
    await repo.markSeen(t.id, {});
    expect(await repo.seen(t.id), isEmpty);
  });

  test('markSeen on a removed search is a no-op', () async {
    await repo.markSeen('missing', {'ba:1'});
    expect(await repo.all(), isEmpty);
  });

  test('a row that no longer parses is skipped', () async {
    await repo.save(query());
    await db.insert('saved_searches', {
      'id': 'broken',
      'query_json': '{"nope": 1}',
      'seen_json': null,
      'created_at': 0,
      'last_run_at': null,
    });
    expect(await repo.all(), hasLength(1));
  });
}
