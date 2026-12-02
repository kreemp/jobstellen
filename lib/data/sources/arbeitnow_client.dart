import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html;
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/geo.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:jobstellen/domain/models.dart';

/// Arbeitnow job board (keyless, global feed). Only Ausbildung/Praktikum
/// titles within the search radius are kept; locations are geocoded.
class ArbeitnowClient {
  ArbeitnowClient(this._dio, this._cache, this._photon);

  final Dio _dio;
  final CacheStore _cache;
  final PhotonClient _photon;

  static const _base = 'https://www.arbeitnow.com/api/job-board-api';
  static const _maxPages = 5;
  static const _ttl = Duration(hours: 24);

  static final _ausbildung = RegExp(
    r'Ausbildung|Azubi|Auszubildende',
    caseSensitive: false,
  );
  static final _praktikum = RegExp(
    r'Praktikum|Praktikant|Pflichtpraktikum|Intern(ship)?\b',
    caseSensitive: false,
  );

  Future<List<Vacancy>> fetch({
    String? keyword,
    required CityPoint center,
    required int radiusKm,
    required TypeFilter types,
  }) async {
    final jobs = <Map<String, dynamic>>[];
    for (var page = 1; page <= _maxPages; page++) {
      _Page p;
      try {
        p = await _page(page);
      } catch (_) {
        if (page == 1) rethrow;
        break;
      }
      jobs.addAll(p.jobs);
      if (!p.hasNext) break;
    }

    final kw = _keywordParts(keyword);
    final geo = <String, CityPoint?>{};
    final out = <Vacancy>[];
    for (final j in jobs) {
      final title = (j['title'] as String?)?.trim() ?? '';
      final type = _detectType(title);
      if (type == null || !_typeAllowed(type, types)) continue;
      if (!_matchesKeyword(kw, title, j['tags'])) continue;
      final slug = j['slug'] as String?;
      final url = j['url'] as String?;
      final location = (j['location'] as String?)?.trim() ?? '';
      if (slug == null || url == null || location.isEmpty) continue;

      if (!geo.containsKey(location)) {
        try {
          geo[location] = await _photon.geocode(location);
        } catch (_) {
          geo[location] = null;
        }
      }
      final point = geo[location];
      if (point == null) continue;
      final distance = haversineKm(
        center.lat,
        center.lon,
        point.lat,
        point.lon,
      );
      if (distance > radiusKm) continue;

      final created = j['created_at'];
      out.add(
        Vacancy(
          refId: 'an:$slug',
          source: SourceKind.arbeitnow,
          type: type,
          title: title,
          companyName: (j['company_name'] as String?)?.trim() ?? '',
          lat: point.lat,
          lon: point.lon,
          address: location,
          distanceKm: distance,
          publishedAt: created is num
              ? DateTime.fromMillisecondsSinceEpoch(
                  created.toInt() * 1000,
                  isUtc: true,
                )
              : null,
          url: url,
          description: _plainText(j['description'] as String?),
          detailsLoaded: true,
        ),
      );
    }
    return out;
  }

  Future<_Page> _page(int n) async {
    final key = 'an:page:$n';
    final cached = await _readCache(key);
    if (cached is Map) {
      try {
        return _Page(
          (cached['jobs'] as List)
              .map((e) => (e as Map).cast<String, dynamic>())
              .toList(),
          cached['hasNext'] as bool,
        );
      } catch (_) {
        // corrupt row: treat as miss
      }
    }
    final data = await limitedRetry(
      () async =>
          (await _dio.get<Object?>(_base, queryParameters: {'page': n})).data,
      retryIf: isTransientDioError,
    );
    final m = data is Map ? data : const {};
    final list = m['data'];
    final jobs = <Map<String, dynamic>>[
      if (list is List)
        for (final e in list)
          if (e is Map) e.cast<String, dynamic>(),
    ];
    final links = m['links'];
    final hasNext = links is Map && links['next'] != null;
    try {
      await _cache.putJson(key, {'jobs': jobs, 'hasNext': hasNext}, _ttl);
    } catch (_) {
      // a cache write failure must not discard a good result
    }
    return _Page(jobs, hasNext);
  }

  Future<Object?> _readCache(String key) async {
    try {
      return await _cache.getJson(key);
    } catch (_) {
      return null;
    }
  }

  VacancyType? _detectType(String title) {
    if (_ausbildung.hasMatch(title)) return VacancyType.ausbildung;
    if (_praktikum.hasMatch(title)) return VacancyType.praktikum;
    return null;
  }

  bool _typeAllowed(VacancyType t, TypeFilter f) => switch (f) {
    TypeFilter.both => true,
    TypeFilter.ausbildung => t == VacancyType.ausbildung,
    TypeFilter.praktikum => t == VacancyType.praktikum,
  };

  /// Lowercased keyword plus its part before "/" (e.g. "Koch/Köchin").
  List<String> _keywordParts(String? keyword) {
    final k = keyword?.trim().toLowerCase() ?? '';
    if (k.isEmpty) return const [];
    final head = k.split('/').first.trim();
    return {k, if (head.isNotEmpty) head}.toList();
  }

  bool _matchesKeyword(List<String> parts, String title, Object? tags) {
    if (parts.isEmpty) return true;
    final hay = [
      title.toLowerCase(),
      if (tags is List) ...tags.whereType<String>().map((t) => t.toLowerCase()),
    ];
    return parts.any((p) => hay.any((h) => h.contains(p)));
  }

  String? _plainText(String? raw) {
    if (raw == null) return null;
    final spaced = raw.replaceAll(
      RegExp(r'</(p|div|li|ul|ol|h[1-6])>|<br\s*/?>', caseSensitive: false),
      '\n',
    );
    final text = html.parse(spaced).body?.text ?? '';
    final out = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return out.isEmpty ? null : out;
  }
}

class _Page {
  const _Page(this.jobs, this.hasNext);

  final List<Map<String, dynamic>> jobs;
  final bool hasNext;
}
