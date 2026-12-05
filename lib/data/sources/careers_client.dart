/// A company's own Ausbildung/Praktikum postings, read from the public job
/// feed of its applicant tracking system. Runs only when a company card is
/// opened (refine).
///
/// Supported systems (keyless public feeds, checked live on 2026-12-02):
/// - Personio: `https://<slug>.jobs.personio.de/xml?language=de` (also
///   `.jobs.personio.com`), XML `<workzag-jobs><position>…`; the posting is
///   `https://<slug>.jobs.personio.de/job/<id>?language=de`.
/// - softgarden: career sites `<slug>.softgarden.io` and
///   `<slug>.career.softgarden.de`; feed
///   `https://<slug>.career.softgarden.de/jobs.feed.json`, a schema.org
///   `DataFeed` of `JobPosting` items.
///
/// Detection stops at the first hit: (1) the website itself is an ATS host
/// (or redirects to one); (2) the homepage links or embeds one; (3) up to two
/// same-host career pages ("karriere", "jobs", …) do. At most three page
/// requests and one feed request per company, each bounded to 8 s and 1 MB,
/// no retries. Results, including "no ATS found", are cached per website host
/// for 24 h. Any failure yields an empty list.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/data/sources/website_scraper.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/vacancy_type.dart';
import 'package:xml/xml.dart';

enum _Ats { personio, softgarden }

/// One company's feed: [host] is the ATS host the feed lives on.
typedef _Feed = ({_Ats ats, String slug, String host});

class CareersClient {
  CareersClient(this._dio, this._cache);

  final Dio _dio;
  final CacheStore _cache;

  static const _ttl = Duration(hours: 24);
  static const _timeout = Duration(seconds: 8);
  static const _maxBytes = 1024 * 1024;

  /// Feeds of big employers list every job of the company (seen: 2.5 MB).
  static const _maxFeedBytes = 5 * 1024 * 1024;
  static const _maxCareerPages = 2;

  /// Scans in progress, so a card opened twice does not scan twice.
  final _inFlight = <String, Future<List<Map<String, Object?>>?>>{};

  /// The Ausbildung/Praktikum postings of [company]'s own ATS feed, with the
  /// company's name and location; empty when it has no (supported) feed or
  /// anything fails.
  Future<List<Vacancy>> vacancies({required Company company}) async {
    try {
      final site = _siteUri(company.website);
      if (site == null) return [];
      final key = 'careers:${_bare(site.host)}';
      // The callback must not return the removed future: whenComplete would
      // then wait for itself.
      final postings = await (_inFlight[key] ??= _postings(
        key,
        site,
      ).whenComplete(() => _inFlight.remove(key) == null));
      return [
        for (final p in postings ?? const <Map<String, Object?>>[])
          ?_vacancy(p, company),
      ];
    } catch (_) {
      return [];
    }
  }

  /// Cached postings of [site], or a fresh scan; null when the scan failed
  /// (not cached).
  Future<List<Map<String, Object?>>?> _postings(String key, Uri site) async {
    final cached = await _readCache(key);
    if (cached is List) {
      try {
        return [for (final e in cached) (e as Map).cast<String, Object?>()];
      } catch (_) {
        // corrupt row: treat as miss
      }
    }
    final List<Map<String, Object?>> postings;
    try {
      final feed = await _detect(site);
      postings = feed == null ? const [] : await _readFeed(feed);
    } catch (_) {
      return null;
    }
    try {
      await _cache.putJson(key, postings, _ttl);
    } catch (_) {
      // cache is best-effort
    }
    return postings;
  }

  /// The company's feed, or null when none was found after a complete scan.
  /// Throws when a page could not be loaded (the result is then not cached).
  Future<_Feed?> _detect(Uri site) async {
    final own = _feedOfHost(site.host);
    if (own != null) return own;

    final home = await _page(site);
    if (home == null) return null;
    if (home.feed != null) return home.feed;
    final (linked, careerPages) = await _scanInBackground(home.html, site);
    if (linked != null) return linked;

    for (final url in careerPages.take(_maxCareerPages)) {
      final page = await _page(url);
      if (page == null) continue;
      if (page.feed != null) return page.feed;
      final (found, _) = await _scanInBackground(page.html, url);
      if (found != null) return found;
    }
    return null;
  }

