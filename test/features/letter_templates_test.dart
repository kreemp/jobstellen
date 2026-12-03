import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/letter/letter_templates.dart';

const sender = SenderProfile(
  name: 'Lena Schulz',
  street: 'Mönckebergstraße 7',
  plzCity: '20095 Hamburg',
  phone: '0151 1234567',
  email: 'lena@example.org',
);

const company = Company(
  id: 'ba:otto',
  name: 'Otto Group',
  address: 'Werner-Otto-Straße 1-7, 22179 Hamburg',
);

final vacancy = Vacancy(
  refId: '1',
  source: SourceKind.ba,
  type: VacancyType.ausbildung,
  title: 'Ausbildung zum Kaufmann im E-Commerce (m/w/d) 2027',
  profession: 'Kaufmann/-frau - E-Commerce',
  companyName: 'Otto Group',
  startDate: DateTime(2027, 8, 1),
  url: 'https://example.org/1',
);

final today = DateTime(2026, 12, 3);

void main() {
  group('salutation', () {
    test('woman', () {
      expect(letterSalutation('Frau Anna Müller'), 'Sehr geehrte Frau Müller,');
    });

    test('man with title', () {
      expect(
        letterSalutation('Herr Dr. Max Schmidt'),
        'Sehr geehrter Herr Dr. Schmidt,',
      );
      expect(
        letterSalutation('Herr Prof Klein'),
        'Sehr geehrter Herr Prof. Klein,',
      );
    });

    test('no or unusable person: Damen und Herren', () {
      for (final p in [
        null,
        '',
        'Anna Müller',
        'Frau',
        'Frau Dr.',
        'Team HR',
      ]) {
        expect(
          letterSalutation(p),
          'Sehr geehrte Damen und Herren,',
          reason: p,
        );
      }
    });
  });

  group('profession', () {
    test('vacancy profession first', () {
      expect(letterProfession(vacancy), 'Kaufmann/-frau - E-Commerce');
    });

    test('else the cleaned title', () {
      final v = Vacancy(
        refId: '2',
        source: SourceKind.ihk,
        type: VacancyType.ausbildung,
        title: 'Ausbildung zum Koch (m/w/d) 2027',
        companyName: 'X',
        url: '',
      );
      expect(letterProfession(v), 'Koch');
    });

    test('placeholder without vacancy', () {
      expect(letterProfession(null), letterPlaceholderProfession);
    });
  });

  test('Ausbildung letter layout', () {
    final text = buildLetter(
      LetterKind.ausbildung,
      sender: sender,
      company: company,
      vacancy: vacancy,
      contactPerson: 'Frau Anna Müller',
      today: today,
    );
    final blocks = text.split('\n\n');
    expect(
      blocks[0],
      'Lena Schulz\nMönckebergstraße 7\n20095 Hamburg\n'
      'Tel.: 0151 1234567\nE-Mail: lena@example.org',
    );
    expect(
      blocks[1],
      'Otto Group\nFrau Anna Müller\nWerner-Otto-Straße 1-7\n22179 Hamburg',
    );
    expect(blocks[2], 'Hamburg, 03.12.2026');
    expect(
      blocks[3],
      'Bewerbung um einen Ausbildungsplatz als Kaufmann/-frau - E-Commerce',
    );
    expect(blocks[4], 'Sehr geehrte Frau Müller,');
    expect(text, contains('ab dem 01.08.2027'));
    expect(text, contains(letterPlaceholderStrengths));
    expect(text, contains(letterPlaceholderSchool));
    expect(text, contains(letterPlaceholderMotivation));
    expect(text, contains('Mit freundlichen Grüßen\n\nLena Schulz'));
    expect(text, endsWith('Anlagen: Lebenslauf, Zeugnisse'));
  });

  test('Herr becomes Herrn in the address', () {
    final text = buildLetter(
      LetterKind.ausbildung,
      sender: sender,
      company: company,
      contactPerson: 'Herr Max Schmidt',
      today: today,
    );
    expect(text, contains('Otto Group\nHerrn Max Schmidt\n'));
    expect(text, contains('Sehr geehrter Herr Schmidt,'));
  });

  test('Praktikum subject and period placeholder', () {
    final text = buildLetter(
      LetterKind.praktikum,
      sender: sender,
      company: company,
      today: today,
    );
    expect(text, contains('Bewerbung um einen Praktikumsplatz\n'));
    expect(text, contains(letterPlaceholderPeriod));
    expect(text, contains('Sehr geehrte Damen und Herren,'));
  });

  test('Initiativbewerbung without vacancy', () {
    final text = buildLetter(
      LetterKind.initiativ,
      sender: sender,
      company: company,
      today: today,
    );
    expect(
      text,
      contains('Initiativbewerbung um einen Ausbildungsplatz als [Beruf]'),
    );
    expect(text, contains('zum nächstmöglichen Zeitpunkt'));
  });

  test('empty sender: name placeholder, date without place', () {
    final text = buildLetter(
      LetterKind.ausbildung,
      sender: const SenderProfile(),
      company: const Company(id: 'x', name: 'Bäckerei Schmidt'),
      today: today,
    );
    final blocks = text.split('\n\n');
    expect(blocks[0], letterPlaceholderName);
    expect(blocks[1], 'Bäckerei Schmidt');
    expect(blocks[2], '03.12.2026');
    expect(text, contains('Mit freundlichen Grüßen\n\n$letterPlaceholderName'));
  });

  test('sender city strips the PLZ', () {
    expect(const SenderProfile(plzCity: '20095 Hamburg').city, 'Hamburg');
    expect(const SenderProfile(plzCity: 'Hamburg').city, 'Hamburg');
  });
}
