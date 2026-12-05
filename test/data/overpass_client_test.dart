import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/overpass_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Answers each request with the next entry of [script]: an int is an HTTP
/// status (a JSON body is only sent for 200), a [DioExceptionType] is thrown.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.script, {this.okBody = '{"elements":[]}'});

  /// Entries may also be a `String`: sent as a 200 body (HTML, truncated JSON).
  final List<Object> script;
  final String okBody;
  final urls = <String>[];
  final bodies = <String>[];
  final contentTypes = <String?>[];
  final receiveTimeouts = <Duration?>[];
  final cancelTokens = <CancelToken?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    urls.add(options.uri.toString());
    bodies.add(options.data as String);
    contentTypes.add(options.contentType);
    receiveTimeouts.add(options.receiveTimeout);
    cancelTokens.add(options.cancelToken);
    final step = script[urls.length - 1];
    if (step is Completer<void>) {
      // A request that hangs until the caller gives up.
      await step.future;
    }
    if (step is DioExceptionType) {
      throw DioException(requestOptions: options, type: step);
    }
    if (step is String) {
      return ResponseBody.fromString(
        step,
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    final status = step as int;
    return ResponseBody.fromString(
      status == 200 ? okBody : 'err',
      status,
      headers: {
        Headers.contentTypeHeader: [
          status == 200 ? 'application/json' : 'text/plain',
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _hamburg = CityPoint(name: 'Hamburg', lat: 53.5511, lon: 9.9937);
const _mirrors = ['https://m1.test/api', 'https://m2.test/api'];

String _fixture() =>
    File('test/fixtures/overpass_hamburg.json').readAsStringSync();

void main() {
  late CacheStore cache;
  final delays = <Duration>[];

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    delays.clear();
  });

  tearDown(() => cache.db.close());

  OverpassClient make(_FakeAdapter a, {List<String> mirrors = _mirrors}) =>
      OverpassClient(
        Dio()..httpClientAdapter = a,
        cache,
        mirrors: mirrors,
        delay: (d) async => delays.add(d),
      );

  String decodedQuery(String body) {
    expect(body, startsWith('data='));
    return Uri.decodeQueryComponent(body.substring(5));
  }

  test('a mirror that failed goes last for a while', () async {
    var now = DateTime(2026, 12, 5, 12);
    final a = _FakeAdapter([
      DioExceptionType.connectionTimeout, // m1 down
      200, // m2
      200, // second search: m2 first
      200, // after the pause: m1 again
    ]);
    final client = OverpassClient(
      Dio()..httpClientAdapter = a,
      cache,
      mirrors: _mirrors,
      delay: (d) async => delays.add(d),
      now: () => now,
    );
    await client.places(center: _hamburg, radiusKm: 5);
    await cache.clear();
    await client.places(center: _hamburg, radiusKm: 5);
    expect(a.urls[2], _mirrors[1]);
    await cache.clear();
    now = now.add(OverpassClient.mirrorPause + const Duration(minutes: 1));
    await client.places(center: _hamburg, radiusKm: 5);
    expect(a.urls[3], _mirrors[0]);
  });

  group('buildOverpassQuery', () {
    test('caps radius at 15 km', () async {
      final a = _FakeAdapter([200]);
      await make(a).places(center: _hamburg, radiusKm: 40);
      expect(decodedQuery(a.bodies.single), contains('around:15000,'));
      expect(decodedQuery(a.bodies.single), isNot(contains('around:40000')));
    });

    test('query uses profession filters', () {
      final q = buildOverpassQuery(_hamburg, 5000, const [
        OsmTagFilter(key: 'craft', values: ['bakery', 'butcher']),
        OsmTagFilter(key: 'office', values: []),
      ]);
      expect(
        q,
        '[out:json][timeout:25];('
        'nwr(around:5000,53.5511,9.9937)[name][craft=bakery];'
        'nwr(around:5000,53.5511,9.9937)[name][craft=butcher];'
        'nwr(around:5000,53.5511,9.9937)[name][office];'
        ');out center tags 400;',
      );
    });

    test('quotes unusual values', () {
      final q = buildOverpassQuery(_hamburg, 1000, const [
        OsmTagFilter(key: 'shop', values: ['a b"c']),
      ]);
      expect(q, contains(r'[shop="a b\"c"]'));
    });

    test('default company filters cover the brief', () {
      final q = buildOverpassQuery(_hamburg, 1000, defaultCompanyFilters);
      for (final k in [
        'office',
        'craft',
        'company',
        'industrial',
        'healthcare',
      ]) {
        expect(q, contains('[name][$k];'));
      }
      for (final v in [
        'clinic',
        'dentist',
        'doctors',
        'pharmacy',
        'kindergarten',
      ]) {
        expect(q, contains('[name][amenity=$v];'));
      }
    });
  });

  group('places', () {
    test('parses places with contacts and center', () async {
      final a = _FakeAdapter([200], okBody: _fixture());
      final r = await make(a).places(center: _hamburg, radiusKm: 5);

      expect(r.map((p) => p.id), [
        'node/123456789',
        'way/987654321',
        'relation/555000',
      ]);
      final bakery = r[0];
      expect(bakery.name, 'Bäckerei Nord');
      expect(bakery.lat, 53.5522);
      expect(bakery.lon, 9.9931);
      expect(bakery.website, 'https://www.baeckerei-nord.example');
      expect(bakery.phone, '+49 40 123456');
      expect(bakery.email, 'info@baeckerei-nord.example');
      expect(bakery.address, 'Mönckebergstraße 7, 20095 Hamburg');
      expect(bakery.categoryKey, 'craft:bakery');

      final way = r[1];
      expect(way.lat, 53.5498);
      expect(way.lon, 9.9972);
      expect(way.website, 'https://elbblick.example');
      expect(way.address, isNull);
      expect(way.categoryKey, 'office:lawyer');

      final rel = r[2];
      expect(rel.lat, 53.5531);
      expect(rel.categoryKey, 'amenity:doctors');
    });

    test('deduplicates by id and skips nameless or coordinate-less', () async {
      final body = jsonEncode({
        'elements': [
          {
            'type': 'node',
            'id': 1,
            'lat': 1.0,
            'lon': 2.0,
            'tags': {'name': 'A'},
          },
          {
            'type': 'node',
            'id': 1,
            'lat': 1.0,
            'lon': 2.0,
            'tags': {'name': 'A'},
          },
          {
            'type': 'node',
            'id': 2,
            'lat': 1.0,
            'lon': 2.0,
            'tags': {'office': 'x'},
          },
          {
            'type': 'way',
            'id': 3,
            'tags': {'name': 'B'},
          },
        ],
      });
      final r = await make(_FakeAdapter([200], okBody: body))
          .places(center: _hamburg, radiusKm: 5);
      expect(r.map((p) => p.id), ['node/1']);
    });

    test('posts form data with a 30 s receive timeout', () async {
      final a = _FakeAdapter([200]);
      await make(a).places(center: _hamburg, radiusKm: 5);
      expect(a.urls.single, 'https://m1.test/api');
      expect(
        a.contentTypes.single,
        startsWith('application/x-www-form-urlencoded'),
      );
      expect(a.receiveTimeouts.single, const Duration(seconds: 30));
      expect(decodedQuery(a.bodies.single), contains('out center tags 400;'));
    });

    test('tries next mirror on 502', () async {
      final a = _FakeAdapter([502, 200], okBody: _fixture());
      final r = await make(a).places(center: _hamburg, radiusKm: 5);
      expect(r, isNotEmpty);
      expect(a.urls, ['https://m1.test/api', 'https://m2.test/api']);
      expect(delays, [const Duration(seconds: 1)]);
    });

    test('falls through timeouts, connection errors and 429', () async {
      final a = _FakeAdapter([
        DioExceptionType.receiveTimeout,
        DioExceptionType.connectionError,
        429,
        200,
      ], okBody: _fixture());
      final c = make(
        a,
        mirrors: [..._mirrors, 'https://m3.test/a', 'https://m4.test/a'],
      );
      final r = await c.places(center: _hamburg, radiusKm: 5);
      expect(r, isNotEmpty);
      expect(delays, const [
        Duration(seconds: 1),
        Duration(seconds: 2),
        Duration(seconds: 4),
      ]);
    });

    for (final bad in <String, String>{
      'HTML': '<html>busy</html>',
      'truncated JSON': '{"elements": [{"type": "no',
      'non-object JSON': '[1,2]',
      'missing elements': '{"version":0.6}',
      'runtime error remark':
          '{"remark":"runtime error: Query timed out","elements":[]}',
      'out of memory remark':
          '{"remark":"runtime error: out of memory","elements":[]}',
    }.entries) {
      test('200 ${bad.key} falls to next mirror', () async {
        final a = _FakeAdapter([bad.value, 200], okBody: _fixture());
        final r = await make(a).places(center: _hamburg, radiusKm: 5);
        expect(r, isNotEmpty);
        expect(a.urls.length, 2);
        expect(delays, [const Duration(seconds: 1)]);
      });
    }

    test(
      'all mirrors with bad 200 bodies: unavailable, nothing cached',
      () async {
        const remark = '{"remark":"runtime error: timed out","elements":[]}';
        final a = _FakeAdapter([remark, remark, 200], okBody: _fixture());
        final c = make(a);
        await expectLater(
          c.places(center: _hamburg, radiusKm: 5),
          throwsA(isA<OverpassUnavailable>()),
        );
        // not cached: a later call goes to the network again
        final r = await c.places(center: _hamburg, radiusKm: 5);
        expect(r, isNotEmpty);
        expect(a.urls.length, 3);
      },
    );

    test('empty filter list returns nothing without a request', () async {
      final a = _FakeAdapter([200]);
      final r = await make(a)
          .places(center: _hamburg, radiusKm: 5, filters: const []);
      expect(r, isEmpty);
      expect(a.urls, isEmpty);
    });

    test('throws OverpassUnavailable when all mirrors fail', () async {
      final a = _FakeAdapter([503, DioExceptionType.connectionTimeout]);
      await expectLater(
        make(a).places(center: _hamburg, radiusKm: 5),
        throwsA(isA<OverpassUnavailable>()),
      );
      expect(a.urls.length, 2);
      expect(delays, [const Duration(seconds: 1)]);
    });

    test('throws immediately on a non-transient error', () async {
      final a = _FakeAdapter([400, 200]);
      await expectLater(
        make(a).places(center: _hamburg, radiusKm: 5),
        throwsA(isA<DioException>()),
      );
      expect(a.urls.length, 1);
      expect(delays, isEmpty);
    });

    test('caches by rounded center, radius and filters', () async {
      final a = _FakeAdapter([200, 200], okBody: _fixture());
      final c = make(a);
      final first = await c.places(center: _hamburg, radiusKm: 5);
      final second = await c.places(
        center: const CityPoint(name: 'x', lat: 53.5549, lon: 9.9901),
        radiusKm: 5,
      );
      expect(a.urls.length, 1);
      expect(second.map((p) => p.id), first.map((p) => p.id));
      expect(second.first.categoryKey, 'craft:bakery');

      await c.places(center: _hamburg, radiusKm: 6);
      expect(a.urls.length, 2);
    });
  });

  group('cancellation', () {
    test('the token reaches the request', () async {
      final a = _FakeAdapter([200]);
      final token = CancelToken();
      await make(a).places(center: _hamburg, radiusKm: 5, cancelToken: token);
      expect(a.cancelTokens.single, same(token));
    });

    test('cancelled mid-request: aborts, no further mirror', () async {
      final a = _FakeAdapter([Completer<void>(), 200]);
      final token = CancelToken();
      final result = make(a)
          .places(center: _hamburg, radiusKm: 5, cancelToken: token);
      await pumpEventQueue();
      expect(a.urls, hasLength(1));

      token.cancel('budget');

      await expectLater(
        result,
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      expect(a.urls, hasLength(1));
      expect(delays, isEmpty);
    });

    test('cancelled during the wait between mirrors: stops', () async {
      final a = _FakeAdapter([502, 200]);
      final token = CancelToken();
      final client = OverpassClient(
        Dio()..httpClientAdapter = a,
        cache,
        mirrors: _mirrors,
        delay: (d) {
          delays.add(d);
          token.cancel('budget');
          return Completer<void>().future; // a wait that never ends
        },
      );

      await expectLater(
        client.places(center: _hamburg, radiusKm: 5, cancelToken: token),
        throwsA(isA<DioException>()),
      );
      expect(a.urls, hasLength(1));
      expect(delays, [const Duration(seconds: 1)]);
    });

    test('an already cancelled token sends nothing', () async {
      final a = _FakeAdapter([200]);
      final token = CancelToken()..cancel();
      await expectLater(
        make(a).places(center: _hamburg, radiusKm: 5, cancelToken: token),
        throwsA(isA<DioException>()),
      );
      expect(a.urls, isEmpty);
    });
  });

  test('decodes large bodies (over 100 KB) and truncated ones', () async {
    final elements = [
      for (var i = 0; i < 1500; i++)
        {
          'type': 'node',
          'id': i,
          'lat': 53.55,
          'lon': 9.99,
          'tags': {'name': 'Firma $i', 'craft': 'carpenter'},
        },
    ];
    final big = jsonEncode({'elements': elements});
    expect(big.length, greaterThan(100 * 1024));
    final places = await make(
      _FakeAdapter([big.substring(0, big.length - 10), big]),
    ).places(center: _hamburg, radiusKm: 5);
    expect(places, hasLength(1500));
    expect(places.last.name, 'Firma 1499');
  });
}
