import 'dart:async';

import 'package:dio/dio.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/data/sources/html_source.dart';
import 'package:jobstellen/domain/models.dart';

/// Geocoding: city autocomplete limited to Germany, free-text geocoding and
/// reverse geocoding. Keyless.
///
/// Photon (komoot) first. When it does not answer (it can be down for hours)
/// the client switches to fallbacks for [photonPause], so neither the city
/// field nor a search waits for it again and again:
/// - Open-Meteo geocoding (GeoNames places, prefix search) for city names
///   and the place part of addresses ("20457 Hamburg" → Hamburg);
/// - Nominatim (OpenStreetMap), one request at a time and at most one per
///   second as its usage policy asks, for a complete PLZ and for reverse
///   geocoding. Never for autocomplete, which that policy forbids.
class PhotonClient {
  PhotonClient(
    this._dio,
    this._cache, {
    DateTime Function() now = DateTime.now,
    Future<void> Function(Duration) delay = Future.delayed,
  }) : _now = now,
       _nominatimGate = SequentialGate(delay: delay, now: now);

  final Dio _dio;
  final CacheStore _cache;
  final DateTime Function() _now;
  final SequentialGate _nominatimGate;

  static const _base = 'https://photon.komoot.io';
  static const _openMeteo = 'https://geocoding-api.open-meteo.com/v1/search';
  static const _nominatim = 'https://nominatim.openstreetmap.org';
  static const _bbox = '5.87,47.27,15.04,55.06';
  static const _suggestTtl = Duration(hours: 24);
  static const _geocodeTtl = Duration(days: 30);

  /// Fallback results are coarser (town level): kept only a day.
  static const _fallbackTtl = Duration(days: 1);

  /// Longest wait for one Photon answer, retries included.
  static const photonTimeout = Duration(seconds: 4);

  /// How long Photon is skipped after it failed to answer.
  static const photonPause = Duration(minutes: 10);

  DateTime? _photonDownUntil;

  /// Whether Photon is skipped right now (it failed recently).
  bool get _photonPaused {
    final until = _photonDownUntil;
    return until != null && _now().isBefore(until);
  }

  Future<List<CityPoint>> suggestCities(String q, {String lang = 'de'}) async {
    final query = _normalize(q);
    if (query.length < 2) return [];
    final isDigits = RegExp(r'^\d{4,5}$').hasMatch(query);
    final key = 'photon:suggest:$lang:$query';
    final cached = await _readCache(key);
    if (cached is List) {
      try {
        return cached
            .map((e) => CityPoint.fromJson((e as Map).cast<String, dynamic>()))
            .toList();
      } catch (_) {
        // corrupt row: treat as miss
      }
    }
    final photon = await _photon('$_base/api/', {
      'q': q.trim(),
      'lang': lang,
      'limit': 8,
      if (!isDigits) 'layer': ['city'],
      'bbox': _bbox,
    });
    final List<CityPoint> result;
    final Duration ttl;
    if (photon.ok) {
      final seen = <String>{};
      result = [
        for (final p in _parse(photon.data, onlyPostcodes: isDigits))
          if (seen.add('${p.name}|${p.plz ?? ''}')) p,
      ];
      ttl = _suggestTtl;
    } else if (isDigits) {
      // A whole PLZ is one lookup; a partial one can't be completed.
      final p = query.length == 5 ? await _nominatimPostcode(query) : null;
      result = [?p];
      ttl = _fallbackTtl;
    } else {
      result = await _openMeteoPlaces(q.trim());
      ttl = _fallbackTtl;
    }
    await _writeCache(key, result.map((e) => e.toJson()).toList(), ttl);
    return result;
  }

  Future<CityPoint?> geocode(String text) async {
    final query = _normalize(text);
    if (query.isEmpty) return null;
    final key = 'photon:geocode:$query';
    final cached = await _readCache(key);
    if (cached is Map) {
      try {
        return CityPoint.fromJson(cached.cast<String, dynamic>());
      } catch (_) {
        // corrupt row: treat as miss
      }
    }
    final photon = await _photon('$_base/api/', {
      'q': text.trim(),
      'lang': 'de',
      'limit': 1,
      'bbox': _bbox,
    });
    final CityPoint? first;
    final Duration ttl;
    if (photon.ok) {
      first = _parse(photon.data).firstOrNull;
      ttl = _geocodeTtl;
    } else {
      first = await _fallbackGeocode(text);
      ttl = _fallbackTtl;
    }
    if (first != null) await _writeCache(key, first.toJson(), ttl);
    return first;
  }

  Future<CityPoint?> reverse(double lat, double lon) async {
    final photon = await _photon('$_base/reverse', {
      'lat': lat,
      'lon': lon,
      'lang': 'de',
    });
    if (photon.ok) return _parse(photon.data, preferCity: true).firstOrNull;
    final data = await _nominatimGet('/reverse', {
      'lat': lat,
      'lon': lon,
      'format': 'jsonv2',
      'zoom': 10,
      'addressdetails': 1,
    });
    return parseNominatimPlace(data);
  }

