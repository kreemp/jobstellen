import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/insights.dart';
import 'package:jobstellen/domain/models.dart';

Vacancy vac({
  String? description,
  bool payGiven = false,
  bool isTemp = false,
  bool isPrivateAgency = false,
  DateTime? publishedAt,
  double? distanceKm,
}) => Vacancy(
  refId: 'r',
  source: SourceKind.ba,
  type: VacancyType.ausbildung,
  title: 't',
  companyName: 'c',
  url: 'u',
  description: description,
  payGiven: payGiven,
  isTemp: isTemp,
  isPrivateAgency: isPrivateAgency,
  publishedAt: publishedAt,
  distanceKm: distanceKm,
);

Set<String> keys(List<Insight> l) => {for (final i in l) i.key};

void main() {
  final now = DateTime(2026, 12, 1);

  test('detects Übernahme and Tarif', () {
    final r = vacancyInsights(
      vac(
        description:
            'Wir bieten gute Übernahmechancen und Vergütung nach Tarifvertrag.',
        payGiven: true,
      ),
      radiusKm: 25,
      now: now,
    );
    expect(keys(r), containsAll(['uebernahme', 'tarif', 'pay_given']));
    expect(r.firstWhere((i) => i.key == 'tarif').positive, isTrue);
  });

  test('detects shifts as negative', () {
    final r = vacancyInsights(
      vac(description: 'Schichtdienst, auch am Wochenende', payGiven: true),
      radiusKm: 25,
      now: now,
    );
    final shifts = r.firstWhere((i) => i.key == 'shifts');
    expect(shifts.positive, isFalse);
  });

  test('no text rules when description null', () {
    final r = vacancyInsights(vac(), radiusKm: 25, now: now);
    expect(keys(r), {'no_pay'});
  });

  test('far when 20 km of 25', () {
    final r = vacancyInsights(
      vac(distanceKm: 20, payGiven: true),
      radiusKm: 25,
      now: now,
    );
    expect(keys(r), {'pay_given', 'far'});
    final near = vacancyInsights(
      vac(distanceKm: 18, payGiven: true),
      radiusKm: 25,
      now: now,
    );
    expect(keys(near), {'pay_given'});
  });

  test('stale when older than 60 days', () {
    final old = vacancyInsights(
      vac(payGiven: true, publishedAt: now.subtract(const Duration(days: 61))),
      radiusKm: 25,
      now: now,
    );
    expect(keys(old), contains('stale'));
    final fresh = vacancyInsights(
      vac(payGiven: true, publishedAt: now.subtract(const Duration(days: 59))),
      radiusKm: 25,
      now: now,
    );
    expect(keys(fresh), isNot(contains('stale')));
  });

  test('agency flags', () {
    final r = vacancyInsights(
      vac(payGiven: true, isTemp: true, isPrivateAgency: true),
      radiusKm: 25,
      now: now,
    );
    expect(keys(r), {'pay_given', 'temp_agency', 'private_agency'});
  });

  test('positives come before negatives', () {
    final r = vacancyInsights(
      vac(description: 'Schicht und Tarif', payGiven: true),
      radiusKm: 25,
      now: now,
    );
    expect(r.map((i) => i.positive).toList(), [true, true, false]);
  });

  group('text rules by key', () {
    const samples = <String, String>{
      'uebernahme': 'Übernahme nach der Ausbildung',
      'tarif': 'Bezahlung nach TVöD',
      'bonus_pay': '13. Monatsgehalt und Weihnachtsgeld',
      'vacation': '30 Tage Urlaub',
      'ticket': 'Deutschlandticket oder Jobticket',
      'training': 'Prüfungsvorbereitung und Seminare',
      'canteen': 'Kantine im Haus',
      'homeoffice': 'Home-Office möglich',
      'device': 'Ein Laptop wird gestellt',
      'pension': 'betriebliche Altersvorsorge',
      'fitness': 'Zuschuss zu Hansefit',
      'mentor': 'Du bekommst einen Mentor und Azubi-Events',
      'shifts': 'Arbeit in Nachtarbeit und am Wochenende',
    };
    samples.forEach((key, text) {
      test(key, () {
        final r = vacancyInsights(
          vac(description: text, payGiven: true),
          radiusKm: 25,
          now: now,
        );
        expect(keys(r), contains(key));
      });
    });

    test('does not trigger on unrelated text', () {
      final r = vacancyInsights(
        vac(description: 'Du magst Brot und Kuchen.', payGiven: true),
        radiusKm: 25,
        now: now,
      );
      expect(keys(r), {'pay_given'});
    });

    const negatives = <String, String>{
      'shifts': 'Unsere Geschichte; Ausbildung in der Beschichtungstechnik',
      'uebernahme': 'Übernahme von Verantwortung, Übernahme der Fahrtkosten, Fahrtkosten werden übernommen',
      'vacation': 'Kündigungsfrist 30 Tage, gegründet vor 30 Tagen',
      'tarif': 'Mobilfunktarif und Stromtarif, kein Tarifvertrag',
    };
    negatives.forEach((key, text) {
      test('$key does not match: $text', () {
        final r = vacancyInsights(
          vac(description: text, payGiven: true),
          radiusKm: 25,
          now: now,
        );
        expect(keys(r), isNot(contains(key)));
      });
    });

    test('vacation, shifts and tarif positives', () {
      for (final t in [
        '30 Tage Urlaub',
        '28 Urlaubstage',
        '30 Tage bezahlten Urlaub',
      ]) {
        expect(
          keys(
            vacancyInsights(
              vac(description: t, payGiven: true),
              radiusKm: 25,
              now: now,
            ),
          ),
          contains('vacation'),
          reason: t,
        );
      }
      for (final t in [
        'Schichtdienst',
        'im Schichtsystem',
        'Früh- und Spätdienst',
      ]) {
        expect(
          keys(
            vacancyInsights(
              vac(description: t, payGiven: true),
              radiusKm: 25,
              now: now,
            ),
          ),
          contains('shifts'),
          reason: t,
        );
      }
      expect(tarifPattern.hasMatch('übertarifliche Bezahlung'), isTrue);
      expect(uebernahmePattern.hasMatch('Wir übernehmen dich'), isFalse);
      expect(uebernahmePattern.hasMatch('Übernahme im Anschluss'), isTrue);
      expect(
        uebernahmePattern.hasMatch(
          'Du wirst in ein Angestelltenverhältnis übernommen',
        ),
        isTrue,
      );
      expect(
        uebernahmePattern.hasMatch('nach der Ausbildung übernommen'),
        isTrue,
      );
    });

    test('Teilzeit/Vollzeit is not a rule', () {
      expect(insightRules.any((r) => RegExp('zeit').hasMatch(r.key)), isFalse);
      expect(
        insightRules.any(
          (r) => RegExp('Teilzeit|Vollzeit').hasMatch(r.pattern.pattern),
        ),
        isFalse,
      );
    });
  });

  group('companyInsights', () {
    test('counts temp_agency 1 of 3', () {
      final c = Company(
        id: 'x',
        name: 'x',
        website: 'https://x.de',
        vacancies: [
          vac(payGiven: true, isTemp: true),
          vac(payGiven: true),
          vac(payGiven: true),
        ],
      );
      final r = companyInsights(c, radiusKm: 25, now: now);
      final temp = r.firstWhere((i) => i.key == 'temp_agency');
      expect(temp.count, 1);
      expect(temp.total, 3);
      expect(temp.positive, isFalse);
      final pay = r.firstWhere((i) => i.key == 'pay_given');
      expect(pay.count, 3);
      expect(r.indexOf(pay), lessThan(r.indexOf(temp)));
      expect(keys(r), isNot(contains('no_contact')));
    });

    test('no_contact when no contacts and no website', () {
      final c = Company(id: 'x', name: 'x', vacancies: [vac(payGiven: true)]);
      final r = companyInsights(c, radiusKm: 25, now: now);
      final nc = r.firstWhere((i) => i.key == 'no_contact');
      expect(nc.count, 1);
      expect(nc.total, 1);
      expect(nc.positive, isFalse);
    });

    test('contacts suppress no_contact', () {
      final c = Company(
        id: 'x',
        name: 'x',
        contacts: const [
          Contact(
            kind: ContactKind.email,
            value: 'a@b.de',
            source: ContactSource.osm,
          ),
        ],
      );
      expect(companyInsights(c, radiusKm: 25, now: now), isEmpty);
    });
  });
}
