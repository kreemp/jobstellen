import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late CacheStore store;
  setUp(() async {
    store = await CacheStore.open(path: inMemoryDatabasePath);
  });
  tearDown(() async => store.db.close());

  test('cache roundtrip', () async {
    final m = {
      'a': 1,
      'b': [1, 2, 'x'],
    };
    await store.putJson('k', m, const Duration(hours: 1));
    expect(await store.getJson('k'), m);
  });

  test('cache returns null after ttl', () async {
    await store.putJson('k', {'a': 1}, const Duration(milliseconds: 1));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await store.getJson('k'), isNull);
  });

  test('clear removes entries', () async {
    await store.putJson('k', {'a': 1}, const Duration(hours: 1));
    await store.clear();
    expect(await store.getJson('k'), isNull);
  });

  test('getJsonMany returns the unexpired values only', () async {
    await store.putJson('a', 1, const Duration(hours: 1));
    await store.putJson('b', {'x': 2}, const Duration(hours: 1));
    await store.putJson('old', 3, const Duration(milliseconds: 1));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await store.getJsonMany(['a', 'b', 'old', 'missing']), {
      'a': 1,
      'b': {'x': 2},
    });
    expect(await store.getJsonMany(const []), isEmpty);
  });

  test('open deletes expired rows', () async {
    final dir = await Directory.systemTemp.createTemp('jobstellen_cache');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}${Platform.pathSeparator}c.db';
    var file = await CacheStore.open(path: path);
    await file.putJson('fresh', 1, const Duration(hours: 1));
    await file.putJson('stale', 2, const Duration(milliseconds: 1));
    await file.db.close();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    file = await CacheStore.open(path: path);
    final rows = await file.db.query('cache', columns: ['key']);
    await file.db.close();
    expect(rows.map((r) => r['key']), ['fresh']);
  });

  test('clear keeps Anschreiben drafts', () async {
    final store = await CacheStore.open(path: inMemoryDatabasePath);
    await store.putJson('company:1', {'a': 1}, const Duration(days: 1));
    await store.putJson('letter:1', {'text': 'Hallo'}, const Duration(days: 9));
    await store.clear();
    expect(await store.getJson('company:1'), isNull);
    expect(await store.getJson('letter:1'), {'text': 'Hallo'});
    await store.db.close();
  });
}