  String _normalize(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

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
      // a cache failure must not lose the answer
    }
  }

  Future<Object?> _get(String url, Map<String, dynamic> params) {
    return limitedRetry(
      () async => (await _dio.get<Object?>(url, queryParameters: params)).data,
      retryIf: isTransientDioError,
    );
  }

  /// A Photon request; `ok` is false when Photon did not answer (it is then
  /// skipped for [photonPause]) or answered with an error.
  Future<({bool ok, Object? data})> _photon(
    String url,
    Map<String, dynamic> params,
  ) async {
    if (_photonPaused) return (ok: false, data: null);
    try {
      return (ok: true, data: await _get(url, params).timeout(photonTimeout));
    } catch (e) {
      if (e is TimeoutException || isTransientDioError(e)) {
        _photonDownUntil = _now().add(photonPause);
      }
      return (ok: false, data: null);
    }
  }

  Future<List<CityPoint>> _openMeteoPlaces(String name, {int count = 8}) async {
    final data = await _get(_openMeteo, {
      'name': name,
      'count': count,
      // German names: they are what the job sites understand.
      'language': 'de',
      'countryCode': 'DE',
      'format': 'json',
    });
    return parseOpenMeteoPlaces(data);
  }

  Future<Object?> _nominatimGet(String path, Map<String, dynamic> params) =>
      _nominatimGate.run(() => _get('$_nominatim$path', params));

  Future<CityPoint?> _nominatimPostcode(String plz) async {
    final data = await _nominatimGet('/search', {
      'postalcode': plz,
      'country': 'de',
      'format': 'jsonv2',
      'limit': 1,
      'addressdetails': 1,
    });
    return parseNominatimPlace(data is List ? data.firstOrNull : null);
  }

  /// Town-level coordinates for a place or an address: the town after a
  /// PLZ ("Musterweg 1, 20095 Hamburg" → Hamburg), else the first part
  /// ("Hamburg, Germany" → Hamburg); a bare PLZ goes to Nominatim.
  Future<CityPoint?> _fallbackGeocode(String text) async {
    final t = text.replaceAll(RegExp(r'\([^)]*\)'), ' ').trim();
    final m = RegExp(r'\b(\d{5})\b\s*([^,\d][^,]*)?').firstMatch(t);
    final plz = m?.group(1);
    final town = (m?.group(2) ?? (m == null ? t.split(',').first : ''))
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (town.length >= 2) {
      final p = (await _openMeteoPlaces(town, count: 1)).firstOrNull;
      if (p != null) {
        return plz == null
            ? p
            : CityPoint(
                name: p.name,
                plz: plz,
                state: p.state,
                lat: p.lat,
                lon: p.lon,
              );
      }
    }
    return plz == null ? null : _nominatimPostcode(plz);
  }

  /// Maps DE features to [CityPoint]s. Postcode features (and, for reverse
  /// geocoding, street-level ones) are named after `properties.city`.
  List<CityPoint> _parse(
    Object? data, {
    bool preferCity = false,
    bool onlyPostcodes = false,
  }) {
    if (data is! Map) return [];
    final features = data['features'];
    if (features is! List) return [];
    final out = <CityPoint>[];
    for (final f in features) {
      if (f is! Map) continue;
      final props = f['properties'];
      final coords = (f['geometry'] as Map?)?['coordinates'];
      if (props is! Map || coords is! List || coords.length < 2) continue;
      if (props['countrycode'] != 'DE') continue;
      final name = props['name'] as String?;
      final city = props['city'] as String?;
      final isPostcode =
          props['osm_value'] == 'postcode' || props['type'] == 'postcode';
      if (onlyPostcodes && !isPostcode) continue;
      final plz = (props['postcode'] as String?) ?? (isPostcode ? name : null);
      final resolved = (preferCity || isPostcode) ? (city ?? name) : name;
      if (resolved == null) continue;
      out.add(
        CityPoint(
          name: resolved,
          plz: plz,
          state: props['state'] as String?,
          lat: (coords[1] as num).toDouble(),
          lon: (coords[0] as num).toDouble(),
        ),
      );
    }
    return out;
  }
}

/// Towns and villages of an Open-Meteo geocoding answer, in its order
/// (largest match first). City districts and historic or abandoned places are
/// left out; the PLZ is kept only when the place has exactly one.
List<CityPoint> parseOpenMeteoPlaces(Object? data) {
  if (data is! Map) return [];
  final results = data['results'];
  if (results is! List) return [];
  final seen = <String>{};
  final out = <CityPoint>[];
  for (final r in results) {
    if (r is! Map || r['country_code'] != 'DE') continue;
    final code = r['feature_code'] as String? ?? '';
    if (!code.startsWith('PPL') ||
        const {'PPLX', 'PPLH', 'PPLQ', 'PPLW', 'PPLCH'}.contains(code)) {
      continue;
    }
    final name = r['name'] as String?;
    final lat = (r['latitude'] as num?)?.toDouble();
    final lon = (r['longitude'] as num?)?.toDouble();
    if (name == null || lat == null || lon == null) continue;
    final postcodes = r['postcodes'];
    final state = r['admin1'] as String?;
    if (!seen.add('$name|$state')) continue;
    out.add(
      CityPoint(
        name: name,
        plz: postcodes is List && postcodes.length == 1
            ? '${postcodes.single}'
            : null,
        state: state,
        lat: lat,
        lon: lon,
      ),
    );
  }
  return out;
}

/// A Nominatim `search`/`reverse` result (jsonv2 with addressdetails) as the
/// town it lies in; null when it is not in Germany or has no town.
CityPoint? parseNominatimPlace(Object? r) {
  if (r is! Map) return null;
  final a = r['address'];
  if (a is! Map || (a['country_code'] as String?)?.toLowerCase() != 'de') {
    return null;
  }
  final name =
      (a['city'] ?? a['town'] ?? a['village'] ?? a['municipality']) as String?;
  final lat = double.tryParse('${r['lat']}');
  final lon = double.tryParse('${r['lon']}');
  if (name == null || lat == null || lon == null) return null;
  return CityPoint(
    name: name,
    plz: a['postcode'] as String?,
    state: a['state'] as String?,
    lat: lat,
    lon: lon,
  );
}
