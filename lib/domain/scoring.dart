/// Company rating (0-100 -> stars) computed purely from open data.
library;

import 'dart:math' as math;

import 'insights.dart';
import 'models.dart';

final RegExp _unbefristetPattern = RegExp(
  r'\bunbefristet',
  caseSensitive: false,
);

bool _anyDescription(Company c, bool Function(String) test) =>
    c.vacancies.any((v) => v.description != null && test(v.description!));

/// Pure scoring function; no I/O. [now] defaults to [DateTime.now].
ScoreResult scoreCompany(Company c, {DateTime? now}) {
  final at = now ?? DateTime.now();

  final transparency =
      ((c.website ?? '').trim().isNotEmpty ? 9 : 0) +
      (c.contacts.isNotEmpty ? 9 : 0) +
      (_anyDescription(c, (d) => d.length > 600) ? 7 : 0);
  final known = c.info != null ? 10 : 0;

  if (c.vacancies.isEmpty) {
    // Nothing more to load for a company without vacancies (apart from
    // Wikidata, which does not affect refinement), so it counts as refined.
    return ScoreResult(
      total: ((transparency + known) / 35 * 100).round(),
      parts: {
        ScoreComponent.transparency: transparency,
        ScoreComponent.known: known,
      },
      applicable: {ScoreComponent.transparency, ScoreComponent.known},
      refined: true,
    );
  }

  // Pay is not rated (user decision, v1.2): weights are hiring 30,
  // perspective 20, transparency 25, freshness 15, known 10.
  final hiring = math.min(c.vacancies.length, 5) * 6;

  final perspective =
      _anyDescription(
        c,
        (d) => uebernahmePattern.hasMatch(d) || _unbefristetPattern.hasMatch(d),
      )
      ? 20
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
      freshness = 15;
    } else if (age <= const Duration(days: 45)) {
      freshness = 8;
    }
  }

  final parts = {
    ScoreComponent.hiring: hiring,
    ScoreComponent.perspective: perspective,
    ScoreComponent.transparency: transparency,
    ScoreComponent.freshness: freshness,
    ScoreComponent.known: known,
  };
  return ScoreResult(
    total: parts.values.fold(0, (a, b) => a + b).clamp(0, 100),
    parts: parts,
    applicable: {
      for (final k in ScoreComponent.values)
        if (k != ScoreComponent.pay) k,
    },
    // Only BA vacancies have details to load; other sites give all at once.
    refined: c.vacancies.every(
      (v) => v.source != SourceKind.ba || v.detailsLoaded,
    ),
  );
}
