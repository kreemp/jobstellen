import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/contact_extractor.dart';
import 'package:jobstellen/domain/models.dart';

List<String> vals(List<Contact> l, ContactKind k) => [
  for (final c in l)
    if (c.kind == k) c.value,
];

void main() {
  const src = ContactSource.vacancyText;

  group('extractContactsFromText', () {
    test('extracts plain email lowercase', () {
      final r = extractContactsFromText('Mail an Info@Firma.DE bitte', src);
      expect(vals(r, ContactKind.email), ['info@firma.de']);
      expect(r.single.source, src);
    });

    test('extracts obfuscated email', () {
      final r = extractContactsFromText(
        'Bewerbung an bewerbung [at] firma [dot] de.',
        src,
      );
      expect(vals(r, ContactKind.email), ['bewerbung@firma.de']);
    });

    test('extracts (at) and at/dot variants', () {
      expect(
        vals(extractContactsFromText('hr(at)firma.de', src), ContactKind.email),
        ['hr@firma.de'],
      );
      expect(
        vals(
          extractContactsFromText('jobs at firma dot de', src),
          ContactKind.email,
        ),
        ['jobs@firma.de'],
      );
    });

    test('does not treat prose "at" as email', () {
      final r = extractContactsFromText('We look at the house and more', src);
      expect(r, isEmpty);
    });

    test('ignores image file names', () {
      final r = extractContactsFromText('logo@2x.png und a@b.jpg', src);
      expect(vals(r, ContactKind.email), isEmpty);
    });

    test("extracts phone '040 / 123 456-7'", () {
      final r = extractContactsFromText('Tel. 040 / 123 456-7 oder mail', src);
      expect(vals(r, ContactKind.phone), ['040 / 123 456-7']);
    });

    test('extracts +49 and 0049 phones', () {
      final r = extractContactsFromText(
        'Tel +49 (0) 40 1234567, Fax 0049 40 7654321',
        src,
      );
      expect(vals(r, ContactKind.phone), [
        '+49 (0) 40 1234567',
        '0049 40 7654321',
      ]);
    });

    test('rejects dates, PLZ and short numbers', () {
      final r = extractContactsFromText(
        'Stand 01.02.2024, 20457 Hamburg, Nr. 0815',
        src,
      );
      expect(vals(r, ContactKind.phone), isEmpty);
    });

    test('extracts person near Ansprechpartner', () {
      final r = extractContactsFromText(
        'Ansprechpartnerin: Frau Anna Müller',
        src,
      );
      final p = r.singleWhere((c) => c.kind == ContactKind.person);
      expect(p.value, 'Frau Anna Müller');
      expect(p.label, 'Ansprechpartner');
    });

    test('ignores person without keyword nearby', () {
      final r = extractContactsFromText(
        'Herr Meier hat die Bäckerei ${'x' * 200} gegründet.',
        src,
      );
      expect(vals(r, ContactKind.person), isEmpty);
    });

    test('ignores IBAN and Steuernummer', () {
      final r = extractContactsFromText(
        'IBAN: DE89 3704 0044 0532 0130 00 Steuernummer: 037/123/45678',
        src,
      );
      expect(vals(r, ContactKind.phone), isEmpty);
    });

    test('phone guard is word-bounded', () {
      for (final t in [
        'Max Mustermann, Telefon 040 1234567',
        'Industriestraße 5, Tel. 040 7654321',
      ]) {
        expect(
          vals(extractContactsFromText(t, src), ContactKind.phone),
          hasLength(1),
          reason: t,
        );
      }
    });

    test('keeps academic title in person', () {
      final r = extractContactsFromText(
        'Ansprechpartner: Frau Dr. Anna Meier, Telefon 040 123456',
        src,
      );
      expect(vals(r, ContactKind.person), ['Frau Dr. Anna Meier']);
      expect(vals(r, ContactKind.phone), ['040 123456']);
    });

    test('dedupes equal contacts', () {
      final r = extractContactsFromText('a@b.de und A@B.de', src);
      expect(r.length, 1);
    });
  });

  group('extractContactsFromHtml', () {
    test('html mailto and tel', () {
      final r = extractContactsFromHtml(
        '<p><a href="mailto:info%40firma.de?subject=Hi">Mail</a> '
        '<a href="tel:+49 40 123456">Tel</a></p>',
      );
      expect(vals(r, ContactKind.email), ['info@firma.de']);
      expect(vals(r, ContactKind.phone), ['+49 40 123456']);
      expect(r.every((c) => c.source == ContactSource.website), isTrue);
    });

    test('impressum fixture', () {
      final html = File('test/fixtures/impressum_sample.html')
          .readAsStringSync();
      final r = extractContactsFromHtml(html);
      expect(
        vals(r, ContactKind.email),
        unorderedEquals([
          'info@baeckerei-muster.de',
          'bewerbung@baeckerei-muster.de',
        ]),
      );
      final phones = r.where((c) => c.kind == ContactKind.phone).toList();
      expect(phones.map((c) => c.value), contains('040 / 123 456-7'));
      expect(phones.any((c) => c.normalizedValue == '+4915112345678'), isTrue);
      expect(vals(r, ContactKind.person), ['Herr Peter Schmidt']);
      for (final p in vals(r, ContactKind.phone)) {
        expect(p, isNot(contains('0044')));
        expect(p, isNot(contains('037/123')));
      }
      expect(
        vals(r, ContactKind.email),
        isNot(contains('tracker@example.org')),
      );
      expect(
        vals(r, ContactKind.email),
        isNot(contains('kontakt@versteckt.de')),
      );
    });
  });

  group('findContactPageLinks', () {
    test('returns impressum first and same-host only', () {
      final html = File('test/fixtures/homepage_sample.html')
          .readAsStringSync();
      final r = findContactPageLinks(
        html,
        Uri.parse('https://baeckerei-muster.de/'),
      );
      expect(r.map((u) => u.toString()).toList(), [
        'https://baeckerei-muster.de/impressum.html',
        'https://www.baeckerei-muster.de/kontakt',
        'https://baeckerei-muster.de/karriere/ausbildung',
      ]);
    });

    test('ignores mailto, tel, anchors and other hosts', () {
      final r = findContactPageLinks(
        '<a href="mailto:kontakt@x.de">Kontakt</a>'
        '<a href="tel:123">Kontakt</a><a href="#kontakt">Kontakt</a>'
        '<a href="https://other.de/impressum">Impressum</a>',
        Uri.parse('https://x.de/'),
      );
      expect(r, isEmpty);
    });

    test('matches by link text too', () {
      final r = findContactPageLinks(
        '<a href="/seite-3">Unser Impressum</a>',
        Uri.parse('https://x.de/a/'),
      );
      expect(r.single.toString(), 'https://x.de/seite-3');
    });
  });

  group('withVacancyTextContacts', () {
    const osm = Contact(
      kind: ContactKind.email,
      value: 'bewerbung@firma.de',
      source: ContactSource.osm,
    );
    const phone = Contact(
      kind: ContactKind.phone,
      value: '040 123456',
      source: ContactSource.osm,
    );

    test('vacancy text contacts come first, duplicates removed', () {
      final r = withVacancyTextContacts(
        [null, 'Ansprechpartnerin: Frau Anna Müller, Bewerbung@firma.de'],
        const [osm, phone],
      );
      expect(r.map((c) => (c.kind, c.value, c.source)), [
        (ContactKind.email, 'bewerbung@firma.de', ContactSource.vacancyText),
        (ContactKind.person, 'Frau Anna Müller', ContactSource.vacancyText),
        (ContactKind.phone, '040 123456', ContactSource.osm),
      ]);
    });

    test('returns the existing list when the texts have no contact', () {
      const existing = [osm];
      expect(
        withVacancyTextContacts(['Wir bilden aus.'], existing),
        same(existing),
      );
    });
  });
}
