/// IHK Azubi-Stellenmarkt (the chambers' apprenticeship exchange, embedded in
/// meine-ausbildung-in-deutschland.de). There is no API: the client reads the
/// public result pages of https://ihk-azubi-stellenmarkt.indexinternet.de/.
///
/// Requests, strictly one at a time and at least 1 s apart:
/// 1. `POST ajax.php` with `action=geopost`, `stellenmarkt=D` and
///    `text=<plz or lowercased, URI-encoded name>`: the site's place
///    suggestions as `<option value="id_ort=29162">` elements labelled
///    `Stadt Hamburg [Hamburg]`; cached 30 days.
/// 2. `GET index.php` with `page`, `jobs` (keyword), `id_geopost_eo` (place
///    id), `umkreis_eo` (km) and `id_geopost_name` (place label) for page 1
///    and, if page 1 links to a next page, page 2; 20 ads per page.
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
  String region,
  String url,
});

typedef _Page = ({List<_Item> items, bool hasNext});

/// A place as the site knows it: `id_ort=29162` / `Stadt Hamburg [Hamburg]`.
typedef _Place = ({String id, String name});

class IhkClient {
  IhkClient(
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

  static const _base = 'https://ihk-azubi-stellenmarkt.indexinternet.de';
  static const _maxPages = 2;
  static const _listTtl = Duration(hours: 24);
  static const _placeTtl = Duration(days: 30);
  static const _maxDistanceFactor = 1.2;

  /// The site's largest radius option.
  static const _maxRadiusKm = 100;

  /// Place kinds the site applies a radius to.
  static const _radiusKinds = ['id_ort=', 'id_plz=', 'id_ortsteil_2='];

  /// Ausbildung (or, by title, Praktikum) ads within [radiusKm] of [city];
  /// empty when the site does not know the place. [ParseFailed] when a result
  /// page's markup changed. Results with geocoding failures or a cut-off
  /// geocoding budget are returned but not cached.
  Future<List<Vacancy>> search({
    String? keyword,
    required CityPoint city,
    required int radiusKm,
  }) async {
    final kw = keyword?.trim() ?? '';
    final key =
        'ihk:list2:$kw|${city.name}|${city.plz ?? ''}|'
        '${city.lat.toStringAsFixed(2)},${city.lon.toStringAsFixed(2)}|'
        '$radiusKm';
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

    final place = await _place(city);
    if (place == null) return [];
    final radius = radiusKm.clamp(1, _maxRadiusKm);
    final items = <String, _Item>{};
    var complete = true;
    for (var n = 1; n <= _maxPages; n++) {
      _Page page;
      try {
        page = await _page(n, kw, place, radius);
      } catch (e) {
        if (n == 1 || e is ParseFailed) rethrow;
        complete = false; // keep page 1, but do not cache a partial result
        break;
      }
      for (final i in page.items) {
        items.putIfAbsent(i.id, () => i);
      }
      if (!page.hasNext) break;
    }

    final (result, geocoded) = await _vacancies(items.values, city, radiusKm);
    if (complete && geocoded) {
      await _writeCache(key, [for (final v in result) v.toJson()], _listTtl);
    }
    return result;
  }

  /// The site's place for [city]: by PLZ when known, else by name.
  Future<_Place?> _place(CityPoint city) async {
    final plz = RegExp(r'\d{5}').firstMatch(city.plz ?? '')?.group(0);
    final name = city.name.trim();
    if (plz != null) {
      final p = await _lookupPlace(plz, plz);
      if (p != null) return p;
    }
    if (name.isEmpty) return null;
    // Encoded like the site's own script does it.
    return _lookupPlace(Uri.encodeComponent(name).toLowerCase(), name);
  }

  Future<_Place?> _lookupPlace(String text, String wanted) async {
    final key = 'ihk:geopost:$text';
    final cached = await _readCache(key);
    if (cached is Map && cached['id'] is String && cached['name'] is String) {
      return (id: cached['id'] as String, name: cached['name'] as String);
    }
    final body = await _gate.run(
      () => limitedRetry(
        () async => (await _dio.post<String>(
          '$_base/ajax.php',
          data: {'action': 'geopost', 'stellenmarkt': 'D', 'text': text},
          options: Options(
            contentType: Headers.formUrlEncodedContentType,
            responseType: ResponseType.plain,
          ),
        )).data,
        retryIf: isTransientDioError,
      ),
    );
    final place = _choosePlace(body ?? '', wanted);
    if (place != null) {
      await _writeCache(key, {'id': place.id, 'name': place.name}, _placeTtl);
    }
    return place;
  }

  /// The suggestion whose name is [wanted] (ignoring "Stadt " and the
  /// "[district]" suffix), else the first one a radius applies to.
  _Place? _choosePlace(String body, String wanted) {
    String head(String label) => label
        .replaceFirst(RegExp(r'\s*\[.*\]\s*$'), '')
        .replaceFirst(RegExp(r'^(Stadt|Gemeinde|Markt)\s+'), '')
        .trim()
        .toLowerCase();

    _Place? fallback;
    for (final o in html.parseFragment(body).querySelectorAll('option')) {
      final id = o.attributes['value']?.trim() ?? '';
      if (!_radiusKinds.any(id.startsWith)) continue;
      final p = (id: id, name: o.text.trim());
      if (head(p.name) == wanted.toLowerCase()) return p;
      fallback ??= p;
    }
    return fallback;
  }

  Future<_Page> _page(int n, String keyword, _Place place, int radius) async {
    final body = await _gate.run(
      () => limitedRetry(
        () async => (await _dio.get<String>(
          '$_base/index.php',
          queryParameters: {
            'page': n,
            'jobs': keyword,
            'id_geopost_eo': place.id,
            'umkreis_eo': radius,
            'id_geopost_name': place.name,
          },
          options: Options(responseType: ResponseType.plain),
        )).data,
        retryIf: isTransientDioError,
      ),
    );
    final page = await _parseInBackground(body ?? '');
    if (page == null) {
      throw const ParseFailed('IHK: results container not found');
    }
    return page;
  }

  /// [items] as vacancies with coordinates from Photon; those farther than
  /// 1.2 x [radiusKm] are dropped, those that cannot be geocoded are kept.
  /// Places are geocoded by [geocodeWithBudget] within [_geocodeBudget];
  /// after a batch with a failure (Photon unreachable) or when the budget runs
  /// out, the rest stay without coordinates and `geocoded` is false.
  Future<(List<Vacancy>, bool geocoded)> _vacancies(
    Iterable<_Item> items,
    CityPoint city,
    int radiusKm,
  ) async {
    final places = {for (final i in items) i: _placeText(i.region)};
    final (points: geo, :geocoded) = await geocodeWithBudget(
      _photon,
      places.values,
      budget: _geocodeBudget,
    );

    final max = radiusKm * _maxDistanceFactor;
    final out = <Vacancy>[];
    for (final MapEntry(key: i, value: place) in places.entries) {
      final point = geo[place];
      final distance = point == null
          ? null
          : haversineKm(city.lat, city.lon, point.lat, point.lon);
      if (distance != null && distance > max) continue;
      out.add(
        Vacancy(
          refId: 'ihk:${i.id}',
          source: SourceKind.ihk,
          type: _type(i.title),
          title: i.title,
          companyName: i.company,
          lat: point?.lat,
          lon: point?.lon,
          address: place.isEmpty ? null : place,
          distanceKm: distance,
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

/// Praktikum when the title says so and does not mention an Ausbildung;
/// otherwise Ausbildung, as the site is an apprenticeship exchange.
VacancyType _type(String title) =>
    classifyTrainingTitle(title) ?? VacancyType.ausbildung;

const _states = {
  'baden-württemberg',
  'bayern',
  'berlin',
  'brandenburg',
  'bremen',
  'hamburg',
  'hessen',
  'mecklenburg-vorpommern',
  'niedersachsen',
  'nordrhein-westfalen',
  'rheinland-pfalz',
  'saarland',
  'sachsen',
  'sachsen-anhalt',
  'schleswig-holstein',
  'thüringen',
};

const _countries = {'germany', 'deutschland', 'de'};

/// "20537 Hamburg Hamburg" -> "20537 Hamburg", "Hamburg Germany 22297" ->
/// "22297 Hamburg", "21635 Jork Niedersachsen" -> "21635 Jork": the PLZ
/// first, without country and trailing state.
String _placeText(String region) {
  final words = [
    for (final w in region.split(RegExp(r'\s+')))
      if (w.isNotEmpty && !_countries.contains(w.toLowerCase())) w,
  ];
  final plz = words.where(RegExp(r'^\d{5}$').hasMatch).firstOrNull;
  final rest = [
    for (final w in words)
      if (w != plz) w,
  ];
  if (rest.length > 1 && _states.contains(rest.last.toLowerCase())) {
    rest.removeLast();
  }
  return [?plz, ...rest].join(' ');
}

/// [_parseResults] in a background isolate (pages are about 100 KB). A
/// top-level function, so the closure captures nothing but [body].
Future<_Page?> _parseInBackground(String body) =>
    Isolate.run(() => _parseResults(body));

String _clean(String? s) => (s ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();

/// The ads of a result page and whether it links to a next page; `null` when
/// the results container is missing or its content is not recognised.
_Page? _parseResults(String body) {
  final doc = html.parse(body);
  final jobs = doc.querySelector('div.jobs');
  if (jobs == null) return null;
  final base = Uri.parse('${IhkClient._base}/');
  final items = <_Item>[];
  for (final s in jobs.querySelectorAll('section.job')) {
    final a = s.querySelector('.job_title a');
    final href = a?.attributes['href']?.trim();
    final uri = href == null ? null : Uri.tryParse(href);
    final id = uri?.queryParameters['anzeige']?.trim() ?? '';
    final title = _clean(a?.text);
    if (uri == null || id.isEmpty || title.isEmpty) continue;
    items.add((
      id: id,
      title: title,
      company: _clean(s.querySelector('.firma')?.text),
      region: _clean(s.querySelector('.job-region')?.text),
      url: uri.hasScheme ? href! : base.resolveUri(uri).toString(),
    ));
  }
  if (items.isEmpty &&
      jobs.querySelector('.keine_treffer') == null &&
      jobs.children.isNotEmpty) {
    return null;
  }
  final hasNext =
      doc.querySelector('div.paging li.paging-nav.forward a') != null;
  return (items: items, hasNext: hasNext);
}
