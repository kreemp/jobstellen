import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/geo.dart';
import 'package:jobstellen/data/sources/ba_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

typedef _Handler = (int, String) Function(RequestOptions o);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  _Handler handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = handler(options);
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

const _berlin = CityPoint(name: 'Berlin', lat: 52.52, lon: 13.405);

void main() {
  late CacheStore cache;
  late _FakeAdapter adapter;
  late BaClient client;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    adapter = _FakeAdapter((_) => (200, _fixture('ba_list_ausbildung.json')));
    client = BaClient(Dio()..httpClientAdapter = adapter, cache);
  });

  tearDown(() => cache.db.close());

  Future<BaPage> searchAus() =>
      client.search(city: _berlin, radiusKm: 25, type: VacancyType.ausbildung);

  test('parses ausbildung list', () async {
    final page = await searchAus();
    final raw = jsonDecode(_fixture('ba_list_ausbildung.json')) as Map;
    expect(page.items.length, (raw['ergebnisliste'] as List).length);
    expect(page.total, raw['maxErgebnisse']);
    final v = page.items.first;
    expect(v.companyName, 'BAUHAUS AG');
    expect(v.type, VacancyType.ausbildung);
    expect(v.source, SourceKind.ba);
    expect(v.refId, '16818-100906961-S');
    expect(v.title, 'Kaufleute im Einzelhandel');
    expect(v.profession, 'Kaufmann/-frau - Einzelhandel');
    expect(v.lat, closeTo(52.513, 0.001));
    expect(v.lon, closeTo(13.416, 0.001));
    expect(v.payGiven, isFalse);
    expect(v.distanceKm, closeTo(1.1, 1.0));
    expect(v.address, '10179 Berlin');
    expect(v.publishedAt, DateTime.parse('2026-11-30'));
    expect(v.startDate, DateTime.parse('2026-12-01'));
    expect(
      v.url,
      'https://www.arbeitsagentur.de/jobsuche/jobdetail/16818-100906961-S',
    );
  });

  test('maps employer hash, street address and missing coordinates', () async {
    adapter.handler = (_) => (
      200,
      jsonEncode({
        'maxErgebnisse': 1,
        'ergebnisliste': [
          {
            'referenznummer': 'x-1',
            'stellenangebotsTitel': 'T',
            'firma': 'F',
            'arbeitgeberKundennummerHash': 'abc=',
            'stellenlokationen': [
              {
                'adresse': {
                  'strasse': 'Weg',
                  'hausnummer': '3',
                  'plz': '10115',
                  'ort': 'Berlin',
                },
              },
            ],
          },
        ],
      }),
    );
    final v = (await searchAus()).items.single;
    expect(v.companyKey, 'abc=');
    expect(v.lat, isNull);
    expect(v.distanceKm, isNull);
    expect(v.address, 'Weg 3, 10115 Berlin');
  });

  test('sends api key header and angebotsart=34 for praktikum', () async {
    adapter.handler = (_) => (200, _fixture('ba_list_praktikum.json'));
    final page = await client.search(
      was: 'Informatik',
      city: _berlin,
      radiusKm: 30,
      type: VacancyType.praktikum,
      page: 2,
      size: 50,
    );
    final r = adapter.requests.single;
    expect(r.headers['X-API-Key'], 'jobboerse-jobsuche');
    expect(r.uri.path, endsWith('/pc/v6/jobs'));
    expect(r.queryParameters['angebotsart'], 34);
    expect(r.queryParameters['wo'], 'Berlin');
    expect(r.queryParameters['umkreis'], 30);
    expect(r.queryParameters['page'], 2);
    expect(r.queryParameters['size'], 50);
    expect(r.queryParameters['was'], 'Informatik');
    expect(page.items.first.type, VacancyType.praktikum);
    expect(page.items.any((v) => v.companyKey != null), isTrue);
  });

  test('omits was when not given; ausbildung is angebotsart=4', () async {
    await searchAus();
    final q = adapter.requests.single.queryParameters;
    expect(q.containsKey('was'), isFalse);
    expect(q['angebotsart'], 4);
  });

  test('falls back to v4 on 403', () async {
    adapter.handler = (o) => o.uri.path.contains('/pc/v6/')
        ? (403, '{}')
        : (200, _fixture('ba_list_ausbildung.json'));
    final page = await searchAus();
    expect(page.items, isNotEmpty);
    expect(adapter.requests.map((r) => r.uri.path), [
      endsWith('/pc/v6/jobs'),
      endsWith('/pc/v4/jobs'),
    ]);
  });

  test('throws BaUnavailable when all versions return 403/404', () async {
    var n = 0;
    adapter.handler = (_) => (n++ == 0 ? 403 : 404, '{}');
    await expectLater(searchAus(), throwsA(isA<BaUnavailable>()));
  });

  test('non-fallback errors propagate without fallback', () async {
    adapter.handler = (_) => (400, '{}');
    await expectLater(searchAus(), throwsA(isA<DioException>()));
    expect(adapter.requests.length, 1);
  });

  test('details parses description and flags', () async {
    adapter.handler = (_) => (200, _fixture('ba_details.json'));
    final d = await client.details('10000-1208540025-S');
    expect(d.description, startsWith('# Über uns'));
    expect(d.payGiven, isFalse);
    expect(d.isTemp, isFalse);
    expect(d.isPrivateAgency, isFalse);

    final raw = jsonDecode(_fixture('ba_details.json')) as Map<String, dynamic>
      ..['verguetungsangabe'] = 'TARIF'
      ..['istArbeitnehmerUeberlassung'] = true
      ..['istPrivateArbeitsvermittlung'] = true;
    adapter.handler = (_) => (200, jsonEncode(raw));
    final d2 = await client.details('other-ref');
    expect(d2.payGiven, isTrue);
    expect(d2.isTemp, isTrue);
    expect(d2.isPrivateAgency, isTrue);
  });

  test('details base64-encodes refnr and prefers v4', () async {
    adapter.handler = (_) => (200, _fixture('ba_details.json'));
    await client.details('10000-1208821439-S');
    final r = adapter.requests.single;
    expect(r.uri.path, endsWith('/pc/v4/jobdetails/MTAwMDAtMTIwODgyMTQzOS1T'));
    expect(r.headers['X-API-Key'], 'jobboerse-jobsuche');
  });

  test('details falls back to v6 on 403', () async {
    adapter.handler = (o) => o.uri.path.contains('/pc/v4/')
        ? (403, '{}')
        : (200, _fixture('ba_details.json'));
    final d = await client.details('10000-1208821439-S');
    expect(d.description, isNotNull);
    expect(adapter.requests.last.uri.path, contains('/pc/v6/jobdetails/'));
  });

  test('sends wo as "<plz> <name>" when the postcode is known', () async {
    await client.search(
      city: const CityPoint(
        name: 'Neustadt',
        plz: '67433',
        lat: 49.35,
        lon: 8.14,
      ),
      radiusKm: 25,
      type: VacancyType.ausbildung,
    );
    expect(adapter.requests.single.queryParameters['wo'], '67433 Neustadt');
  });

  test('cache key includes the rounded centre', () async {
    await searchAus();
    // Same name, other place: a new request.
    await client.search(
      city: const CityPoint(name: 'Berlin', lat: 48.0, lon: 11.0),
      radiusKm: 25,
      type: VacancyType.ausbildung,
    );
    expect(adapter.requests, hasLength(2));
  });

  test('cached items get distances from the current centre', () async {
    await searchAus();
    const moved = CityPoint(name: 'Berlin', lat: 52.5249, lon: 13.4001);
    final page = await client.search(
      city: moved,
      radiusKm: 25,
      type: VacancyType.ausbildung,
    );
    expect(adapter.requests, hasLength(1));
    final v = page.items.firstWhere((v) => v.lat != null);
    expect(
      v.distanceKm,
      closeTo(haversineKm(moved.lat, moved.lon, v.lat!, v.lon!), 1e-9),
    );
  });

  test('drops vacancies farther than 1.2 x radius', () async {
    Map<String, Object?> item(String ref, [double? lat, double? lon]) => {
      'referenznummer': ref,
      'stellenangebotsTitel': 'T',
      'firma': 'F',
      'stellenlokationen': [
        {'breite': ?lat, 'laenge': ?lon},
      ],
    };
    adapter.handler = (_) => (
      200,
      jsonEncode({
        'maxErgebnisse': 3,
        'ergebnisliste': [
          item('near', 52.53, 13.41),
          item('munich', 48.14, 11.58),
          item('nocoords'),
        ],
      }),
    );
    final page = await searchAus();
    expect(page.items.map((v) => v.refId), ['near', 'nocoords']);
    expect(page.fetched, 3);
    // Same on a cache hit.
    final again = await searchAus();
    expect(again.items.map((v) => v.refId), ['near', 'nocoords']);
    expect(again.fetched, 3);
  });

  test('a failing cache does not fail the request', () async {
    await cache.db.close();
    final page = await searchAus();
    expect(page.items, isNotEmpty);
    adapter.handler = (_) => (200, _fixture('ba_details.json'));
    final d = await client.details('r1');
    expect(d.description, isNotNull);
  });

  test('second call served from cache', () async {
    await searchAus();
    await searchAus();
    expect(adapter.requests.length, 1);

    adapter.handler = (_) => (200, _fixture('ba_details.json'));
    adapter.requests.clear();
    await client.details('r1');
    await client.details('r1');
    expect(adapter.requests.length, 1);
  });
}
