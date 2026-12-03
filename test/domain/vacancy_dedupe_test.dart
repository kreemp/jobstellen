import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/vacancy_dedupe.dart';

Vacancy v(
  String id,
  SourceKind source,
  String title, {
  VacancyType type = VacancyType.ausbildung,
  String? description,
  DateTime? start,
}) => Vacancy(
  refId: id,
  source: source,
  type: type,
  title: title,
  companyName: 'Otto',
  url: 'https://example.org/$id',
  payGiven: false,
  isTemp: false,
  isPrivateAgency: false,
  detailsLoaded: description != null,
  description: description,
  startDate: start,
);

void main() {
  test('normalizeVacancyTitle drops gender tags, years and punctuation', () {
    expect(
      normalizeVacancyTitle('Ausbildung zum Koch (m/w/d) 2027!'),
      'ausbildung zum koch',
    );
    expect(
      normalizeVacancyTitle('Ausbildung zum Koch (all genders)'),
      'ausbildung zum koch',
    );
    expect(normalizeVacancyTitle('Ausbildung: Koch – w/m/d'), contains('koch'));
  });

  test('merges BA + IHK + ausbildung.de copies, keeps BA, lists 3 links', () {
    final out = dedupeVacancies([
      v('adde:1', SourceKind.ausbildungde, 'Ausbildung zum Koch (m/w/d)'),
      v('ba-1', SourceKind.ba, 'Ausbildung zum Koch (w/m/d)'),
      v('ihk:1', SourceKind.ihk, 'Ausbildung zum Koch 2027 (m/w/d)'),
    ]);
    expect(out, hasLength(1));
    expect(out.single.source, SourceKind.ba);
    expect(out.single.refId, 'ba-1');
    expect(out.single.links.map((l) => l.source), [
      SourceKind.ba,
      SourceKind.ihk,
      SourceKind.ausbildungde,
    ]);
  });

  test('different titles or types are not merged', () {
    final out = dedupeVacancies([
      v('a', SourceKind.ba, 'Ausbildung zum Koch'),
      v('b', SourceKind.ihk, 'Ausbildung zur Hotelfachfrau'),
      v(
        'c',
        SourceKind.ihk,
        'Ausbildung zum Koch',
        type: VacancyType.praktikum,
      ),
    ]);
    expect(out.map((x) => x.refId), ['a', 'b', 'c']);
  });

  test(
    'a non-BA kept copy takes the description and start of another copy',
    () {
      final start = DateTime(2027, 8, 1);
      final out = dedupeVacancies([
        v('adde:1', SourceKind.ausbildungde, 'Koch (m/w/d)', start: start),
        v('cr:1', SourceKind.careers, 'Koch (m/w/d)', description: 'Text'),
        v('ihk:1', SourceKind.ihk, 'Koch (m/w/d)'),
      ]);
      expect(out.single.source, SourceKind.ihk);
      expect(out.single.description, 'Text');
      expect(out.single.detailsLoaded, isTrue);
      expect(out.single.startDate, start);
    },
  );

  test('two postings of one site with the same title stay apart', () {
    final out = dedupeVacancies([
      v('ba-1', SourceKind.ba, 'Auszubildende/r'),
      v('ba-2', SourceKind.ba, 'Auszubildende/r'),
      v('ihk:1', SourceKind.ihk, 'Auszubildende/r'),
      v('ihk:2', SourceKind.ihk, 'Auszubildende/r'),
    ]);
    expect(out.map((x) => x.refId), ['ba-1', 'ba-2']);
    expect(out[0].links.map((l) => l.source), [SourceKind.ba, SourceKind.ihk]);
    expect(out[1].links.map((l) => l.source), [SourceKind.ba, SourceKind.ihk]);
  });

  test('a BA copy keeps loading its own details', () {
    final out = dedupeVacancies([
      v('ba-1', SourceKind.ba, 'Koch'),
      v('cr:1', SourceKind.careers, 'Koch', description: 'Text'),
    ]);
    expect(out.single.source, SourceKind.ba);
    expect(out.single.detailsLoaded, isFalse);
    expect(out.single.description, isNull);
  });

  test('without duplicates the same list comes back', () {
    final list = [
      v('a', SourceKind.ba, 'Koch'),
      v('b', SourceKind.ba, 'Bäcker'),
    ];
    expect(identical(dedupeVacancies(list), list), isTrue);
  });

  test('a city in brackets is not a gender tag', () {
    expect(
      normalizeVacancyTitle('Ausbildung Koch (München)'),
      'ausbildung koch münchen',
    );
    expect(
      normalizeVacancyTitle('Ausbildung Koch (Düsseldorf) (m/w/d)'),
      'ausbildung koch düsseldorf',
    );
  });
}