  /// An HTML page of the company site; `feed` is set when the page redirected
  /// to an ATS host. Null for non-HTML, oversized or off-host pages.
  Future<({String html, _Feed? feed})?> _page(Uri url) async {
    final res = await _download(
      url,
      accept: (real, type) =>
          _feedOfHost(real.host) != null ||
          (_bare(real.host) == _bare(url.host) &&
              type.toLowerCase().contains('text/html')),
    );
    if (res == null) return null;
    return (html: res.body, feed: _feedOfHost(res.realUri.host));
  }

  /// Postings of [feed] with an Ausbildung/Praktikum title. Throws when the
  /// feed cannot be loaded or read.
  Future<List<Map<String, Object?>>> _readFeed(_Feed feed) async {
    final url = switch (feed.ats) {
      _Ats.personio => Uri.https(feed.host, '/xml', {'language': 'de'}),
      _Ats.softgarden => Uri.https(
        '${feed.slug}.career.softgarden.de',
        '/jobs.feed.json',
      ),
    };
    final res = await _download(
      url,
      accept: (real, _) => real.host == url.host,
      maxBytes: _maxFeedBytes,
    );
    if (res == null) throw const FormatException('feed not readable');
    return _parseFeedInBackground(feed, res.body);
  }

  /// Body of [url] when [accept] approves the final URL and content type;
  /// one attempt, bounded to 8 s and [maxBytes] (1 MB for pages). Throws on
  /// network errors and HTTP errors.
  Future<({String body, Uri realUri})?> _download(
    Uri url, {
    required bool Function(Uri realUri, String contentType) accept,
    int maxBytes = _maxBytes,
  }) async {
    final cancel = CancelToken();
    try {
      return await globalLimiter
          .run(() => _fetch(url, cancel, accept, maxBytes))
          .timeout(_timeout);
    } on TimeoutException {
      cancel.cancel();
      rethrow;
    }
  }

  Future<({String body, Uri realUri})?> _fetch(
    Uri url,
    CancelToken cancel,
    bool Function(Uri realUri, String contentType) accept,
    int maxBytes,
  ) async {
    final res = await _dio.getUri<ResponseBody>(
      url,
      cancelToken: cancel,
      options: Options(
        responseType: ResponseType.stream,
        receiveTimeout: _timeout,
        validateStatus: (s) => s != null && s < 400,
      ),
    );
    final stream = res.data;
    if (stream == null) return null;
    final type = res.headers.value(Headers.contentTypeHeader) ?? '';
    final length = int.tryParse(
      res.headers.value(Headers.contentLengthHeader) ?? '',
    );
    if (!accept(res.realUri, type) || (length != null && length > maxBytes)) {
      cancel.cancel();
      await _discard(stream);
      return null;
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in stream.stream) {
      bytes.add(chunk);
      if (bytes.length > maxBytes) {
        cancel.cancel();
        return null;
      }
    }
    return (
      body: utf8.decode(bytes.takeBytes(), allowMalformed: true),
      realUri: res.realUri,
    );
  }

  Future<void> _discard(ResponseBody body) async {
    try {
      await body.stream.listen(null).cancel();
    } catch (_) {
      // already closed
    }
  }

  Future<Object?> _readCache(String key) async {
    try {
      return await _cache.getJson(key);
    } catch (_) {
      return null;
    }
  }
}

/// [raw] ("muster.de", "https://www.muster.de/") as an http(s) URI on a
/// public host; null otherwise.
Uri? _siteUri(String? raw) {
  final s = raw?.trim() ?? '';
  if (s.isEmpty) return null;
  final hasScheme = RegExp(r'^[a-z][a-z0-9+.-]*:', caseSensitive: false);
  final uri = Uri.tryParse(hasScheme.hasMatch(s) ? s : 'https://$s');
  if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
    return null;
  }
  if (uri.host.isEmpty || !isPublicWebHost(uri.host)) return null;
  return uri.path.isEmpty ? uri.replace(path: '/') : uri;
}

String _bare(String host) {
  final h = host.toLowerCase();
  return h.startsWith('www.') ? h.substring(4) : h;
}

/// Subdomains of the ATS domains that are not company career sites.
const _reservedSlugs = {'www', 'app', 'api', 'static', 'cdn', 'career', 'jobs'};

final _personioHost = RegExp(
  r'^([a-z0-9][a-z0-9-]*)\.jobs\.personio\.(de|com)$',
);
final _softgardenHost = RegExp(
  r'^([a-z0-9][a-z0-9-]*)\.(?:softgarden\.io|career\.softgarden\.de)$',
);

