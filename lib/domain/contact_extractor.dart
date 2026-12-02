/// Rule-based contact extraction (emails, phones, persons) from text and HTML.
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'models.dart';

// --- Text normalisation ----------------------------------------------------

final _atBracket = RegExp(r'\s*[\[(]\s*at\s*[\])]\s*', caseSensitive: false);
final _dotBracket = RegExp(r'\s*[\[(]\s*dot\s*[\])]\s*', caseSensitive: false);

/// `name at firma dot de` - only with surrounding spaces and at least one
/// " dot ", so ordinary prose with the word "at" is untouched.
final _plainObfuscated = RegExp(
  r'([\w.\-+]+) at ([\w\-]+(?: dot [\w\-]+)+)',
  caseSensitive: false,
);

String _deobfuscate(String text) {
  var t = text.replaceAll(_atBracket, '@').replaceAll(_dotBracket, '.');
  t = t.replaceAllMapped(
    _plainObfuscated,
    (m) =>
        '${m[1]}@${m[2]!.replaceAll(RegExp(r' dot ', caseSensitive: false), '.')}',
  );
  return t;
}

// --- Emails ----------------------------------------------------------------

final _emailRe = RegExp(
  r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9\-]+(?:\.[A-Za-z0-9\-]+)*\.[A-Za-z]{2,}',
);
final _imageExt = RegExp(r'\.(?:png|jpe?g|gif|svg|webp|bmp|ico)$');

Iterable<String> _emails(String text) sync* {
  for (final m in _emailRe.allMatches(text)) {
    final e = m[0]!.toLowerCase();
    if (_imageExt.hasMatch(e)) continue;
    yield e;
  }
}

// --- Phones ----------------------------------------------------------------

final _phoneRe = RegExp(
  r'(?<![\w+])(?:\+49|0049|0)(?:[ \t]*[/\-]?[ \t]*\(?\d\)?){6,20}',
);

bool _validPhoneDigits(String value) {
  final n = value.replaceAll(RegExp(r'\D'), '').length;
  return n >= 7 && n <= 15;
}

final _ibanRe = RegExp(r'\b[A-Z]{2}\d{2}(?:\s?[0-9]{2,4}){3,}');
final _phoneContextBlock = RegExp(
  r'\b(?:IBAN|BIC|HRB|USt(?:-?Id(?:Nr)?)?)\b|\b[Ss]teuer|\bSt\.?-?Nr',
);

Iterable<String> _phones(String raw) sync* {
  // Blank out IBANs (same length keeps offsets valid).
  final text = raw.replaceAllMapped(_ibanRe, (m) => ' ' * m[0]!.length);
  for (final m in _phoneRe.allMatches(text)) {
    final v = m[0]!.trim();
    final before = text.substring((m.start - 20).clamp(0, m.start), m.start);
    if (_phoneContextBlock.hasMatch(before)) continue;
    if (!_validPhoneDigits(v)) continue;
    // Digits glued to the end mean this was part of a longer number.
    if (m.end < text.length && RegExp(r'\d').hasMatch(text[m.end])) continue;
    yield v;
  }
}

// --- Persons ---------------------------------------------------------------

final _personRe = RegExp(
  r'(?:Frau|Herr) (?:(?:Prof|Dr)\.? )*[A-ZÄÖÜ][\wäöüß\-]+(?: [A-ZÄÖÜ][\wäöüß\-]+)?',
);
final _personKeyword = RegExp(
  r'Ansprechpartner|Ausbildungsleit|Personal|Recruiting|\bHR\b|Kontakt',
);
const _notNames = {
  'Telefon',
  'Tel',
  'Mobil',
  'Fax',
  'Mail',
  'Email',
  'E',
  'Durchwahl',
  'Ausbildungsleitung',
  'Personalleitung',
  'Geschäftsführer',
  'Kontakt',
  'Ansprechpartner',
  'Ansprechpartnerin',
  'Und',
  'Oder',
  'Bewerbung',
};

Iterable<String> _persons(String text) sync* {
  for (final m in _personRe.allMatches(text)) {
    final parts = m[0]!.split(' ');
    if (_notNames.contains(parts.last)) parts.removeLast();
    // Only salutation/titles left: no actual name.
    if (parts.every(
      (w) => const {'Frau', 'Herr', 'Dr', 'Dr.', 'Prof', 'Prof.'}.contains(w),
    )) {
      continue;
    }
    final value = parts.join(' ');
    final from = (m.start - 120).clamp(0, text.length);
    final to = (m.end + 120).clamp(0, text.length);
    if (_personKeyword.hasMatch(text.substring(from, to))) yield value;
  }
}

// --- Public API ------------------------------------------------------------

void _add(List<Contact> out, Contact c) {
  if (!out.contains(c)) out.add(c);
}

