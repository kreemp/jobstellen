/// azubi.de, an Ausbildung portal. There is no public API: the client reads
/// the public, server-rendered search result pages (robots.txt only blocks
/// the report form).
///
/// `GET https://www.azubi.de/suche?text=<keyword>&location=<PLZ or city>&radius=<km>`
/// lists 20 postings per page; `&page=2` is the next one (the page has a
/// `rel="next"` link while there is one).
///
/// - With a PLZ the radius is free (1..200). With a city name the site
///   answers 302 to a Beruf page (`/beruf/.../stadt/<city>?radius=<km>`), which
///   only knows 10/30/50/100 km and silently drops the place for other values;
///   the radius is snapped to those then. The redirect is followed by Dio.
/// - Markup relied on (CSS classes are Tailwind and unstable, so only ids,
///   tags and text patterns are used): `a[id^=teaser_job_offer_<id>]` is a
///   card, its first `h2` the title, the first `span` the company, the `li`
///   items of its `ul` hold the start date (`01.08.2027`) and the place
///   (`20099 Hamburg`, sometimes only the city) and sometimes a salary.
///   `h2` "22 Ausbildungsplätze" is the count; "Leider konnten wir keine
///   freien Stellen ... finden" marks an empty result.
library;

import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html;
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/geo.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/data/sources/html_source.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/vacancy_type.dart';

typedef _Item = ({
  String id,
  String title,
  String company,
  String place,
  DateTime? start,
  String url,
});

/// The postings of a result page, how many cards it had, whether a next page
/// exists and whether the site says it found nothing.
typedef _Page = ({
  List<_Item> items,
  int cards,
  bool hasNext,
  bool nothingFound,
});

class AzubiClient {
  AzubiClient(
    this._dio,
    this._cache,
    this._photon, {
    Future<void> Function(Duration) delay = Future.delayed,
    DateTime Function() now = DateTime.now,
    this._geocodeBudget = const Duration(seconds: 6),
  }) : _gate = SequentialGate(delay: delay, now: now);

  final Dio _dio;
  final CacheStore _cache;
  final PhotonClient _photon;
  final SequentialGate _gate;

  /// Overall time for geocoding one result list.
  final Duration _geocodeBudget;

  static const _base = 'https://www.azubi.de';
  static const _pageSize = 20;
  static const _maxPages = 2;
  static const _listTtl = Duration(hours: 24);
  static const _maxDistanceFactor = 1.2;
  static const _maxRadiusKm = 200;
  static const _cityRadii = [10, 30, 50, 100];

