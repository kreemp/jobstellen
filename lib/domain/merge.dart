import 'package:jobstellen/core/geo.dart';
import 'package:jobstellen/domain/models.dart';

/// Name of a company made from a vacancy without an employer name.
const unknownEmployerName = 'Unbekannter Arbeitgeber';
const _osmMatchKm = 0.5;
const _containmentMinLength = 5;

const _umlauts = {'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'ß': 'ss'};

// Multi-token legal forms, applied before punctuation is stripped.
final _multiWordForms = <RegExp>[
  RegExp(r'\bgmbh\s*&\s*co\.?\s*kg\b'),
  RegExp(r'\bug\s*\(\s*haftungsbeschraenkt\s*\)'),
  RegExp(r'(?<![a-z0-9])e\.\s?k\b\.?'),
  RegExp(r'(?<![a-z0-9])e\.\s?v\b\.?'),
];

const _legalTokens = {
  'gmbh',
  'mbh',
  'ag',
  'kg',
  'ug',
  'co',
  'se',
  'ohg',
  'gbr',
};

String _clean(String x) => x
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

String _fold(String name) {
  var s = name.toLowerCase();
  _umlauts.forEach((k, v) => s = s.replaceAll(k, v));
  return s;
}

/// Lowercase, umlauts folded, legal forms and punctuation removed.
String normalizeCompanyName(String name) {
  var s = _fold(name);
  for (final re in _multiWordForms) {
    s = s.replaceAll(re, ' ');
  }
  final tokens = _clean(s)
      .split(' ')
      .where((t) => t.isNotEmpty && !_legalTokens.contains(t))
      .toList();
  // A name made only of legal forms stays comparable.
  return tokens.isEmpty ? _clean(_fold(name)) : tokens.join(' ');
}

class MergeResult {
  const MergeResult({required this.withVacancies, required this.initiative});

  final List<Company> withVacancies;
  final List<Company> initiative;
}

String? _blankToNull(String? s) =>
    s == null || s.trim().isEmpty ? null : s.trim();

class _Draft {
  _Draft(this.id, this.name, this.normName);

  final String id;
  final String name;

  /// Empty for anonymous (ref) companies, which never match by name.
  final String normName;
  final vacancies = <Vacancy>[];
  final sources = <SourceKind>{};
  final contacts = <Contact>[];
  double? lat;
  double? lon;
  String? address;
  String? website;
  String? categoryKey;

  void addVacancy(Vacancy v) {
    vacancies.add(v);
    sources.add(v.source);
    if (lat == null && v.lat != null && v.lon != null) {
      lat = v.lat;
      lon = v.lon;
    }
    address ??= v.address;
  }

  void _addContact(ContactKind kind, String? value) {
    final v = _blankToNull(value);
    if (v == null) return;
    final c = Contact(kind: kind, value: v, source: ContactSource.osm);
    if (!contacts.contains(c)) contacts.add(c);
  }

  void absorb(OsmPlace p) {
    sources.add(SourceKind.osm);
    website ??= _blankToNull(p.website);
    categoryKey ??= p.categoryKey;
    address ??= p.address;
    _addContact(ContactKind.website, p.website);
    _addContact(ContactKind.phone, p.phone);
    _addContact(ContactKind.email, p.email);
  }

  Company build(CityPoint center) {
    final la = lat, lo = lon;
    return Company(
      id: id,
      name: name,
      lat: la,
      lon: lo,
      address: address,
      distanceKm: la == null || lo == null
          ? null
          : haversineKm(center.lat, center.lon, la, lo),
      website: website,
      categoryKey: categoryKey,
      vacancies: List.unmodifiable(vacancies),
      contacts: List.unmodifiable(contacts),
      sources: Set.unmodifiable(sources),
    );
  }
}

/// Groups vacancies of one source into drafts (insertion-ordered).
Map<String, _Draft> _group(Iterable<Vacancy> vacancies, String prefix) {
  final out = <String, _Draft>{};
  for (final v in vacancies) {
    final name = v.companyName.trim();
    final _Draft d;
    if (name.isEmpty) {
      final id = '$prefix:ref:${v.refId}';
      d = out.putIfAbsent(id, () => _Draft(id, unknownEmployerName, ''));
    } else {
      final norm = normalizeCompanyName(name);
      final id = '$prefix:${_blankToNull(v.companyKey) ?? norm}';
      d = out.putIfAbsent(id, () => _Draft(id, name, norm));
    }
    d.addVacancy(v);
  }
  return out;
}

bool _namesMatch(String a, String b) {
  if (a.isEmpty || b.isEmpty) return false;
  if (a == b) return true;
  final (shorter, longer) = a.length <= b.length ? (a, b) : (b, a);
  return shorter.length >= _containmentMinLength && longer.contains(shorter);
}

MergeResult mergeCompanies({
  required List<Vacancy> vacancies,
  required List<OsmPlace> places,
  required CityPoint center,
}) {
  // BA vacancies are grouped by employer key; every other site (Arbeitnow,
  // IHK, ausbildung.de, company feeds) has none and joins BA companies by
  // name below.
  final ba = _group(vacancies.where((v) => v.source == SourceKind.ba), 'ba');
  final an = _group(vacancies.where((v) => v.source != SourceKind.ba), 'an');

  final byName = <String, _Draft>{};
  for (final d in ba.values) {
    if (d.normName.isNotEmpty) byName.putIfAbsent(d.normName, () => d);
  }
  final companies = <_Draft>[...ba.values];
  for (final d in an.values) {
    final target = d.normName.isEmpty ? null : byName[d.normName];
    if (target == null) {
      companies.add(d);
      if (d.normName.isNotEmpty) byName[d.normName] = d;
    } else {
      d.vacancies.forEach(target.addVacancy);
    }
  }

  final initiative = <_Draft>[];
  final seenOsm = <String>{};
  for (final p in places) {
    if (!seenOsm.add(p.id)) continue;
    final pn = normalizeCompanyName(p.name);
    _Draft? best;
    var bestKm = double.infinity;
    for (final c in companies) {
      final la = c.lat, lo = c.lon;
      if (la == null || lo == null || !_namesMatch(pn, c.normName)) continue;
      final km = haversineKm(la, lo, p.lat, p.lon);
      if (km < _osmMatchKm && km < bestKm) {
        best = c;
        bestKm = km;
      }
    }
    if (best != null) {
      best.absorb(p);
    } else {
      initiative.add(
        _Draft('osm:${p.id}', p.name.trim(), pn)
          ..lat = p.lat
          ..lon = p.lon
          ..absorb(p),
      );
    }
  }

  return MergeResult(
    withVacancies: [for (final c in companies) c.build(center)],
    initiative: [for (final c in initiative) c.build(center)],
  );
}
