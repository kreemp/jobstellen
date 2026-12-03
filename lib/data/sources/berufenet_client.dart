/// BERUFENET (Bundesagentur für Arbeit): facts about an Ausbildung
/// profession — duration, what the job is about, entry requirements, the
/// usual school background of starters and the training pay. Only called
/// when the user opens "О профессии".
library;

import 'dart:convert';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/http.dart';

/// Ausbildungsvergütung info field suffix per Bundesland.
const berufenetStateSuffixes = {
  'Baden-Württemberg': 'baw',
  'Bayern': 'bay',
  'Berlin': 'ber',
  'Brandenburg': 'bra',
  'Bremen': 'bre',
  'Hamburg': 'ham',
  'Hessen': 'hes',
  'Mecklenburg-Vorpommern': 'mvp',
  'Niedersachsen': 'nsa',
  'Nordrhein-Westfalen': 'nwf',
  'Rheinland-Pfalz': 'rlp',
  'Saarland': 'sar',
  'Sachsen': 'sax',
  'Schleswig-Holstein': 'slh',
  'Sachsen-Anhalt': 'sxa',
  'Thüringen': 'thg',
};

String _foldState(String s) => s
    .trim()
    .toLowerCase()
    .replaceAll('ä', 'ae')
    .replaceAll('ö', 'oe')
    .replaceAll('ü', 'ue')
    .replaceAll('ß', 'ss')
    .replaceAll(RegExp(r'[\s_]+'), '-');

/// The pay suffix for a Bundesland name ("Hamburg" → `ham`); umlauts may be
/// spelled out ("Baden-Wuerttemberg"). Null for anything else.
String? berufenetStateSuffix(String? state) {
  if (state == null || state.trim().isEmpty) return null;
  final f = _foldState(state);
  for (final e in berufenetStateSuffixes.entries) {
    if (_foldState(e.key) == f) return e.value;
  }
  return null;
}

/// A profession as described by BERUFENET; texts are plain German text,
/// paragraphs separated by blank lines.
class ProfessionInfo {
  const ProfessionInfo({
    required this.id,
    required this.title,
    this.facts = const {},
    this.duration,
    this.whatYouDo,
    this.requirements,
    this.schoolBackground,
    this.payGermany,
    this.payByState = const {},
  });

  final int id;
  final String title;

  /// Rows of the short profile: Berufstyp, Ausbildungsart, Ausbildungsdauer,
  /// Lernorte (labels as given by BERUFENET).
  final Map<String, String> facts;
  final String? duration;
  final String? whatYouDo;
  final String? requirements;
  final String? schoolBackground;
  final String? payGermany;

  /// Pay text per Bundesland suffix (`ham`, `bay`, ...).
  final Map<String, String> payByState;

  Uri get url => Uri.https('web.arbeitsagentur.de', '/berufenet/beruf/$id');

  /// The pay for [state] (a Bundesland name), else for Germany.
  ({String text, String? state})? payFor(String? state) {
    final suffix = berufenetStateSuffix(state);
    final local = suffix == null ? null : payByState[suffix];
    if (local != null) {
      final name = berufenetStateSuffixes.entries
          .firstWhere((e) => e.value == suffix)
          .key;
      return (text: local, state: name);
    }
    final de = payGermany;
    return de == null ? null : (text: de, state: null);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'facts': facts,
    'duration': duration,
    'whatYouDo': whatYouDo,
    'requirements': requirements,
    'schoolBackground': schoolBackground,
    'payGermany': payGermany,
    'payByState': payByState,
  };

  factory ProfessionInfo.fromJson(Map<String, dynamic> j) => ProfessionInfo(
    id: j['id'] as int,
    title: j['title'] as String,
    facts: (j['facts'] as Map? ?? const {}).cast<String, String>(),
    duration: j['duration'] as String?,
    whatYouDo: j['whatYouDo'] as String?,
    requirements: j['requirements'] as String?,
    schoolBackground: j['schoolBackground'] as String?,
    payGermany: j['payGermany'] as String?,
    payByState: (j['payByState'] as Map? ?? const {}).cast<String, String>(),
  );
}

