/// Company rating (0-100 -> stars) computed purely from open data.
library;

import 'dart:math' as math;

import 'insights.dart';
import 'models.dart';

final RegExp _unbefristetPattern = RegExp(
  r'\bunbefristet',
  caseSensitive: false,
);
final RegExp _euroPattern = RegExp(
  r'\d[\d.]*\s?(?:€|EUR|Euro)|€\s?\d',
  caseSensitive: false,
);

bool _anyDescription(Company c, bool Function(String) test) =>
    c.vacancies.any((v) => v.description != null && test(v.description!));

/// Pure scoring function; no I/O. [now] defaults to [DateTime.now].
ScoreResult scoreCompany(Company c, {DateTime? now}) {
  final at = now ?? DateTime.now();

  final transparency =
      ((c.website ?? '').trim().isNotEmpty ? 7 : 0) +
      (c.contacts.isNotEmpty ? 7 : 0) +
      (_anyDescription(c, (d) => d.length > 600) ? 6 : 0);
  final known = c.info != null ? 10 : 0;

  if (c.vacancies.isEmpty) {
    // Nothing more to load for a company without vacancies (apart from
    // Wikidata, which does not affect refinement), so it counts as refined.
    return ScoreResult(
      total: ((transparency + known) / 30 * 100).round(),
      parts: {
        ScoreComponent.transparency: transparency,
        ScoreComponent.known: known,
      },
      applicable: {ScoreComponent.transparency, ScoreComponent.known},
      refined: true,
    );
  }

  final hiring = math.min(c.vacancies.length, 5) * 5;

  var pay = 0;
  if (c.vacancies.any((v) => v.payGiven)) pay += 12;
  if (_anyDescription(
    c,
    (d) => tarifPattern.hasMatch(d) || _euroPattern.hasMatch(d),
  )) {
    pay += 8;
  }

  final perspective =
      _anyDescription(
        c,
        (d) => uebernahmePattern.hasMatch(d) || _unbefristetPattern.hasMatch(d),
      )
      ? 15
      : 0;

  DateTime? newest;
  for (final v in c.vacancies) {
    final p = v.publishedAt;
    if (p != null && (newest == null || p.isAfter(newest))) newest = p;
  }
  var freshness = 0;
  if (newest != null) {
    final age = at.difference(newest);
    if (age <= const Duration(days: 14)) {
      freshness = 10;
    } else if (age <= const Duration(days: 45)) {
      freshness = 5;
    }
  }

  final parts = {
    ScoreComponent.hiring: hiring,
    ScoreComponent.pay: pay,
    ScoreComponent.perspective: perspective,
    ScoreComponent.transparency: transparency,
    ScoreComponent.freshness: freshness,
    ScoreComponent.known: known,
  };
  return ScoreResult(
    total: parts.values.fold(0, (a, b) => a + b).clamp(0, 100),
    parts: parts,
    applicable: ScoreComponent.values.toSet(),
    // Only BA vacancies have details to load; other sites give all at once.
    refined: c.vacancies.every(
      (v) => v.source != SourceKind.ba || v.detailsLoaded,
    ),
  );
}
