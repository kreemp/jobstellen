import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:jobstellen/features/hidden/hidden_companies.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';
import 'package:jobstellen/features/sync/sync_bundle.dart';
import 'package:jobstellen/features/sync/sync_crypto.dart';
import 'package:jobstellen/features/sync/sync_transport.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _key = List<int>.generate(32, (i) => i * 7 % 256);

const _hamburg = CityPoint(name: 'Hamburg', lat: 53.55, lon: 9.99);

SearchQuery _q(String keyword) => SearchQuery(
  keyword: keyword,
  city: _hamburg,
  radiusKm: 25,
  includeInitiative: false,
);

Future<Database> _db() async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  await db.execute(
    'CREATE TABLE cache(key TEXT PRIMARY KEY, json TEXT, expires_at INTEGER)',
  );
  return db;
}

Favorite _fav(
  String id, {
  ApplicationStatus status = ApplicationStatus.interested,
  String note = '',
  required DateTime changed,
  required DateTime refreshed,
  String name = 'Firma',
}) => Favorite(
  company: Company(id: id, name: name),
  status: status,
  note: note,
  statusChangedAt: changed,
  refreshedAt: refreshed,
);

void main() {
  group('invite', () {
    test('encodes and parses', () {
      final invite = SyncInvite(
        addresses: const ['192.168.1.20', '10.0.0.5'],
        port: 41234,
        key: _key,
      );
      final code = invite.encode();
      expect(code, startsWith('jobstellen-sync:1?a=192.168.1.20,10.0.0.5'));
      final back = SyncInvite.parse('  $code\n')!;
      expect(back.addresses, invite.addresses);
      expect(back.port, 41234);
      expect(back.key, _key);
    });

    test('rejects other text, other versions and bad keys', () {
      final good = SyncInvite(
        addresses: const ['192.168.1.20'],
        port: 1,
        key: _key,
      ).encode();
      expect(SyncInvite.parse('https://example.com'), isNull);
      expect(SyncInvite.parse(good.replaceFirst(':1?', ':2?')), isNull);
      expect(SyncInvite.parse(good.replaceFirst('p=1', 'p=0')), isNull);
      expect(SyncInvite.parse(good.substring(0, good.length - 4)), isNull);
      expect(
        SyncInvite.parse(good.replaceFirst('192.168.1.20', 'evil.example')),
        isNull,
      );
    });

    test('only local network addresses are accepted', () {
      String code(String a) =>
          SyncInvite(addresses: [a], port: 5, key: _key).encode();
      expect(SyncInvite.parse(code('203.0.113.9')), isNull);
      expect(SyncInvite.parse(code('8.8.8.8')), isNull);
      expect(SyncInvite.parse(code('127.0.0.1')), isNull);
      expect(SyncInvite.parse(code('192.168.0.300')), isNull);
      expect(
        SyncInvite.parse(
          code('8.8.8.8').replaceFirst('a=8.8.8.8', 'a=8.8.8.8,10.0.0.2'),
        )!.addresses,
        ['10.0.0.2'],
      );
      expect(
        SyncInvite.parse('jobstellen-sync:99999999999999999999999?a=10.0.0.1'),
        isNull,
      );
    });

    test('a new invite has a random key', () {
      final a = SyncInvite.create(const ['192.168.0.2'], 5);
      final b = SyncInvite.create(const ['192.168.0.2'], 5);
      expect(a.key, hasLength(32));
      expect(a.key, isNot(b.key));
    });
  });

  group('crypto', () {
    test('round trip', () async {
      final sealed = await sealBundle(
        {'a': 1, 'ü': 'ß'},
        _key,
        SyncDirection.toHost,
      );
      expect(utf8.decode(sealed, allowMalformed: true), isNot(contains('ß')));
      expect(await openBundle(sealed, _key, SyncDirection.toHost), {
        'a': 1,
        'ü': 'ß',
      });
    });

    test('wrong key, wrong direction or a changed byte is refused', () async {
      final sealed = await sealBundle({'a': 1}, _key, SyncDirection.toHost);
      final other = List<int>.filled(32, 1);
      await expectLater(
        openBundle(sealed, other, SyncDirection.toHost),
        throwsA(isA<SyncAuthError>()),
      );
      await expectLater(
        openBundle(sealed, _key, SyncDirection.toGuest),
        throwsA(isA<SyncAuthError>()),
      );
      final changed = [...sealed]..[20] ^= 1;
      await expectLater(
        openBundle(changed, _key, SyncDirection.toHost),
        throwsA(isA<SyncAuthError>()),
      );
      await expectLater(
        openBundle([1, 2, 3], _key, SyncDirection.toHost),
        throwsA(isA<SyncAuthError>()),
      );
    });
  });

  test('private addresses', () {
    expect(isPrivateIPv4('192.168.178.20'), isTrue);
    expect(isPrivateIPv4('10.1.2.3'), isTrue);
    expect(isPrivateIPv4('172.20.0.1'), isTrue);
    expect(isPrivateIPv4('172.32.0.1'), isFalse);
    expect(isPrivateIPv4('8.8.8.8'), isFalse);
    expect(isPrivateIPv4('169.254.1.1'), isFalse);
  });

  group('merge', () {
    late Database dbA, dbB;
    late SyncStore a, b;
    setUp(() async {
      dbA = await _db();
      dbB = await _db();
      a = SyncStore(dbA);
      b = SyncStore(dbB);
    });
    tearDown(() async {
      await dbA.close();
      await dbB.close();
    });

    Future<void> exchange() async {
      final fromA = await a.export(const SenderProfile());
      final fromB = await b.export(const SenderProfile());
      // Through JSON, as on the wire.
      Map<String, Object?> wire(Map<String, Object?> m) =>
          (jsonDecode(jsonEncode(m)) as Map).cast<String, Object?>();
      await a.merge(wire(fromB), const SenderProfile());
      await b.merge(wire(fromA), const SenderProfile());
    }

    test('favorites: union; newer status and newer data win', () async {
      final favA = FavoritesRepository(dbA), favB = FavoritesRepository(dbB);
      await favA.upsert(
        _fav(
          'ba:1',
          status: ApplicationStatus.applied,
          note: 'sent',
          changed: DateTime(2026, 12, 3),
          refreshed: DateTime(2026, 12, 1),
          name: 'Old name',
        ),
      );
      await favB.upsert(
        _fav(
          'ba:1',
          changed: DateTime(2026, 12, 2),
          refreshed: DateTime(2026, 12, 4),
          name: 'New name',
        ),
      );
      await favB.upsert(
        _fav(
          'osm:node/7',
          changed: DateTime(2026, 12, 2),
          refreshed: DateTime(2026, 12, 2),
        ),
      );
      await exchange();
      for (final repo in [favA, favB]) {
        final all = {for (final f in await repo.all()) f.id: f};
        expect(all.keys, unorderedEquals(['ba:1', 'osm:node/7']));
        expect(all['ba:1']!.status, ApplicationStatus.applied);
        expect(all['ba:1']!.note, 'sent');
        expect(all['ba:1']!.company.name, 'New name');
        expect(all['ba:1']!.refreshedAt, DateTime(2026, 12, 4));
      }
    });

    test('saved searches: matched by query, seen sets joined', () async {
      final sA = SavedSearchRepository(dbA), sB = SavedSearchRepository(dbB);
      final koch = await sA.save(_q('Koch'), now: DateTime(2026, 12, 1));
      await sA.markSeen(koch.id, {'k1', 'k2'}, now: DateTime(2026, 12, 2));
      final koch2 = await sB.save(_q('koch'), now: DateTime(2026, 12, 3));
      await sB.markSeen(koch2.id, {'k3'}, now: DateTime(2026, 12, 4));
      await sB.save(_q('Bäcker'), now: DateTime(2026, 12, 3));
      await exchange();
      for (final repo in [sA, sB]) {
        final all = await repo.all();
        expect(all, hasLength(2));
        final k = all.firstWhere((s) => sameSearch(s.query, _q('Koch')));
        expect(await repo.seen(k.id), {'k1', 'k2', 'k3'});
        expect(k.lastRunAt, DateTime(2026, 12, 4));
      }
    });

    test('at most maxSavedSearches are kept', () async {
      final sA = SavedSearchRepository(dbA), sB = SavedSearchRepository(dbB);
      for (var i = 0; i < maxSavedSearches; i++) {
        await sA.save(_q('a$i'), now: DateTime(2026, 1, 1 + i));
        await sB.save(_q('b$i'), now: DateTime(2026, 2, 1 + i));
      }
      await exchange();
      final kept = await sA.all();
      expect(kept, hasLength(maxSavedSearches));
      expect(kept.every((s) => s.query.keyword!.startsWith('b')), isTrue);
    });

    test('hidden companies and letter drafts', () async {
      await HiddenCompaniesRepository(
        dbA,
      ).put(HiddenCompany(id: 'ba:9', name: 'Nope', hiddenAt: DateTime(2026)));
      await dbA.insert('cache', {
        'key': 'letter:ba:1',
        'json': jsonEncode({'text': 'old'}),
        'expires_at': 100,
      });
      await dbB.insert('cache', {
        'key': 'letter:ba:1',
        'json': jsonEncode({'text': 'new'}),
        'expires_at': 200,
      });
      await dbB.insert('cache', {
        'key': 'ba:list2:x',
        'json': '{}',
        'expires_at': 300,
      });
      await exchange();
      expect((await HiddenCompaniesRepository(dbB).all()).map((h) => h.id), [
        'ba:9',
      ]);
      for (final db in [dbA, dbB]) {
        final row = (await db.query(
          'cache',
          where: 'key = ?',
          whereArgs: ['letter:ba:1'],
        )).single;
        expect(jsonDecode(row['json'] as String), {'text': 'new'});
      }
      // Other cache rows are not transferred.
      expect(
        await dbA.query('cache', where: 'key = ?', whereArgs: ['ba:list2:x']),
        isEmpty,
      );
    });

    test('second exchange changes nothing; stats count changes', () async {
      await FavoritesRepository(dbA).upsert(
        _fav('ba:1', changed: DateTime(2026), refreshed: DateTime(2026)),
      );
      final first = await b.merge(
        await a.export(const SenderProfile()),
        const SenderProfile(),
      );
      expect(first.$1.favorites, 1);
      final second = await b.merge(
        (jsonDecode(jsonEncode(await a.export(const SenderProfile()))) as Map)
            .cast<String, Object?>(),
        const SenderProfile(),
      );
      expect(second.$1.isEmpty, isTrue);
    });

    test('times from the future count as now', () async {
      final far = DateTime.now().add(const Duration(days: 400));
      final bundle = await a.export(const SenderProfile());
      bundle['favorites'] = [
        {
          'company': const Company(id: 'ba:5', name: 'X').toJson(),
          'status': 'rejected',
          'note': 'x',
          'statusChangedAt': far.millisecondsSinceEpoch,
          'refreshedAt': far.millisecondsSinceEpoch,
        },
      ];
      bundle['letters'] = [
        {
          'key': 'letter:ba:5',
          'json': {'text': 'x'},
          'expiresAt': far
              .add(const Duration(days: 3650 * 3))
              .millisecondsSinceEpoch,
        },
      ];
      await b.merge(bundle, const SenderProfile());
      final f = (await FavoritesRepository(dbB).all()).single;
      expect(f.statusChangedAt.isAfter(DateTime.now()), isFalse);
      final row = (await dbB.query('cache')).single;
      expect(
        row['expires_at'] as int,
        lessThanOrEqualTo(
          DateTime.now().add(const Duration(days: 3651)).millisecondsSinceEpoch,
        ),
      );
    });

    test('searches dropped by the limit are not counted', () async {
      final sA = SavedSearchRepository(dbA), sB = SavedSearchRepository(dbB);
      for (var i = 0; i < maxSavedSearches; i++) {
        await sB.save(_q('new$i'), now: DateTime(2026, 6, 1 + i));
      }
      await sA.save(_q('old'), now: DateTime(2025));
      final (stats, _) = await b.merge(
        await a.export(const SenderProfile()),
        const SenderProfile(),
      );
      expect(stats.savedSearches, 0);
    });

    test('sender: only empty fields are filled', () async {
      final (stats, sender) = await b.merge(
        await a.export(
          const SenderProfile(name: 'Anna', street: 'Weg 1', email: 'a@b.de'),
        ),
        const SenderProfile(name: 'Bob', phone: '0123'),
      );
      expect(stats.sender, isTrue);
      expect(sender.name, 'Bob');
      expect(sender.street, 'Weg 1');
      expect(sender.phone, '0123');
      expect(sender.email, 'a@b.de');
    });

    test('foreign or newer bundles are refused', () async {
      await expectLater(
        b.merge({'app': 'other', 'format': 1}, const SenderProfile()),
        throwsA(isA<SyncFormatError>()),
      );
      await expectLater(
        b.merge({'app': 'jobstellen', 'format': 99}, const SenderProfile()),
        throwsA(isA<SyncFormatError>()),
      );
    });
  });

  group('transport (loopback)', () {
    test('one exchange, then the host stops', () async {
      final host = (await SyncHost.start(
        (guest) async => {'from': 'host', 'got': guest['from']},
        addresses: const ['127.0.0.1'],
      ))!;
      final reply = await syncWithHost(host.invite, {'from': 'guest'});
      expect(reply, {'from': 'host', 'got': 'guest'});
      expect(await host.done, {'from': 'guest'});
      // Closed: a second attempt finds nobody.
      await expectLater(
        syncWithHost(host.invite, {'from': 'guest'}),
        throwsA(
          isA<SyncException>().having(
            (e) => e.failure,
            'failure',
            SyncFailure.unreachable,
          ),
        ),
      );
    });

    test('a wrong key is rejected and the host keeps waiting', () async {
      final host = (await SyncHost.start(
        (guest) async => {'ok': true},
        addresses: const ['127.0.0.1'],
      ))!;
      final wrong = SyncInvite(
        addresses: host.invite.addresses,
        port: host.invite.port,
        key: List<int>.filled(32, 3),
      );
      await expectLater(
        syncWithHost(wrong, {}),
        throwsA(
          isA<SyncException>().having(
            (e) => e.failure,
            'failure',
            SyncFailure.rejected,
          ),
        ),
      );
      expect(await syncWithHost(host.invite, {}), {'ok': true});
      await host.done;
    });

    test('an unreachable address falls through to the next', () async {
      final host = (await SyncHost.start(
        (guest) async => {'ok': true},
        addresses: const ['127.0.0.1'],
      ))!;
      final invite = SyncInvite(
        // TEST-NET-1: never answers.
        addresses: ['192.0.2.1', ...host.invite.addresses],
        port: host.invite.port,
        key: host.invite.key,
      );
      final reply = await syncWithHost(
        invite,
        {},
        connectTimeout: const Duration(milliseconds: 300),
      );
      expect(reply, {'ok': true});
      await host.done;
    });

    test('an incompatible bundle is reported as such', () async {
      final host = (await SyncHost.start(
        (guest) async => throw const SyncFormatError('newer'),
        addresses: const ['127.0.0.1'],
      ))!;
      final done = expectLater(host.done, throwsA(isA<SyncFormatError>()));
      await expectLater(
        syncWithHost(host.invite, {}),
        throwsA(
          isA<SyncException>().having(
            (e) => e.failure,
            'failure',
            SyncFailure.incompatible,
          ),
        ),
      );
      await done;
    });

    test('a device answering 404 is not taken for the host', () async {
      final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      other.listen((r) {
        r.response.statusCode = 404;
        r.response.close();
      });
      addTearDown(() => other.close(force: true));
      final host = (await SyncHost.start(
        (guest) async => {'ok': true},
        addresses: const ['127.0.0.1'],
      ))!;
      final stale = SyncInvite(
        addresses: const ['127.0.0.1'],
        port: other.port,
        key: host.invite.key,
      );
      await expectLater(
        syncWithHost(stale, {}),
        throwsA(
          isA<SyncException>().having(
            (e) => e.failure,
            'failure',
            SyncFailure.rejected,
          ),
        ),
      );
      expect(await syncWithHost(host.invite, {}), {'ok': true});
      await host.done;
    });

    test('closing completes done with an error', () async {
      final host = (await SyncHost.start(
        (guest) async => {},
        addresses: const ['127.0.0.1'],
      ))!;
      final done = expectLater(host.done, throwsA(isA<SyncException>()));
      await host.close();
      await done;
    });
  });
}