List<Contact> extractContactsFromText(String text, ContactSource source) {
  final t = _deobfuscate(text);
  final out = <Contact>[];
  for (final e in _emails(t)) {
    _add(out, Contact(kind: ContactKind.email, value: e, source: source));
  }
  for (final p in _phones(t)) {
    _add(out, Contact(kind: ContactKind.phone, value: p, source: source));
  }
  for (final p in _persons(t)) {
    _add(
      out,
      Contact(
        kind: ContactKind.person,
        value: p,
        label: 'Ansprechpartner',
        source: source,
      ),
    );
  }
  return out;
}

/// Contacts found in the vacancy [texts] first (spec §5.7: the vacancy text
/// is the first source), then [existing]; duplicates removed. Returns
/// [existing] itself when the texts contain no contact.
List<Contact> withVacancyTextContacts(
  Iterable<String?> texts,
  List<Contact> existing,
) {
  final out = <Contact>[];
  for (final t in texts) {
    if (t == null || t.isEmpty) continue;
    for (final c in extractContactsFromText(t, ContactSource.vacancyText)) {
      _add(out, c);
    }
  }
  if (out.isEmpty) return existing;
  for (final c in existing) {
    _add(out, c);
  }
  return out;
}

const _blockTags = {
  'p',
  'div',
  'br',
  'li',
  'ul',
  'ol',
  'tr',
  'td',
  'th',
  'table',
  'section',
  'article',
  'header',
  'footer',
  'nav',
  'main',
  'address',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'dl',
  'dt',
  'dd',
  'form',
  'body',
};

void _collectText(Node node, StringBuffer buf) {
  if (node is Text) {
    buf.write(node.data);
  } else if (node is Element) {
    final tag = node.localName;
    if (tag == 'script' || tag == 'style' || tag == 'noscript') return;
    final block = _blockTags.contains(tag);
    if (block) buf.write('\n');
    for (final c in node.nodes) {
      _collectText(c, buf);
    }
    buf.write(block ? '\n' : ' ');
  }
}

String _htmlToText(Document doc) {
  final buf = StringBuffer();
  _collectText(doc.documentElement ?? doc, buf);
  return buf.toString();
}

String _hrefPayload(String href, int prefixLen) {
  var v = href.substring(prefixLen);
  final q = v.indexOf('?');
  if (q >= 0) v = v.substring(0, q);
  try {
    v = Uri.decodeComponent(v);
  } on FormatException {
    // keep raw value
  }
  return v.trim();
}

List<Contact> extractContactsFromHtml(
  String html, {
  ContactSource source = ContactSource.website,
}) {
  final doc = html_parser.parse(html);
  final out = extractContactsFromText(_htmlToText(doc), source);
  for (final a in doc.querySelectorAll('a[href]')) {
    final href = (a.attributes['href'] ?? '').trim();
    final lower = href.toLowerCase();
    if (lower.startsWith('mailto:')) {
      for (final part in _hrefPayload(href, 7).split(',')) {
        for (final e in _emails(part)) {
          _add(out, Contact(kind: ContactKind.email, value: e, source: source));
        }
      }
    } else if (lower.startsWith('tel:')) {
      final v = _hrefPayload(href, 4);
      if (_validPhoneDigits(v)) {
        _add(out, Contact(kind: ContactKind.phone, value: v, source: source));
      }
    }
  }
  return out;
}

const _pageKeywords = [
  'impressum',
  'kontakt',
  'karriere',
  'jobs',
  'ausbildung',
];

String _bareHost(String host) => host.toLowerCase().startsWith('www.')
    ? host.substring(4)
    : host.toLowerCase();

List<Uri> findContactPageLinks(String html, Uri base) {
  final doc = html_parser.parse(html);
  final found = <(int, Uri)>[];
  final seen = <String>{};
  for (final a in doc.querySelectorAll('a[href]')) {
    final href = (a.attributes['href'] ?? '').trim();
    if (href.isEmpty || href.startsWith('#')) continue;
    final Uri resolved;
    try {
      resolved = base.resolve(href).removeFragment();
    } on FormatException {
      continue;
    }
    if (resolved.scheme != 'http' && resolved.scheme != 'https') continue;
    if (_bareHost(resolved.host) != _bareHost(base.host)) continue;
    final hay = '${resolved.path} ${a.text}'.toLowerCase();
    final rank = _pageKeywords.indexWhere(hay.contains);
    if (rank < 0) continue;
    if (!seen.add(resolved.toString())) continue;
    found.add((rank, resolved));
  }
  // Stable sort by keyword priority (List.sort is not guaranteed stable).
  final indexed = [for (var i = 0; i < found.length; i++) (i, found[i])];
  indexed.sort((x, y) {
    final c = x.$2.$1.compareTo(y.$2.$1);
    return c != 0 ? c : x.$1.compareTo(y.$1);
  });
  return [for (final e in indexed.take(3)) e.$2.$2];
}
