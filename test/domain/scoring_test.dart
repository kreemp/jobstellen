import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/scoring.dart';

final _now = DateTime(2026, 12, 1);

const _contact = Contact(
  kind: ContactKind.phone,
  value: '+49 30 1234',
  source: ContactSource.osm,
);

Vacancy _vac({
  String id = 'v1',
  String? description,
  bool payGiven = false,
  DateTime? publishedAt,
  bool detailsLoaded = false,
}) => Vacancy(
  refId: id,
  source: SourceKind.ba,
  type: VacancyType.ausbildung,
  title: 'Azubi',
  companyName: 'Muster GmbH',
  url: 'https://example.com/$id',
  description: description,
  payGiven: payGiven,
  publishedAt: publishedAt,
  detailsLoaded: detailsLoaded,
);

const _info = CompanyInfo(wikidataId: 'Q1');

void main() {
  test('OSM company with website+phone, not known -> 47', () {
    const c = Company(
      id: 'c',
      name: 'Bäckerei',
      website: 'https://b.de',
      contacts: [_contact],
    );
    final s = scoreCompany(c, now: _now);
    expect(s.total, 47);
    expect(s.applicable, {ScoreComponent.transparency, ScoreComponent.known});
    expect(s.parts.keys.toSet(), s.applicable);
    expect(s.refined, isTrue);
  });

  test('same + known -> 80', () {
    const c = Company(
      id: 'c',
      name: 'Bäckerei',
      website: 'https://b.de',
      contacts: [_contact],
      info: _info,
    );
    expect(scoreCompany(c, now: _now).total, 80);
  });

  test('5 fresh paid vacancies with everything -> 100', () {
    final long = '${'x' * 601} Tarifvertrag, Übernahme nach der Ausbildung.';
    final c = Company(
      id: 'c',
      name: 'Big AG',
      website: 'https://big.de',
      contacts: const [_contact],
      info: _info,
      vacancies: [
        for (var i = 0; i < 5; i++)
          _vac(
            id: 'v$i',
            description: long,
            payGiven: true,
            publishedAt: _now.subtract(const Duration(days: 3)),
            detailsLoaded: true,
          ),
      ],
    );
    final s = scoreCompany(c, now: _now);
    expect(s.total, 100);
    expect(s.applicable, ScoreComponent.values.toSet());
    expect(s.refined, isTrue);
    expect(s.stars, 5);
  });

  test('1 vacancy, no details, 30 days old', () {
    final c = Company(
      id: 'c',
      name: 'X',
      vacancies: [_vac(publishedAt: _now.subtract(const Duration(days: 30)))],
    );
    final s = scoreCompany(c, now: _now);
    expect(s.parts[ScoreComponent.hiring], 5);
    expect(s.parts[ScoreComponent.pay], 0);
    expect(s.parts[ScoreComponent.freshness], 5);
    expect(s.refined, isFalse);
  });

  test('perspective only from description', () {
    Company withDesc(String? d) => Company(
      id: 'c',
      name: 'X',
      vacancies: [_vac(description: d)],
    );
    int p(String? d) =>
        scoreCompany(withDesc(d), now: _now).parts[ScoreComponent.perspective]!;
    expect(p(null), 0);
    expect(p('Wir bieten Verantwortung'), 0);
    expect(p('Gute Übernahmechancen'), 15);
    expect(p('Danach unbefristet bei uns'), 15);
  });

  test('pay: payGiven 12, +8 for euro amount or Tarif', () {
    int pay(Vacancy v) => scoreCompany(
      Company(id: 'c', name: 'X', vacancies: [v]),
      now: _now,
    ).parts[ScoreComponent.pay]!;
    expect(pay(_vac(payGiven: true)), 12);
    expect(pay(_vac(payGiven: true, description: 'ab 1.100 € monatlich')), 20);
    expect(pay(_vac(payGiven: true, description: 'Vergütung nach TVöD')), 20);
    expect(pay(_vac(description: 'kein Tarifvertrag')), 0);
  });

  test('freshness uses newest date, ignores undated', () {
    int f(List<Vacancy> vs) => scoreCompany(
      Company(id: 'c', name: 'X', vacancies: vs),
      now: _now,
    ).parts[ScoreComponent.freshness]!;
    expect(f([_vac()]), 0);
    expect(
      f([
        _vac(id: 'a', publishedAt: _now.subtract(const Duration(days: 60))),
        _vac(id: 'b', publishedAt: _now.subtract(const Duration(days: 10))),
        _vac(id: 'c'),
      ]),
      10,
    );
    expect(f([_vac(publishedAt: _now.subtract(const Duration(days: 46)))]), 0);
  });
}
