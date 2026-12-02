import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/website_scraper.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Redirect implements RedirectRecord {
  _Redirect(this.location);
  @override
  final Uri location;
  @override
  String get method => 'GET';
  @override
  int get statusCode => 302;
}

typedef _Handler = Future<(int, String, String)> Function(RequestOptions o);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  _Handler handler;
  Map<String, List<String>> extraHeaders = {};
  Uri? redirectTo;
  int pulled = 0;
  int chunkCount = 0;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, type, body) = await handler(options);
    if (chunkCount > 0) {
      Stream<Uint8List> chunks() async* {
        for (var i = 0; i < chunkCount; i++) {
          pulled++;
          yield Uint8List.fromList(List.filled(300 * 1024, 0x61));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      }

      return ResponseBody(
        chunks(),
        status,
        headers: {
          Headers.contentTypeHeader: [type],
        },
      );
    }
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [type],
        ...extraHeaders,
      },
    )..redirects = redirectTo == null ? null : [_Redirect(redirectTo!)];
  }

  @override
  void close({bool force = false}) {}
}

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

void main() {
  late CacheStore cache;
  late _FakeAdapter adapter;
  late WebsiteScraper scraper;
  final site = Uri.parse('https://www.baeckerei-muster.de/');

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    adapter = _FakeAdapter((o) async {
      final isHome = o.uri.path == '/' || o.uri.path.isEmpty;
      return (
        200,
        'text/html; charset=utf-8',
        _fixture(isHome ? 'homepage_sample.html' : 'impressum_sample.html'),
      );
    });
    scraper = WebsiteScraper(Dio()..httpClientAdapter = adapter, cache);
  });

  tearDown(() => cache.db.close());

  test('scraper follows impressum and extracts email', () async {
    final contacts = await scraper.contacts(site);
    expect(adapter.requests.length, greaterThan(1));
    expect(adapter.requests.length, lessThanOrEqualTo(4));
    expect(
      adapter.requests.any((r) => r.uri.path.contains('impressum')),
      isTrue,
    );
    expect(contacts.where((c) => c.kind == ContactKind.email), isNotEmpty);
    expect(contacts.every((c) => c.source == ContactSource.website), isTrue);
    expect(contacts.toSet().length, contacts.length);
    expect(adapter.requests.first.receiveTimeout, const Duration(seconds: 8));
  });

  test('scraper returns [] on timeout', () async {
    adapter.handler = (o) async => throw DioException.receiveTimeout(
      timeout: const Duration(seconds: 8),
      requestOptions: o,
    );
    expect(await scraper.contacts(site), isEmpty);
  });

  test('scraper skips non-html and non-http', () async {
    adapter.handler = (o) async => (200, 'application/pdf', 'x');
    expect(await scraper.contacts(site), isEmpty);
    expect(await scraper.contacts(Uri.parse('ftp://example.com/')), isEmpty);
  });

  test('scraper skips oversized bodies', () async {
    adapter.handler = (o) async => (200, 'text/html', 'a' * (1024 * 1024 + 1));
    expect(await scraper.contacts(site), isEmpty);
  });

  test('scraper keeps what it collected when a later page fails', () async {
    adapter.handler = (o) async {
      if (o.uri.path != '/') {
        throw DioException.connectionError(requestOptions: o, reason: 'down');
      }
      return (200, 'text/html', _fixture('homepage_sample.html'));
    };
    expect(await scraper.contacts(site), isNotEmpty);
  });

  test('scraper caches by host', () async {
    await scraper.contacts(site);
    final n = adapter.requests.length;
    final again = await scraper.contacts(site);
    expect(adapter.requests.length, n);
    expect(again, isNotEmpty);
  });

  test('scraper skips pages whose content-length exceeds 1 MB', () async {
    adapter.extraHeaders = {
      Headers.contentLengthHeader: ['${1024 * 1024 + 1}'],
    };
    adapter.handler = (o) async => (200, 'text/html', '<html></html>');
    expect(await scraper.contacts(site), isEmpty);
  });

  test('scraper discards pages redirected to another host', () async {
    adapter.redirectTo = Uri.parse('https://parking.example.net/');
    expect(await scraper.contacts(site), isEmpty);
  });

  test('scraper accepts www-only host differences after redirect', () async {
    adapter.redirectTo = Uri.parse('https://baeckerei-muster.de/');
    expect(await scraper.contacts(site), isNotEmpty);
  });

  test('scraper stops reading a chunked body above 1 MB', () async {
    adapter.chunkCount = 5; // 5 x 300 KB, no content-length header
    adapter.handler = (o) async => (200, 'text/html', '');
    expect(await scraper.contacts(site), isEmpty);
    expect(adapter.pulled, lessThan(5));
    expect(adapter.pulled, greaterThanOrEqualTo(4));
  });

  test('scraper never contacts local or private hosts', () async {
    for (final url in [
      'http://localhost/',
      'http://intranet.localhost/',
      'http://127.0.0.1/',
      'http://10.0.0.5/',
      'http://172.16.3.4/',
      'http://172.31.255.255/',
      'http://192.168.1.1/',
      'http://169.254.169.254/',
      'http://0.0.0.0/',
      'http://[::1]/',
      'http://[fd00::1]/',
      'http://[fe80::1]/',
      'http://[::ffff:192.168.1.1]/',
    ]) {
      expect(await scraper.contacts(Uri.parse(url)), isEmpty, reason: url);
    }
    expect(adapter.requests, isEmpty);
  });

  test('isPublicWebHost accepts public names and addresses', () {
    expect(isPublicWebHost('www.baeckerei-muster.de'), isTrue);
    expect(isPublicWebHost('172.32.0.1'), isTrue);
    expect(isPublicWebHost('8.8.8.8'), isTrue);
    expect(isPublicWebHost('2a00:1450::1'), isTrue);
    expect(isPublicWebHost('LOCALHOST'), isFalse);
    expect(isPublicWebHost('fc00::1'), isFalse);
  });
}
