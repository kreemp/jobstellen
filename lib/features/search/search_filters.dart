/// The start-year and certificate filters of the search form: their
/// options, labels and the last choice (kept in shared_preferences).
library;

import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _startYearKey = 'filters.startYear';
const _mySchoolKey = 'filters.mySchool';

/// The start years offered: this year and the next two.
List<int> startYearOptions([DateTime? now]) {
  final year = (now ?? DateTime.now()).year;
  return [year, year + 1, year + 2];
}

class SearchFilters {
  const SearchFilters({this.startYear, this.mySchool});

  final int? startYear;
  final SchoolLevel? mySchool;

  bool get isEmpty => startYear == null && mySchool == null;

  String get summary => filtersSummary(startYear, mySchool);

  /// The last chosen filters; a start year that has passed is dropped.
  static SearchFilters load(SharedPreferences prefs, {DateTime? now}) {
    var year = prefs.getInt(_startYearKey);
    if (year != null && year < (now ?? DateTime.now()).year) year = null;
    final school = prefs.getString(_mySchoolKey);
    return SearchFilters(
      startYear: year,
      mySchool: SchoolLevel.values.where((l) => l.name == school).firstOrNull,
    );
  }

  Future<void> save(SharedPreferences prefs) async {
    final year = startYear, school = mySchool;
    await (year == null
        ? prefs.remove(_startYearKey)
        : prefs.setInt(_startYearKey, year));
    await (school == null
        ? prefs.remove(_mySchoolKey)
        : prefs.setString(_mySchoolKey, school.name));
  }
}

/// Full German name of the certificate (a German term in both languages).
String schoolLevelLabel(SchoolLevel s) => switch (s) {
  SchoolLevel.hauptschule => 'Hauptschulabschluss',
  SchoolLevel.realschule => 'Realschulabschluss (Mittlere Reife)',
  SchoolLevel.abitur => 'Abitur (Fachhochschulreife)',
};

/// Short form for the results header.
String schoolLevelShort(SchoolLevel s) => switch (s) {
  SchoolLevel.hauptschule => 'Hauptschule',
  SchoolLevel.realschule => 'Realschule',
  SchoolLevel.abitur => 'Abitur',
};

/// "2027 · Realschule"; empty without filters.
String filtersSummary(int? startYear, SchoolLevel? mySchool) => [
  ?startYear?.toString(),
  if (mySchool != null) schoolLevelShort(mySchool),
].join(' · ');

/// "Koch · Hamburg · 25 км · Оба · 2027 · Realschule" for a saved search.
String searchSummary(AppLocalizations l, SearchQuery q) {
  final keyword = q.keyword?.trim() ?? '';
  final filters = filtersSummary(q.startYear, q.mySchool);
  return [
    keyword.isEmpty ? l.resultsAnyProfession : keyword,
    q.city.plz == null ? q.city.name : '${q.city.plz} ${q.city.name}',
    l.radiusKm(q.radiusKm),
    typeFilterLabel(l, q.types),
    if (filters.isNotEmpty) filters,
  ].join(' · ');
}
