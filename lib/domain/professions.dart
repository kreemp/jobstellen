import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:jobstellen/domain/models.dart';

class Profession {
  const Profession({
    required this.id,
    required this.de,
    required this.ru,
    this.en = '',
    this.uk = '',
    this.synonyms = const [],
    this.osm = const [],
    this.praktikumField = false,
  });

  final String id;
  final String de;
  final String ru;

  /// English and Ukrainian names; empty when unknown.
  final String en;
  final String uk;
  final List<String> synonyms;
  final List<OsmTagFilter> osm;
  final bool praktikumField;

  factory Profession.fromJson(Map<String, dynamic> j) => Profession(
    id: j['id'] as String,
    de: j['de'] as String,
    ru: j['ru'] as String,
    en: (j['en'] as String?) ?? '',
    uk: (j['uk'] as String?) ?? '',
    synonyms: ((j['synonyms'] as List?) ?? const []).cast<String>(),
    osm: ((j['osm'] as List?) ?? const [])
        .map((e) => OsmTagFilter.fromJson(e as Map<String, dynamic>))
        .toList(),
    praktikumField: (j['praktikumField'] as bool?) ?? false,
  );

  /// The name shown in the UI language [lang] (German when unknown).
  String labelIn(String lang) => switch (lang) {
    'ru' => ru,
    'en' when en.isNotEmpty => en,
    'uk' when uk.isNotEmpty => uk,
    _ => de,
  };

  /// The second name under [labelIn]: German, or Russian in a German UI.
  String secondaryIn(String lang) => lang == 'de' ? ru : de;

  /// A suggestion for this profession in UI language [lang].
  Suggestion suggestionIn(String lang) => Suggestion(
    label: labelIn(lang),
    secondary: secondaryIn(lang),
    queryValue: de,
    professionId: id,
  );
}

class Suggestion {
  const Suggestion({
    required this.label,
    required this.queryValue,
    this.secondary,
    this.professionId,
    this.recent = false,
  });

  final String label;
  final String? secondary;

  /// Always the German search term.
  final String queryValue;
  final String? professionId;
  final bool recent;
}

/// Lower-case, ä→ae, ö→oe, ü→ue, ß→ss; Cyrillic kept (ё→е).
String _normalize(String s) => s
    .toLowerCase()
    .replaceAll('ä', 'ae')
    .replaceAll('ö', 'oe')
    .replaceAll('ü', 'ue')
    .replaceAll('ß', 'ss')
    .replaceAll('ё', 'е');

/// Looser form for typo matching: umlauts lose their dots instead of expanding.
String _fold(String s) => s
    .toLowerCase()
    .replaceAll('ä', 'a')
    .replaceAll('ö', 'o')
    .replaceAll('ü', 'u')
    .replaceAll('ß', 's')
    .replaceAll('ё', 'е');

final _tokenSplit = RegExp(r'[^a-zа-яіїєґ0-9]+');

/// Edit distance with adjacent transpositions counted as one edit.
int _distance(String a, String b) {
  final n = a.length, m = b.length;
  final d = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = 0; i <= n; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= m; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var v = [
        d[i - 1][j] + 1,
        d[i][j - 1] + 1,
        d[i - 1][j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        final t = d[i - 2][j - 2] + 1;
        if (t < v) v = t;
      }
      d[i][j] = v;
    }
  }
  return d[n][m];
}

class _Entry {
  _Entry(this.profession)
    : nDe = _normalize(profession.de),
      nNames = [
        for (final s in [
          profession.de,
          profession.ru,
          profession.en,
          profession.uk,
        ])
          if (s.isNotEmpty) _normalize(s),
      ],
      nSyn = profession.synonyms.map(_normalize).toList(),
      tokens = {
        for (final s in [
          profession.de,
          profession.ru,
          profession.en,
          profession.uk,
          ...profession.synonyms,
        ])
          ..._fold(s).split(_tokenSplit).where((t) => t.length >= 3),
      };

  final Profession profession;
  final String nDe;

  /// de, ru, en and uk names, normalized.
  final List<String> nNames;
  final List<String> nSyn;
  final Set<String> tokens;

