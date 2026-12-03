/// Title-based vacancy type detection shared by the sources whose ads carry
/// no reliable type field (IHK, ausbildung.de, company career feeds).
library;

import 'package:jobstellen/domain/models.dart';

final _ausbildungTitle = RegExp(
  r'Ausbildung|Azubi|Auszubildende|duales Studium',
  caseSensitive: false,
);
final _praktikumTitle = RegExp(
  r'Praktikum|Praktikant|Pflichtpraktikum|Intern(ship)?\b',
  caseSensitive: false,
);

/// Praktikum when the title says so and does not mention an Ausbildung,
/// Ausbildung when it mentions one (or a dual study programme); `null` for
/// anything else, such as an "Umschulung" or a regular job.
VacancyType? classifyTrainingTitle(String title) {
  final ausbildung = _ausbildungTitle.hasMatch(title);
  if (_praktikumTitle.hasMatch(title) && !ausbildung) {
    return VacancyType.praktikum;
  }
  return ausbildung ? VacancyType.ausbildung : null;
}
