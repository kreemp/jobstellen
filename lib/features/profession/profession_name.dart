/// The profession a vacancy is about, for "О профессии" and Anschreiben.
library;

import 'package:jobstellen/domain/models.dart';

/// "Ausbildung zum Koch (m/w/d) 2027" → "Koch". Null when nothing that
/// looks like a profession name (at most four words) is left.
String? professionFromTitle(String title) {
  final t = title
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .replaceAll(
        RegExp(r'\b[mwdfx](\s*/\s*[mwdfx])+\b', caseSensitive: false),
        ' ',
      )
      .replaceAll(
        RegExp(
          r'^\s*(Ausbildung|Ausbildungsplatz|Azubi|Praktikum|Duales Studium)'
          r'\s*(\d{4})?\s*(zum|zur|als|im|in der|in|-|:)?\s+',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(RegExp(r'\b(ab\s+)?20\d\d\b', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'[,:;|–-]+\s*$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (t.isEmpty || RegExp(r'\d').hasMatch(t)) return null;
  if (t.split(' ').length > 4) return null;
  return t;
}

/// The vacancy's profession, else one read from its title; null when
/// neither is usable.
String? professionNameOf(Vacancy v) {
  final p = v.profession?.trim();
  if (p != null && p.isNotEmpty) return p;
  return professionFromTitle(v.title);
}