  /// 3 prefix of a name, 2 prefix of synonym, 1 substring, 0.5 typo, 0 none.
  double rank(String nq, String fq) {
    if (nNames.any((n) => n.startsWith(nq))) return 3;
    if (nSyn.any((s) => s.startsWith(nq))) return 2;
    if (nNames.any((n) => n.contains(nq)) || nSyn.any((s) => s.contains(nq))) {
      return 1;
    }
    if (fq.length >= 4) {
      for (final t in tokens) {
        if (_distance(fq, t) <= 1) return 0.5;
        if (t.length > fq.length &&
            _distance(fq, t.substring(0, fq.length)) <= 1) {
          return 0.5;
        }
      }
    }
    return 0;
  }
}

class ProfessionIndex {
  ProfessionIndex.fromJson(List json, {List<String> initialLearned = const []})
    : _entries = json
          .map((e) => _Entry(Profession.fromJson(e as Map<String, dynamic>)))
          .toList(growable: false) {
    for (final e in _entries) {
      _byId[e.profession.id] = e.profession;
      _knownDe.add(e.nDe);
    }
    learn(initialLearned);
  }

  static Future<ProfessionIndex> load(
    AssetBundle b, {
    List<String> initialLearned = const [],
  }) async {
    final raw = await b.loadString('assets/data/professions.json');
    return ProfessionIndex.fromJson(
      jsonDecode(raw) as List,
      initialLearned: initialLearned,
    );
  }

  final List<_Entry> _entries;
  final Map<String, Profession> _byId = {};
  final Set<String> _knownDe = {};
  final List<String> _learned = [];
  final Set<String> _learnedNorm = {};

  List<String> get learned => List.unmodifiable(_learned);

  Profession? byId(String id) => _byId[id];

  /// Remembers German names (e.g. from search results) that are not in the
  /// dictionary, so they can be suggested later.
  void learn(Iterable<String> germanNames) {
    for (final raw in germanNames) {
      final name = raw.trim();
      if (name.isEmpty) continue;
      final n = _normalize(name);
      if (_knownDe.contains(n) || !_learnedNorm.add(n)) continue;
      _learned.add(name);
    }
  }

  /// [uiLang] ('ru', 'de', 'en' or 'uk') decides the label (see
  /// [Profession.labelIn]). `queryValue` is always German.
  List<Suggestion> suggest(
    String q, {
    List<String> recent = const [],
    int limit = 8,
    String uiLang = 'ru',
  }) {
    final nq = _normalize(q.trim());
    final out = <Suggestion>[];
    final seen = <String>{};

    bool add(Suggestion s) {
      if (out.length >= limit || !seen.add(_normalize(s.queryValue))) {
        return false;
      }
      out.add(s);
      return true;
    }

    for (final r in recent) {
      if (_normalize(r).startsWith(nq)) {
        add(Suggestion(label: r, queryValue: r, recent: true));
      }
    }
    if (nq.length < 2) return out;

    final fq = _fold(q.trim());
    // (rank, tier, order, suggestion): learned (tier 0) wins ties and the
    // most recently learned comes first; professions keep dictionary order.
    final ranked = <(double, int, int, Suggestion)>[];
    for (var i = 0; i < _learned.length; i++) {
      final n = _normalize(_learned[i]);
      final r = n.startsWith(nq) ? 2.5 : (n.contains(nq) ? 1.0 : 0.0);
      if (r > 0) {
        ranked.add((
          r,
          0,
          -i,
          Suggestion(label: _learned[i], queryValue: _learned[i]),
        ));
      }
    }
    for (var i = 0; i < _entries.length; i++) {
      final r = _entries[i].rank(nq, fq);
      if (r <= 0) continue;
      final p = _entries[i].profession;
      ranked.add((r, 1, i, p.suggestionIn(uiLang)));
    }
    ranked.sort((a, b) {
      var c = b.$1.compareTo(a.$1);
      if (c == 0) c = a.$2.compareTo(b.$2);
      return c != 0 ? c : a.$3.compareTo(b.$3);
    });
    for (final r in ranked) {
      add(r.$4);
    }
    return out;
  }
}
