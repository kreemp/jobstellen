import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/geo.dart';
import 'package:jobstellen/data/sources/nominatim_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _hamburg = CityPoint(name: 'Hamburg', lat: 53.5511, lon: 9.9937);

const _bakery = [
  OsmTagFilter(key: 'shop', values: ['bakery']),
];

String _fixture() =>
    File('test/fixtures/nominatim_baeckerei.json').readAsStringSync();

/// Test clock: only [advance] (the injected delay) moves it.
class _Clock {
  DateTime now = DateTime(2026, 12, 1, 12);
  final delays = <Duration>[];

  Future<void> advance(Duration d) async {
    delays.add(d);
    now = now.add(d);
  }
}

/// Answers each request with the next [script] entry: an int is an HTTP
/// status (an empty list for 200), a String is a 200 body.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.script, this.clock);

  final List<Object> script;
  final _Clock clock;
  final uris = <Uri>[];
  final times = <DateTime>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    uris.add(options.uri);
    times.add(clock.now);
    final step = script[uris.length - 1];
    if (step is Completer<void>) await step.future; // hangs until cancelled
    final status = step is int ? step : 200;
    final body = step is String ? step : (status == 200 ? '[]' : 'err');
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// One Nominatim jsonv2 result.
Map<String, Object?> _hit(
  String type,
  int id,
  String name, {
  double lat = 53.55,
  double lon = 10.0,
  String category = 'shop',
  String kind = 'bakery',
  Map<String, String>? extratags,
  Map<String, String> address = const {},
}) => {
  'osm_type': type,
  'osm_id': id,
  'lat': '$lat',
  'lon': '$lon',
  'category': category,
  'type': kind,
  'name': name,
  'address': address,
  'extratags': extratags,
};

