/// Rule-based pros/cons ("insights") for vacancies and companies.
/// Text rules are German regexes; the rest derive from vacancy fields.
library;

import 'models.dart';

class InsightRule {
  const InsightRule(this.key, this.positive, this.pattern);

  final String key;
  final bool positive;
  final RegExp pattern;
}

RegExp _re(String p) => RegExp(p, caseSensitive: false, unicode: true);

/// Takeover after the apprenticeship (not "Übernahme von Verantwortung").
final RegExp uebernahmePattern = _re(
  r'Übernahme(?:chance|garantie|perspektive|möglichkeit|angebot)\w*'
  r'|Übernahme\s+(?:nach|im Anschluss|in ein)'
  r'|(?:in ein|unbefristet[a-zäöüß]*|nach der Ausbildung)\s+(?:[a-zäöüß]+\s+)?übernommen|unbefristete Übernahme',
);

/// Collective agreement; "kein Tarifvertrag" / "ohne Tarif" do not match,
/// nor do compounds such as "Mobilfunktarif".
final RegExp tarifPattern = _re(
  r'(?<!\bkeine?n? )(?<!\bohne )(?<![a-zäöüß])(?:über)?tarif\w*|TVöD|\bTV-?L\b|IG Metall',
);

/// Text-based rules. Field-based keys (pay_given, no_pay, temp_agency,
/// private_agency, far, stale, no_contact) are handled in code.
final List<InsightRule> insightRules = [
  InsightRule('uebernahme', true, uebernahmePattern),
  InsightRule('tarif', true, tarifPattern),
  InsightRule(
    'bonus_pay',
    true,
    _re(r'13\. ?(?:Monats)?gehalt|Weihnachtsgeld|Urlaubsgeld'),
  ),
  InsightRule(
    'vacation',
    true,
    _re(
      r'\b(?:2[89]|3\d)\s+(?:Urlaubstage|Tagen?\s+(?:bezahlte[rn]?\s+)?'
      r'(?:Jahres)?urlaub)',
    ),
  ),
  InsightRule('ticket', true, _re(r'Jobticket|Deutschland-?ticket')),
  InsightRule(
    'training',
    true,
    _re(r'Weiterbildung|\bSeminar|Prüfungsvorbereitung'),
  ),
  InsightRule('canteen', true, _re(r'Kantine|Essenszuschuss')),
  InsightRule('homeoffice', true, _re(r'Home[- ]?office|mobiles Arbeiten')),
  InsightRule(
    'device',
    true,
    _re(r'(?:Laptop|Tablet|iPad|Notebook).{0,40}(?:gestellt|zur Verfügung)'),
  ),
  InsightRule('pension', true, _re(r'betriebliche Altersvorsorge|\bbAV\b')),
  InsightRule(
    'fitness',
    true,
    _re(r'Fitness|Hansefit|Urban Sports|EGYM|Wellpass'),
  ),
  InsightRule('mentor', true, _re(r'Azubi-?(?:Event|Ausflug)|Mentor|\bPate\b')),
  InsightRule(
    'shifts',
    false,
    _re(
      r'\bSchicht(?:dienst|arbeit|system|plan|zuschl\w*|betrieb|en)?\b'
      r'|Wechselschicht|Früh-?\s*(?:und|/)\s*Spät|Wochenend|Nachtarbeit'
      r'|Nachtdienst',
    ),
  ),
];

/// Display order: positives first, then negatives.
const _positiveOrder = [
  'uebernahme',
  'tarif',
  'bonus_pay',
  'vacation',
  'ticket',
  'training',
  'canteen',
  'homeoffice',
  'device',
  'pension',
  'fitness',
  'mentor',
  'pay_given',
];

const _negativeOrder = [
  'shifts',
  'no_pay',
  'temp_agency',
  'private_agency',
  'far',
  'no_contact',
  'stale',
];

const _staleAfter = Duration(days: 60);

/// Keys (with polarity) that apply to one vacancy.
/// A null [radiusKm] (no search centre to compare with) skips "far".
Set<String> _vacancyKeys(Vacancy v, int? radiusKm, DateTime now) {
  final keys = <String>{};
  final text = v.description;
  if (text != null) {
    for (final r in insightRules) {
      if (r.pattern.hasMatch(text)) keys.add(r.key);
    }
  }
  keys.add(v.payGiven ? 'pay_given' : 'no_pay');
  if (v.isTemp) keys.add('temp_agency');
  if (v.isPrivateAgency) keys.add('private_agency');
  final d = v.distanceKm;
  if (radiusKm != null && d != null && d > 0.75 * radiusKm) keys.add('far');
  final p = v.publishedAt;
  if (p != null && now.difference(p) > _staleAfter) keys.add('stale');
  return keys;
}

List<Insight> _build(Map<String, int> counts, int total) => [
  for (final k in _positiveOrder)
    if (counts.containsKey(k))
      Insight(key: k, positive: true, count: counts[k]!, total: total),
  for (final k in _negativeOrder)
    if (counts.containsKey(k))
      Insight(key: k, positive: false, count: counts[k]!, total: total),
];

List<Insight> vacancyInsights(
  Vacancy v, {
  required int radiusKm,
  DateTime? now,
}) {
  final keys = _vacancyKeys(v, radiusKm, now ?? DateTime.now());
  return _build({for (final k in keys) k: 1}, 1);
}

List<Insight> companyInsights(
  Company c, {
  required int? radiusKm,
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final counts = <String, int>{};
  for (final v in c.vacancies) {
    for (final k in _vacancyKeys(v, radiusKm, at)) {
      counts[k] = (counts[k] ?? 0) + 1;
    }
  }
  final hasWebsite = (c.website ?? '').trim().isNotEmpty;
  final result = _build(counts, c.vacancies.length);
  if (c.contacts.isEmpty && !hasWebsite) {
    result.add(
      const Insight(key: 'no_contact', positive: false, count: 1, total: 1),
    );
  }
  return result;
}
