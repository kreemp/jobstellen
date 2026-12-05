import 'package:jobstellen/domain/models.dart';

/// Which copy of a posting published on several sites is kept: BA has the
/// richest details, Arbeitnow the poorest company data.
const _priority = [
  SourceKind.ba,
  SourceKind.ihk,
  SourceKind.ausbildungde,
  SourceKind.azubi,
  SourceKind.azubiyo,
  SourceKind.careers,
  SourceKind.arbeitnow,
  SourceKind.osm,
];

final _genderTag = RegExp(
  // Unicode-aware boundaries: "(München)" or "(Düsseldorf)" are places,
  // not tags.
  r'\((?:[^()]*(?<!\p{L})(?:m|w|d|f|x|div|all genders|alle geschlechter)'
  r'(?!\p{L})[^()]*)\)',
  caseSensitive: false,
  unicode: true,
);
final _year = RegExp(r'\b20(?:2[5-9]|30)\b');
final _nonWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// Title key for spotting the same posting on several sites: lower case,
/// without gender tags like "(m/w/d)" / "(all genders)", start years
/// 2025–2030, punctuation and extra spaces.
String normalizeVacancyTitle(String title) => title
    .toLowerCase()
    .replaceAll(_genderTag, ' ')
    .replaceAll(RegExp(r'\ball genders\b'), ' ')
    .replaceAll(_year, ' ')
    .replaceAll(_nonWord, ' ')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

/// Merges copies of one posting within a company (same normalized title and
/// type) into a single vacancy: the copy from the highest-priority source
/// stays, and its [Vacancy.links] list every copy's site and URL. A kept copy
/// that has no text takes the description of another copy (BA copies keep
/// their own detail loading). Order of first appearance is preserved.
List<Vacancy> dedupeVacancies(List<Vacancy> vacancies) {
  final groups = <String, List<Vacancy>>{};
  final order = <String>[];
  for (final v in vacancies) {
    final norm = normalizeVacancyTitle(v.title);
    final base = norm.isEmpty ? 'ref:${v.refId}' : '${v.type.name}|$norm';
    // Two postings from the same site are different postings (e.g. two
    // "Auszubildende/r" ads of one employer): only copies from different
    // sites are merged, so a group holds at most one vacancy per source.
    var key = base;
    for (
      var n = 1;
      groups[key]?.any((x) => x.source == v.source) ?? false;
      n++
    ) {
      key = '$base#$n';
    }
    final group = groups.putIfAbsent(key, () {
      order.add(key);
      return [];
    });
    group.add(v);
  }
  if (order.length == vacancies.length) return vacancies;
  return [for (final key in order) _merge(groups[key]!)];
}

Vacancy _merge(List<Vacancy> copies) {
  if (copies.length == 1) return copies.single;
  final sorted = [...copies]
    ..sort(
      (a, b) =>
          _priority.indexOf(a.source).compareTo(_priority.indexOf(b.source)),
    );
  final keep = sorted.first;

  final links = <VacancyLink>[];
  final urls = <String>{};
  void add(VacancyLink l) {
    if (l.url.isNotEmpty && urls.add(l.url)) links.add(l);
  }

  for (final v in sorted) {
    add(VacancyLink(source: v.source, url: v.url));
    v.links.forEach(add);
  }

  var merged = keep.copyWith(links: links);
  if (keep.source != SourceKind.ba &&
      (keep.description == null || keep.description!.isEmpty)) {
    final withText = sorted.where(
      (v) => v.description != null && v.description!.isNotEmpty,
    );
    if (withText.isNotEmpty) {
      merged = merged.copyWith(
        description: withText.first.description,
        detailsLoaded: true,
      );
    }
  }
  if (merged.startDate == null) {
    final start = sorted.map((v) => v.startDate).nonNulls;
    if (start.isNotEmpty) merged = merged.copyWith(startDate: start.first);
  }
  return merged;
}