void main() {
  late CacheStore cache;
  late _Clock clock;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    clock = _Clock();
  });
  tearDown(() => cache.db.close());

  NominatimClient make(_FakeAdapter a) => NominatimClient(
    Dio()..httpClientAdapter = a,
    cache,
    delay: clock.advance,
    now: () => clock.now,
  );

  test('maps every OSM tag used in professions.json to a phrase', () {
    final raw = jsonDecode(
      File('assets/data/professions.json').readAsStringSync(),
    ) as List;
    final missing = <String>{};
    for (final p in raw.cast<Map<String, dynamic>>()) {
      for (final f in (p['osm'] as List? ?? const [])) {
        final m = (f as Map).cast<String, dynamic>();
        for (final v in (m['values'] as List).cast<String>()) {
          final tag = '${m['key']}=$v';
          if (!nominatimPhrases.containsKey(tag)) missing.add(tag);
        }
      }
    }
    expect(missing, isEmpty);
    expect(nominatimPhrases['shop=bakery'], 'Bäckerei');
    expect(nominatimPhrases['amenity=restaurant'], 'Restaurant');
    expect(nominatimPhrases['craft=electrician'], 'Elektriker');
  });

  test('phrasesFor: distinct, known only, at most 4', () {
    expect(
      phrasesFor(const [
        OsmTagFilter(key: 'craft', values: ['bakery', 'unknown_thing']),
        OsmTagFilter(
          key: 'shop',
          values: ['bakery', 'pastry', 'butcher', 'florist', 'hairdresser'],
        ),
      ]),
      ['Bäckerei', 'Konditorei', 'Metzgerei', 'Blumenladen'],
    );
  });

  test('parses the fixture: ids, category, address, contacts', () async {
    final a = _FakeAdapter([_fixture()], clock);

    final places = await make(a)
        .places(center: _hamburg, radiusKm: 15, filters: _bakery);

    expect(places.map((p) => p.id), [
      'node/4427753592',
      'node/1288267194',
      'node/274850437',
      'node/3620684582',
      'node/3728396382',
    ]);
    final schanze = places.firstWhere((p) => p.id == 'node/274850437');
    expect(schanze.name, 'Schanzenbäcker');
    expect(schanze.lat, closeTo(53.544986, 1e-6));
    expect(schanze.lon, closeTo(10.0226721, 1e-6));
    expect(schanze.categoryKey, 'shop:bakery');
    expect(schanze.phone, '+49 40 23688303');
    expect(
      schanze.website,
      'https://www.schanzenbaeckerei.de/filialen/sachsenfeld',
    );
    expect(schanze.address, 'Sachsenfeld 2, 20097 Hamburg');
    final koerner = places.firstWhere((p) => p.id == 'node/1288267194');
    expect(koerner.address, 'Liebermannstraße 46, 22605 Hamburg');
    expect(koerner.website, isNull);
    expect(koerner.phone, isNull);
  });

  test('sends the bounded German query with a 15 km viewbox', () async {
    final a = _FakeAdapter(['[]'], clock);

    await make(a).places(center: _hamburg, radiusKm: 40, filters: _bakery);

    final uri = a.uris.single;
    expect(uri.host, 'nominatim.openstreetmap.org');
    expect(uri.path, '/search');
    final q = uri.queryParameters;
    expect(q['q'], 'Bäckerei');
    expect(q['format'], 'jsonv2');
    expect(q['limit'], '40');
    expect(q['extratags'], '1');
    expect(q['addressdetails'], '1');
    expect(q['bounded'], '1');
    expect(q['accept-language'], 'de');
    final box = q['viewbox']!.split(',').map(double.parse).toList();
    // lonMin, latMax, lonMax, latMin around the centre, 15 km each way.
    expect(box[0], lessThan(_hamburg.lon));
    expect(box[1], greaterThan(_hamburg.lat));
    expect(box[2], greaterThan(_hamburg.lon));
    expect(box[3], lessThan(_hamburg.lat));
    expect(
      haversineKm(_hamburg.lat, _hamburg.lon, box[1], _hamburg.lon),
      closeTo(15, 0.1),
    );
    expect(
      haversineKm(_hamburg.lat, _hamburg.lon, _hamburg.lat, box[2]),
      closeTo(15, 0.1),
    );
  });

  test('extratags contact:* keys, email, town and village', () async {
    final a = _FakeAdapter([
      jsonEncode([
        _hit(
          'way',
          7,
          'Bäckerei Dorf',
          extratags: {
            'contact:website': 'https://dorf.example',
            'contact:phone': '+49 1',
            'contact:email': 'info@dorf.example',
          },
          address: {'road': 'Dorfstr.', 'postcode': '21000', 'village': 'Dorf'},
        ),
        _hit(
          'relation',
          8,
          'Bäckerei Stadt',
          extratags: {
            'website': 'https://stadt.example',
            'phone': '+49 2',
            'email': 'a@stadt.example',
            'contact:website': 'https://other.example',
          },
          address: {'postcode': '22000', 'town': 'Kleinstadt'},
        ),
      ]),
    ], clock);

    final places = await make(a)
        .places(center: _hamburg, radiusKm: 15, filters: _bakery);

    final dorf = places.first;
    expect(dorf.id, 'way/7');
    expect(dorf.website, 'https://dorf.example');
    expect(dorf.phone, '+49 1');
    expect(dorf.email, 'info@dorf.example');
    expect(dorf.address, 'Dorfstr., 21000 Dorf');
    final stadt = places.last;
    expect(stadt.id, 'relation/8');
    expect(stadt.website, 'https://stadt.example');
    expect(stadt.email, 'a@stadt.example');
    expect(stadt.address, '22000 Kleinstadt');
  });

  test('drops nameless, out-of-radius, other categories and dupes', () async {
    final a = _FakeAdapter([
      jsonEncode([
        _hit('node', 1, 'Nah'),
        _hit('node', 1, 'Nah again'),
        _hit('node', 2, ''),
        _hit('node', 3, 'Fern', lat: 53.70),
        _hit('node', 4, 'Strasse', category: 'highway', kind: 'residential'),
        {..._hit('node', 5, 'Kaputt'), 'lat': 'x'},
      ]),
    ], clock);

    final places = await make(a)
        .places(center: _hamburg, radiusKm: 5, filters: _bakery);

    expect(places.map((p) => p.name), ['Nah']);
  });

  test('radius filter uses the fixture distances', () async {
    final a = _FakeAdapter([_fixture()], clock);

    final places = await make(a)
        .places(center: _hamburg, radiusKm: 5, filters: _bakery);

    expect(places.map((p) => p.name), [
      'Schanzenbäcker',
      'Ditsch',
      'Le Crobag',
    ]);
  });

  test('sequential requests at least 1.1 s apart, across calls', () async {
    final a = _FakeAdapter(['[]', '[]', '[]', '[]', '[]'], clock);
    final client = make(a);

    await client.places(
      center: _hamburg,
      radiusKm: 10,
      filters: const [
        OsmTagFilter(
          key: 'amenity',
          values: ['restaurant', 'cafe', 'fast_food', 'bank', 'library'],
        ),
      ],
    );
    expect(a.uris.map((u) => u.queryParameters['q']), [
      'Restaurant',
      'Café',
      'Imbiss',
      'Bank',
    ]);
    // A second search right after still keeps the spacing.
    await client.places(center: _hamburg, radiusKm: 10, filters: _bakery);

    expect(a.times, hasLength(5));
    for (var i = 1; i < a.times.length; i++) {
      expect(
        a.times[i].difference(a.times[i - 1]),
        greaterThanOrEqualTo(const Duration(milliseconds: 1100)),
      );
    }
  });

  test('stops at 429 and returns what it has', () async {
    final a = _FakeAdapter([
      jsonEncode([
        _hit('node', 1, 'Resto', category: 'amenity', kind: 'restaurant'),
      ]),
      429,
      '[]',
    ], clock);

    final places = await make(a).places(
      center: _hamburg,
      radiusKm: 10,
      filters: const [
        OsmTagFilter(key: 'amenity', values: ['restaurant', 'cafe', 'bank']),
      ],
    );

    expect(a.uris, hasLength(2));
    expect(places.single.name, 'Resto');
  });

  test('throws NominatimUnavailable when nothing could be loaded', () async {
    final a = _FakeAdapter([429], clock);

    await expectLater(
      make(a).places(center: _hamburg, radiusKm: 10, filters: _bakery),
      throwsA(isA<NominatimUnavailable>()),
    );
    expect(a.uris, hasLength(1));
  });

  test('no known phrase: no request, NominatimUnavailable', () async {
    final a = _FakeAdapter([], clock);

    await expectLater(
      make(a).places(
        center: _hamburg,
        radiusKm: 10,
        filters: const [
          OsmTagFilter(key: 'shop', values: ['no_such_shop']),
        ],
      ),
      throwsA(isA<NominatimUnavailable>()),
    );
    expect(a.uris, isEmpty);
  });

  test('caches per phrase, rounded centre and radius', () async {
    final a = _FakeAdapter([_fixture(), _fixture()], clock);
    final client = make(a);

    final first = await client.places(
      center: _hamburg,
      radiusKm: 15,
      filters: _bakery,
    );
    final again = await client.places(
      center: _hamburg.copyWith(lat: 53.5512, lon: 9.9941),
      radiusKm: 15,
      filters: _bakery,
    );
    expect(a.uris, hasLength(1));
    expect(again.map((p) => p.id), first.map((p) => p.id));
    expect(clock.delays, isEmpty);

    await client.places(center: _hamburg, radiusKm: 10, filters: _bakery);
    expect(a.uris, hasLength(2));
  });

  test('a broken cache is a miss and does not lose the result', () async {
    await cache.db.execute('DROP TABLE cache');
    final a = _FakeAdapter([_fixture()], clock);

    final places = await make(a)
        .places(center: _hamburg, radiusKm: 15, filters: _bakery);

    expect(places, hasLength(5));
  });

  test('token cancelled mid-request: partial places, nothing more', () async {
    final a = _FakeAdapter([
      jsonEncode([
        _hit('node', 1, 'Resto', category: 'amenity', kind: 'restaurant'),
      ]),
      Completer<void>(),
      '[]',
    ], clock);
    final token = CancelToken();

    final result = make(a).places(
      center: _hamburg,
      radiusKm: 10,
      filters: const [
        OsmTagFilter(key: 'amenity', values: ['restaurant', 'cafe', 'bank']),
      ],
      cancelToken: token,
    );
    while (a.uris.length < 2) {
      await pumpEventQueue();
    }
    token.cancel('budget');

    final places = await result;
    expect(places.single.name, 'Resto');
    expect(a.uris, hasLength(2));
  });

  test('token cancelled during the spacing wait: no request', () async {
    final a = _FakeAdapter([
      jsonEncode([
        _hit('node', 1, 'Resto', category: 'amenity', kind: 'restaurant'),
      ]),
      '[]',
    ], clock);
    final token = CancelToken();
    final client = NominatimClient(
      Dio()..httpClientAdapter = a,
      cache,
      delay: (d) {
        token.cancel('budget');
        return Completer<void>().future; // a wait that never ends
      },
      now: () => clock.now,
    );

    final places = await client.places(
      center: _hamburg,
      radiusKm: 10,
      filters: const [
        OsmTagFilter(key: 'amenity', values: ['restaurant', 'cafe']),
      ],
      cancelToken: token,
    );

    expect(places.single.name, 'Resto');
    expect(a.uris, hasLength(1));
  });

  test('stops before the next request once cancelled', () async {
    final a = _FakeAdapter(['[]', '[]'], clock);
    var cancelled = false;

    await make(a).places(
      center: _hamburg,
      radiusKm: 10,
      filters: const [
        OsmTagFilter(key: 'amenity', values: ['restaurant', 'cafe']),
      ],
      cancelled: () {
        final c = cancelled;
        cancelled = true;
        return c;
      },
    );

    expect(a.uris, hasLength(1));
  });
}
