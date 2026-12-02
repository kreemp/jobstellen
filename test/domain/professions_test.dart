import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/professions.dart';

void main() {
  late List<dynamic> raw;
  late ProfessionIndex index;

  setUpAll(() {
    raw = jsonDecode(
      File('assets/data/professions.json').readAsStringSync(),
    ) as List<dynamic>;
  });
  setUp(() => index = ProfessionIndex.fromJson(raw));

  group('data', () {
    test('has >= 300 entries with non-empty de/ru and unique ids', () {
      expect(raw.length, greaterThanOrEqualTo(300));
      final ids = <String>{};
      for (final e in raw.cast<Map<String, dynamic>>()) {
        expect((e['de'] as String).trim(), isNotEmpty);
        expect((e['ru'] as String).trim(), isNotEmpty);
        expect(RegExp(r'^[a-z0-9-]+$').hasMatch(e['id'] as String), isTrue);
        expect(ids.add(e['id'] as String), isTrue, reason: e['id'] as String);
        expect((e['synonyms'] as List).length, lessThanOrEqualTo(5));
      }
    });

    test('has praktikum fields and >= 60 professions with osm filters', () {
      final profs = raw.cast<Map<String, dynamic>>();
      expect(
        profs.where((e) => e['praktikumField'] == true).length,
        greaterThanOrEqualTo(25),
      );
      expect(
        profs
            .where(
              (e) =>
                  e['praktikumField'] != true && (e['osm'] as List).isNotEmpty,
            )
            .length,
        greaterThanOrEqualTo(60),
      );
    });

    test('mandatory osm mappings', () {
      Map<String, List<String>> osm(String id) => {
        for (final f in index.byId(id)!.osm) f.key: f.values,
      };
      expect(osm('koch')['amenity'], ['restaurant', 'cafe']);
      expect(osm('koch')['tourism'], ['hotel']);
      expect(osm('baecker')['craft'], ['bakery']);
      expect(osm('baecker')['shop'], ['bakery']);
      expect(osm('medizinische-fachangestellte')['amenity'], [
        'doctors',
        'clinic',
      ]);
      expect(osm('zahnmedizinische-fachangestellte')['amenity'], ['dentist']);
      expect(osm('kfz-mechatroniker')['shop'], ['car_repair', 'car']);
      expect(osm('friseur')['shop'], ['hairdresser']);
      expect(osm('pharmazeutisch-technischer-assistent')['amenity'], [
        'pharmacy',
      ]);
      expect(osm('erzieher')['amenity'], ['kindergarten']);
      expect(osm('elektroniker')['craft'], ['electrician']);
      expect(osm('anlagenmechaniker-shk')['craft'], ['plumber', 'hvac']);
      expect(osm('kaufmann-einzelhandel')['shop'], [
        'supermarket',
        'clothes',
        'department_store',
      ]);
      expect(osm('hotelfachmann')['tourism'], ['hotel', 'guest_house']);
      expect(osm('fachinformatiker')['office'], ['it', 'company']);
      expect(osm('industriekaufmann')['office'], ['company']);
      expect(osm('steuerfachangestellter')['office'], ['tax_advisor']);
      expect(osm('rechtsanwaltsfachangestellter')['office'], ['lawyer']);
    });
  });

  group('suggest', () {
    test('ru query, ru UI: first is Koch with ru label', () {
      final s = index.suggest('пов');
      expect(s.first.queryValue, 'Koch/Köchin');
      expect(s.first.label, 'Повар');
      expect(s.first.secondary, 'Koch/Köchin');
      expect(s.first.professionId, 'koch');
      expect(s.first.recent, isFalse);
    });

    test('de UI: label is German, secondary Russian', () {
      final s = index.suggest('пов', uiLang: 'de');
      expect(s.first.queryValue, 'Koch/Köchin');
      expect(s.first.label, 'Koch/Köchin');
      expect(s.first.secondary, 'Повар');
    });

    test('koch finds Koch/Köchin', () {
      expect(
        index.suggest('koch').map((e) => e.queryValue),
        contains('Koch/Köchin'),
      );
    });

    test('umlaut transliteration: "koechin" and "baecker" match', () {
      expect(
        index.suggest('koechin').map((e) => e.queryValue),
        contains('Koch/Köchin'),
      );
      expect(index.suggest('baecker').first.queryValue, 'Bäcker/in');
    });

    test('russian prefixes find Fachinformatiker', () {
      expect(
        index.suggest('фахинф').map((e) => e.queryValue),
        contains('Fachinformatiker/in'),
      );
      expect(
        index.suggest('програм').map((e) => e.queryValue),
        contains('Fachinformatiker/in - Anwendungsentwicklung'),
      );
    });

    test('typo "bakcer" finds Bäcker/in', () {
      expect(
        index.suggest('bakcer').map((e) => e.queryValue),
        contains('Bäcker/in'),
      );
    });

    test('1 char query returns only matching recents', () {
      final s = index.suggest('k', recent: ['Koch', 'Bäcker']);
      expect(s.length, 1);
      expect(s.first.queryValue, 'Koch');
      expect(s.first.label, 'Koch');
      expect(s.first.recent, isTrue);
    });

    test('recents come first, then profession matches, no duplicates', () {
      final s = index.suggest('koch', recent: ['Koch/Köchin', 'Kochhelfer']);
      expect(s.first.recent, isTrue);
      expect(s.first.queryValue, 'Koch/Köchin');
      expect(s[1].queryValue, 'Kochhelfer');
      expect(s.where((e) => e.queryValue == 'Koch/Köchin').length, 1);
    });

    test('learned names are suggested with label = queryValue', () {
      index.learn(['Fachkraft Küche']);
      // Many dictionary names start with "Fachkraft" and outrank learned
      // ones, so look past the default limit; a more specific query surfaces it.
      expect(index.suggest('fachkraft kü').first.queryValue, 'Fachkraft Küche');
      final s = index.suggest('fachkr', limit: 200);
      final hit = s.firstWhere((e) => e.queryValue == 'Fachkraft Küche');
      expect(hit.label, 'Fachkraft Küche');
      expect(hit.secondary, isNull);
      expect(hit.professionId, isNull);
    });

    test('many learned names do not crowd out Koch/Köchin', () {
      index.learn([for (var i = 1; i <= 10; i++) 'Kochhelfer $i']);
      final s = index.suggest('koch');
      expect(s.length, 8);
      expect(s.map((e) => e.queryValue), contains('Koch/Köchin'));
      expect(s.first.queryValue, 'Koch/Köchin');
    });

    test('learned: most recent first among equal rank', () {
      index.learn(['Zzalt eins', 'Zzalt zwei']);
      expect(index.suggest('zzalt').map((e) => e.queryValue), [
        'Zzalt zwei',
        'Zzalt eins',
      ]);
    });

    test('learn ignores known professions and duplicates', () {
      index.learn(['Koch/Köchin', 'koch/köchin', 'Neuer Beruf', 'neuer beruf']);
      expect(index.learned, ['Neuer Beruf']);
      expect(() => index.learned.add('x'), throwsUnsupportedError);
    });

    test('initialLearned is used', () {
      final i = ProfessionIndex.fromJson(raw, initialLearned: ['Wunschberuf']);
      expect(i.learned, ['Wunschberuf']);
      expect(i.suggest('wunsch').first.queryValue, 'Wunschberuf');
    });

    test('limit defaults to 8 and is configurable', () {
      expect(index.suggest('fach').length, 8);
      expect(index.suggest('fach', limit: 3).length, 3);
    });

    test('byId', () {
      expect(index.byId('koch')!.de, 'Koch/Köchin');
      expect(index.byId('nope'), isNull);
    });

    test('no match returns empty', () {
      expect(index.suggest('qqqqzzzz'), isEmpty);
    });
  });
}
