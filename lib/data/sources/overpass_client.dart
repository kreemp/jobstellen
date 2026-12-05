import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/domain/models.dart';

const defaultMirrors = <String>[
  'https://overpass-api.de/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
];

/// Tag filters that find employers for an Initiativbewerbung.
/// An empty `values` list means "any value".
const defaultCompanyFilters = <OsmTagFilter>[
  OsmTagFilter(key: 'office', values: []),
  OsmTagFilter(key: 'craft', values: []),
  OsmTagFilter(key: 'company', values: []),
  OsmTagFilter(key: 'industrial', values: []),
  OsmTagFilter(
    key: 'amenity',
    values: ['clinic', 'dentist', 'doctors', 'pharmacy', 'kindergarten'],
  ),
  OsmTagFilter(key: 'healthcare', values: []),
];

/// Thrown when every Overpass mirror failed transiently.
class OverpassUnavailable implements Exception {
  const OverpassUnavailable([this.message = 'All Overpass mirrors failed']);

  final String message;

  @override
  String toString() => 'OverpassUnavailable: $message';
}

const _maxRadiusKm = 15;

/// Bodies above this size are decoded in a background isolate.
const _isolateDecodeBytes = 100 * 1024;

Future<Object?> _decode(String body) => body.length > _isolateDecodeBytes
    ? Isolate.run(() => jsonDecode(body))
    : Future.value(jsonDecode(body));

final _plainToken = RegExp(r'^[A-Za-z0-9_:\-]+$');

/// Plain tokens stay bare; anything else is quoted and escaped.
String _token(String v) {
  if (_plainToken.hasMatch(v)) return v;
  final escaped = v.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  return '"$escaped"';
}

/// Builds the Overpass QL query: one statement per filter value, every
/// statement requires a `name`.
String buildOverpassQuery(
  CityPoint c,
  int radiusM,
  List<OsmTagFilter> filters,
) {
  final around = 'around:$radiusM,${c.lat},${c.lon}';
  final statements = StringBuffer();
  for (final f in filters) {
    final key = _token(f.key);
    if (f.values.isEmpty) {
      statements.write('nwr($around)[name][$key];');
    } else {
      for (final v in f.values) {
        statements.write('nwr($around)[name][$key=${_token(v)}];');
      }
    }
  }
  return '[out:json][timeout:25];($statements);out center tags 400;';
}

class OverpassClient {
  OverpassClient(
    this._dio,
    this._cache, {
    this._mirrors = defaultMirrors,
    this._delay = Future.delayed,
    this._now = DateTime.now,
  });

  final Dio _dio;
  final CacheStore _cache;
  final List<String> _mirrors;
  final Future<void> Function(Duration) _delay;
  final DateTime Function() _now;

  /// How long a mirror that failed is tried only after the others.
  static const mirrorPause = Duration(minutes: 10);

  /// A server that does not accept the connection by then is down; the
  /// search budget is better spent on the next mirror.
  static const _connectTimeout = Duration(seconds: 4);

  /// A request cancelled after this long counts as a hanging mirror.
  static const _slowCancel = Duration(seconds: 8);

  /// Mirror → until when it goes last.
  final _pausedUntil = <String, DateTime>{};

  /// The mirrors in order, those that failed recently last.
  List<String> get _order {
    final now = _now();
    bool paused(String m) => _pausedUntil[m]?.isAfter(now) ?? false;
    return [
      ..._mirrors.where((m) => !paused(m)),
      ..._mirrors.where(paused),
    ];
  }

  static const _ttl = Duration(hours: 24);
  // Overpass aborts server-side at 25 s, so wait a little longer than the
  // default 15 s receive timeout.
  static const _receiveTimeout = Duration(seconds: 30);
  static const _transientStatuses = {429, 502, 503, 504};
  static const _categoryKeys = [
    'craft',
    'shop',
    'amenity',
    'office',
    'healthcare',
    'tourism',
    'industrial',
  ];

  Future<List<OsmPlace>> places({
    required CityPoint center,
    required int radiusKm,
    List<OsmTagFilter>? filters,
    CancelToken? cancelToken,
  }) async {
    final f = filters ?? defaultCompanyFilters;
    if (f.isEmpty) return const [];
    final radiusM = min(radiusKm, _maxRadiusKm) * 1000;
    final key = _cacheKey(center, radiusM, f);

    final cached = await _readCache(key);
    if (cached is List) {
      try {
        return cached
            .map((e) => OsmPlace.fromJson((e as Map).cast<String, dynamic>()))
            .toList();
      } catch (_) {
        // corrupt row: treat as miss
      }
    }

    final query = buildOverpassQuery(center, radiusM, f);
    final data = await _post(query, cancelToken);
    final result = _parse(data);
    try {
      await _cache.putJson(key, result.map((p) => p.toJson()).toList(), _ttl);
    } catch (_) {
      // a cache write failure must not discard a good result
    }
    return result;
  }

