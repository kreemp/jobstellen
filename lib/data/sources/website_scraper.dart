import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/domain/contact_extractor.dart';
import 'package:jobstellen/domain/models.dart';

/// False for hosts that point into the local network: `localhost`,
/// loopback, private (10/8, 172.16/12, 192.168/16), link-local, unspecified
/// and IPv6 loopback/ULA/link-local literals, and numeric hosts that are not
/// plain IP addresses. Other host names are accepted (no DNS lookup).
bool isPublicWebHost(String host) {
  var h = host.trim().toLowerCase();
  if (h.startsWith('[') && h.endsWith(']')) h = h.substring(1, h.length - 1);
  if (h.endsWith('.')) h = h.substring(0, h.length - 1);
  if (h.isEmpty || h == 'localhost' || h.endsWith('.localhost')) return false;
  final ip = InternetAddress.tryParse(h);
  if (ip == null) {
    // "2130706433" or "0x7f.1" may still resolve to a local address.
    return !RegExp(r'^(?:0x[0-9a-f]*|\d+)(?:\.(?:0x[0-9a-f]*|\d+))*$')
        .hasMatch(h);
  }
  final b = ip.rawAddress;
  if (ip.type == InternetAddressType.IPv4) return _publicV4(b);
  bool zeros(int from, int to) => b.sublist(from, to).every((x) => x == 0);
  if (zeros(0, 15) && (b[15] == 0 || b[15] == 1)) return false; // :: and ::1
  if (zeros(0, 10) && b[10] == 0xff && b[11] == 0xff) {
    return _publicV4(b.sublist(12)); // IPv4-mapped
  }
  if ((b[0] & 0xfe) == 0xfc) return false; // fc00::/7 unique local
  if (b[0] == 0xfe && (b[1] & 0xc0) == 0x80) return false; // fe80::/10
  return true;
}

bool _publicV4(List<int> b) =>
    !(b[0] == 0 ||
        b[0] == 10 ||
        b[0] == 127 ||
        (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
        (b[0] == 192 && b[1] == 168) ||
        (b[0] == 169 && b[1] == 254));

/// Contacts of one page and, when [base] is given, its contact page links;
/// parsed in a background isolate (pages can be up to 1 MB).
Future<(List<Contact>, List<Uri>)> _parsePage(String html, Uri? base) =>
    Isolate.run(
      () => (
        extractContactsFromHtml(html),
        base == null ? const <Uri>[] : findContactPageLinks(html, base),
      ),
    );

/// Best-effort scraper for the company website: homepage plus up to three
/// Impressum/Kontakt pages. One attempt per page, no retries.
class WebsiteScraper {
  WebsiteScraper(this._dio, this._cache);

  final Dio _dio;
  final CacheStore _cache;

  static const _ttl = Duration(days: 7);
  static const _timeout = Duration(seconds: 8);
  static const _maxBytes = 1024 * 1024;
  static const _maxSubPages = 3;

  Future<List<Contact>> contacts(Uri website) async {
    if (website.scheme != 'http' && website.scheme != 'https') return [];
    if (website.host.isEmpty || !isPublicWebHost(website.host)) return [];

    final key = 'web:${website.host}';
    final cached = await _readCache(key);
    if (cached is List) {
      try {
        return [
          for (final e in cached)
            Contact.fromJson((e as Map).cast<String, dynamic>()),
        ];
      } catch (_) {
        // corrupt row: treat as miss
      }
    }

    final found = <Contact>{};
    try {
      final home = await _page(website);
      if (home != null) {
        final (contacts, links) = await _parsePage(home, website);
        found.addAll(contacts);
        for (final link in links.take(_maxSubPages)) {
          final html = await _page(link);
          if (html != null) found.addAll((await _parsePage(html, null)).$1);
        }
      }
    } catch (_) {
      // best-effort: return what was collected; do not cache partial results
      return found.toList();
    }

    final result = found.toList();
    try {
      await _cache.putJson(key, [for (final c in result) c.toJson()], _ttl);
    } catch (_) {
      // cache is best-effort
    }
    return result;
  }

  /// HTML body of [url], or null when it is not HTML, too large, or was
  /// served from another host after redirects. The whole fetch (headers and
  /// body) is bounded to 8 s and 1 MB.
  Future<String?> _page(Uri url) async {
    final cancel = CancelToken();
    try {
      return await globalLimiter
          .run(() => _fetch(url, cancel))
          .timeout(_timeout);
    } on TimeoutException {
      cancel.cancel();
      rethrow;
    }
  }

  Future<String?> _fetch(Uri url, CancelToken cancel) async {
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
    String bare(String h) => h.startsWith('www.') ? h.substring(4) : h;
    final type = res.headers.value(Headers.contentTypeHeader) ?? '';
    final length = int.tryParse(
      res.headers.value(Headers.contentLengthHeader) ?? '',
    );
    if (bare(res.realUri.host) != bare(url.host) ||
        !type.toLowerCase().contains('text/html') ||
        (length != null && length > _maxBytes)) {
      cancel.cancel();
      await _discard(stream);
      return null;
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in stream.stream) {
      bytes.add(chunk);
      if (bytes.length > _maxBytes) {
        cancel.cancel();
        return null;
      }
    }
    return utf8.decode(bytes.takeBytes(), allowMalformed: true);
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
