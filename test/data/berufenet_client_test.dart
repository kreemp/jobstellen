import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/berufenet_client.dart';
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
        Headers.contentTypeHeader: ['application/json; charset=utf-8'],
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
  late BerufenetClient client;

  (int, String) route(RequestOptions o) {
    if (o.uri.path.endsWith('/berufe')) {
      return (200, _fixture('berufenet_search_koch.json'));
    }
    if (o.uri.path.endsWith('/berufe/3726')) {
      return (200, _fixture('berufenet_koch_3726.json'));
    }
    return (404, '{}');
  }

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    adapter = _FakeAdapter(route);
    client = BerufenetClient(Dio()..httpClientAdapter = adapter, cache);
  });

  tearDown(() => cache.db.close());

  group('name matching', () {
    test('masculine form drops the feminine suffix and (m/w/d)', () {
      expect(masculineForm('Koch/Köchin'), 'Koch');
      expect(masculineForm('Chemiker/in'), 'Chemiker');
      expect(
        masculineForm('Kaufmann/-frau im Einzelhandel'),
        'Kaufmann im Einzelhandel',
      );
      expect(masculineForm('Koch (m/w/d)'), 'Koch');
    });

    test('key ignores filler words and punctuation', () {
      expect(
        professionKey('Kaufmann/-frau - Einzelhandel'),
        professionKey('Kaufmann/-frau im Einzelhandel'),
      );
      expect(professionKey('Koch/Köchin'), 'koch');
    });

    const names = [
      (3742, 'Diätkoch/-köchin'),
      (3747, 'Fachpraktiker/in Küche (Beikoch)'),
      (3726, 'Koch/Köchin'),
      (3723, 'Küchenchef/in'),
    ];

    test('equal name wins over earlier partial matches', () {
      expect(pickProfession('Koch', names), 3726);
      expect(pickProfession('Koch/Köchin', names), 3726);
      expect(pickProfession('KOCH', names), 3726);
    });

    test('falls back to the first name starting with the query', () {
      expect(pickProfession('Fachpraktiker', names), 3747);
    });

    test('no match gives null', () {
      expect(pickProfession('Pilot', names), isNull);
      expect(pickProfession('', names), isNull);
    });
  });

  test('parses the Koch profile', () async {
    final info = await client.lookup('Koch/Köchin');
    expect(info, isNotNull);
    expect(info!.id, 3726);
    expect(info.title, 'Koch/Köchin');
    expect(info.duration, '3 Jahre');
    expect(info.facts['Berufstyp'], 'Anerkannter Ausbildungsberuf');
    expect(info.whatYouDo, startsWith('Köche und Köchinnen stellen'));
    expect(info.requirements, contains('keine bestimmte Vorbildung'));
    expect(info.schoolBackground, contains('31 Prozent'));
    // The SVG chart and the source note are left out.
    expect(info.schoolBackground, isNot(contains('Ausbildungsanfänger/innen')));
    expect(info.schoolBackground, isNot(contains('Quelle')));
    expect(info.payGermany, contains('1. Ausbildungsjahr: 950 € bis 1.200 €'));
    expect(info.payByState['ham'], contains('1. Ausbildungsjahr: 1.200 €'));
    expect(
      info.url.toString(),
      'https://web.arbeitsagentur.de/berufenet/beruf/3726',
    );

    final search = adapter.requests.first;
    expect(search.headers['X-API-Key'], 'infosysbub-berufenet');
    expect(search.queryParameters['suchwoerter'], 'Koch');
  });

  test('pay follows the Bundesland, else Germany', () async {
    final info = (await client.lookup('Koch'))!;
    final ham = info.payFor('Hamburg')!;
    expect(ham.state, 'Hamburg');
    expect(ham.text, contains('1.200 €'));
    // No Berlin entry in the trimmed fixture: Germany.
    final ber = info.payFor('Berlin')!;
    expect(ber.state, isNull);
    expect(ber.text, contains('950 €'));
    expect(info.payFor(null)!.state, isNull);
    expect(berufenetStateSuffix('Baden-Wuerttemberg'), 'baw');
    expect(berufenetStateSuffix('Thüringen'), 'thg');
    expect(berufenetStateSuffix('Wien'), isNull);
  });

  test('second lookup is served from cache', () async {
    await client.lookup('Koch');
    final n = adapter.requests.length;
    final again = await client.lookup('Koch/Köchin');
    expect(again!.id, 3726);
    expect(adapter.requests.length, n);
  });

  test('unknown profession is null and the miss is cached', () async {
    adapter.handler = (o) => (
      200,
      jsonEncode({
        '_embedded': {
          'berufSucheList': [
            {'id': 1, 'kurzBezeichnungNeutral': 'Chemiker/in'},
          ],
        },
      }),
    );
    expect(await client.lookup('Astronaut'), isNull);
    final n = adapter.requests.length;
    expect(n, 1);
    expect(await client.lookup('Astronaut'), isNull);
    expect(adapter.requests.length, n);
  });

  test('empty search result is null', () async {
    adapter.handler = (o) => (200, '{"page":{"totalElements":0}}');
    expect(await client.lookup('Xyz'), isNull);
  });

  test('a single-object detail response is accepted', () {
    final list = jsonDecode(_fixture('berufenet_koch_3726.json')) as List;
    final info = parseProfessionDetail(jsonEncode(list.first));
    expect(info?.id, 3726);
  });

  test('network errors propagate (not cached as "none")', () async {
    adapter.handler = (o) => (404, '{}');
    await expectLater(client.lookup('Koch'), throwsA(isA<DioException>()));
    adapter.handler = route;
    expect(await client.lookup('Koch'), isNotNull);
  });

  test('html blocks: list items get bullets, svg text is dropped', () {
    expect(
      htmlBlocks(
        '<p>A&uuml;</p><ul><li><p>x</p></li></ul>'
        '<svg><text>chart</text></svg>',
      ),
      ['Aü', '• x'],
    );
  });
}
