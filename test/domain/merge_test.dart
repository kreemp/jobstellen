import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/merge.dart';
import 'package:jobstellen/domain/models.dart';

const center = CityPoint(name: 'Hamburg', lat: 53.55, lon: 10.0);

Vacancy vac(
  String ref,
  String company, {
  SourceKind source = SourceKind.ba,
  String? key,
  double? lat = 53.55,
  double? lon = 10.0,
}) => Vacancy(
  refId: ref,
  source: source,
  type: VacancyType.ausbildung,
  title: 'Ausbildung $ref',
  companyName: company,
  companyKey: key,
  lat: lat,
  lon: lon,
  url: 'https://example.org/$ref',
);

OsmPlace place(
  String id,
  String name, {
  double lat = 53.55,
  double lon = 10.0,
  String? website,
}) => OsmPlace(
  id: id,
  name: name,
  lat: lat,
  lon: lon,
  website: website,
  phone: '+49 40 123',
  categoryKey: 'craft:bakery',
);

void main() {
  test('normalize strips legal forms', () {
    expect(
      normalizeCompanyName('Otto GmbH & Co. KG'),
      normalizeCompanyName('OTTO'),
    );
    expect(normalizeCompanyName('Otto GmbH & Co. KG'), 'otto');
    expect(
      normalizeCompanyName('Müller Bäckerei UG (haftungsbeschränkt)'),
      'mueller baeckerei',
    );
    expect(normalizeCompanyName('Groß e.V.'), 'gross');
  });

  test('groups vacancies by companyKey', () {
    final r = mergeCompanies(
      vacancies: [
        vac('1', 'Alpha GmbH', key: 'k1'),
        vac('2', 'Alpha Gesellschaft', key: 'k1'),
        vac('3', 'Beta AG', key: 'k2'),
      ],
      places: [],
      center: center,
    );
    expect(r.withVacancies.length, 2);
    final a = r.withVacancies.firstWhere((c) => c.id == 'ba:k1');
    expect(a.vacancies.length, 2);
    expect(a.distanceKm, closeTo(0, 0.01));
    expect(r.initiative, isEmpty);
  });

  test('empty company names are not merged', () {
    final r = mergeCompanies(
      vacancies: [vac('1', ' '), vac('2', '')],
      places: [],
      center: center,
    );
    expect(r.withVacancies.map((c) => c.id).toSet(), {'ba:ref:1', 'ba:ref:2'});
    expect(r.withVacancies.first.name, 'Unbekannter Arbeitgeber');
  });

  test('merges OSM place within 500m and similar name', () {
    final r = mergeCompanies(
      vacancies: [vac('1', 'Bäckerei Schmidt GmbH')],
      places: [
        place(
          'node/1',
          'Bäckerei Schmidt',
          lat: 53.552,
          website: 'https://schmidt.de',
        ),
      ],
      center: center,
    );
    expect(r.initiative, isEmpty);
    final c = r.withVacancies.single;
    expect(c.website, 'https://schmidt.de');
    expect(c.sources, containsAll({SourceKind.ba, SourceKind.osm}));
    expect(c.categoryKey, 'craft:bakery');
    expect(c.contacts.where((x) => x.source == ContactSource.osm).length, 2);
  });

  test('keeps OSM place 2 km away as initiative', () {
    final r = mergeCompanies(
      vacancies: [vac('1', 'Bäckerei Schmidt GmbH')],
      places: [place('node/1', 'Bäckerei Schmidt', lat: 53.568)],
      center: center,
    );
    expect(r.withVacancies.single.sources, {SourceKind.ba});
    expect(r.initiative.single.id, 'osm:node/1');
    expect(r.initiative.single.vacancies, isEmpty);
    expect(r.initiative.single.sources, {SourceKind.osm});
  });

  test('merges BA and Arbeitnow same company', () {
    final r = mergeCompanies(
      vacancies: [
        vac('1', 'Otto GmbH & Co. KG', key: 'K'),
        vac('2', 'OTTO', source: SourceKind.arbeitnow),
        vac('3', 'Gamma', source: SourceKind.arbeitnow),
      ],
      places: [],
      center: center,
    );
    expect(r.withVacancies.length, 2);
    final o = r.withVacancies.firstWhere((c) => c.id == 'ba:K');
    expect(o.vacancies.length, 2);
    expect(o.sources, {SourceKind.ba, SourceKind.arbeitnow});
    expect(r.withVacancies.any((c) => c.id == 'an:gamma'), isTrue);
  });

  test('does not merge short names by containment', () {
    final r = mergeCompanies(
      vacancies: [vac('1', 'abc')],
      places: [place('node/1', 'abc logistik')],
      center: center,
    );
    expect(r.withVacancies.single.sources, {SourceKind.ba});
    expect(r.initiative.single.id, 'osm:node/1');
  });

  test('company without coordinates never matches OSM', () {
    final r = mergeCompanies(
      vacancies: [vac('1', 'Bäckerei Schmidt', lat: null, lon: null)],
      places: [place('node/1', 'Bäckerei Schmidt')],
      center: center,
    );
    expect(r.withVacancies.single.distanceKm, isNull);
    expect(r.initiative.length, 1);
  });
}
