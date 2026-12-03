import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/html_source.dart';
import 'package:jobstellen/data/sources/ihk_client.dart';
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
  _Request(this.method, this.path, this.params, this.at);

  final String method;
  final String path;
  final Map<String, dynamic> params;
  final DateTime at;
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(
    this.clock, {
    Map<String, Object>? geopost,
    Map<int, Object>? pages,
  }) : geopost = geopost ?? {'hamburg': _fixture('ihk_geopost_hamburg.html')},
       pages =
           pages ??
           {
             1: _fixture('ihk_koch_hamburg_p1.html'),
             2: _fixture('ihk_koch_hamburg_p2.html'),
           };

  final _Clock clock;

  /// Place text -> body (String) or HTTP status (int); missing -> no options.
  final Map<String, Object> geopost;

  /// Result page -> body (String) or HTTP status (int); missing -> 404.
  final Map<int, Object> pages;
  final requests = <_Request>[];
  int _inFlight = 0;
  int maxInFlight = 0;

  List<int> get pagesRequested => [
    for (final r in requests)
      if (r.path.endsWith('/index.php')) int.parse('${r.params['page']}'),
  ];

  List<String> get placesRequested => [
    for (final r in requests)
      if (r.path.endsWith('/ajax.php')) '${r.params['text']}',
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
      final params = options.method == 'POST'
          ? Map<String, dynamic>.from(options.data as Map)
          : options.uri.queryParameters;
      requests.add(
        _Request(options.method, options.uri.path, params, clock.now),
      );
      final Object? answer;
      if (options.uri.path.endsWith('/ajax.php')) {
        answer =
            geopost[params['text']] ?? _fixture('ihk_geopost_unknown.html');
      } else {
        answer = pages[int.parse('${params['page']}')] ?? 404;
      }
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

  IhkClient make(_FakeAdapter a, {Duration? geocodeBudget}) => IhkClient(
    Dio()..httpClientAdapter = a,
    cache,
    photon,
    delay: clock.advance,
    now: () => clock.now,
    geocodeBudget: geocodeBudget ?? const Duration(seconds: 6),
  );

  test('parses Koch Hamburg results', () async {
    final a = _FakeAdapter(clock);
    final r = await make(a)
        .search(keyword: 'Koch', city: _hamburg, radiusKm: 25);

    expect(r, hasLength(29)); // 20 on page 1 + 9 on page 2
    final v = r.first;
    expect(v.title, 'Auszubildende Koch / Köchin (m/w/d)');
    expect(v.companyName, 'Best Western Premier ALSTERKRUG HOTEL');
    expect(v.type, VacancyType.ausbildung);
    expect(v.source, SourceKind.ihk);
    expect(v.refId, 'ihk:2502479603');
    expect(
      v.url,
      'https://jobs.meine-ausbildung-in-deutschland.de/klick_zaehler.cfm'
      '?anzeige=2502479603&mid=43',
    );
    expect(v.address, 'Hamburg');
    expect(v.lat, _hamburg.lat);
    expect(v.distanceKm, closeTo(0, 0.01));
    expect(r.map((v) => v.type).toSet(), {VacancyType.ausbildung});
    expect(r.map((v) => v.refId).toSet(), hasLength(29));
    expect(r.last.refId, 'ihk:2413297190');

    // "20537 Hamburg Hamburg", "Hamburg Germany 22297", "21635 Jork
    // Niedersachsen": PLZ first, country and trailing state dropped.
    expect(r[1].address, '20537 Hamburg');
    expect(r[3].address, '22297 Hamburg');
    expect(photon.calls, containsAll(['20537 Hamburg', '21635 Jork', '21423']));
    expect(photon.calls.toSet(), hasLength(photon.calls.length));

    // geopost lookup by name (no PLZ known), then the two result pages
    expect(a.placesRequested, ['hamburg']);
    expect(a.requests.first.method, 'POST');
    expect(a.requests.first.params, {
      'action': 'geopost',
      'stellenmarkt': 'D',
      'text': 'hamburg',
    });
    expect(a.pagesRequested, [1, 2]);
    expect(a.requests[1].method, 'GET');
    expect(a.requests[1].params, {
      'page': '1',
      'jobs': 'Koch',
      'id_geopost_eo': 'id_ort=29162',
      'umkreis_eo': '25',
      'id_geopost_name': 'Stadt Hamburg [Hamburg]',
    });
  });

  test('looks the place up by PLZ when known', () async {
    final a = _FakeAdapter(
      clock,
      geopost: {'20095': _fixture('ihk_geopost_20095.html')},
    );
    await make(a).search(
      keyword: 'Koch',
      city: _hamburg.copyWith(plz: '20095'),
      radiusKm: 25,
    );
    expect(a.placesRequested, ['20095']);
    expect(a.requests[1].params['id_geopost_eo'], 'id_plz=12603');
    expect(a.requests[1].params['id_geopost_name'], '20095 [Hamburg]');
  });

  test('drops results beyond radius', () async {
    photon.points['21635 Jork'] = _munich;
    photon.failing.add('Ahrensburg');
    final r = await make(_FakeAdapter(clock))
        .search(keyword: 'Koch', city: _hamburg, radiusKm: 25);

    expect(r.map((v) => v.refId), isNot(contains('ihk:2474538792')));
    expect(r, hasLength(28));
    // A place that cannot be geocoded is kept (the site filtered it already).
    final ahrensburg = r.singleWhere((v) => v.refId == 'ihk:2460481909');
    expect(ahrensburg.lat, isNull);
    expect(ahrensburg.distanceKm, isNull);
  });

  test(
    'Photon failing: stops geocoding after that batch, keeps the ads',
    () async {
      photon.failing.add('Hamburg'); // the first place of page 1
      final r = await make(_FakeAdapter(clock))
          .search(keyword: 'Koch', city: _hamburg, radiusKm: 25);
      expect(photon.calls, hasLength(4)); // one batch of four
      expect(r, hasLength(29));
      // Only the other places of that batch have coordinates: 20537 Hamburg (1
      // ad), 22297 Hamburg (4, also from "Hamburg Germany 22297"), 20457 (1).
      expect(r.where((v) => v.lat != null), hasLength(6));
    },
  );

  test('unknown city → empty list, no throw', () async {
    final a = _FakeAdapter(clock);
    final r = await make(a).search(
      keyword: 'Koch',
      city: const CityPoint(name: 'Xqzwv', plz: '99999', lat: 50, lon: 10),
      radiusKm: 25,
    );
    expect(r, isEmpty);
    expect(a.placesRequested, ['99999', 'xqzwv']);
    expect(a.pagesRequested, isEmpty);
  });

  test('changed markup → ParseFailed', () async {
    final a = _FakeAdapter(
      clock,
      pages: {1: _fixture('ihk_changed_markup.html')},
    );
    await expectLater(
      make(a).search(keyword: 'Koch', city: _hamburg, radiusKm: 25),
      throwsA(isA<ParseFailed>()),
    );
  });

  test('empty results page → empty list', () async {
    final a = _FakeAdapter(clock, pages: {1: _fixture('ihk_empty.html')});
    final r = await make(a)
        .search(keyword: 'Xqzwvbla', city: _hamburg, radiusKm: 25);
    expect(r, isEmpty);
    expect(a.pagesRequested, [1]);
  });

  test('at most 2 pages, sequential with ≥1 s pause', () async {
    // Page 2 still links to a next page: the client must stop anyway.
    final p1 = _fixture('ihk_koch_hamburg_p1.html');
    final a = _FakeAdapter(clock, pages: {1: p1, 2: p1, 3: p1});
    final client = make(a);
    final results = await Future.wait([
      client.search(keyword: 'Koch', city: _hamburg, radiusKm: 25),
      client.search(keyword: 'Bäcker', city: _hamburg, radiusKm: 25),
    ]);

    expect(results.first, hasLength(20)); // duplicates of page 1 dropped
    expect(a.pagesRequested..sort(), [1, 1, 2, 2]);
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

  test('cache hit makes no request', () async {
    final a = _FakeAdapter(clock);
    final client = make(a);
    final first = await client.search(
      keyword: 'Koch',
      city: _hamburg,
      radiusKm: 25,
    );
    final count = a.requests.length;
    final again = await client.search(
      keyword: 'Koch',
      city: _hamburg,
      radiusKm: 25,
    );
    expect(a.requests, hasLength(count));
    expect(again.map((v) => v.refId), first.map((v) => v.refId));
    expect(again.first.distanceKm, first.first.distanceKm);

    // The place lookup is cached separately: another keyword asks only for
    // the result pages.
    await client.search(keyword: 'Bäcker', city: _hamburg, radiusKm: 25);
    expect(a.placesRequested, ['hamburg']);
  });

  test('a failing page 2 keeps page 1 and is not cached', () async {
    final a = _FakeAdapter(
      clock,
      pages: {1: _fixture('ihk_koch_hamburg_p1.html')},
    );
    final client = make(a);
    final r = await client.search(
      keyword: 'Koch',
      city: _hamburg,
      radiusKm: 25,
    );
    expect(r, hasLength(20));
    await client.search(keyword: 'Koch', city: _hamburg, radiusKm: 25);
    expect(a.pagesRequested, [1, 2, 1, 2]);
  });

  test('a changed page 2 is ParseFailed, not a partial result', () async {
    final a = _FakeAdapter(
      clock,
      pages: {
        1: _fixture('ihk_koch_hamburg_p1.html'),
        2: _fixture('ihk_changed_markup.html'),
      },
    );
    await expectLater(
      make(a).search(keyword: 'Koch', city: _hamburg, radiusKm: 25),
      throwsA(isA<ParseFailed>()),
    );
  });

  test('Photon failing: result returned but not cached', () async {
    photon.failing.add('Hamburg');
    final a = _FakeAdapter(clock);
    final client = make(a);
    final r = await client.search(
      keyword: 'Koch',
      city: _hamburg,
      radiusKm: 25,
    );
    expect(r, hasLength(29));
    await client.search(keyword: 'Koch', city: _hamburg, radiusKm: 25);
    expect(a.pagesRequested, [1, 2, 1, 2]);
  });

  test(
    'slow Photon: returns within the geocoding budget, not cached',
    () async {
      photon.hanging.add('20537 Hamburg'); // in the first batch
      final a = _FakeAdapter(clock);
      final client = make(a, geocodeBudget: const Duration(milliseconds: 200));
      final watch = Stopwatch()..start();
      final r = await client.search(
        keyword: 'Koch',
        city: _hamburg,
        radiusKm: 25,
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(r, hasLength(29));
      // nothing geocoded once the budget ran out: kept, without coordinates
      expect(r.every((v) => v.lat == null && v.distanceKm == null), isTrue);
      expect(photon.calls, hasLength(4));
      await client.search(keyword: 'Koch', city: _hamburg, radiusKm: 25);
      expect(a.pagesRequested, [1, 2, 1, 2]);
    },
  );

  test('praktikum titles without Ausbildung words are praktikum', () async {
    final p1 = _fixture('ihk_koch_hamburg_p1.html')
        .replaceFirst(
          '>Auszubildende Koch / Köchin (m/w/d)<',
          '>Schülerpraktikum im Restaurant<',
        )
        .replaceFirst(
          '>Ausbildung zur/zum Köchin/Koch (all genders) {Koch/Köchin}<',
          '>Ausbildung zum Koch inkl. Praktikum<',
        );
    final a = _FakeAdapter(
      clock,
      pages: {1: p1, 2: _fixture('ihk_koch_hamburg_p2.html')},
    );
    final r = await make(a)
        .search(keyword: 'Koch', city: _hamburg, radiusKm: 25);
    expect(r[0].title, 'Schülerpraktikum im Restaurant');
    expect(r[0].type, VacancyType.praktikum);
    expect(r[1].title, 'Ausbildung zum Koch inkl. Praktikum');
    expect(r[1].type, VacancyType.ausbildung);
    expect(r.skip(2).map((v) => v.type).toSet(), {VacancyType.ausbildung});
  });

  test('the result cache is keyed by PLZ too', () async {
    final a = _FakeAdapter(
      clock,
      geopost: {
        'hamburg': _fixture('ihk_geopost_hamburg.html'),
        '20095': _fixture('ihk_geopost_20095.html'),
      },
    );
    final client = make(a);
    await client.search(keyword: 'Koch', city: _hamburg, radiusKm: 25);
    await client.search(
      keyword: 'Koch',
      city: _hamburg.copyWith(plz: '20095'),
      radiusKm: 25,
    );
    expect(a.pagesRequested, [1, 2, 1, 2]);
  });

  test('page 1 HTTP error propagates', () async {
    final a = _FakeAdapter(clock, pages: {1: 403});
    await expectLater(
      make(a).search(keyword: 'Koch', city: _hamburg, radiusKm: 25),
      throwsA(isA<DioException>()),
    );
  });
}
