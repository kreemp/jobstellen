/// German Anschreiben templates: a business letter (DIN 5008 style) with the
/// sender, the company as recipient, place and date, subject, salutation, a
/// short body with [placeholders] the user replaces, and the closing.
///
/// Templates only: nothing is generated beyond filling in known data.
library;

import 'package:intl/intl.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/profession/profession_name.dart';

enum LetterKind { ausbildung, praktikum, initiativ, dualesStudium }

/// Placeholders the user fills in themselves.
const letterPlaceholderStrengths = '[Ihre Stärken]';
const letterPlaceholderSchool = '[Ihre Schule / Ihr Abschluss]';
const letterPlaceholderMotivation = '[Ihre Gründe]';
const letterPlaceholderProfession = '[Beruf]';
const letterPlaceholderPeriod = '[Zeitraum]';
const letterPlaceholderName = '[Ihr Name]';

/// A contact person as "Frau Anna Müller" / "Herr Dr. Max Schmidt";
/// null for anything else.
({bool female, String formal})? parseContactPerson(String? raw) {
  final words = (raw ?? '').trim().split(RegExp(r'\s+'));
  if (words.length < 2) return null;
  final female = switch (words.first.toLowerCase()) {
    'frau' => true,
    'herr' || 'herrn' => false,
    _ => null,
  };
  if (female == null) return null;
  final titles = [
    for (final w in words.skip(1))
      if (RegExp(r'^(dr|prof)\.?$', caseSensitive: false).hasMatch(w))
        w.endsWith('.') ? w : '$w.',
  ];
  final last = words.last;
  if (titles.contains(last) || last.endsWith('.')) return null;
  final formal = [female ? 'Frau' : 'Herr', ...titles, last].join(' ');
  return (female: female, formal: formal);
}

/// "Sehr geehrte Frau Müller," / "Sehr geehrter Herr Dr. Schmidt," for a
/// contact person, else "Sehr geehrte Damen und Herren,".
String letterSalutation(String? contactPerson) {
  final p = parseContactPerson(contactPerson);
  if (p == null) return 'Sehr geehrte Damen und Herren,';
  return p.female ? 'Sehr geehrte ${p.formal},' : 'Sehr geehrter ${p.formal},';
}

/// "Frau Anna Müller" → "Frau Anna Müller"; "Herr …" → "Herrn …" (address
/// line, accusative). Null when [contactPerson] is not a person.
String? _addressee(String? contactPerson) {
  final p = parseContactPerson(contactPerson);
  if (p == null) return null;
  final words = contactPerson!.trim().split(RegExp(r'\s+'));
  return [p.female ? 'Frau' : 'Herrn', ...words.skip(1)].join(' ');
}

/// The profession for the subject: the vacancy's, else one read from its
/// title, else a placeholder.
String letterProfession(Vacancy? v) =>
    (v == null ? null : professionNameOf(v)) ?? letterPlaceholderProfession;

String buildLetter(
  LetterKind kind, {
  required SenderProfile sender,
  required Company company,
  Vacancy? vacancy,
  String? contactPerson,
  DateTime? today,
}) {
  final date = DateFormat('dd.MM.yyyy').format(today ?? DateTime.now());
  final city = sender.city;
  final profession = letterProfession(vacancy);
  final start = vacancy?.startDate;
  final startText = start == null
      ? 'zum nächstmöglichen Zeitpunkt'
      : 'ab dem ${DateFormat('dd.MM.yyyy').format(start)}';
  final name = sender.name.trim().isEmpty
      ? letterPlaceholderName
      : sender.name.trim();

  final senderBlock = [
    name,
    if (sender.street.trim().isNotEmpty) sender.street.trim(),
    if (sender.plzCity.trim().isNotEmpty) sender.plzCity.trim(),
    if (sender.phone.trim().isNotEmpty) 'Tel.: ${sender.phone.trim()}',
    if (sender.email.trim().isNotEmpty) 'E-Mail: ${sender.email.trim()}',
  ];

  final addressee = _addressee(contactPerson);
  final recipientBlock = [
    company.name.trim(),
    ?addressee,
    ..._addressLines(company.address),
  ];

  final subject = switch (kind) {
    LetterKind.ausbildung =>
      'Bewerbung um einen Ausbildungsplatz als $profession',
    LetterKind.praktikum =>
      'Bewerbung um einen Praktikumsplatz${profession == letterPlaceholderProfession ? '' : ' im Bereich $profession'}',
    LetterKind.initiativ =>
      'Initiativbewerbung um einen Ausbildungsplatz als $profession',
    LetterKind.dualesStudium =>
      vacancy == null
          ? 'Bewerbung um einen dualen Studienplatz'
          : 'Bewerbung um einen dualen Studienplatz: ${vacancy.title.trim()}',
  };

  final intro = switch (kind) {
    LetterKind.ausbildung =>
      vacancy == null
          ? 'mit großem Interesse habe ich erfahren, dass Sie $startText '
                'einen Ausbildungsplatz als $profession anbieten. Hiermit '
                'bewerbe ich mich um diesen Ausbildungsplatz.'
          : 'mit großem Interesse habe ich Ihre Stellenanzeige '
                '„${vacancy.title.trim()}“ gelesen. Hiermit bewerbe ich mich '
                'um einen Ausbildungsplatz als $profession $startText.',
    LetterKind.praktikum =>
      'ich möchte praktische Erfahrungen sammeln und bewerbe mich daher um '
          'einen Praktikumsplatz in Ihrem Unternehmen im Zeitraum '
          '$letterPlaceholderPeriod.',
    LetterKind.initiativ =>
      'auch wenn Sie derzeit keine Ausbildungsstelle ausgeschrieben haben, '
          'möchte ich mich bei Ihnen $startText um einen Ausbildungsplatz '
          'als $profession bewerben.',
    LetterKind.dualesStudium =>
      vacancy == null
          ? 'mit großem Interesse habe ich erfahren, dass Sie $startText '
                'duale Studienplätze anbieten. Hiermit bewerbe ich mich um '
                'einen dualen Studienplatz in Ihrem Unternehmen.'
          : 'mit großem Interesse habe ich Ihre Stellenanzeige '
                '„${vacancy.title.trim()}“ gelesen. Hiermit bewerbe ich mich '
                '$startText um diesen dualen Studienplatz.',
  };

  final about =
      'Zurzeit besuche ich $letterPlaceholderSchool. '
      'Zu meinen Stärken gehören $letterPlaceholderStrengths. '
      'Ihr Unternehmen interessiert mich besonders, weil '
      '$letterPlaceholderMotivation.';

  const outro =
      'Über eine Einladung zu einem persönlichen Gespräch freue ich mich '
      'sehr.';

  return [
    senderBlock.join('\n'),
    recipientBlock.join('\n'),
    city.isEmpty ? date : '$city, $date',
    subject,
    letterSalutation(contactPerson),
    intro,
    about,
    outro,
    'Mit freundlichen Grüßen\n\n$name',
    'Anlagen: Lebenslauf, Zeugnisse',
  ].join('\n\n');
}

/// "Werner-Otto-Straße 1-7, 22179 Hamburg" → two lines.
List<String> _addressLines(String? address) => [
  for (final part in (address ?? '').split(','))
    if (part.trim().isNotEmpty) part.trim(),
];
