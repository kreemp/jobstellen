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
      types: TypeFilter.both,
      includeInitiative: true,
    );
    final r = SearchQuery.fromJson(q.toJson());
    expect(r.keyword, 'bäcker');
    expect(r.city.plz, '20095');
    expect(r.types, TypeFilter.both);
    expect(r.includeInitiative, isTrue);
    const p = OsmPlace(
      id: 'n1',
      name: 'N',
      lat: 1,
      lon: 2,
      categoryKey: 'craft:bakery',
    );
    expect(OsmPlace.fromJson(p.toJson()).categoryKey, 'craft:bakery');
  });
}
