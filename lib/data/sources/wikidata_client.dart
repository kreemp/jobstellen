import 'package:dio/dio.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/domain/merge.dart';
import 'package:jobstellen/domain/models.dart';

/// Wikidata + Wikipedia lookup: "what does the company do". Only called when
/// the user opens a company card. Accepts German companies only.
class WikidataClient {
  WikidataClient(this._dio, this._cache);

  final Dio _dio;
  final CacheStore _cache;

  static const _api = 'https://www.wikidata.org/w/api.php';
  static const _ttl = Duration(days: 7);
  static const _germany = 'Q183';

  Future<CompanyInfo?> lookup(
    String companyName, {
    required String lang,
  }) async {
    final key = 'wd:${normalizeCompanyName(companyName)}:$lang';
    final cached = await _readCache(key);
    if (cached is Map) {
      if (cached['none'] == true) return null;
      try {
        return CompanyInfo.fromJson(cached.cast<String, dynamic>());
      } catch (_) {
        // corrupt row: treat as miss
      }
    }

    final info = await _fetch(companyName, lang);
    await _writeCache(key, info?.toJson() ?? const {'none': true});
    return info;
  }

  Future<CompanyInfo?> _fetch(String name, String lang) async {
    final search = await _get(_api, {
      'action': 'wbsearchentities',
      'search': name,
      'language': 'de',
      'uselang': 'de',
      'type': 'item',
      'limit': 5,
      'format': 'json',
    });
    final ids = [
      for (final s in _list(_map(search)['search']))
        if (_map(s)['id'] is String) _map(s)['id'] as String,
    ];
    if (ids.isEmpty) return null;

    final data = await _get(_api, {
      'action': 'wbgetentities',
      'ids': ids.join('|'),
      'props': 'claims|descriptions|labels|aliases|sitelinks',
      'languages': '$lang|de',
      'format': 'json',
    });
    final entities = _map(_map(data)['entities']);
    final candidates = [
      for (final id in ids)
        if (entities[id] is Map && _plausible(_map(entities[id]), name))
          _map(entities[id]),
    ];

    final entity = await _firstGerman(candidates);
    if (entity == null) return null;

    final claims = _map(entity['claims']);
    final id = entity['id'] as String? ?? '';
    final sitelinks = _map(entity['sitelinks']);
    final title =
        _map(sitelinks['${lang}wiki'])['title'] ??
        _map(sitelinks['dewiki'])['title'];
    final wikiLang = sitelinks.containsKey('${lang}wiki') ? lang : 'de';

    return CompanyInfo(
      wikidataId: id,
      description: _description(entity, lang),
      industry: await _industry(claims, lang),
      employees: _employees(claims),
      website: _firstString(claims['P856']),
      summary: title is String ? await _summary(wikiLang, title) : null,
    );
  }

  static const _notBusiness = {
    'Q5', 'Q486972', 'Q532', 'Q515', 'Q1549591', 'Q262166', 'Q42744322',
    'Q215380', 'Q11424', 'Q482994', 'Q7366', 'Q5398426', 'Q4167410', //
  };

  /// Name equals the query (or starts with it at a word boundary) and the
  /// item is not a person, place, creative work or disambiguation page.
  bool _plausible(Map entity, String query) {
    final q = normalizeCompanyName(query);
    if (q.isEmpty) return false;
    final claims = _map(entity['claims']);
    if (_itemIds(claims['P31']).any(_notBusiness.contains)) return false;
    final names = <String>[
      for (final l in _map(entity['labels']).values)
        if (_map(l)['value'] is String) _map(l)['value'] as String,
      for (final a in _list(_map(entity['aliases'])['de']))
        if (_map(a)['value'] is String) _map(a)['value'] as String,
    ];
    return names.any((n) {
      final norm = normalizeCompanyName(n);
      return norm == q || norm.startsWith('$q ');
    });
  }