/// The feed when [host] is a company's ATS career site.
_Feed? _feedOfHost(String host) {
  final h = host.toLowerCase();
  if (_personioHost.firstMatch(h) case final m?) {
    final slug = m.group(1)!;
    if (_reservedSlugs.contains(slug)) return null;
    return (ats: _Ats.personio, slug: slug, host: h);
  }
  if (_softgardenHost.firstMatch(h) case final m?) {
    final slug = m.group(1)!;
    if (_reservedSlugs.contains(slug)) return null;
    return (ats: _Ats.softgarden, slug: slug, host: h);
  }
  return null;
}

/// ATS hosts anywhere in a page (links, iframes, widget scripts).
final _atsHostInText = RegExp(
  r'(?<![a-z0-9.-])[a-z0-9][a-z0-9-]*\.(?:jobs\.personio\.(?:de|com)|'
  r'softgarden\.io|career\.softgarden\.de)(?![a-z0-9-])',
  caseSensitive: false,
);

final _careerWords = RegExp(r'karriere|jobs|stellen|ausbildung|career');

/// [_scanPage] in a background isolate (pages can be up to 1 MB). A
/// top-level function, so the closure captures only its arguments.
Future<(_Feed?, List<Uri>)> _scanInBackground(String html, Uri base) =>
    Isolate.run(() => _scanPage(html, base));

/// The first ATS feed the page refers to, and its same-host career page
/// links (document order, without duplicates and the page itself).
(_Feed?, List<Uri>) _scanPage(String html, Uri base) {
  for (final m in _atsHostInText.allMatches(html)) {
    final feed = _feedOfHost(m.group(0)!);
    if (feed != null) return (feed, const []);
  }
  final links = <Uri>[];
  final seen = {base.removeFragment().toString()};
  for (final a in html_parser.parse(html).querySelectorAll('a[href]')) {
    final href = (a.attributes['href'] ?? '').trim();
    if (href.isEmpty || href.startsWith('#')) continue;
    final Uri url;
    try {
      url = base.resolve(href).removeFragment();
    } on FormatException {
      continue;
    }
    if (!url.isScheme('http') && !url.isScheme('https')) continue;
    if (_bare(url.host) != _bare(base.host)) continue;
    if (!_careerWords.hasMatch('${url.path} ${a.text}'.toLowerCase())) {
      continue;
    }
    if (seen.add(url.toString())) links.add(url);
  }
  return (null, links);
}

Future<List<Map<String, Object?>>> _parseFeedInBackground(
  _Feed feed,
  String body,
) => Isolate.run(() => _parseFeed(feed, body));

/// Training postings of a feed as cache rows; throws when the feed is not
/// in the expected format.
List<Map<String, Object?>> _parseFeed(_Feed feed, String body) =>
    switch (feed.ats) {
      _Ats.personio => _parsePersonio(feed, body),
      _Ats.softgarden => _parseSoftgarden(body),
    };

List<Map<String, Object?>> _parsePersonio(_Feed feed, String body) {
  final root = XmlDocument.parse(body).rootElement;
  if (root.name.local != 'workzag-jobs') {
    throw const FormatException('not a Personio feed');
  }
  final out = <Map<String, Object?>>[];
  for (final p in root.findElements('position')) {
    String text(String name) => p.getElement(name)?.innerText.trim() ?? '';
    final id = text('id');
    final title = _clean(text('name'));
    final type = classifyTrainingTitle(title);
    if (!RegExp(r'^\d+$').hasMatch(id) || type == null) continue;
    final sections = [
      for (final d
          in p.getElement('jobDescriptions')?.findElements('jobDescription') ??
              const <XmlElement>[])
        [
          _clean(d.getElement('name')?.innerText),
          _plainText(d.getElement('value')?.innerText),
        ].where((s) => s.isNotEmpty).join('\n'),
    ].where((s) => s.isNotEmpty);
    out.add(
      _row(
        ats: 'personio',
        id: id,
        type: type,
        title: title,
        url: 'https://${feed.host}/job/$id?language=de',
        publishedAt: DateTime.tryParse(text('createdAt')),
        description: sections.join('\n\n'),
        location: text('office'),
      ),
    );
  }
  return out;
}