  /// Tries each mirror in order; transient failures wait 1 s, 2 s, 4 s...
  /// before the next mirror. Other errors (e.g. 400) are query bugs and throw.
  /// Each attempt holds a limiter slot; the waits between them do not.
  /// A cancelled [cancelToken] aborts the request in flight (or the wait)
  /// and stops: no further mirror is tried, the cancellation is thrown.
  Future<Map<dynamic, dynamic>> _post(
    String query,
    CancelToken? cancelToken,
  ) async {
    var failures = 0;
    final mirrors = _order;
    for (var i = 0; i < mirrors.length; i++) {
      _throwIfCancelled(cancelToken);
      final started = _now();
      try {
        final res = await globalLimiter.run(() {
          _throwIfCancelled(cancelToken);
          return _dio.post<String>(
            mirrors[i],
            data: 'data=${Uri.encodeQueryComponent(query)}',
            cancelToken: cancelToken,
            options: Options(
              contentType: Headers.formUrlEncodedContentType,
              responseType: ResponseType.plain,
              receiveTimeout: _receiveTimeout,
              connectTimeout: _connectTimeout,
            ),
          );
        });
        final body = await _decode(res.data ?? '');
        if (body is Map && _isUsable(body)) {
          _pausedUntil.remove(mirrors[i]);
          return body;
        }
        // error page, remark or not Overpass JSON: try the next mirror
      } on FormatException {
        // undecodable body: same as above
      } on DioException catch (e) {
        if (e.type == DioExceptionType.cancel &&
            _now().difference(started) >= _slowCancel) {
          // The search gave up waiting: this mirror hangs, ask it last.
          _pausedUntil[mirrors[i]] = _now().add(mirrorPause);
        }
        if (!_isTransient(e)) rethrow;
      }
      failures++;
      _pausedUntil[mirrors[i]] = _now().add(mirrorPause);
      if (i < mirrors.length - 1) {
        final wait = _delay(Duration(seconds: 1 << (failures - 1)));
        await (cancelToken == null
            ? wait
            : Future.any([wait, cancelToken.whenCancel]));
      }
    }
    throw const OverpassUnavailable();
  }

  void _throwIfCancelled(CancelToken? token) {
    if (token != null && token.isCancelled) throw token.cancelError!;
  }

  /// An overloaded server answers 200 with a runtime-error remark and
  /// empty or partial elements; that must not be taken as "no results".
  bool _isUsable(Map<dynamic, dynamic> body) {
    if (body['elements'] is! List) return false;
    final remark = body['remark'];
    return !(remark is String &&
        (remark.contains('runtime error') || remark.contains('out of memory')));
  }

  bool _isTransient(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return true;
      case DioExceptionType.badResponse:
        return _transientStatuses.contains(e.response?.statusCode);
      case DioExceptionType.cancel:
        return false; // stop: the caller gave up
      default:
        return false;
    }
  }

  List<OsmPlace> _parse(Map<dynamic, dynamic> data) {
    final elements = data['elements'];
    if (elements is! List) return const [];
    final out = <String, OsmPlace>{};
    for (final e in elements) {
      if (e is! Map) continue;
      final type = e['type'];
      final id = e['id'];
      final tags = e['tags'];
      if (type is! String || id == null || tags is! Map) continue;

      String? tag(String k) {
        final v = tags[k];
        if (v is! String) return null;
        final t = v.trim();
        return t.isEmpty ? null : t;
      }

      String? first(List<String> keys) {
        for (final k in keys) {
          final v = tag(k);
          if (v != null) return v;
        }
        return null;
      }

      final name = tag('name');
      if (name == null) continue;

      final coords = type == 'node' ? e : e['center'];
      if (coords is! Map) continue;
      final lat = coords['lat'];
      final lon = coords['lon'];
      if (lat is! num || lon is! num) continue;

      final placeId = '$type/$id';
      if (out.containsKey(placeId)) continue;
      out[placeId] = OsmPlace(
        id: placeId,
        name: name,
        lat: lat.toDouble(),
        lon: lon.toDouble(),
        website: first(['website', 'contact:website']),
        phone: first(['phone', 'contact:phone']),
        email: first(['email', 'contact:email']),
        address: _address(tag),
        categoryKey: _category(tag),
      );
    }
    return out.values.toList();
  }

  String? _address(String? Function(String) tag) {
    final street = [
      tag('addr:street'),
      tag('addr:housenumber'),
    ].whereType<String>().join(' ');
    final town = [
      tag('addr:postcode'),
      tag('addr:city'),
    ].whereType<String>().join(' ');
    final s = [street, town].where((p) => p.isNotEmpty).join(', ');
    return s.isEmpty ? null : s;
  }

  String? _category(String? Function(String) tag) {
    for (final k in _categoryKeys) {
      final v = tag(k);
      if (v != null) return '$k:$v';
    }
    return null;
  }

  String _cacheKey(CityPoint c, int radiusM, List<OsmTagFilter> filters) {
    final sig = filters.map((f) {
      final v = [...f.values]..sort();
      return '${f.key}=${v.join('|')}';
    }).toList()..sort();
    return 'osm:${c.lat.toStringAsFixed(2)}:${c.lon.toStringAsFixed(2)}'
        ':$radiusM:${sig.join(',')}';
  }

  Future<Object?> _readCache(String key) async {
    try {
      return await _cache.getJson(key);
    } catch (_) {
      return null;
    }
  }
}
