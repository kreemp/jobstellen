import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/careers_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// (status, content type, body) for a request URL; null = 404.
typedef _Route = (int, String, String)? Function(Uri uri);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.route);

  _Route route;
  final requests = <RequestOptions>[];

  List<Uri> get uris => [for (final r in requests) r.uri];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final r = route(options.uri) ?? (404, 'text/html', 'Not Found');
    return ResponseBody.fromString(
      r.$3,
      r.$1,
      headers: {
        Headers.contentTypeHeader: [r.$2],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _html = 'text/html; charset=utf-8';
const _xml = 'text/xml';
const _json = 'application/json; charset=utf-8';

Company _company(
  String? website, {
  String address = 'Musterweg 1, 28195 Bremen',
}) => Company(
  id: 'c1',
  name: 'Muster Solar GmbH',
  lat: 53.07,
  lon: 8.80,
  address: address,
  distanceKm: 2.5,
  website: website,
);

void main() {
  late CacheStore cache;
  late _FakeAdapter adapter;
  late CareersClient client;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    adapter = _FakeAdapter((_) => null);
    client = CareersClient(Dio()..httpClientAdapter = adapter, cache);
  });

  tearDown(() => cache.db.close());

  (int, String, String)? personioFeed(Uri u) =>
      u.host == '1komma5grad.jobs.personio.de' && u.path == '/xml'
      ? (200, _xml, _fixture('personio_1komma5grad.xml'))
      : null;

  test('personio xml → only Ausbildung/Praktikum vacancies', () async {
    adapter.route = personioFeed;
    final company = _company('https://1komma5grad.jobs.personio.de/');
    final result = await client.vacancies(company: company);

    expect(adapter.uris, [
      Uri.parse('https://1komma5grad.jobs.personio.de/xml?language=de'),
    ]);
    expect(adapter.requests.single.receiveTimeout, const Duration(seconds: 8));
    // Only the Bremen branch's postings: Remscheid and "Remote" are dropped.
    expect(result.map((v) => v.refId), [
      'cr:personio:2459881',
      'cr:personio:2459888',
    ]);
    expect(result.map((v) => v.type), [
      VacancyType.ausbildung,
      VacancyType.ausbildung,
    ]);
    final v = result.first;
    expect(
      v.title,
      'Ausbildung zum Anlagenmechaniker SHK (m/w/d) zum 01.08.2027 - '
      '1KOMMA5° Bremen',
    );
    expect(v.source, SourceKind.careers);
    expect(
      v.url,
      'https://1komma5grad.jobs.personio.de/job/2459881?language=de',
    );
    expect(v.companyName, 'Muster Solar GmbH');
    expect(v.companyKey, isNull);
    expect(v.lat, 53.07);
    expect(v.lon, 8.80);
    expect(v.address, 'Musterweg 1, 28195 Bremen');
    expect(v.distanceKm, 2.5);
    expect(v.publishedAt, DateTime.utc(2025, 12, 12, 10, 5, 46));
    expect(v.detailsLoaded, isTrue);
    expect(v.description, contains('Du erlernst die Montage'));
    expect(v.description, isNot(contains('<')));

    // A branch in Remscheid gets the Remscheid posting instead.
    final remscheid = await client.vacancies(
      company: _company(
        'https://1komma5grad.jobs.personio.de/',
        address: 'Hauptstr. 3, 42853 Remscheid',
      ),
    );
    expect(remscheid.map((v) => v.refId), ['cr:personio:2871134']);
    expect(remscheid.single.title, contains('Warehouse & Logistics'));
  });

  test('detects personio link on homepage', () async {
    adapter.route = (u) {
      if (u.host == 'www.muster-solar.de' && u.path == '/') {
        return (
          200,
          _html,
          '<html><body><nav><a href="/kontakt">Kontakt</a>'
              '<a href="https://1komma5grad.jobs.personio.de/?language=de">'
              'Offene Stellen</a></nav></body></html>',
        );
      }
      return personioFeed(u);
    };
    final result = await client.vacancies(
      company: _company('www.muster-solar.de'),
    );
    expect(adapter.uris.map((u) => '${u.host}${u.path}'), [
      'www.muster-solar.de/',
      '1komma5grad.jobs.personio.de/xml',
    ]);
    expect(result, hasLength(2));
  });

  test('softgarden feed parsed', () async {
    adapter.route = (u) => switch ('${u.host}${u.path}') {
      'muster-moebel.de/' => (
        200,
        _html,
        '<a href="/impressum">Impressum</a>'
            '<a href="/unternehmen/karriere">Karriere</a>',
      ),
      'muster-moebel.de/unternehmen/karriere' => (
        200,
        _html,
        '<h1>Jobs</h1><iframe '
            'src="https://home24.softgarden.io/de/widgets/jobs"></iframe>',
      ),
      'home24.career.softgarden.de/jobs.feed.json' => (
        200,
        _json,
        _fixture('softgarden_home24.json'),
      ),
      _ => null,
    };
    final result = await client.vacancies(
      company: _company(
        'https://muster-moebel.de',
        address: 'Industriestr. 5, 50735 Köln',
      ),
    );
    expect(adapter.requests, hasLength(3));
    expect(result, hasLength(1));
    final v = result.single;
    expect(v.refId, 'cr:softgarden:58069717');
    expect(v.type, VacancyType.ausbildung);
    expect(v.source, SourceKind.careers);
    expect(
      v.title,
      'Ausbildung zur Fachkraft für Lagerlogistik (m/w/d) im Möbel-Outlet Köln',
    );
    expect(v.url, startsWith('https://home24.softgarden.io/job/58069717/'));
    expect(v.publishedAt, DateTime.parse('2026-12-02T15:11:40.377+01:00'));
    expect(v.description, isNotEmpty);
    expect(v.description, isNot(contains('<')));
    expect(v.detailsLoaded, isTrue);
    expect(v.companyName, 'Muster Solar GmbH');
  });

  test('no ATS → empty, ≤ 3 page requests', () async {
    adapter.route = (u) => (
      200,
      _html,
      '<a href="/karriere">Karriere</a><a href="/jobs">Jobs</a>'
          '<a href="/stellen">Stellenangebote</a>'
          '<a href="/ausbildung">Ausbildung</a>'
          '<a href="https://other.example.org/karriere">Partner</a>',
    );
    final company = _company('https://www.muster-solar.de/');
    expect(await client.vacancies(company: company), isEmpty);
    expect(adapter.requests, hasLength(3)); // homepage + 2 career pages
    expect(adapter.uris.every((u) => u.host == 'www.muster-solar.de'), isTrue);

    // The empty result is cached: reopening the card does not re-scan.
    final n = adapter.requests.length;
    expect(await client.vacancies(company: company), isEmpty);
    expect(adapter.requests.length, n);
  });

  test('broken feed → empty, no throw', () async {
    for (final body in [
      '<workzag-jobs><position><id>1</id><name>Ausbildung',
      '<html>maintenance</html>',
    ]) {
      adapter.route = (u) => (200, _xml, body);
      expect(
        await client.vacancies(
          company: _company('https://broken.jobs.personio.de/'),
        ),
        isEmpty,
      );
    }
    adapter.route = (u) => (200, _json, '{"dataFeedElement": [{"item": 5}');
    expect(
      await client.vacancies(
        company: _company('https://broken.career.softgarden.de/'),
      ),
      isEmpty,
    );
    adapter.route = (u) => throw DioException.connectionError(
      requestOptions: RequestOptions(path: '$u'),
      reason: 'down',
    );
    expect(
      await client.vacancies(company: _company('https://down.example.de/')),
      isEmpty,
    );
    adapter.route = (_) => null; // 404 everywhere
    expect(
      await client.vacancies(
        company: _company('https://gone.jobs.personio.com/'),
      ),
      isEmpty,
    );
  });

  test('private host rejected', () async {
    for (final site in [
      'http://localhost/',
      'http://127.0.0.1/',
      'http://192.168.1.10/',
      'http://[::1]/',
      'ftp://example.de/',
      '',
      null,
    ]) {
      expect(
        await client.vacancies(company: _company(site)),
        isEmpty,
        reason: '$site',
      );
    }
    expect(adapter.requests, isEmpty);
  });

  test('a feed up to 5 MB is read, a bigger one is dropped', () async {
    final base = _fixture('personio_1komma5grad.xml');
    // Pad with an XML comment to ~2.5 MB (a real big-employer feed size).
    final big = base.replaceFirst(
      '<workzag-jobs>',
      '<workzag-jobs><!--${'x' * (2500 * 1024)}-->',
    );
    expect(big.length, greaterThan(2500 * 1024));
    adapter.route = (u) =>
        u.host == '1komma5grad.jobs.personio.de' ? (200, _xml, big) : null;
    final ok = await client.vacancies(
      company: _company('https://1komma5grad.jobs.personio.de/'),
    );
    expect(ok, isNotEmpty);

    final huge = base.replaceFirst(
      '<workzag-jobs>',
      '<workzag-jobs><!--${'x' * (6 * 1024 * 1024)}-->',
    );
    adapter.route = (u) =>
        u.host == 'big.jobs.personio.de' ? (200, _xml, huge) : null;
    final dropped = await client.vacancies(
      company: _company('https://big.jobs.personio.de/'),
    );
    expect(dropped, isEmpty);
  });
}
