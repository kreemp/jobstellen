import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/models.dart';

Company _company() => Company(
  id: 'c1',
  name: 'Bäckerei Muster',
  lat: 53.55,
  lon: 10.0,
  address: 'Hafenstr. 1, Hamburg',
  distanceKm: 3.2,
  website: 'https://muster.de',
  categoryKey: 'craft:bakery',
  vacancies: [
    Vacancy(
      refId: 'ba-1',
      source: SourceKind.ba,
      type: VacancyType.ausbildung,
      title: 'Bäcker/in',
      profession: 'Bäcker',
      companyName: 'Bäckerei Muster',
      companyKey: 'baeckerei muster',
      lat: 53.55,
      lon: 10.0,
      address: 'Hamburg',
      distanceKm: 3.2,
      publishedAt: DateTime.utc(2026, 11, 20, 8),
      startDate: DateTime.utc(2027, 9, 1),
      payGiven: true,
      url: 'https://example.com/1',
      description: 'text',
      detailsLoaded: true,
    ),
  ],
  contacts: const [
    Contact(
      kind: ContactKind.email,
      value: 'info@muster.de',
      label: 'Info',
      source: ContactSource.website,
    ),
    Contact(
      kind: ContactKind.phone,
      value: '+49 40 123',
      source: ContactSource.osm,
    ),
  ],
  sources: {SourceKind.ba, SourceKind.osm},
  info: const CompanyInfo(
    wikidataId: 'Q1',
    description: 'd',
    industry: 'food',
    employees: 12,
    website: 'https://muster.de',
    summary: 's',
  ),
  score: const ScoreResult(
    total: 72,
    parts: {ScoreComponent.hiring: 80, ScoreComponent.pay: 100},
    applicable: {ScoreComponent.hiring, ScoreComponent.pay},
    refined: true,
  ),
  insights: const [Insight(key: 'pay', positive: true, count: 3, total: 4)],
);

