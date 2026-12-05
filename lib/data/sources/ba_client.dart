import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/geo.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/vacancy_type.dart';

/// Thrown when every known API version answers 403/404.
class BaUnavailable implements Exception {
  const BaUnavailable([this.message = 'Bundesagentur API unavailable']);

  final String message;

  @override
  String toString() => 'BaUnavailable: $message';
}

class BaPage {
  const BaPage({required this.items, required this.total, this._fetched});

  /// Vacancies within reach of the search centre.
  final List<Vacancy> items;
  final int total;
  final int? _fetched;

  /// Items BA returned on this page, including dropped far-away ones; used
  /// for paging.
  int get fetched => _fetched ?? items.length;
}

class BaDetails {
  const BaDetails({
    this.description,
    this.payGiven = false,
    this.isTemp = false,
    this.isPrivateAgency = false,
    this.requiredSchool,
  });

  final String? description;
  final bool payGiven;
  final bool isTemp;
  final bool isPrivateAgency;
  final SchoolLevel? requiredSchool;

  Map<String, dynamic> toJson() => {
    'description': description,
    'payGiven': payGiven,
    'isTemp': isTemp,
    'isPrivateAgency': isPrivateAgency,
    if (requiredSchool != null) 'requiredSchool': requiredSchool!.name,
  };

  factory BaDetails.fromJson(Map<String, dynamic> j) => BaDetails(
    description: j['description'] as String?,
    payGiven: j['payGiven'] as bool? ?? false,
    isTemp: j['isTemp'] as bool? ?? false,
    isPrivateAgency: j['isPrivateAgency'] as bool? ?? false,
    requiredSchool: SchoolLevel.values
        .where((l) => l.name == j['requiredSchool'])
        .firstOrNull,
  );
}

/// Bundesagentur für Arbeit "Jobsuche" client: vacancy list and details.
/// The API version in use changes without notice, so each call tries the
/// currently working version first and falls back on 403/404.
class BaClient {
  BaClient(this._dio, this._cache);

  final Dio _dio;
  final CacheStore _cache;

  /// The key header is also sent per request, so any Dio works.
  static const apiKeyHeaders = {'X-API-Key': 'jobboerse-jobsuche'};
  static const _base =
      'https://rest.arbeitsagentur.de/jobboerse/jobsuche-service';
  static const _ttl = Duration(hours: 24);

  /// Vacancies with coordinates farther than this many radii are dropped
  /// (BA occasionally returns homonymous or nationwide places).
  static const _maxDistanceFactor = 1.2;

  static String jobUrl(String refnr) =>
      'https://www.arbeitsagentur.de/jobsuche/jobdetail/$refnr';

  /// BA offer type: 4 = "Ausbildung/Duales Studium", 34 = Praktikum.
  static int _angebotsart(VacancyType t) => t == VacancyType.praktikum ? 34 : 4;

  Future<BaPage> search({
    String? was,
    required CityPoint city,
    required int radiusKm,
    required VacancyType type,
    int page = 1,
    int size = 100,
  }) async {
    final query = was?.trim();
    final hasWas = query != null && query.isNotEmpty;
    final key =
        'ba:list2:${hasWas ? query : ''}|${city.name}|'
        '${city.lat.toStringAsFixed(2)},${city.lon.toStringAsFixed(2)}|'
        '$radiusKm|${_angebotsart(type)}|$page|$size';
    final cached = await _readCache(key);
    if (cached is Map) {
      try {
        final items = (cached['items'] as List)
            .map((e) => Vacancy.fromJson((e as Map).cast<String, dynamic>()))
            .toList();
        return _within(
          items,
          city,
          radiusKm,
          total: cached['total'] as int,
          fetched: (cached['fetched'] as int?) ?? items.length,
        );
      } catch (_) {
        // corrupt row: treat as miss
      }
    }
    final plz = city.plz?.trim() ?? '';
    final data = await _getWithFallback(
      ['pc/v6/jobs', 'pc/v4/jobs'],
      {
        'wo': plz.isEmpty ? city.name : '$plz ${city.name}',
        'umkreis': radiusKm,
        'angebotsart': _angebotsart(type),
        'page': page,
        'size': size,
        if (hasWas) 'was': query,
      },
    );
    final parsed = _parseList(data, city, type);
    final result = _within(
      parsed.items,
      city,
      radiusKm,
      total: parsed.total,
      fetched: parsed.items.length,
    );
    await _writeCache(key, {
      'items': result.items.map((v) => v.toJson()).toList(),
      'total': result.total,
      'fetched': result.fetched,
    });
    return result;
  }

  /// [items] with distances from [city], without those (with coordinates)
  /// farther than 1.2 x [radiusKm].
  BaPage _within(
    List<Vacancy> items,
    CityPoint city,
    int radiusKm, {
    required int total,
    required int fetched,
  }) {
    final max = radiusKm * _maxDistanceFactor;
    final kept = <Vacancy>[];
    for (final v in items) {
      final lat = v.lat, lon = v.lon;
      if (lat == null || lon == null) {
        kept.add(v);
        continue;
      }
      final d = haversineKm(city.lat, city.lon, lat, lon);
      if (d <= max) kept.add(v.copyWith(distanceKm: d));
    }
    return BaPage(items: kept, total: total, fetched: fetched);
  }

