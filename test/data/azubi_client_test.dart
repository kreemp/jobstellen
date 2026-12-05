import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/azubi_client.dart';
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
    : pages = pages ?? {1: _fixture('azubi_koch_20095_p1.html')};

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

  AzubiClient make(_FakeAdapter a, {Duration? geocodeBudget}) => AzubiClient(
    Dio()..httpClientAdapter = a,
    cache,
    photon,
    delay: clock.advance,
    now: () => clock.now,
    geocodeBudget: geocodeBudget ?? const Duration(seconds: 6),
  );

  Future<List<Vacancy>> search(
    AzubiClient c, {
    String? keyword = 'Koch',
    CityPoint city = _hamburg,
    int radiusKm = 25,
    Set<VacancyType> types = kAllVacancyTypes,
  }) =>
      c.search(keyword: keyword, city: city, radiusKm: radiusKm, types: types);

  test('parses cards: title, company, place, url, id, start, type', () async {
    final a = _FakeAdapter(
      clock,
      pages: {1: _fixture('azubi_koch_20095_p1.html')},
    );
    final r = await search(make(a));

    // 20 cards; "BWL - Management ..." has no training word and is skipped
    expect(r, hasLength(19));
    final v = r.first;
    expect(v.title, 'Ausbildung zum Koch (m/w/d)');
    expect(v.companyName, 'SV (Deutschland) GmbH');
    expect(v.address, '20099 Hamburg');
    expect(
      v.url,
      'https://www.azubi.de/ausbildungsplatz/13194849-s-ausbildung-zum-koch-m-w-d',
    );
    expect(v.refId, 'azubi:13194849');
    expect(v.source, SourceKind.azubi);
    expect(v.type, VacancyType.ausbildung);
    expect(v.startDate, DateTime(2027, 8, 1));
    expect(v.distanceKm, closeTo(0, 0.01));

    // entities decoded
    expect(
      r.map((v) => v.companyName),
      contains('"Hotel Cap Polonio" Harder & Co.Betr.ges.mbH'),
    );
    // a place with a PLZ and a comma part, and a city without PLZ
    expect(
      r.map((v) => v.address),
      contains('21629 Neu Wulmstorf, Niederelbe'),
    );
    expect(r.map((v) => v.refId).toSet(), hasLength(19));
    expect(r.map((v) => v.type).toSet(), {VacancyType.ausbildung});

    // 20 cards but no rel=next on the fixture's page 1? It has one: page 2 is
    // requested and missing (404) -> page 1 only, nothing cached.
    expect(a.requests.first.uri.host, 'www.azubi.de');
    expect(a.requests.first.uri.path, '/suche');
    expect(a.requests.first.params, {
      'text': 'Koch',
      'location': 'Hamburg',
      'radius': '30',
    });
  });

  test('PLZ: used as location with the exact radius', () async {
    final a = _FakeAdapter(clock, pages: {1: _fixture('azubi_nomatch.html')});
    await search(make(a), city: _hamburg.copyWith(plz: '20095'));
    expect(a.requests.single.params, {
      'text': 'Koch',
      'location': '20095',
      'radius': '25',
    });
  });

  test('city name: radius snapped to 10/30/50/100', () async {
    Future<String?> radiusFor(int km) async {
      final a = _FakeAdapter(clock, pages: {1: _fixture('azubi_nomatch.html')});
      await search(make(a), radiusKm: km);
      return a.requests.single.params['radius'];
    }

    expect(await radiusFor(5), '10');
    expect(await radiusFor(25), '30');
    expect(await radiusFor(50), '50');
    expect(await radiusFor(75), '100');
    expect(await radiusFor(300), '100');
  });

  test('type filter', () async {
    final page = _fixture('azubi_koch_20095_p1.html')
        .replaceFirst(
          '>Ausbildung zum Koch (m/w/d)<',
          '>Schülerpraktikum in der Küche (m/w/d)<',
        )
        .replaceFirst(
          '>Ausbildung zum Koch (d/w/m)<',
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
    expect((await run({VacancyType.praktikum})).map((v) => v.type).toSet(), {
      VacancyType.praktikum,
    });
    final onlyDual = await run({VacancyType.dualesStudium});
    expect(onlyDual.map((v) => v.title), ['Duales Studium Hotelmanagement']);
  });

  test('radius filter', () async {
    photon.points['20457 Hamburg'] = _munich;
    photon.failing.add('20355 Hamburg');
    final a = _FakeAdapter(clock);
    final r = await search(make(a), radiusKm: 40);
    expect(r.map((v) => v.address), isNot(contains('20457 Hamburg')));
    expect(r, hasLength(18));
    // A place that cannot be geocoded is kept, without coordinates.
    final tortue = r.singleWhere((v) => v.address == '20355 Hamburg');
    expect(tortue.lat, isNull);
    expect(tortue.distanceKm, isNull);
  });

  test('no results page → empty list', () async {
    final a = _FakeAdapter(clock, pages: {1: _fixture('azubi_nomatch.html')});
    final r = await search(make(a), keyword: 'Xqzwvbla');
    expect(r, isEmpty);
    expect(a.pagesRequested, [1]);
  });

  test('changed markup → ParseFailed', () async {
    final page = _fixture('azubi_koch_20095_p1.html')
        .replaceAll('teaser_job_offer_', 'job_teaser_');
    final a = _FakeAdapter(clock, pages: {1: page});
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });

  test('no results container → ParseFailed', () async {
    final a = _FakeAdapter(clock, pages: {1: '<html><body></body></html>'});
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });

  test('cards without a title → ParseFailed', () async {
    final page = _fixture('azubi_koch_20095_p1.html')
        .replaceAll('<h2', '<h3')
        .replaceAll('</h2>', '</h3>');
    final a = _FakeAdapter(clock, pages: {1: page});
    await expectLater(search(make(a)), throwsA(isA<ParseFailed>()));
  });

  test('2 pages max with pause, page 2 only via rel=next', () async {
    final p1 = _fixture('azubi_koch_20095_p1.html');
    final p2 = _fixture('azubi_koch_20095_p2.html');
    final a = _FakeAdapter(clock, pages: {1: p1, 2: p2, 3: p2});
    final r = await search(make(a));
    expect(a.pagesRequested, [1, 2]);
    expect(a.requests.last.params['page'], '2');
    expect(r, hasLength(greaterThan(19)));
    expect(a.maxInFlight, 1);
    expect(
      a.requests[1].at.difference(a.requests[0].at),
      greaterThanOrEqualTo(const Duration(seconds: 1)),
    );
    // no rel=next on page 2: the list ends there even if more pages existed
    final b = _FakeAdapter(clock, pages: {1: p2, 2: p2});
    await search(make(b), keyword: 'Zweite');
    expect(b.pagesRequested, [1]);
  });

  test('empty keyword: page 1 only, no text parameter', () async {
    final a = _FakeAdapter(
      clock,
      pages: {
        1: _fixture('azubi_koch_20095_p1.html'),
        2: _fixture('azubi_koch_20095_p2.html'),
      },
    );
    await search(make(a), keyword: '  ');
    expect(a.pagesRequested, [1]);
    expect(a.requests.single.params.containsKey('text'), isFalse);
  });

  test('cache hit no request', () async {
    final a = _FakeAdapter(
      clock,
      pages: {1: _fixture('azubi_koch_20095_p2.html')},
    );
    final client = make(a);
    final first = await search(client);
    final again = await search(client, keyword: '  koch ');
    expect(a.requests, hasLength(1));
    expect(again.map((v) => v.refId), first.map((v) => v.refId));
    await search(client, radiusKm: 50);
    expect(a.requests, hasLength(2));
  });

  test('a failing page 2 keeps page 1 and is not cached', () async {
    final a = _FakeAdapter(
      clock,
      pages: {1: _fixture('azubi_koch_20095_p1.html'), 2: 404},
    );
    final client = make(a);
    expect(await search(client), hasLength(19));
    await search(client);
    expect(a.pagesRequested, [1, 2, 1, 2]);
  });

  test('a changed page 2 keeps page 1 and is not cached', () async {
    final a = _FakeAdapter(
      clock,
      pages: {
        1: _fixture('azubi_koch_20095_p1.html'),
        2: '<html><body></body></html>',
      },
    );
    final client = make(a);
    expect(await search(client), hasLength(19));
    await search(client);
    expect(a.pagesRequested, [1, 2, 1, 2]);
  });

  test('page 1 HTTP error propagates', () async {
    final a = _FakeAdapter(clock, pages: {1: 403});
    await expectLater(search(make(a)), throwsA(isA<DioException>()));
  });

  test('Photon failing: result returned but not cached', () async {
    photon.failing.add('21436 Marschacht');
    final a = _FakeAdapter(
      clock,
      pages: {1: _fixture('azubi_koch_20095_p2.html')},
    );
    final client = make(a);
    await search(client);
    await search(client);
    expect(a.requests, hasLength(2));
  });

  test('start dates: "ab" prefix, impossible dates, words', () async {
    final page = _fixture('azubi_koch_20095_p1.html')
        .replaceFirst('>01.08.2027<', '>ab 01.08.2027<')
        .replaceFirst('>01.08.2027<', '>31.02.2027<')
        .replaceFirst('>01.08.2027<', '>sofort<');
    final r = await search(make(_FakeAdapter(clock, pages: {1: page})));
    expect(r[0].startDate, DateTime(2027, 8, 1));
    expect(r[1].startDate, isNull);
  });

  test(
    'icon titles in the items (live markup) are not part of the text',
    () async {
      final page = _fixture('azubi_koch_20095_p1.html')
          .replaceAll(
            '>01.08.2027<',
            '><svg><title>Beginn</title><path d="M0"/></svg>01.08.2027<',
          )
          .replaceAllMapped(
            RegExp(r'>(\s*)(\d{5} Hamburg)'),
            (m) => '><svg><title>Ort</title></svg>${m[2]}',
          );
      final r = await search(make(_FakeAdapter(clock, pages: {1: page})));
      expect(r[0].startDate, DateTime(2027, 8, 1));
      expect(
        r.where((v) => v.address?.contains('Hamburg') ?? false),
        isNotEmpty,
      );
      expect(
        r.map((v) => v.address),
        everyElement(isNot(startsWith('Beginn'))),
      );
      expect(r.map((v) => v.address), everyElement(isNot(startsWith('Ort'))));
    },
  );
}
