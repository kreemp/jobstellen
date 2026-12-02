import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.body);

  String body;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

void main() {
  late CacheStore cache;
  late _FakeAdapter adapter;
  late PhotonClient client;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    adapter = _FakeAdapter(_fixture('photon_hamburg.json'));
    client = PhotonClient(Dio()..httpClientAdapter = adapter, cache);
  });

  tearDown(() => cache.db.close());

  test('suggestCities parses Hamburg with lat/lon', () async {
    final r = await client.suggestCities('Hamburg');
    expect(r.first.name, 'Hamburg');
    expect(r.first.lat, closeTo(53.55, 0.01));
    expect(r.first.lon, closeTo(10.0, 0.01));
    expect(r.any((c) => c.name == 'Hainburg' && c.plz == '63512'), isTrue);
    expect(r.any((c) => c.state == 'Hessen'), isTrue);
  });

  test('drops non-DE features', () async {
    adapter.body = _fixture('photon_ham.json');
    final r = await client.suggestCities('Ham');
    expect(r.map((c) => c.name), containsAll(['Hamburg', 'Hameln']));
    expect(r.map((c) => c.name), isNot(contains('Hampat')));
    expect(r.map((c) => c.name), isNot(contains('Ham unter Warsberg')));
  });

  test('dedups by name+plz', () async {
    adapter.body = _fixture(
      'photon_ham.json',
    ); // contains two "Hamm" (DE) with different state, no plz
    final r = await client.suggestCities('Ham');
    expect(r.where((c) => c.name == 'Hamm').length, 1);
  });

  test('query sends bbox param', () async {
    await client.suggestCities('Hamburg');
    final u = adapter.requests.single.uri;
    expect(u.host, 'photon.komoot.io');
    expect(u.path, '/api/');
    expect(u.queryParameters['bbox'], '5.87,47.27,15.04,55.06');
    expect(u.queryParameters['q'], 'Hamburg');
    expect(u.queryParameters['lang'], 'de');
    expect(u.queryParameters['limit'], '8');
    expect(u.queryParametersAll['layer'], contains('city'));
  });

  test('short query returns [] without request', () async {
    expect(await client.suggestCities('H'), isEmpty);
    expect(await client.suggestCities(' '), isEmpty);
    expect(adapter.requests, isEmpty);
  });

  test('suggestions are cached by normalized query', () async {
    await client.suggestCities('Hamburg');
    final again = await client.suggestCities('  hamburg ');
    expect(adapter.requests.length, 1);
    expect(again.first.name, 'Hamburg');
  });

  test('corrupt cache row is treated as a miss', () async {
    await cache.putJson('photon:suggest:de:hamburg', {
      'oops': 1,
    }, const Duration(hours: 1));
    final r = await client.suggestCities('Hamburg');
    expect(r.first.name, 'Hamburg');
    expect(adapter.requests.length, 1);
  });

  test('geocode returns first DE feature with limit=1, cached', () async {
    final p = await client.geocode('Hamburg');
    expect(p!.name, 'Hamburg');
    final u = adapter.requests.single.uri;
    expect(u.queryParameters['limit'], '1');
    expect(u.queryParameters['bbox'], '5.87,47.27,15.04,55.06');
    expect(u.queryParametersAll.containsKey('layer'), isFalse);
    await client.geocode('hamburg');
    expect(adapter.requests.length, 1);
  });

  test('geocode returns null when no DE feature', () async {
    adapter.body = jsonEncode({'type': 'FeatureCollection', 'features': []});
    expect(await client.geocode('Nirgendwo'), isNull);
  });

  test('postcode geocode and suggestions use city name and plz', () async {
    adapter.body = _fixture('photon_postcode.json');
    final g = await client.geocode('20095');
    expect(g!.name, 'Hamburg');
    expect(g.plz, '20095');
    final r = await client.suggestCities('20095');
    expect(r.single.name, 'Hamburg');
    expect(r.single.plz, '20095');
    final u = adapter.requests.last.uri;
    expect(u.queryParametersAll.containsKey('layer'), isFalse);
    expect(u.queryParameters['bbox'], '5.87,47.27,15.04,55.06');
    expect(u.queryParameters['limit'], '8');
  });

  test('reverse hits /reverse and prefers city', () async {
    adapter.body = _fixture('photon_reverse.json');
    final p = await client.reverse(53.55, 10.0);
    expect(p!.name, 'Hamburg');
    expect(p.plz, '20095');
    expect(p.lat, closeTo(53.55, 0.01));
    final u = adapter.requests.single.uri;
    expect(u.path, '/reverse');
    expect(u.queryParameters['lat'], '53.55');
    expect(u.queryParameters['lon'], '10.0');
    expect(u.queryParameters['lang'], 'de');
  });
}