  Future<BaDetails> details(String refnr) async {
    final key = 'ba:det:$refnr';
    final cached = await _readCache(key);
    if (cached is Map) {
      try {
        return BaDetails.fromJson(cached.cast<String, dynamic>());
      } catch (_) {
        // corrupt row: treat as miss
      }
    }
    final id = base64.encode(utf8.encode(refnr));
    final data = await _getWithFallback([
      'pc/v4/jobdetails/$id',
      'pc/v6/jobdetails/$id',
    ], const {});
    final m = data is Map ? data : const {};
    final result = BaDetails(
      description: m['stellenangebotsBeschreibung'] as String?,
      payGiven: _payGiven(m),
      isTemp: m['istArbeitnehmerUeberlassung'] == true,
      isPrivateAgency: m['istPrivateArbeitsvermittlung'] == true,
      requiredSchool: schoolLevelFromBa(
        m['geforderterBildungsabschluss'] as String?,
      ),
    );
    await _writeCache(key, result.toJson());
    return result;
  }

  bool _payGiven(Map m) =>
      m['verguetungsangabe'] != null &&
      m['verguetungsangabe'] != 'KEINE_ANGABEN';

  Future<Object?> _readCache(String key) async {
    try {
      return await _cache.getJson(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(String key, Object json) async {
    try {
      await _cache.putJson(key, json, _ttl);
    } catch (_) {
      // a cache write failure must not discard a good result
    }
  }

  /// Tries [paths] in order; moves on only for 403/404. Other errors
  /// propagate (after retries); all paths refused -> [BaUnavailable].
  Future<Object?> _getWithFallback(
    List<String> paths,
    Map<String, dynamic> params,
  ) async {
    for (final path in paths) {
      try {
        return await limitedRetry(
          () async => (await _dio.get<Object?>(
            '$_base/$path',
            queryParameters: params,
            options: Options(headers: apiKeyHeaders),
          )).data,
          retryIf: isTransientDioError,
        );
      } on DioException catch (e) {
        final s = e.response?.statusCode;
        if (e.type == DioExceptionType.badResponse && (s == 403 || s == 404)) {
          continue;
        }
        rethrow;
      }
    }
    throw const BaUnavailable();
  }

  BaPage _parseList(Object? data, CityPoint city, VacancyType type) {
    if (data is! Map) return const BaPage(items: [], total: 0);
    final list = data['ergebnisliste'];
    final items = <Vacancy>[];
    if (list is List) {
      for (final e in list) {
        if (e is! Map) continue;
        final v = _vacancy(e, city, type);
        if (v != null) items.add(v);
      }
    }
    return BaPage(
      items: items,
      total: (data['maxErgebnisse'] as num?)?.toInt() ?? items.length,
    );
  }

  Vacancy? _vacancy(Map e, CityPoint city, VacancyType type) {
    final refnr = e['referenznummer'] as String?;
    if (refnr == null) return null;
    final locs = e['stellenlokationen'];
    final loc = locs is List && locs.isNotEmpty && locs.first is Map
        ? locs.first as Map
        : null;
    final lat = (loc?['breite'] as num?)?.toDouble();
    final lon = (loc?['laenge'] as num?)?.toDouble();
    final addr = loc?['adresse'];
    final title =
        (e['stellenangebotsTitel'] as String?) ??
        (e['hauptberuf'] as String?) ??
        '';
    return Vacancy(
      refId: refnr,
      source: SourceKind.ba,
      type: _typeOf(e, title, type),
      title: title,
      profession: e['hauptberuf'] as String?,
      companyName: (e['firma'] as String?) ?? '',
      companyKey: e['arbeitgeberKundennummerHash'] as String?,
      lat: lat,
      lon: lon,
      address: addr is Map ? _address(addr) : null,
      distanceKm: lat != null && lon != null
          ? haversineKm(city.lat, city.lon, lat, lon)
          : null,
      publishedAt: _date(e['datumErsteVeroeffentlichung']),
      startDate: _date((e['eintrittszeitraum'] as Map?)?['von']),
      payGiven: _payGiven(e),
      url: jobUrl(refnr),
    );
  }

  /// The list's [type] (asked offer type), refined to Duales Studium when
  /// BA marks it (`ausbildungsart`, list v6) or the title announces one.
  static VacancyType _typeOf(Map e, String title, VacancyType type) {
    if (type == VacancyType.praktikum) return type;
    final art = e['ausbildungsart'];
    if (art == 'DUALES_STUDIUM') return VacancyType.dualesStudium;
    if (art == 'AUSBILDUNG') return VacancyType.ausbildung;
    return isDualStudyTitle(title) ? VacancyType.dualesStudium : type;
  }

  String? _address(Map a) {
    String? s(String k) {
      final v = (a[k] as String?)?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    final street = [
      s('strasse'),
      s('hausnummer'),
    ].whereType<String>().join(' ');
    final town = [s('plz'), s('ort')].whereType<String>().join(' ');
    final out = [street, town].where((p) => p.isNotEmpty).join(', ');
    return out.isEmpty ? null : out;
  }

  DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
}
