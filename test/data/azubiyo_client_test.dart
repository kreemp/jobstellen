import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/azubiyo_client.dart';
import 'package:jobstellen/data/sources/html_source.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// Test clock: only the injected delay moves it.
class _Clock {
  DateTime now = DateTime(2026, 12, 2, 12);
  final delays = <Duration>[];

  Future<void> advance(Duration d) async {
    delays.add(d);
    now = now.add(d);
  }
}

class _Request {
  _Request(this.uri, this.params, this.at);

  final Uri uri;
  final Map<String, String> params;
  final DateTime at;
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.clock, {Map<int, Object>? pages})
    : pages = pages ?? {1: _fixture('azubiyo_koch_hamburg.html')};

  final _Clock clock;

  /// Result page (1 = no `page`, 2 = `page=2`, ...) -> body (String) or
  /// HTTP status (int); missing -> 404.
  final Map<int, Object> pages;
  final requests = <_Request>[];
  int _inFlight = 0;
  int maxInFlight = 0;

  List<int> get pagesRequested => [
    for (final r in requests) int.parse(r.params['page'] ?? '1'),
  ];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    _inFlight++;
    if (_inFlight > maxInFlight) maxInFlight = _inFlight;
    try {
      await Future<void>.delayed(Duration.zero);
      final params = options.uri.queryParameters;
      requests.add(_Request(options.uri, params, clock.now));
      final answer = pages[int.parse(params['page'] ?? '1')] ?? 404;
      return ResponseBody.fromString(
        answer is String ? answer : '',
        answer is int ? answer : 200,
        headers: {
          Headers.contentTypeHeader: ['text/html; charset=utf-8'],
        },
      );
    } finally {
      _inFlight--;
    }
  }

  @override
  void close({bool force = false}) {}
}

const _hamburg = CityPoint(name: 'Hamburg', lat: 53.5511, lon: 9.9937);
const _munich = CityPoint(name: 'München', lat: 48.137, lon: 11.575);

class _FakePhoton implements PhotonClient {
  /// Text -> point; unknown texts geocode to the Hamburg centre.
  final points = <String, CityPoint?>{};
  final failing = <String>{};

  /// Texts whose geocoding never finishes.
  final hanging = <String>{};
  final calls = <String>[];