final _jobIdInUrl = RegExp(r'/jobs?/(\d+)(?:/|$)');

List<Map<String, Object?>> _parseSoftgarden(String body) {
  final data = jsonDecode(body);
  final elements = data is Map ? data['dataFeedElement'] : null;
  if (elements is! List) throw const FormatException('not a softgarden feed');
  final out = <Map<String, Object?>>[];
  for (final e in elements) {
    final item = e is Map ? e['item'] : null;
    if (item is! Map) continue;
    final title = _clean(
      item['title'] is String ? item['title'] as String : '',
    );
    final type = classifyTrainingTitle(title);
    final url = _webUrl(item['url']);
    if (type == null || url == null) continue;
    final identifier = item['identifier'];
    final value = identifier is Map ? identifier['value'] : null;
    final id = value is num || value is String
        ? '$value'.trim()
        : _jobIdInUrl.firstMatch(url.path)?.group(1) ?? '';
    if (id.isEmpty) continue;
    final place = item['jobLocation'];
    final address = place is Map ? place['address'] : null;
    final locality = address is Map ? address['addressLocality'] : null;
    out.add(
      _row(
        ats: 'softgarden',
        id: id,
        type: type,
        title: title,
        url: url.toString(),
        publishedAt: item['datePosted'] is String
            ? DateTime.tryParse(item['datePosted'] as String)
            : null,
        description: _plainText(
          item['description'] is String ? item['description'] as String : '',
        ),
        location: locality is String ? locality.trim() : '',
      ),
    );
  }
  return out;
}

Map<String, Object?> _row({
  required String ats,
  required String id,
  required VacancyType type,
  required String title,
  required String url,
  required DateTime? publishedAt,
  required String description,
  String location = '',
}) => {
  'ats': ats,
  'id': id,
  'type': type.name,
  'title': title,
  'url': url,
  'publishedAt': publishedAt?.toIso8601String(),
  'description': description.isEmpty ? null : description,
  if (location.isNotEmpty) 'location': location,
};

/// Whether a feed posting at [location] belongs to the company branch at
/// [address] ("Straße 1, 28195 Bremen"). Postings without a location, and
/// companies without an address, are kept; "Remote" or another city is not.
bool _atCompanyBranch(String? location, String? address) {
  final loc = location?.trim().toLowerCase() ?? '';
  final addr = address?.toLowerCase() ?? '';
  if (loc.isEmpty || addr.isEmpty) return true;
  return loc
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((w) => w.length >= 3)
      .any(addr.contains);
}

/// A cache row as a vacancy of [company]; null for a malformed row.
Vacancy? _vacancy(Map<String, Object?> p, Company company) {
  try {
    final url = _webUrl(p['url']);
    if (url == null) return null;
    if (!_atCompanyBranch(p['location'] as String?, company.address)) {
      return null;
    }
    final description = p['description'] as String?;
    return Vacancy(
      refId: 'cr:${p['ats'] as String}:${p['id'] as String}',
      source: SourceKind.careers,
      // Rows cached by an older version may predate a type (Duales Studium).
      type:
          classifyTrainingTitle(p['title'] as String) ??
          VacancyType.values.byName(p['type'] as String),
      title: p['title'] as String,
      companyName: company.name,
      lat: company.lat,
      lon: company.lon,
      address: company.address,
      distanceKm: company.distanceKm,
      publishedAt: switch (p['publishedAt']) {
        final String s => DateTime.tryParse(s),
        _ => null,
      },
      url: url.toString(),
      description: description,
      // A feed posting has nothing more to load.
      detailsLoaded: true,
    );
  } catch (_) {
    return null;
  }
}

/// [raw] as an absolute http(s) URL; null otherwise.
Uri? _webUrl(Object? raw) {
  if (raw is! String) return null;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.host.isEmpty) return null;
  return uri.isScheme('http') || uri.isScheme('https') ? uri : null;
}

String _clean(String? s) => (s ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();

/// Plain text of an HTML fragment, one line per paragraph or list item.
String _plainText(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  final spaced = raw.replaceAll(
    RegExp(r'</(p|div|li|ul|ol|h[1-6])>|<br\s*/?>', caseSensitive: false),
    '\n',
  );
  final text = html_parser.parseFragment(spaced).text ?? '';
  return [
    for (final line in text.split('\n'))
      if (_clean(line) case final l when l.isNotEmpty) l,
  ].join('\n');
}
