import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/vacancy_type.dart';

void main() {
  test('dual study programmes are their own type', () {
    for (final t in [
      'Duales Studium BWL (B.A.) 2027 (w/m/d)',
      'Duale Studenten | Betriebswirtschaftslehre (m/w/d)',
      'Bankkaufmann (m/w/d) inklusive BWL-Studium ab August 2027',
      'Bachelor-Studium Bibliotheksmanagement in dualer Form',
      'Dualer Studiengang Informatik',
      'Bachelor of Science Informatik – dual',
      'Studium (dual) Wirtschaftsinformatik',
      'DHBW Studium Maschinenbau',
    ]) {
      expect(classifyTrainingTitle(t), VacancyType.dualesStudium, reason: t);
    }
  });

  test('Ausbildung and Praktikum titles keep their types', () {
    expect(
      classifyTrainingTitle('Ausbildung zum Koch (m/w/d)'),
      VacancyType.ausbildung,
    );
    expect(
      classifyTrainingTitle('Pflichtpraktikum Marketing'),
      VacancyType.praktikum,
    );
    expect(
      classifyTrainingTitle('Praktikum im Rahmen der Ausbildung'),
      VacancyType.ausbildung,
    );
    expect(classifyTrainingTitle('Umschulung Lagerlogistik'), isNull);
    expect(
      classifyTrainingTitle('Praktikum für duale Studenten'),
      VacancyType.praktikum,
    );
    expect(
      classifyTrainingTitle('Duales Studium Hotelmanagement mit Praktikum'),
      VacancyType.dualesStudium,
    );
    expect(
      classifyTrainingTitle('Individual Student Support Intern'),
      VacancyType.praktikum,
    );
  });
}