// ---------------------------------------------------------------------------
// Name matching
// ---------------------------------------------------------------------------

const _stopWords = {
  'im', 'in', 'der', 'die', 'das', 'den', 'dem', 'für', 'fuer', 'zum', //
  'zur', 'als', 'm', 'w', 'd', 'x', 'i',
};

/// "Koch/Köchin" → "Koch"; "Kaufmann/-frau im Einzelhandel" → "Kaufmann im
/// Einzelhandel"; "Chemiker/in" → "Chemiker". Also drops "(m/w/d)".
String masculineForm(String name) => name
    .replaceAll(
      RegExp(r'\(\s*[mwdfx](\s*/\s*[mwdfx])+\s*\)', caseSensitive: false),
      ' ',
    )
    .replaceAll(RegExp(r'/-?[^\s/()]+'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Comparable words of a profession name: masculine form, lowercased,
/// without punctuation and filler words ("im", "für").
String professionKey(String name) =>
    masculineForm(name)
        .toLowerCase()
        .split(RegExp(r'[^a-zäöüß0-9]+'))
        .where((w) => w.isNotEmpty && !_stopWords.contains(w))
        .join(' ');

/// The entry of [names] (id → kurzBezeichnungNeutral, in search order) that
/// describes [query]: equal names first, else the first one starting with
/// it. Null when none does.
int? pickProfession(String query, List<(int, String)> names) {
  final q = professionKey(query);
  if (q.isEmpty) return null;
  for (final (id, n) in names) {
    if (professionKey(n) == q) return id;
  }
  for (final (id, n) in names) {
    final k = professionKey(n);
    if (k.startsWith('$q ')) return id;
  }
  return null;
}

// ---------------------------------------------------------------------------
// HTML → text
// ---------------------------------------------------------------------------

const _blockTags = {'p', 'li', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'td'};

/// Text blocks (paragraphs, headings, list items as "• …") of [html]; SVG
/// graphics are left out.
List<String> htmlBlocks(String html) {
  final doc = html_parser.parseFragment(html);
  for (final e in doc.querySelectorAll('svg, ba-berufepool-svggrafik')) {
    e.remove();
  }
  final out = <String>[];
  void walk(dom.Node node) {
    if (node is dom.Element) {
      final tag = node.localName;
      if (tag == 'li' ||
          (_blockTags.contains(tag) &&
              node.querySelector(_blockTags.join(',')) == null)) {
        final text = node.text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (text.isNotEmpty) out.add(tag == 'li' ? '• $text' : text);
        return;
      }
    }
    for (final c in node.nodes) {
      walk(c);
    }
  }

  walk(doc);
  return out;
}

String? _join(Iterable<String> blocks, [String separator = '\n\n']) {
  final s = blocks.join(separator).trim();
  return s.isEmpty ? null : s;
}

/// Blocks before a "Quelle:" line (the source note and what follows).
Iterable<String> _beforeSource(List<String> blocks) =>
    blocks.takeWhile((b) => !b.startsWith('Quelle'));

/// Parses the detail response (an object, or a list with one) into
/// [ProfessionInfo]. Runs in an isolate.
ProfessionInfo? parseProfessionDetail(String body) {
  Object? data = jsonDecode(body);
  if (data is List) data = data.isEmpty ? null : data.first;
  if (data is! Map) return null;
  final id = data['id'];
  if (id is! int) return null;
  final title =
      (data['kurzBezeichnungNeutral'] ?? data['bezeichnungNeutral'] ?? '')
          as String;

  final steckbrief = data['steckbrief'] is Map
      ? data['steckbrief'] as Map
      : const {};
  final facts = <String, String>{};
  final kurz = steckbrief['kurz'];
  if (kurz is String) {
    final doc = html_parser.parseFragment(kurz);
    for (final row in doc.querySelectorAll('tr')) {
      final cells = row.querySelectorAll('td');
      if (cells.length < 2) continue;
      final k = cells[0].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      final v = cells[1].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (k.isNotEmpty && v.isNotEmpty) facts[k] = v;
    }
  }

  String? whatYouDo;
  final lang = steckbrief['lang'];
  if (lang is String) {
    final doc = html_parser.parseFragment(lang);
    for (final section in doc.querySelectorAll('section')) {
      final h = section.querySelector('h3');
      if (h == null || !h.text.contains('Was macht man')) continue;
      h.remove();
      whatYouDo = _join(htmlBlocks(section.outerHtml));
      break;
    }
  }

  final fields = <String, String>{};
  for (final f
      in data['infofelder'] is List ? data['infofelder'] as List : []) {
    if (f is Map && f['id'] is String && f['content'] is String) {
      fields[f['id'] as String] = f['content'] as String;
    }
  }
  String? field(String id, {bool cutSource = false, bool lines = false}) {
    final html = fields[id];
    if (html == null) return null;
    final blocks = htmlBlocks(html);
    return _join(
      cutSource ? _beforeSource(blocks) : blocks,
      lines ? '\n' : '\n\n',
    );
  }

  final payByState = <String, String>{};
  for (final suffix in berufenetStateSuffixes.values) {
    final text = field('a50-1_$suffix', cutSource: true, lines: true);
    if (text != null) payByState[suffix] = text;
  }

  return ProfessionInfo(
    id: id,
    title: title,
    facts: facts,
    duration: field('a10-4') ?? facts['Ausbildungsdauer'],
    whatYouDo: whatYouDo,
    requirements: field('a30-0'),
    schoolBackground: field('a31-12', cutSource: true),
    payGermany: field('a50-1', cutSource: true, lines: true),
    payByState: payByState,
  );
}

// ---------------------------------------------------------------------------
// Client
// ---------------------------------------------------------------------------

class BerufenetClient {
  BerufenetClient(this._dio, this._cache);

  final Dio _dio;
  final CacheStore _cache;

  static const _base = 'https://rest.arbeitsagentur.de/infosysbub/bnet/pc/v1';
  static const _headers = {'X-API-Key': 'infosysbub-berufenet'};
  static const _ttl = Duration(days: 30);

  /// The BERUFENET profile of the profession called [name]; null when
  /// BERUFENET has none. Both outcomes are cached for 30 days.
  Future<ProfessionInfo?> lookup(String name) async {
    final key = 'bnet:${professionKey(name)}';
    if (professionKey(name).isEmpty) return null;
    final cached = await _readCache(key);
    if (cached is Map) {
      if (cached['none'] == true) return null;
      try {
        return ProfessionInfo.fromJson(cached.cast<String, dynamic>());
      } catch (_) {
        // corrupt row: treat as miss
      }
    }
    final info = await _fetch(name);
    await _writeCache(key, info?.toJson() ?? const {'none': true});
    return info;
  }

  Future<ProfessionInfo?> _fetch(String name) async {
    final masc = masculineForm(name);
    final search = await _get('$_base/berufe', {
      'suchwoerter': masc.isEmpty ? name.trim() : masc,
      'page': 0,
    });
    final list = _map(_map(_decode(search))['_embedded'])['berufSucheList'];
    final names = <(int, String)>[
      for (final e in list is List ? list : const [])
        if (_map(e)['id'] case final int id)
          if (_map(e)['kurzBezeichnungNeutral'] case final String n) (id, n),
    ];
    final id = pickProfession(name, names);
    if (id == null) return null;
    final body = await _get('$_base/berufe/$id', const {});
    final text = body is String ? body : jsonEncode(body);
    return Isolate.run(() => parseProfessionDetail(text));
  }

  Object? _decode(Object? body) => body is String ? jsonDecode(body) : body;

  Map _map(Object? v) => v is Map ? v : const {};

  Future<Object?> _get(String url, Map<String, dynamic> params) => limitedRetry(
    () async => (await _dio.get<String>(
      url,
      queryParameters: params,
      options: Options(headers: _headers, responseType: ResponseType.plain),
    )).data,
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