  /// First candidate (search order) located in Germany: P17 = Q183, or its
  /// headquarters (P159) has P17 = Q183.
  Future<Map?> _firstGerman(List<Map> candidates) async {
    final needHq = <String>{};
    for (final c in candidates) {
      final claims = _map(c['claims']);
      if (!_hasItem(claims['P17'], _germany)) {
        needHq.addAll(_itemIds(claims['P159']));
      }
    }
    var hqCountry = <String, Map>{};
    var hqLoaded = false;
    for (final c in candidates) {
      final claims = _map(c['claims']);
      if (_hasItem(claims['P17'], _germany)) return c;
      final hq = _itemIds(claims['P159']);
      if (hq.isEmpty) continue;
      if (!hqLoaded) {
        hqLoaded = true;
        final data = await _get(_api, {
          'action': 'wbgetentities',
          'ids': needHq.join('|'),
          'props': 'claims',
          'format': 'json',
        });
        hqCountry = {
          for (final e in _map(_map(data)['entities']).entries)
            e.key as String: _map(_map(e.value)['claims']),
        };
      }
      if (hq.any((h) => _hasItem(hqCountry[h]?['P17'], _germany))) return c;
    }
    return null;
  }

  Future<String?> _industry(Map claims, String lang) async {
    final ids = _itemIds(claims['P452']);
    if (ids.isEmpty) return null;
    try {
      final data = await _get(_api, {
        'action': 'wbgetentities',
        'ids': ids.first,
        'props': 'labels',
        'languages': '$lang|de',
        'format': 'json',
      });
      final labels = _map(_map(_map(data)['entities'])[ids.first])['labels'];
      final l = _map(labels);
      return (_map(l[lang])['value'] ?? _map(l['de'])['value']) as String?;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _summary(String wikiLang, String title) async {
    try {
      final data = await _get(
        'https://$wikiLang.wikipedia.org/api/rest_v1/page/summary/'
        '${Uri.encodeComponent(title.replaceAll(' ', '_'))}',
        const {},
      );
      final extract = _map(data)['extract'];
      return extract is String && extract.isNotEmpty ? extract : null;
    } catch (_) {
      return null;
    }
  }

  String? _description(Map entity, String lang) {
    final d = _map(entity['descriptions']);
    return (_map(d[lang])['value'] ?? _map(d['de'])['value']) as String?;
  }

  /// Most recent P1128 value by P585 point in time; otherwise the first.
  int? _employees(Map claims) {
    String? bestTime;
    int? best;
    int? first;
    for (final s in _list(claims['P1128'])) {
      final amount = _map(_map(_map(s)['mainsnak'])['datavalue'])['value'];
      final raw = _map(amount)['amount'];
      if (raw is! String) continue;
      final n = int.tryParse(raw.startsWith('+') ? raw.substring(1) : raw);
      if (n == null) continue;
      first ??= n;
      final q = _list(_map(_map(s)['qualifiers'])['P585']);
      final time = q.isEmpty
          ? null
          : _map(_map(_map(q.first)['datavalue'])['value'])['time'];
      if (time is String &&
          (bestTime == null || time.compareTo(bestTime) > 0)) {
        bestTime = time;
        best = n;
      }
    }
    return best ?? first;
  }

  String? _firstString(Object? statements) {
    for (final s in _list(statements)) {
      final v = _map(_map(s)['mainsnak'])['datavalue'];
      final value = _map(v)['value'];
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }

  List<String> _itemIds(Object? statements) => [
    for (final s in _list(statements))
      if (_map(_map(_map(_map(s)['mainsnak'])['datavalue'])['value'])['id']
          case final String id)
        id,
  ];

  bool _hasItem(Object? statements, String id) =>
      _itemIds(statements).contains(id);

  Map _map(Object? v) => v is Map ? v : const {};

  List _list(Object? v) => v is List ? v : const [];

  Future<Object?> _get(String url, Map<String, dynamic> params) => limitedRetry(
    () async => (await _dio.get<Object?>(url, queryParameters: params)).data,
    retryIf: isTransientDioError,
  );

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
      // cache is best-effort
    }
  }
}
