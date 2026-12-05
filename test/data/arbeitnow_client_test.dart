import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/arbeitnow_client.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.pages);

  /// page number -> body; a missing page answers 404.
  final Map<int, String> pages;
  final requested = <int>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final page = options.queryParameters['page'] as int;
    requested.add(page);
    final body = pages[page];
    return ResponseBody.fromString(
      body ?? '{}',
      body == null ? 404 : 200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakePhoton implements PhotonClient {
  _FakePhoton(this.points);

  final Map<String, CityPoint?> points;
  final calls = <String>[];

  @override
  Future<CityPoint?> geocode(String text) async {
    calls.add(text);
    if (!points.containsKey(text)) throw StateError('geocode failed');
    return points[text];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _berlin = CityPoint(name: 'Berlin', lat: 52.52, lon: 13.405);
const _stuttgart = CityPoint(name: 'Stuttgart', lat: 48.78, lon: 9.18);

String _fixture() =>
    File('test/fixtures/arbeitnow_page1.json').readAsStringSync();

String _end = jsonEncode({
  'data': <Object>[],
  'links': {'next': null},
});

void main() {
  late CacheStore cache;
  late _FakeAdapter adapter;
  late _FakePhoton photon;
  late ArbeitnowClient client;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    adapter = _FakeAdapter({1: _fixture(), 2: _end});
    photon = _FakePhoton({
      'Berlin': _berlin,
      'Hamburg': const CityPoint(name: 'Hamburg', lat: 53.55, lon: 9.99),
      'Stuttgart': _stuttgart,
      'Stuttgart Schockenriedstr. 17': _stuttgart,
      'Cologne': const CityPoint(name: 'Köln', lat: 50.94, lon: 6.96),
    });
    client = ArbeitnowClient(Dio()..httpClientAdapter = adapter, cache, photon);
  });

  tearDown(() => cache.db.close());

  Future<List<Vacancy>> run({
    String? keyword,
    int radius = 1000,
    Set<VacancyType> types = kAllVacancyTypes,
  }) => client.fetch(
    keyword: keyword,
    center: _berlin,
    radiusKm: radius,
    types: types,
  );

  test('keeps only internship/ausbildung titles', () async {
    final r = await run();
    expect(r.map((v) => v.title), [
      'Internship - GTM',
      'Praktikant(m/w/d), Praktikum in der Marktforschung, Pflichtpraktikum, ab 22.02.2027',
      'R&D Intern – Humanoid Robotics & Physical AI',
      'Ausbildung zum Fachinformatiker (m/w/d)',
      'Werkstudent:in/Praktikant:in (m/w/d) Produktmanagement',
    ]);
    expect(r.map((v) => v.type), [
      VacancyType.praktikum,
      VacancyType.praktikum,
      VacancyType.praktikum,
      VacancyType.ausbildung,
      VacancyType.praktikum,
    ]);
    // "Internet ... International" must not count as an internship.
    expect(r.any((v) => v.title.contains('Internet')), isFalse);
    final v = r.first;
    expect(v.refId, 'an:internship-gtm-berlin-47336');
    expect(v.source, SourceKind.arbeitnow);
    expect(v.companyName, isNotEmpty);
    expect(v.detailsLoaded, isTrue);
    expect(v.payGiven, isFalse);
    expect(v.profession, isNull);
    expect(v.address, 'Berlin');
    expect(v.distanceKm, closeTo(0, 0.01));
    expect(
      v.publishedAt,
      DateTime.fromMillisecondsSinceEpoch(1796139617 * 1000, isUtc: true),
    );
    expect(v.description, isNotNull);
    expect(v.description, isNot(contains('<')));
    expect(v.description, isNot(contains('\n')));
  });

  test('title with both patterns is ausbildung', () async {
    final page = jsonEncode({
      'data': [
        {
          'slug': 'x',
          'company_name': ' Acme ',
          'title': 'Ausbildung mit Praktikum',
          'description': '<p>a</p><p>b</p>',
          'url': 'https://example.com/x',
          'tags': <String>[],
          'location': 'Berlin',
          'created_at': 1,
        },
      ],
      'links': {'next': null},
    });
    adapter.pages[1] = page;
    final r = await run();
    expect(r.single.type, VacancyType.ausbildung);
    expect(r.single.companyName, 'Acme');
    expect(r.single.description, 'a b');
  });

  test('filters by radius', () async {
    final r = await run(radius: 25);
    expect(r.map((v) => v.title), ['Internship - GTM']);
  });

  test('drops jobs whose geocode fails or is null, keeps the rest', () async {
    photon.points['Berlin'] = null;
    photon.points.remove('Stuttgart');
    photon.points.remove('Stuttgart Schockenriedstr. 17');
    final r = await run();
    expect(r.map((v) => v.address), ['Cologne', 'Cologne']);
  });

  test('geocodes each distinct location once', () async {
    await run();
    expect(photon.calls.toSet().length, photon.calls.length);
  });

  test('keyword filter', () async {
    expect((await run(keyword: 'market')).map((v) => v.address), ['Stuttgart']);
    expect((await run(keyword: 'PRODUKT')).map((v) => v.address), ['Cologne']);
    // Slash variants: the part before "/" is enough, tags are searched too.
    expect((await run(keyword: 'Software/Entwickler')).map((v) => v.title), [
      'R&D Intern – Humanoid Robotics & Physical AI',
    ]);
    expect(await run(keyword: 'Schreiner'), isEmpty);
  });

  test('respects the type filter', () async {
    final r = await run(types: {VacancyType.ausbildung});
    expect(r.map((v) => v.type).toSet(), {VacancyType.ausbildung});
    expect(r, hasLength(1));
    final p = await run(types: {VacancyType.praktikum});
    expect(p.map((v) => v.type).toSet(), {VacancyType.praktikum});
    expect(p, hasLength(4));
  });

  test('pages through links.next and caches each page', () async {
    await run();
    expect(adapter.requested, [1, 2]);
    await run();
    expect(adapter.requested, [1, 2]);
  });

  test('later page failure returns what was collected', () async {
    adapter.pages.remove(2);
    final r = await run();
    expect(r, hasLength(5));
  });

  test('page 1 failure propagates', () async {
    adapter.pages.remove(1);
    expect(run(), throwsA(isA<DioException>()));
  });
}
