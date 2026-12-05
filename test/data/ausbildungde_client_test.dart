import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/ausbildungde_client.dart';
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
    : pages = pages ?? {1: _fixture('ausbildungde_koch_hamburg.html')};

  final _Clock clock;

  /// Result page (1 = no `from`, 2 = `from=20`, ...) -> body (String) or HTTP
  /// status (int); missing -> 404.
  final Map<int, Object> pages;
  final requests = <_Request>[];
  int _inFlight = 0;
  int maxInFlight = 0;

  List<int> get pagesRequested => [
    for (final r in requests) int.parse(r.params['from'] ?? '0') ~/ 20 + 1,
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
      final answer = pages[int.parse(params['from'] ?? '0') ~/ 20 + 1] ?? 404;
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

  AusbildungDeClient make(_FakeAdapter a, {Duration? geocodeBudget}) =>
      AusbildungDeClient(
        Dio()..httpClientAdapter = a,
        cache,
        photon,
        delay: clock.advance,
        now: () => clock.now,
        geocodeBudget: geocodeBudget ?? const Duration(seconds: 6),
      );

  Future<List<Vacancy>> search(
    AusbildungDeClient c, {
    String? keyword = 'Koch',
    CityPoint city = _hamburg,
    int radiusKm = 25,
    Set<VacancyType> types = kAllVacancyTypes,
  }) =>
      c.search(keyword: keyword, city: city, radiusKm: radiusKm, types: types);

  test('parses cards: title, company, location, url, type', () async {
    final a = _FakeAdapter(clock);
    final r = await search(make(a));

    expect(r, hasLength(7));
    final v = r.first;
    expect(v.title, 'Ausbildung zur/zum Köchin/Koch (all genders)');
    expect(v.companyName, 'Stadtreinigung Hamburg AöR');
    expect(v.address, '20537 Hamburg');
    expect(
      v.url,
      'https://www.ausbildung.de/stellen/ausbildung-zur-zum-koechin-koch-m-w-d'
      '-bei-stadtreinigung-hamburg-aoer-in-hamburg-'
      '11950d07-10fd-48f9-9e15-f8c2f1de33cf/',
    );
    expect(v.refId, 'adde:11950d07-10fd-48f9-9e15-f8c2f1de33cf');
    expect(v.source, SourceKind.ausbildungde);
    expect(v.type, VacancyType.ausbildung);
    expect(v.startDate, DateTime(2027, 8, 1));
    expect(v.lat, _hamburg.lat);
    expect(v.distanceKm, closeTo(0, 0.01));

    // "22529 Hamburg + 1 weiterer": the first branch only
    expect(r[1].address, '22529 Hamburg');
    expect(r[2].address, 'Hamburg');
    // entities decoded, "bei " dropped
    expect(r[4].companyName, 'DER SPIEGEL GmbH & Co. KG');
    // "Auszubildender (m/w/d) zum Koch ..." is an Ausbildung
    expect(r[4].type, VacancyType.ausbildung);
    expect(r.map((v) => v.type).toSet(), {VacancyType.ausbildung});
    expect(r.map((v) => v.refId).toSet(), hasLength(7));
    expect(photon.calls.toSet(), hasLength(photon.calls.length));

    // 7 cards < 20 per page: a single request
    expect(a.requests, hasLength(1));
    expect(a.requests.single.uri.host, 'www.ausbildung.de');
    expect(a.requests.single.uri.path, '/suche/');
    expect(a.requests.single.params, {
      'search': 'Koch|Hamburg',
      'radius': '25',
    });
  });

  test('type filter', () async {
    final page = _fixture('ausbildungde_koch_hamburg.html')
        .replaceFirst(
          '>Ausbildung zum Koch (m/w/d)<',
          '>Schülerpraktikum in der Küche (m/w/d)<',
        )
        .replaceFirst('>Ausbildung Koch (m/w/d)<', '>Koch (m/w/d)<')
        .replaceFirst(
          '>Ausbildung Koch 2027 (m/w/d)<',
          '>Duales Studium Hotelmanagement mit Praktikum<',
        );
    Future<List<Vacancy>> run(Set<VacancyType> types) =>
        search(make(_FakeAdapter(clock, pages: {1: page})), types: types);

    final both = await run(kAllVacancyTypes);
    // "Koch (m/w/d)" says neither: skipped
    expect(both, hasLength(6));
    expect(both.map((v) => v.title), isNot(contains('Koch (m/w/d)')));
    final praktikum = both.singleWhere(
      (v) => v.title == 'Schülerpraktikum in der Küche (m/w/d)',
    );
    expect(praktikum.type, VacancyType.praktikum);
    expect(
      both
          .singleWhere(
            (v) => v.title == 'Duales Studium Hotelmanagement mit Praktikum',
          )
          .type,
      VacancyType.dualesStudium,
    );

    final onlyPraktikum = await run({VacancyType.praktikum});
    expect(onlyPraktikum.map((v) => v.title), [
      'Schülerpraktikum in der Küche (m/w/d)',
    ]);
    final onlyAusbildung = await run({VacancyType.ausbildung});
    expect(onlyAusbildung, hasLength(4));
    expect(onlyAusbildung.map((v) => v.type).toSet(), {VacancyType.ausbildung});
  });

  test('radius filter', () async {
    photon.points['22529 Hamburg'] = _munich;
    photon.failing.add('20457 Hamburg');
    final a = _FakeAdapter(clock);
    final r = await search(make(a), radiusKm: 40);

    expect(a.requests.single.params['radius'], '40');
    expect(r.map((v) => v.address), isNot(contains('22529 Hamburg')));
    expect(r, hasLength(6));
    // A place that cannot be geocoded is kept, without coordinates.
    final spiegel = r.singleWhere((v) => v.address == '20457 Hamburg');
    expect(spiegel.lat, isNull);
    expect(spiegel.distanceKm, isNull);
  });

  test('changed markup → ParseFailed', () async {
    final a = _FakeAdapter(
      clock,
      pages: {1: _fixture('ausbildungde_changed_markup.html')},
    );
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });

  test('no results container → ParseFailed', () async {
    final a = _FakeAdapter(clock, pages: {1: '<html><body></body></html>'});
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });

  test('cards without a recognisable title or link → ParseFailed', () async {
    final page = _fixture('ausbildungde_koch_hamburg.html')
        .replaceAll('data-testid="jp-title"', 'data-testid="jp-headline"');
    final a = _FakeAdapter(clock, pages: {1: page});
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });

  test('no results page → empty list', () async {
    final a = _FakeAdapter(
      clock,
      pages: {1: _fixture('ausbildungde_empty.html')},
    );
    final r = await search(make(a), keyword: 'Xqzwvbla');
    expect(r, isEmpty);
    expect(a.pagesRequested, [1]);
  });

  test('2 pages max with pause', () async {
    final p1 = _fixture('ausbildungde_kaufmann_hamburg_p1.html');
    final p2 = _fixture('ausbildungde_kaufmann_hamburg_p2.html');
    // Page 2 is full too: the client must stop anyway.
    final a = _FakeAdapter(clock, pages: {1: p1, 2: p2, 3: p2});
    final client = make(a);
    final results = await Future.wait([
      search(client, keyword: 'Kaufmann'),
      search(client, keyword: 'Bäcker'),
    ]);

    // 20 + 20 cards, two "Umschulung ..." titles on page 2 skipped
    expect(results.first, hasLength(38));
    expect(
      results.first.map((v) => v.title),
      contains(
        'IHK Auszubildende zur/zum Kauffrau/-mann für Versicherungen und '
        'Finanzanlagen (m/w/d)',
      ),
    );
    expect(a.pagesRequested..sort(), [1, 1, 2, 2]);
    expect(
      a.requests
          .where((r) => r.params.containsKey('from'))
          .map((r) => r.params['from']),
      ['20', '20'],
    );
    expect(a.maxInFlight, 1);
    for (var i = 1; i < a.requests.length; i++) {
      expect(
        a.requests[i].at.difference(a.requests[i - 1].at),
        greaterThanOrEqualTo(const Duration(seconds: 1)),
      );
    }
    expect(clock.delays, isNotEmpty);
    expect(clock.delays.every((d) => d >= const Duration(seconds: 1)), isTrue);
  });

  test('cache hit no request', () async {
    final a = _FakeAdapter(clock);
    final client = make(a);
    final first = await search(client);
    final again = await search(client, keyword: '  koch ');
    expect(a.requests, hasLength(1));
    expect(again.map((v) => v.refId), first.map((v) => v.refId));
    expect(again.first.distanceKm, first.first.distanceKm);
    expect(again.first.startDate, first.first.startDate);

    // other types, radius or PLZ: a new request
    await search(client, types: {VacancyType.ausbildung});
    await search(client, radiusKm: 50);
    await search(client, city: _hamburg.copyWith(plz: '20095'));
    expect(a.requests, hasLength(4));
  });

  test('an empty page 2 ends the list and is cached', () async {
    final a = _FakeAdapter(
      clock,
      pages: {
        1: _fixture('ausbildungde_kaufmann_hamburg_p1.html'),
        2: _fixture('ausbildungde_past_end.html'),
      },
    );
    final client = make(a);
    expect(await search(client, keyword: 'Kaufmann'), hasLength(20));
    await search(client, keyword: 'Kaufmann');
    expect(a.pagesRequested, [1, 2]);
  });

  test('a failing page 2 keeps page 1 and is not cached', () async {
    final a = _FakeAdapter(
      clock,
      pages: {1: _fixture('ausbildungde_kaufmann_hamburg_p1.html'), 2: 404},
    );
    final client = make(a);
    expect(await search(client, keyword: 'Kaufmann'), hasLength(20));
    await search(client, keyword: 'Kaufmann');
    expect(a.pagesRequested, [1, 2, 1, 2]);
  });

  test('a changed page 2 is ParseFailed, not a partial result', () async {
    final a = _FakeAdapter(
      clock,
      pages: {
        1: _fixture('ausbildungde_kaufmann_hamburg_p1.html'),
        2: '<html><body></body></html>',
      },
    );
    await expectLater(
      search(make(a), keyword: 'Kaufmann'),
      throwsA(isA<ParseFailed>()),
    );
  });

  test('page 1 HTTP error propagates', () async {
    final a = _FakeAdapter(clock, pages: {1: 403});
    await expectLater(search(make(a)), throwsA(isA<DioException>()));
  });

  test('Photon failing: stops after that batch, result not cached', () async {
    photon.failing.add('20537 Hamburg'); // the first place
    final a = _FakeAdapter(clock);
    final client = make(a);
    final r = await search(client);
    // one batch of four: 20537, 22529, Hamburg, 22297
    expect(photon.calls, hasLength(4));
    expect(r, hasLength(7));
    // 22529 (1 ad), Hamburg (1), 22297 (3) have coordinates
    expect(r.where((v) => v.lat != null), hasLength(5));
    await search(client);
    expect(a.requests, hasLength(2));
  });

  test(
    'slow Photon: returns within the geocoding budget, not cached',
    () async {
      photon.hanging.add('22529 Hamburg'); // in the first batch
      final a = _FakeAdapter(clock);
      final client = make(a, geocodeBudget: const Duration(milliseconds: 200));
      final watch = Stopwatch()..start();
      final r = await search(client);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(r, hasLength(7));
      expect(r.every((v) => v.lat == null && v.distanceKm == null), isTrue);
      expect(photon.calls, hasLength(4));
      await search(client);
      expect(a.requests, hasLength(2));
    },
  );

  test('a bogus 00000 PLZ is not geocoded', () async {
    final page = _fixture('ausbildungde_koch_hamburg.html')
        .replaceFirst('>20537 Hamburg<', '>00000 Hamburg<');
    final r = await search(make(_FakeAdapter(clock, pages: {1: page})));
    expect(r.first.address, 'Hamburg');
    expect(photon.calls, isNot(contains('00000 Hamburg')));
  });

  test('start dates: "ab" prefix, impossible dates, words', () async {
    final page = _fixture('ausbildungde_koch_hamburg.html')
        .replaceFirst('>01.08.2027<', '>ab 01.08.2027<')
        .replaceFirst('>01.08.2027<', '>31.02.2027<')
        .replaceFirst('>01.08.2027<', '>sofort<');
    final r = await search(make(_FakeAdapter(clock, pages: {1: page})));
    expect(r[0].startDate, DateTime(2027, 8, 1));
    expect(r[1].startDate, isNull);
    expect(r[2].startDate, isNull);
    expect(r[3].startDate, DateTime(2027, 8, 1));
  });

  test('headline without a count and no cards → ParseFailed', () async {
    final page = _fixture('ausbildungde_changed_markup.html').replaceFirst(
      '>8<!-- --> <!-- -->freie Ausbildungsplätze<',
      '>Freie Ausbildungsplätze<',
    );
    expect(page, contains('>Freie Ausbildungsplätze<'));
    final a = _FakeAdapter(clock, pages: {1: page});
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });
}
