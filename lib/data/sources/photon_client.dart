import 'package:dio/dio.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/domain/models.dart';

/// Photon (komoot) geocoder: city autocomplete limited to Germany,
/// free-text geocoding and reverse geocoding. Keyless.
class PhotonClient {
  PhotonClient(this._dio, this._cache);

  final Dio _dio;
  final CacheStore _cache;

  static const _base = 'https://photon.komoot.io';
  static const _bbox = '5.87,47.27,15.04,55.06';
  static const _suggestTtl = Duration(hours: 24);
  static const _geocodeTtl = Duration(days: 30);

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
    final data = await _get('$_base/api/', {
      'q': q.trim(),
      'lang': lang,
      'limit': 8,
      if (!isDigits) 'layer': ['city'],
      'bbox': _bbox,
    });
    final seen = <String>{};
    final result = <CityPoint>[];
    for (final p in _parse(data, onlyPostcodes: isDigits)) {
      if (seen.add('${p.name}|${p.plz ?? ''}')) result.add(p);
    }
    await _cache.putJson(
      key,
      result.map((e) => e.toJson()).toList(),
      _suggestTtl,
    );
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
    final data = await _get('$_base/api/', {
      'q': text.trim(),
      'lang': 'de',
      'limit': 1,
      'bbox': _bbox,
    });
    final first = _parse(data).firstOrNull;
    if (first != null) {
      await _cache.putJson(key, first.toJson(), _geocodeTtl);
    }
    return first;
  }

  Future<CityPoint?> reverse(double lat, double lon) async {
    final data = await _get('$_base/reverse', {
      'lat': lat,
      'lon': lon,
      'lang': 'de',
    });
    return _parse(data, preferCity: true).firstOrNull;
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

  Future<Object?> _get(String url, Map<String, dynamic> params) {
    return limitedRetry(
      () async => (await _dio.get<Object?>(url, queryParameters: params)).data,
      retryIf: isTransientDioError,
    );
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