  /// Postings of the [types] within [radiusKm] of [city]; empty when the
  /// site finds nothing. [ParseFailed] when a result page's markup changed.
  /// Results with geocoding failures, a cut-off geocoding budget or a failed
  /// page 2 are returned but not cached.
  Future<List<Vacancy>> search({
    String? keyword,
    required CityPoint city,
    required int radiusKm,
    required Set<VacancyType> types,
  }) async {
    final kw = (keyword ?? '').trim();
    final plz = (city.plz ?? '').trim();
    final usePlz = RegExp(r'^\d{5}$').hasMatch(plz);
    final where = usePlz ? plz : city.name.trim();
    final key =
        'azubi:list1:${kw.toLowerCase().replaceAll(RegExp(r'\s+'), ' ')}|'
        '${city.name}|$plz|'
        '${city.lat.toStringAsFixed(2)},${city.lon.toStringAsFixed(2)}|'
        '$radiusKm|${[for (final t in VacancyType.values)
          if (types.contains(t)) t.name].join(',')}';
    final cached = await _readCache(key);
    if (cached is List) {
      try {
        return [
          for (final e in cached)
            Vacancy.fromJson((e as Map).cast<String, dynamic>()),
        ];
      } catch (_) {
        // corrupt row: treat as miss
      }
    }

    final radius = usePlz
        ? radiusKm.clamp(1, _maxRadiusKm)
        : _cityRadii.firstWhere(
            (r) => r >= radiusKm,
            orElse: () => _cityRadii.last,
          );
    // Without a keyword the list is broad and sorted by the site; one page.
    final maxPages = kw.isEmpty ? 1 : _maxPages;
    final items = <String, _Item>{};
    var complete = true;
    for (var n = 1; n <= maxPages; n++) {
      _Page page;
      try {
        page = await _page(n, kw, where, radius);
      } catch (e) {
        if (n == 1) rethrow;
        complete = false; // keep page 1, but do not cache a partial result
        break;
      }
      for (final i in page.items) {
        items.putIfAbsent(i.id, () => i);
      }
      if (!page.hasNext || page.cards < _pageSize) break;
    }

    final typed = <(_Item, VacancyType)>[
      for (final i in items.values)
        if (classifyTrainingTitle(i.title) case final t? when types.contains(t))
          (i, t),
    ];
    final (result, geocoded) = await _vacancies(typed, city, radiusKm);
    if (complete && geocoded) {
      await _writeCache(key, [for (final v in result) v.toJson()], _listTtl);
    }
    return result;
  }

  Future<_Page> _page(int n, String kw, String where, int radius) async {
    final body = await _gate.run(
      () => limitedRetry(
        () async => (await _dio.get<String>(
          '$_base/suche',
          queryParameters: {
            if (kw.isNotEmpty) 'text': kw,
            'location': where,
            'radius': radius,
            if (n > 1) 'page': n,
          },
          options: Options(responseType: ResponseType.plain),
        )).data,
        retryIf: isTransientDioError,
      ),
    );
    final page = await _parseInBackground(body ?? '');
    if (page == null) {
      throw const ParseFailed('azubi.de: results not recognised');
    }
    return page;
  }

  /// [items] as vacancies with coordinates from Photon; those farther than
  /// 1.2 x [radiusKm] are dropped, those that cannot be geocoded are kept.
  /// Places are geocoded by [geocodeWithBudget] within [_geocodeBudget];
  /// after a batch with a failure (Photon unreachable) or when the budget runs
  /// out, the rest stay without coordinates and `geocoded` is false.
  Future<(List<Vacancy>, bool geocoded)> _vacancies(
    List<(_Item, VacancyType)> items,
    CityPoint city,
    int radiusKm,
  ) async {
    final (points: geo, :geocoded) = await geocodeWithBudget(_photon, [
      for (final (i, _) in items) i.place,
    ], budget: _geocodeBudget);

    final max = radiusKm * _maxDistanceFactor;
    final out = <Vacancy>[];
    for (final (i, type) in items) {
      final point = geo[i.place];
      final distance = point == null
          ? null
          : haversineKm(city.lat, city.lon, point.lat, point.lon);
      if (distance != null && distance > max) continue;
      out.add(
        Vacancy(
          refId: 'azubi:${i.id}',
          source: SourceKind.azubi,
          type: type,
          title: i.title,
          companyName: i.company,
          lat: point?.lat,
          lon: point?.lon,
          address: i.place.isEmpty ? null : i.place,
          distanceKm: distance,
          startDate: i.start,
          url: i.url,
        ),
      );
    }
    return (out, geocoded);
  }

  Future<Object?> _readCache(String key) async {
    try {
      return await _cache.getJson(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(String key, Object json, Duration ttl) async {
    try {
      await _cache.putJson(key, json, ttl);
    } catch (_) {
      // a cache write failure must not discard a good result
    }
  }
}

/// [_parseResults] in a background isolate. A top-level function, so the
/// closure captures nothing but [body].
Future<_Page?> _parseInBackground(String body) =>
    Isolate.run(() => _parseResults(body));

String _clean(String? s) => (s ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();

final _dateOnly = RegExp(
  r'^(?:ab\s+)?\d{2}\.\d{2}\.\d{4}$',
  caseSensitive: false,
);

/// The postings of a result page; `null` when neither cards nor the "nothing
/// found" text are there, or when cards are there but none can be read.
_Page? _parseResults(String body) {
  final doc = html.parse(body);
  final cards = doc.querySelectorAll('a[id^="teaser_job_offer_"]');
  final nothingFound = _clean(doc.body?.text)
      .contains('keine freien Stellen zu deiner Suche finden');
  if (cards.isEmpty && !nothingFound) return null;

  final base = Uri.parse(AzubiClient._base);
  final items = <_Item>[];
  for (final c in cards) {
    final title = _clean(c.querySelector('h2')?.text);
    final href = c.attributes['href'];
    final uri = href == null ? null : Uri.tryParse(href.trim());
    if (title.isEmpty || uri == null) continue;
    final id = RegExp(r'/ausbildungsplatz/(\d+)')
        .firstMatch(uri.path)
        ?.group(1);
    if (id == null) continue;
    // Each item has an icon whose <title> ("Beginn", "Ort") would join
    // the text.
    for (final icon in c.querySelectorAll('svg')) {
      icon.remove();
    }
    final texts = [
      for (final li in c.querySelectorAll('ul li'))
        _clean(li.text).replaceFirst(
          RegExp(
            r'^(?:Beginn|Start|Ort|Standort)(?=[:\s\d])\s*:?\s*',
            caseSensitive: false,
          ),
          '',
        ),
    ];
    String dateText = '';
    String place = '';
    for (final t in texts) {
      if (t.isEmpty) continue;
      if (_dateOnly.hasMatch(t)) {
        if (dateText.isEmpty) dateText = t;
      } else if (!t.contains('€') && place.isEmpty) {
        place = t;
      }
    }
    items.add((
      id: id,
      title: title,
      company: _clean(c.querySelector('span')?.text),
      place: _placeText(place),
      start: _date(dateText),
      url: base.resolveUri(uri).toString(),
    ));
  }
  if (cards.isNotEmpty && items.isEmpty) return null;

  final hasNext = doc.querySelector('a[rel="next"], link[rel="next"]') != null;
  return (
    items: items,
    cards: cards.length,
    hasNext: hasNext,
    nothingFound: nothingFound,
  );
}

/// "22529 Hamburg + 1 weiterer" -> "22529 Hamburg"; the placeholder PLZ
/// "00000" is dropped.
String _placeText(String s) => s
    .replaceFirst(RegExp(r'\s*\+\s*\d+\s+weitere[r]?$'), '')
    .replaceFirst(RegExp(r'^00000\s+'), '')
    .trim();

/// "01.08.2027" or "ab 01.08.2027" -> 2027-08-01; `null` for anything else
/// and for impossible dates.
DateTime? _date(String s) {
  final m = RegExp(
    r'^(?:ab\s+)?(\d{2})\.(\d{2})\.(\d{4})$',
    caseSensitive: false,
  ).firstMatch(s);
  if (m == null) return null;
  final [day, month, year] = [
    for (final g in [1, 2, 3]) int.parse(m.group(g)!),
  ];
  final date = DateTime(year, month, day);
  return date.day == day && date.month == month ? date : null;
}
