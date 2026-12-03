/// ausbildung.de, a large Ausbildung portal. There is no public API: the
/// client reads the public, server-rendered search result pages (robots.txt
/// allows /suche/).
///
/// `GET https://www.ausbildung.de/suche/?search=<keyword>|<city>&radius=<km>`
/// lists 20 postings per page, sorted by relevance; `&from=20` is the next
/// page. Requests run strictly one at a time, at least 1 s apart, at most two
/// pages per search.
///
/// Markup relied on (CSS class names are hashed and change, so only
/// `data-testid` attributes and link paths are used):
/// - `[data-testid=search-result-title]`: "8 freie Ausbildungsplätze";
///   `[data-testid=search-result-empty-title]` when nothing was found;
/// - per posting `[data-testid=jp-card]` with `jp-title`, `jp-customer`
///   (`bei <company>`), `jp-branches` ("20537 Hamburg + 1 weiterer"),
///   `jp-starting-at` ("01.08.2027") and a link to
///   `/stellen/<slug>-<vacancy uuid>/`.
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

/// The postings of a result page, how many cards it had and the count in
/// its headline (0 on a "nothing found" page, `null` when unreadable).
typedef _Page = ({List<_Item> items, int cards, int? total});

class AusbildungDeClient {
  AusbildungDeClient(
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

  static const _base = 'https://www.ausbildung.de';
  static const _pageSize = 20;
  static const _maxPages = 2;
  static const _listTtl = Duration(hours: 24);
  static const _maxDistanceFactor = 1.2;
  static const _maxRadiusKm = 500;

  /// Postings of the [types] within [radiusKm] of [city]; empty when the
  /// site finds nothing. [ParseFailed] when a result page's markup changed.
  /// Results with geocoding failures, a cut-off geocoding budget or a failed
  /// page 2 are returned but not cached.
  Future<List<Vacancy>> search({
    String? keyword,
    required CityPoint city,
    required int radiusKm,
    required TypeFilter types,
  }) async {
    final kw = (keyword ?? '').replaceAll('|', ' ').trim();
    final where = (city.name.trim().isEmpty ? city.plz ?? '' : city.name)
        .replaceAll('|', ' ')
        .trim();
    final key =
        'adde:list:${kw.toLowerCase().replaceAll(RegExp(r'\s+'), ' ')}|'
        '${city.name}|${city.plz ?? ''}|'
        '${city.lat.toStringAsFixed(2)},${city.lon.toStringAsFixed(2)}|'
        '$radiusKm|${types.name}';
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
    final items = <String, _Item>{};
    var complete = true;
    for (var n = 1; n <= _maxPages; n++) {
      _Page page;
      try {
        page = await _page((n - 1) * _pageSize, '$kw|$where', radius);
      } catch (e) {
        if (n == 1 || e is ParseFailed) rethrow;
        complete = false; // keep page 1, but do not cache a partial result
        break;
      }
      // A page past the end has the headline but no cards; on page 1 that
      // means the cards (or the headline's count) are no longer recognised,
      // unless the site says it found nothing.
      if (n == 1 && page.cards == 0 && page.total != 0) {
        throw const ParseFailed('ausbildung.de: no result cards found');
      }
      for (final i in page.items) {
        items.putIfAbsent(i.id, () => i);
      }
      if (page.cards < _pageSize) break;
    }

    final typed = <(_Item, VacancyType)>[
      for (final i in items.values)
        if (classifyTrainingTitle(i.title) case final t? when _wanted(t, types))
          (i, t),
    ];
    final (result, geocoded) = await _vacancies(typed, city, radiusKm);
    if (complete && geocoded) {
      await _writeCache(key, [for (final v in result) v.toJson()], _listTtl);
    }
    return result;
  }

  Future<_Page> _page(int from, String search, int radius) async {
    final body = await _gate.run(
      () => limitedRetry(
        () async => (await _dio.get<String>(
          '$_base/suche/',
          queryParameters: {
            'search': search,
            'radius': radius,
            if (from > 0) 'from': from,
          },
          options: Options(responseType: ResponseType.plain),
        )).data,
        retryIf: isTransientDioError,
      ),
    );
    final page = await _parseInBackground(body ?? '');
    if (page == null) {
      throw const ParseFailed('ausbildung.de: results not recognised');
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
          refId: 'adde:${i.id}',
          source: SourceKind.ausbildungde,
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

bool _wanted(VacancyType t, TypeFilter types) => switch (types) {
  TypeFilter.both => true,
  TypeFilter.ausbildung => t == VacancyType.ausbildung,
  TypeFilter.praktikum => t == VacancyType.praktikum,
};

/// [_parseResults] in a background isolate (pages are about 200 KB). A
/// top-level function, so the closure captures nothing but [body].
Future<_Page?> _parseInBackground(String body) =>
    Isolate.run(() => _parseResults(body));

String _clean(String? s) => (s ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();

final _uuidAtEnd = RegExp(
  r'([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})/?$',
);

/// The postings of a result page; `null` when neither cards nor the results
/// headline are found, or when cards are there but none can be read.
_Page? _parseResults(String body) {
  final doc = html.parse(body);
  final headline = doc.querySelector('[data-testid="search-result-title"]');
  final nothingFound =
      doc.querySelector('[data-testid="search-result-empty-title"]') != null;
  final cards = doc.querySelectorAll('[data-testid="jp-card"]');
  if (cards.isEmpty && headline == null && !nothingFound) return null;

  final base = Uri.parse(AusbildungDeClient._base);
  final items = <_Item>[];
  for (final c in cards) {
    final title = _clean(c.querySelector('[data-testid="jp-title"]')?.text);
    final href = c.querySelector('a[href*="/stellen/"]')?.attributes['href'];
    final uri = href == null ? null : Uri.tryParse(href.trim());
    if (title.isEmpty || uri == null) continue;
    final path = uri.path;
    final slug = path
        .replaceFirst(RegExp(r'^.*/stellen/'), '')
        .replaceAll('/', '');
    final id = _uuidAtEnd.firstMatch(path)?.group(1) ?? slug;
    if (id.isEmpty) continue;
    items.add((
      id: id,
      title: title,
      company: _clean(c.querySelector('[data-testid="jp-customer"]')?.text)
          .replaceFirst(RegExp(r'^bei\s+'), ''),
      place: _placeText(
        _clean(c.querySelector('[data-testid="jp-branches"]')?.text),
      ),
      start: _date(
        _clean(c.querySelector('[data-testid="jp-starting-at"]')?.text),
      ),
      url: base.resolveUri(uri).toString(),
    ));
  }
  if (cards.isNotEmpty && items.isEmpty) return null;

  final total = nothingFound
      ? 0
      : int.tryParse(
          RegExp(r'\d+').firstMatch(_clean(headline?.text))?.group(0) ?? '',
        );
  return (items: items, cards: cards.length, total: total);
}

/// "22529 Hamburg + 1 weiterer" -> "22529 Hamburg"; the placeholder PLZ
/// "00000" some postings carry is dropped.
String _placeText(String branches) => branches
    .replaceFirst(RegExp(r'\s*\+\s*\d+\s+weitere[r]?$'), '')
    .replaceFirst(RegExp(r'^00000\s+'), '')
    .trim();

/// "01.08.2027" or "ab 01.08.2027" -> 2027-08-01; `null` for anything else
/// ("sofort") and for impossible dates ("31.02.2027").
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
