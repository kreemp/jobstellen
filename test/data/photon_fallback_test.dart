import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _openMeteoHamb = {
  'results': [
    {
      'name': 'Hamburg',
      'latitude': 53.55073,
      'longitude': 9.99302,
      'feature_code': 'PPLA',
      'country_code': 'DE',
      'postcodes': ['22539', '20090'],
      'admin1': 'Freie und Hansestadt Hamburg',
    },
    {
      'name': 'Bezirk Hamburg-Nord',
      'latitude': 53.58,
      'longitude': 9.98,
      'feature_code': 'PPLX',
      'country_code': 'DE',
    },
    {
      'name': 'Hamb',
      'latitude': 51.57,
      'longitude': 6.38,
      'feature_code': 'PPL',
      'country_code': 'DE',
      'postcodes': ['47608'],
      'admin1': 'Nordrhein-Westfalen',
    },
  ],
};

const _nominatimPlz = [
  {
    'lat': '53.5509',
    'lon': '10.0003',
    'address': {
      'postcode': '20095',
      'city': 'Hamburg',
      'state': 'Hamburg',
      'country_code': 'de',
    },
  },
];

/// Photon never answers; Open-Meteo and Nominatim do.
class _Adapter implements HttpClientAdapter {
  _Adapter();

  bool photonUp = false;
  final hosts = <String>[];
  final paths = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    hosts.add(o.uri.host);
    paths.add('${o.uri.host}${o.uri.path}');
    Object body;
    switch (o.uri.host) {
      case 'photon.komoot.io':
        if (!photonUp) {
          throw DioException.connectionTimeout(
            timeout: const Duration(seconds: 10),
            requestOptions: o,
          );
        }
        body = {'features': <Object>[]};
      case 'geocoding-api.open-meteo.com':
        expect(o.uri.queryParameters['language'], 'de');
        expect(o.uri.queryParameters['countryCode'], 'DE');
        body = _openMeteoHamb;
      case 'nominatim.openstreetmap.org':
        body = o.uri.path == '/reverse' ? _nominatimPlz.first : _nominatimPlz;
      default:
        throw StateError(o.uri.toString());
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late CacheStore cache;
  late _Adapter adapter;
  late PhotonClient client;
  var now = DateTime(2026, 12, 5, 12);

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    now = DateTime(2026, 12, 5, 12);
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    adapter = _Adapter();
    client = PhotonClient(
      Dio()..httpClientAdapter = adapter,
      cache,
      now: () => now,
      delay: (_) async {},
    );
  });
  tearDown(() => cache.db.close());

  test('city suggestions come from Open-Meteo when Photon is down', () async {
    final r = await client.suggestCities('Hamb');
    expect(r.map((c) => c.name), ['Hamburg', 'Hamb']);
    expect(r.first.plz, isNull); // many postcodes: none is "the" PLZ
    expect(r.last.plz, '47608');
    expect(r.first.lat, closeTo(53.55, 0.01));
  });

  test(
    'after a failure Photon is skipped for a while, then tried again',
    () async {
      await client.suggestCities('Hamb');
      expect(adapter.hosts.where((h) => h == 'photon.komoot.io'), isNotEmpty);
      adapter.hosts.clear();
      await client.suggestCities('Hambu');
      await client.geocode('20457 Hamburg');
      expect(adapter.hosts, isNot(contains('photon.komoot.io')));

      now = now.add(PhotonClient.photonPause + const Duration(seconds: 1));
      adapter.photonUp = true;
      adapter.hosts.clear();
      await client.suggestCities('Hamburg');
      expect(adapter.hosts, ['photon.komoot.io']);
    },
  );

  test(
    'a complete PLZ is looked up at Nominatim; a partial one is not',
    () async {
      final r = await client.suggestCities('20095');
      expect(r.single.name, 'Hamburg');
      expect(r.single.plz, '20095');
      adapter.paths.clear();
      expect(await client.suggestCities('2009'), isEmpty);
      expect(
        adapter.paths,
        isNot(contains('nominatim.openstreetmap.org/search')),
      );
    },
  );

  test('addresses geocode to the town after the PLZ', () async {
    final p = await client.geocode('Musterweg 1, 20457 Hamburg (u.a.)');
    expect(p!.name, 'Hamburg');
    expect(p.plz, '20457');
    expect(adapter.paths, contains('geocoding-api.open-meteo.com/v1/search'));
    final q = await client.geocode('Hamburg, Germany');
    expect(q!.name, 'Hamburg');
  });

  test('reverse geocoding falls back to Nominatim', () async {
    final p = await client.reverse(53.55, 10.0);
    expect(p!.name, 'Hamburg');
    expect(adapter.paths, contains('nominatim.openstreetmap.org/reverse'));
  });

  test('parsers skip other countries and unusable rows', () {
    expect(
      parseOpenMeteoPlaces({
        'results': [
          {
            'name': 'Wien',
            'latitude': 48.2,
            'longitude': 16.4,
            'feature_code': 'PPLC',
            'country_code': 'AT',
          },
        ],
      }),
      isEmpty,
    );
    expect(parseOpenMeteoPlaces({'generationtime_ms': 0.1}), isEmpty);
    expect(
      parseNominatimPlace({
        'lat': '1',
        'lon': '2',
        'address': {'city': 'X', 'country_code': 'pl'},
      }),
      isNull,
    );
  });
}