void main() {
  test('ScoreResult.stars', () {
    ScoreResult s(int t) => ScoreResult(
      total: t,
      parts: const {},
      applicable: const {},
      refined: false,
    );
    expect(s(0).stars, 0);
    expect(s(47).stars, 2.5);
    expect(s(90).stars, 4.5);
    expect(s(100).stars, 5);
  });

  test('Contact equality ignores spaces/case', () {
    const p1 = Contact(
      kind: ContactKind.phone,
      value: '+49 40 123',
      source: ContactSource.osm,
    );
    const p2 = Contact(
      kind: ContactKind.phone,
      value: '+4940123',
      source: ContactSource.website,
    );
    expect(p1, p2);
    expect(p1.hashCode, p2.hashCode);
    const e1 = Contact(
      kind: ContactKind.email,
      value: 'A@B.de',
      source: ContactSource.osm,
    );
    const e2 = Contact(
      kind: ContactKind.email,
      value: ' a@b.de ',
      source: ContactSource.osm,
    );
    expect(e1, e2);
    expect({e1, e2}.length, 1);
    const other = Contact(
      kind: ContactKind.website,
      value: 'a@b.de',
      source: ContactSource.osm,
    );
    expect(e1 == other, isFalse);
  });

  test('Company json roundtrip', () {
    final c = _company();
    final decoded = Company.fromJson(
      jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
    );
    expect(jsonEncode(decoded.toJson()), jsonEncode(c.toJson()));
    expect(decoded.hasVacancies, isTrue);
    expect(decoded.vacancies.single.publishedAt, DateTime.utc(2026, 11, 20, 8));
    expect(decoded.contacts, c.contacts);
    expect(decoded.sources, c.sources);
    expect(decoded.score!.parts[ScoreComponent.pay], 100);
    expect(decoded.score!.applicable, c.score!.applicable);
    expect(decoded.info!.employees, 12);
    expect(decoded.insights.single.total, 4);
  });

  test('Company without optional parts roundtrips; copyWith', () {
    const c = Company(id: 'x', name: 'X');
    expect(c.hasVacancies, isFalse);
    final d = Company.fromJson(c.toJson());
    expect(d.info, isNull);
    expect(d.score, isNull);
    expect(c.copyWith(name: 'Y').name, 'Y');
  });

  test('SearchQuery and OsmPlace json roundtrip', () {
    const q = SearchQuery(
      keyword: 'bäcker',
      professionId: 'p1',
      city: CityPoint(
        name: 'Hamburg',
        plz: '20095',
        state: 'HH',
        lat: 53.5,
        lon: 10.0,
      ),
      radiusKm: 25,
      types: kAllVacancyTypes,
      includeInitiative: true,
    );
    final r = SearchQuery.fromJson(q.toJson());
    expect(r.keyword, 'bäcker');
    expect(r.city.plz, '20095');
    expect(r.types, kAllVacancyTypes);
    expect(r.includeInitiative, isTrue);

    // Queries saved by 1.2 had one type value; "ausbildung" then included
    // dual study programmes.
    Map<String, dynamic> legacy(String types) => {
      ...q.toJson(),
      'types': types,
    };
    expect(SearchQuery.fromJson(legacy('both')).types, kAllVacancyTypes);
    expect(SearchQuery.fromJson(legacy('ausbildung')).types, {
      VacancyType.ausbildung,
      VacancyType.dualesStudium,
    });
    expect(SearchQuery.fromJson(legacy('praktikum')).types, {
      VacancyType.praktikum,
    });
    final only = q.copyWith(types: {VacancyType.praktikum});
    expect(only.filtersVacancies, isTrue);
    expect(q.filtersVacancies, isFalse);
    const p = OsmPlace(
      id: 'n1',
      name: 'N',
      lat: 1,
      lon: 2,
      categoryKey: 'craft:bakery',
    );
    expect(OsmPlace.fromJson(p.toJson()).categoryKey, 'craft:bakery');
  });

  Map<String, dynamic> oldVacancyJson() => {
    'refId': 'ba-1',
    'source': 'ba',
    'type': 'ausbildung',
    'title': 'Bäcker/in',
    'companyName': 'Muster',
    'url': 'https://x.de/1',
  };

  test('old Vacancy json without links parses', () {
    final v = Vacancy.fromJson(oldVacancyJson());
    expect(v.links, isEmpty);
    expect(v.source, SourceKind.ba);
  });

  test('VacancyLink roundtrip and Vacancy.links roundtrip', () {
    const l = VacancyLink(source: SourceKind.ihk, url: 'https://ihk.de/1');
    expect(VacancyLink.fromJson(l.toJson()), l);
    final v = Vacancy.fromJson(oldVacancyJson()).copyWith(links: [l]);
    final r = Vacancy.fromJson(
      jsonDecode(jsonEncode(v.toJson())) as Map<String, dynamic>,
    );
    expect(r.links, [l]);
  });

  test('unknown source names do not crash parsing', () {
    final v = Vacancy.fromJson({
      ...oldVacancyJson(),
      'source': 'futuresource',
      'links': [
        {'source': 'futuresource', 'url': 'https://f.de'},
        {'source': 'ihk', 'url': 'https://ihk.de/1'},
      ],
    });
    expect(v.source, SourceKind.careers);
    expect(v.links, [
      const VacancyLink(source: SourceKind.ihk, url: 'https://ihk.de/1'),
    ]);
    final c = Company.fromJson({
      'id': 'c',
      'name': 'C',
      'sources': ['osm', 'futuresource'],
      'vacancies': [oldVacancyJson()],
    });
    expect(c.sources, {SourceKind.osm});
  });

  test('SearchQuery json without sources → all; sources roundtrip', () {
    final j = {
      'keyword': null,
      'professionId': null,
      'city': {'name': 'Hamburg', 'lat': 53.5, 'lon': 10.0},
      'radiusKm': 25,
      'types': 'both',
      'includeInitiative': true,
    };
    expect(SearchQuery.fromJson(j).sources, SourceKind.values.toSet());
    expect(kAllSources, SourceKind.values.toSet());
    final q = SearchQuery.fromJson({
      ...j,
      'sources': ['ba', 'careers', 'futuresource'],
    });
    expect(q.sources, {SourceKind.ba, SourceKind.careers});
    expect(SearchQuery.fromJson(q.toJson()).sources, q.sources);
  });
}
