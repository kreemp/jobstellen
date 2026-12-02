import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/sources/wikidata_client.dart';
import 'package:jobstellen/domain/models.dart';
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
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

Map<String, dynamic> _entities() =>
    jsonDecode(_fixture('wikidata_entity_otto.json')) as Map<String, dynamic>;

Map<String, dynamic> _itemClaim(String prop, String id) => {
  prop: [
    {
      'mainsnak': {
        'datavalue': {
          'value': {'id': id},
        },
      },
    },
  ],
};

String _hqItems(Map<String, String> countryByItem) => jsonEncode({
  'entities': {
    for (final e in countryByItem.entries)
      e.key: {'id': e.key, 'claims': _itemClaim('P17', e.value)},
  },
});

void main() {
  late CacheStore cache;
  late _FakeAdapter adapter;
  late WikidataClient client;

  /// Default routing for Otto: search, entities, industry label, summary.
  (int, String) route(RequestOptions o) {
    final q = o.queryParameters;
    if (o.uri.host == 'www.wikidata.org') {
      switch (q['action']) {
        case 'wbsearchentities':
          return (200, _fixture('wikidata_search_otto.json'));
        case 'wbgetentities':
          if (q['props'] == 'labels') {
            return (
              200,
              jsonEncode({
                'entities': {
                  'Q126793': {
                    'labels': {
                      'de': {'value': 'Versandhandel'},
                      'ru': {'value': 'Посылочная торговля'},
                    },
                  },
                },
              }),
            );
          }
          return (200, _fixture('wikidata_entity_otto.json'));
      }
    }
    if (o.uri.host.endsWith('.wikipedia.org')) {
      return (200, _fixture('wikipedia_summary_otto.json'));
    }
    return (404, '{}');
  }

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    cache = await CacheStore.open(path: inMemoryDatabasePath);
    adapter = _FakeAdapter(route);
    client = WikidataClient(Dio()..httpClientAdapter = adapter, cache);
  });

  tearDown(() => cache.db.close());

  test('lookup returns description, website, employees for Otto', () async {
    final info = await client.lookup('Otto Group', lang: 'de');
    expect(info, isNotNull);
    expect(info!.wikidataId, 'Q466688');
    expect(info.description, isNotEmpty);
    expect(info.website, 'https://ottogroup.com/');
    expect(info.employees, greaterThan(1000));
    expect(info.industry, 'Versandhandel');
    expect(info.summary, isNotEmpty);
    final wp = adapter.requests.last;
    expect(wp.uri.host, 'de.wikipedia.org');
    expect(wp.uri.path, endsWith('/page/summary/Otto_Group'));
  });

  test('second lookup is served from cache', () async {
    await client.lookup('Otto Group', lang: 'de');
    final n = adapter.requests.length;
    final again = await client.lookup('Otto Group', lang: 'de');
    expect(again!.wikidataId, 'Q466688');
    expect(adapter.requests.length, n);
  });

  test('rejects entity without Germany and caches the miss', () async {
    // Only the foreign ESE Group (headquarters Maastricht) is a candidate.
    final all = _entities();
    final ese = (all['entities'] as Map)['Q827001'];
    (ese as Map)['claims'] = _itemClaim('P159', 'Q1');
    adapter.handler = (o) {
      final q = o.queryParameters;
      if (q['action'] == 'wbsearchentities') {
        return (
          200,
          jsonEncode({
            'search': [
              {'id': 'Q827001'},
            ],
          }),
        );
      }
      if (q['action'] == 'wbgetentities') {
        if (q['props'] == 'claims') return (200, _hqItems({'Q1': 'Q55'}));
        return (
          200,
          jsonEncode({
            'entities': {'Q827001': ese},
          }),
        );
      }
      return (404, '{}');
    };
    expect(await client.lookup('ESE Group', lang: 'de'), isNull);
    final n = adapter.requests.length;
    expect(await client.lookup('ESE Group', lang: 'de'), isNull);
    expect(adapter.requests.length, n);
  });

  test('rejects entity without P17 and P159', () async {
    final all = _entities();
    final otto = (all['entities'] as Map)['Q466688'] as Map;
    (otto['claims'] as Map)
      ..remove('P17')
      ..remove('P159');
    adapter.handler = (o) {
      final q = o.queryParameters;
      if (q['action'] == 'wbgetentities') return (200, jsonEncode(all));
      return route(o);
    };
    expect(await client.lookup('Otto Group', lang: 'de'), isNull);
  });

  test('accepts entity whose headquarters is in Germany', () async {
    final all = _entities();
    final otto = (all['entities'] as Map)['Q466688'] as Map;
    (otto['claims'] as Map).remove('P17');
    adapter.handler = (o) {
      final q = o.queryParameters;
      if (q['action'] == 'wbgetentities' && q['props'] == 'claims') {
        return (200, _hqItems({'Q1055': 'Q183'}));
      }
      if (q['action'] == 'wbgetentities' && q['props'] != 'labels') {
        return (200, jsonEncode(all));
      }
      return route(o);
    };
    final info = await client.lookup('Otto Group', lang: 'de');
    expect(info?.wikidataId, 'Q466688');
  });

  test('uses ru summary when lang=ru and sitelink exists', () async {
    adapter.handler = (o) {
      if (o.uri.host == 'ru.wikipedia.org') {
        return (200, jsonEncode({'extract': 'Русское описание'}));
      }
      return route(o);
    };
    final info = await client.lookup('Otto Group', lang: 'ru');
    expect(info!.summary, 'Русское описание');
    expect(adapter.requests.last.uri.host, 'ru.wikipedia.org');
    expect(adapter.requests.last.uri.path, endsWith('/page/summary/Otto'));
    expect(info.industry, 'Посылочная торговля');
  });

  test('summary failure leaves summary null without failing lookup', () async {
    adapter.handler = (o) {
      if (o.uri.host.endsWith('.wikipedia.org')) return (404, '{}');
      return route(o);
    };
    final info = await client.lookup('Otto Group', lang: 'de');
    expect(info, isNotNull);
    expect(info!.summary, isNull);
    expect(info.website, isNotNull);
  });

  Future<CompanyInfo?> lookupWith(
    String query,
    String label,
    Map<String, dynamic> claims,
  ) {
    adapter.handler = (o) {
      final q = o.queryParameters;
      if (q['action'] == 'wbsearchentities') {
        return (
          200,
          jsonEncode({
            'search': [
              {'id': 'Q9'},
            ],
          }),
        );
      }
      return (
        200,
        jsonEncode({
          'entities': {
            'Q9': {
              'id': 'Q9',
              'labels': {
                'de': {'value': label},
              },
              'claims': claims,
            },
          },
        }),
      );
    };
    return client.lookup(query, lang: 'de');
  }

  test('rejects a German village whose label starts with the query', () async {
    final info = await lookupWith('Schmidt', 'Schmidt (Dorf)', {
      ..._itemClaim('P17', 'Q183'),
      ..._itemClaim('P31', 'Q532'),
    });
    expect(info, isNull);
  });

  test('rejects a village even when the label equals the query', () async {
    final info = await lookupWith('Schmidt', 'Schmidt', {
      ..._itemClaim('P17', 'Q183'),
      ..._itemClaim('P31', 'Q532'),
    });
    expect(info, isNull);
  });

  test('rejects a label without word boundary', () async {
    final info = await lookupWith(
      'Schmidt',
      'Schmidtmühlen',
      _itemClaim('P17', 'Q183'),
    );
    expect(info, isNull);
  });
}
