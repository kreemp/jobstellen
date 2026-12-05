/// Title-based vacancy type detection shared by the sources whose ads carry
/// no reliable type field (IHK, ausbildung.de, company career feeds,
/// Arbeitnow) and by the Bundesagentur list when it has no
/// `ausbildungsart`.
library;

import 'package:jobstellen/domain/models.dart';

final _dualTitle = RegExp(
  r'\bdual(?:e[nrs]?)?\s+(?:Studium|Studieng|Bachelor|Studenten|Student)'
  r'|Studium\s*\(?dual\)?|\bin\s+dualer\s+Form'
  r'|(?:Bachelor|B\.\s?(?:A|Sc|Eng)\.).{0,40}\bdual'
  r'|ausbildungsintegrierte[sn]?\s+Studium|Studium\s+mit\s+vertiefter\s+Praxis'
  r'|inkl(?:\.|usive)\s+(?:\S+[-\s])?Studium|\bDHBW\b|Dualstudi',
  caseSensitive: false,
);
final _ausbildungTitle = RegExp(
  r'Ausbildung|Azubi|Auszubildende',
  caseSensitive: false,
);
final _praktikumTitle = RegExp(
  r'Praktikum|Praktikant|Pflichtpraktikum|Intern(ship)?\b',
  caseSensitive: false,
);

/// Whether [title] announces a dual study programme ("Duales Studium BWL",
/// "Bankkaufmann inklusive BWL-Studium", "Bachelor … in dualer Form").
bool isDualStudyTitle(String title) => _dualTitle.hasMatch(title);

/// Duales Studium when the title announces one, unless it is a Praktikum
/// named first ("Praktikum für duale Studenten"); Praktikum when the title
/// says so and does not mention an Ausbildung; Ausbildung when it mentions
/// one; `null` for anything else, such as an "Umschulung" or a regular job.
VacancyType? classifyTrainingTitle(String title) {
  final dual = _dualTitle.firstMatch(title);
  final praktikum = _praktikumTitle.firstMatch(title);
  if (dual != null) {
    return praktikum != null && praktikum.start < dual.start
        ? VacancyType.praktikum
        : VacancyType.dualesStudium;
  }
  final ausbildung = _ausbildungTitle.hasMatch(title);
  if (praktikum != null && !ausbildung) return VacancyType.praktikum;
  return ausbildung ? VacancyType.ausbildung : null;
}