  @override
  Future<CityPoint?> geocode(String text) async {
    calls.add(text);
    if (failing.contains(text)) throw StateError('geocode failed');
    if (hanging.contains(text)) return Completer<CityPoint?>().future;
    return points.containsKey(text) ? points[text] : _hamburg;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late CacheStore cache;
  late _Clock clock;
  late _FakePhoton photon;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    clock = _Clock();
    photon = _FakePhoton();
  });

  tearDown(() => cache.db.close());

  AzubiyoClient make(_FakeAdapter a, {Duration? geocodeBudget}) =>
      AzubiyoClient(
        Dio()..httpClientAdapter = a,
        cache,
        photon,
        delay: clock.advance,
        now: () => clock.now,
        geocodeBudget: geocodeBudget ?? const Duration(seconds: 6),
      );

  Future<List<Vacancy>> search(
    AzubiyoClient c, {
    String? keyword = 'Koch',
    CityPoint city = _hamburg,
    int radiusKm = 25,
    Set<VacancyType> types = kAllVacancyTypes,
  }) =>
      c.search(keyword: keyword, city: city, radiusKm: radiusKm, types: types);

  test('parses cards: title, company, place, url, id, start, type', () async {
    final a = _FakeAdapter(clock);
    final r = await search(make(a));

    final v = r.first;
    expect(v.title, 'Ausbildung zum Koch (d/w/m)');
    expect(v.companyName, 'SV (Deutschland) GmbH');
    expect(v.address, '20457 Hamburg');
    expect(
      v.url,
      'https://www.azubiyo.de/stellenanzeigen/'
      'ausbildung-zum-koch-d-w-m_sv-deutschland_a965881d/',
    );
    expect(v.refId, 'azubiyo:A965881D');
    expect(v.source, SourceKind.azubiyo);
    expect(v.type, VacancyType.ausbildung);
    expect(v.startDate, DateTime(2027, 8, 1));
    expect(v.distanceKm, closeTo(0, 0.01));

    // "... (u.a.)" dropped, "Video"/salary items are not places
    expect(r.map((v) => v.address), contains('20038 Hamburg'));
    expect(r.map((v) => v.address), isNot(contains('Video')));
    expect(r.map((v) => v.address).any((a) => a!.contains('u.a.')), isFalse);
    // entities decoded
    expect(
      r.map((v) => v.companyName),
      contains('LUFTHANSA GROUP TASTE & MORE GmbH'),
    );
    // "Chemikant: in" says neither Ausbildung nor Praktikum: skipped
    expect(r.map((v) => v.title), isNot(contains('Chemikant: in')));
    expect(r.map((v) => v.refId).toSet(), hasLength(r.length));
    expect(r, hasLength(13));

    expect(a.requests, hasLength(1));
    expect(a.requests.single.uri.host, 'www.azubiyo.de');
    expect(a.requests.single.uri.path, '/stellenmarkt/');
    expect(a.requests.single.params, {
      'subject': 'Koch',
      'location': 'Hamburg',
      'radius': '25',
    });
  });

  test('a PLZ is not sent, the city name is', () async {
    final a = _FakeAdapter(clock);
    await search(make(a), city: _hamburg.copyWith(plz: '20095'));
    expect(a.requests.single.params['location'], 'Hamburg');
  });

  test('empty keyword: no subject parameter', () async {
    final a = _FakeAdapter(clock);
    await search(make(a), keyword: null);
    expect(a.requests.single.params.containsKey('subject'), isFalse);
  });

  test('type filter', () async {
    final page = _fixture('azubiyo_koch_hamburg.html')
        .replaceFirst(
          '>Ausbildung zum Koch (d/w/m)<',
          '>Schülerpraktikum in der Küche (m/w/d)<',
        )
        .replaceFirst(
          '>Auszubildender Koch (all genders)<',
          '>Duales Studium Hotelmanagement<',
        );
    Future<List<Vacancy>> run(Set<VacancyType> types) =>
        search(make(_FakeAdapter(clock, pages: {1: page})), types: types);

    final all = await run(kAllVacancyTypes);
    expect(
      all.singleWhere((v) => v.title.startsWith('Schülerpraktikum')).type,
      VacancyType.praktikum,
    );
    expect(
      all.singleWhere((v) => v.title.startsWith('Duales Studium')).type,
      VacancyType.dualesStudium,
    );
    expect((await run({VacancyType.praktikum})).map((v) => v.title), [
      'Schülerpraktikum in der Küche (m/w/d)',
    ]);
    expect((await run({VacancyType.ausbildung})).length, 11);
  });

  test('radius filter', () async {
    photon.points['20537 Hamburg'] = _munich;
    photon.failing.add('20099 Hamburg');
    final r = await search(make(_FakeAdapter(clock)), radiusKm: 40);
    expect(r.map((v) => v.address), isNot(contains('20537 Hamburg')));
    expect(r, hasLength(12));
    // A place that cannot be geocoded is kept, without coordinates.
    final v = r.firstWhere((v) => v.address == '20099 Hamburg');
    expect(v.lat, isNull);
    expect(v.distanceKm, isNull);
  });

  test(
    '"keine Stellen verfügbar" → empty list despite suggested cards',
    () async {
      final page = _fixture('azubiyo_nomatch.html');
      expect(page, contains('job-search-job-list'));
      final a = _FakeAdapter(clock, pages: {1: page});
      final client = make(a);
      expect(await search(client, keyword: 'Raumschiffkapitaen'), isEmpty);
      expect(a.requests, hasLength(1));
      // an empty result is cached
      expect(await search(client, keyword: 'Raumschiffkapitaen'), isEmpty);
      expect(a.requests, hasLength(1));
    },
  );

  test('changed markup → ParseFailed', () async {
    final page = _fixture('azubiyo_koch_hamburg.html')
        .replaceAll('job-search-job-list', 'job-list');
    final a = _FakeAdapter(clock, pages: {1: page});
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });

  test('no results container → ParseFailed', () async {
    final a = _FakeAdapter(clock, pages: {1: '<html><body></body></html>'});
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });

  test('cards without a title → ParseFailed', () async {
    final page = _fixture('azubiyo_koch_hamburg.html')
        .replaceAll('span class="h3', 'span class="h4');
    final a = _FakeAdapter(clock, pages: {1: page});
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });

  test('only page 1 is requested', () async {
    final a = _FakeAdapter(clock);
    await search(make(a));
    expect(a.pagesRequested, [1]);
    expect(a.requests.single.params.containsKey('page'), isFalse);
  });

  test('cache hit no request', () async {
    final a = _FakeAdapter(clock);
    final client = make(a);
    final first = await search(client);
    final again = await search(client, keyword: '  koch ');
    expect(a.requests, hasLength(1));
    expect(again.map((v) => v.refId), first.map((v) => v.refId));
    expect(again.first.startDate, first.first.startDate);
    await search(client, types: {VacancyType.ausbildung});
    await search(client, radiusKm: 50);
    expect(a.requests, hasLength(3));
  });

  test('page 1 HTTP error propagates', () async {
    final a = _FakeAdapter(clock, pages: {1: 403});
    await expectLater(search(make(a)), throwsA(isA<DioException>()));
  });

  test('Photon failing: returned but not cached', () async {
    photon.failing.add('20457 Hamburg');
    final a = _FakeAdapter(clock);
    final client = make(a);
    final r = await search(client);
    expect(r, isNotEmpty);
    await search(client);
    expect(a.requests, hasLength(2));
  });

  test('start dates: "ab" prefix, impossible dates, words', () async {
    final page = _fixture('azubiyo_koch_hamburg.html')
        .replaceFirst(RegExp(r'>\s*01\.08\.2027\s*<'), '>ab 01.08.2027<')
        .replaceFirst(RegExp(r'>\s*01\.08\.2027\s*<'), '>31.02.2027<')
        .replaceFirst(RegExp(r'>\s*01\.08\.2027\s*<'), '>sofort<');
    final r = await search(make(_FakeAdapter(clock, pages: {1: page})));
    expect(r[0].startDate, DateTime(2027, 8, 1));
    expect(r[1].startDate, isNull);
  });
}
