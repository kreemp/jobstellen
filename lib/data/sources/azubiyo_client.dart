/// azubiyo.de, an Ausbildung and Duales-Studium portal. There is no public
/// API: the client reads the server-rendered first result page of the
/// AngularJS search (robots.txt allows /stellenmarkt/ and /stellenanzeigen/).
///
/// `GET https://www.azubiyo.de/stellenmarkt/?subject=<keyword>&location=<city>&radius=<km>`
/// lists 15 postings per page (`&page=2` is the next; only page 1 is read:
/// the relevance is mixed with unrelated postings by page 2). The location
/// must be the city NAME: a PLZ is misread by the site. `keywords=` and
/// `location=` alone do not filter, `subject=` does.
///
/// Markup relied on: `ul#job-search-job-list > li` cards with
/// `div#j<CHIFFRE>` (the posting id), `a[href^=/stellenanzeigen/]`, the
/// title in `span.h3`, the company in the next `span.text-secondary`, and
/// `li` items with the start date (`01.08.2027`), the place
/// (`20457 Hamburg`, `... (u.a.)` for several) and sometimes a salary or
/// "Video". "Leider sind für deine Suchanfrage aktuell keine Stellen
/// verfügbar" means nothing was found, although 15 unrelated "suggested"
/// cards are still rendered then: they are ignored.
library;

import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:html/dom.dart' as dom;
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

/// The postings of a result page and how many cards it had.
typedef _Page = ({List<_Item> items, int cards});

class AzubiyoClient {
  AzubiyoClient(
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

  static const _base = 'https://www.azubiyo.de';
  static const _listTtl = Duration(hours: 24);
  static const _maxDistanceFactor = 1.2;
  static const _maxRadiusKm = 200;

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
    // A PLZ is misread by the site (20095 -> Passau): the name, if any.
    final where = city.name.trim().isEmpty ? plz : city.name.trim();
    final key =
        'azubiyo:list1:${kw.toLowerCase().replaceAll(RegExp(r'\s+'), ' ')}|'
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

    final radius = radiusKm.clamp(1, _maxRadiusKm);
    final page = await _page(kw, where, radius);
    final items = <String, _Item>{};
    for (final i in page.items) {
      items.putIfAbsent(i.id, () => i);
    }

    final typed = <(_Item, VacancyType)>[
      for (final i in items.values)
        if (classifyTrainingTitle(i.title) case final t? when types.contains(t))
          (i, t),
    ];
    final (result, geocoded) = await _vacancies(typed, city, radiusKm);
    if (geocoded) {
      await _writeCache(key, [for (final v in result) v.toJson()], _listTtl);
    }
    return result;
  }

  Future<_Page> _page(String kw, String where, int radius) async {
    final body = await _gate.run(
      () => limitedRetry(
        () async => (await _dio.get<String>(
          '$_base/stellenmarkt/',
          queryParameters: {
            if (kw.isNotEmpty) 'subject': kw,
            'location': where,
            'radius': radius,
          },
          options: Options(responseType: ResponseType.plain),
        )).data,
        retryIf: isTransientDioError,
      ),
    );
    final page = await _parseInBackground(body ?? '');
    if (page == null) {
      throw const ParseFailed('azubiyo.de: results not recognised');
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
          refId: 'azubiyo:${i.id}',
          source: SourceKind.azubiyo,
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
/// found" text are there, or when cards are there but none can be read. On a
/// "nothing found" page the unrelated suggested cards are ignored.
_Page? _parseResults(String body) {
  final doc = html.parse(body);
  final nothingFound = _clean(doc.body?.text).contains(
    'Leider sind für deine Suchanfrage aktuell keine Stellen verfügbar',
  );
  final cards = nothingFound
      ? const <dom.Element>[]
      : doc.querySelectorAll('ul#job-search-job-list > li');
  if (cards.isEmpty) return nothingFound ? (items: [], cards: 0) : null;

  final base = Uri.parse(AzubiyoClient._base);
  final items = <_Item>[];
  for (final c in cards) {
    final title = _clean(c.querySelector('span.h3')?.text);
    final a = c.querySelector('a[href^="/stellenanzeigen/"]');
    final uri = Uri.tryParse((a?.attributes['href'] ?? '').trim());
    if (title.isEmpty || a == null || uri == null) continue;
    final divId = c.querySelector('div[id^="j"]')?.id ?? '';
    final slugId = RegExp(r'_([0-9a-z]+)/?$').firstMatch(uri.path)?.group(1);
    final id = divId.length > 1 ? divId.substring(1) : slugId?.toUpperCase();
    if (id == null || id.isEmpty) continue;
    final texts = [
      for (final li in c.querySelectorAll('ul li')) _clean(li.text),
    ];
    String dateText = '';
    final others = <String>[];
    for (final t in texts) {
      if (t.isEmpty || t.contains('€') || t == 'Video') continue;
      if (_dateOnly.hasMatch(t)) {
        if (dateText.isEmpty) dateText = t;
      } else {
        others.add(t);
      }
    }
    final place = others.firstWhere(
      (t) => RegExp(r'^\d{5}\s').hasMatch(t),
      orElse: () => others.isEmpty ? '' : others.first,
    );
    items.add((
      id: id,
      title: title,
      company: _clean(c.querySelector('span.text-secondary')?.text),
      place: _placeText(place),
      start: _date(dateText),
      url: base.resolveUri(uri).toString(),
    ));
  }
  if (items.isEmpty) return null;
  return (items: items, cards: cards.length);
}

/// "22083 Hamburg (u.a.)" -> "22083 Hamburg"; the placeholder PLZ "00000" is
/// dropped.
String _placeText(String s) => s
    .replaceFirst(RegExp(r'\s*\(u\.a\.\)$'), '')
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
