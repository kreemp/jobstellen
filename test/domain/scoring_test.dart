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
  test('OSM company with website+phone, not known -> 51', () {
    const c = Company(
      id: 'c',
      name: 'Bäckerei',
      website: 'https://b.de',
      contacts: [_contact],
    );
    final s = scoreCompany(c, now: _now);
    expect(s.total, 51);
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

  test('5 fresh vacancies with everything -> 100', () {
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
    expect(
      s.applicable,
      ScoreComponent.values.toSet()..remove(ScoreComponent.pay),
    );
    expect(s.parts.keys.toSet(), s.applicable);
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
    expect(s.parts[ScoreComponent.hiring], 6);
    expect(s.parts.containsKey(ScoreComponent.pay), isFalse);
    expect(s.parts[ScoreComponent.freshness], 8);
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
    expect(p('Gute Übernahmechancen'), 20);
    expect(p('Danach unbefristet bei uns'), 20);
  });

  test('payGiven and pay wording have no effect on the score', () {
    int total(Vacancy v) => scoreCompany(
      Company(id: 'c', name: 'X', vacancies: [v]),
      now: _now,
    ).total;
    final base = total(_vac(description: 'ab 1.100 € monatlich'));
    expect(
      total(_vac(payGiven: true, description: 'ab 1.100 € monatlich')),
      base,
    );
    expect(total(_vac(payGiven: true)), total(_vac()));
  });

  test('company with only non-BA vacancies without details is refined', () {
    const v = Vacancy(
      refId: 'o1',
      source: SourceKind.careers,
      type: VacancyType.ausbildung,
      title: 'Azubi',
      companyName: 'X',
      url: 'https://example.com/o1',
    );
    expect(v.source, isNot(SourceKind.ba));
    final c = Company(id: 'c', name: 'X', vacancies: const [v]);
    expect(scoreCompany(c, now: _now).refined, isTrue);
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
      15,
    );
    expect(f([_vac(publishedAt: _now.subtract(const Duration(days: 46)))]), 0);
  });
}
