import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Company company(String id, {String? name}) =>
    Company(id: id, name: name ?? 'Firma $id');

void main() {
  sqfliteFfiInit();

  late Database db;
  late FavoritesRepository repo;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    repo = FavoritesRepository(db);
  });
  tearDown(() => db.close());

  test('upsert then all returns item', () async {
    final at = DateTime(2026, 12, 1, 10);
    await repo.upsert(
      Favorite(
        company: company('ba:1', name: 'Otto'),
        status: ApplicationStatus.applied,
        note: 'Frau Meier angerufen',
        statusChangedAt: at,
        refreshedAt: at,
      ),
    );
    final all = await repo.all();
    expect(all, hasLength(1));
    expect(all.single.company.name, 'Otto');
    expect(all.single.status, ApplicationStatus.applied);
    expect(all.single.note, 'Frau Meier angerufen');
    expect(all.single.statusChangedAt, at);
    expect(await repo.contains('ba:1'), isTrue);

    await repo.remove('ba:1');
    expect(await repo.all(), isEmpty);
    expect(await repo.contains('ba:1'), isFalse);
  });

  group('notifier', () {
    late ProviderContainer container;
    late List<String> refined;

    setUp(() {
      refined = [];
      container = ProviderContainer(
        overrides: [
          favoritesRepositoryProvider.overrideWith((ref) => repo),
          favoriteRefinerProvider.overrideWithValue((c) async {
            refined.add(c.id);
            if (c.id == 'fail') throw Exception('offline');
            return c.copyWith(name: '${c.name} (neu)');
          }),
        ],
      );
      addTearDown(container.dispose);
    });

    test('status change updates statusChangedAt', () async {
      final notifier = container.read(favoritesProvider.notifier);
      await container.read(favoritesProvider.future);
      await notifier.toggle(company('ba:1'));
      final before = container.read(favoritesProvider).value!.single;
      expect(before.status, ApplicationStatus.interested);

      await Future<void>.delayed(const Duration(milliseconds: 5));
      await notifier.setStatus('ba:1', ApplicationStatus.interview);

      final after = container.read(favoritesProvider).value!.single;
      expect(after.status, ApplicationStatus.interview);
      expect(after.statusChangedAt.isAfter(before.statusChangedAt), isTrue);
      final stored = (await repo.all()).single;
      expect(stored.status, ApplicationStatus.interview);
      expect(
        stored.statusChangedAt.millisecondsSinceEpoch,
        after.statusChangedAt.millisecondsSinceEpoch,
      );
    });

    test('refresh limited to 10 stale items', () async {
      final old = DateTime.now().subtract(const Duration(hours: 30));
      for (var i = 0; i < 12; i++) {
        await repo.upsert(
          Favorite(
            company: company('c$i'),
            statusChangedAt: old,
            refreshedAt: old.add(Duration(minutes: i)),
          ),
        );
      }
      await repo.upsert(
        Favorite(
          company: company('fresh'),
          statusChangedAt: old,
          refreshedAt: DateTime.now(),
        ),
      );
      await repo.upsert(
        Favorite(
          company: company('fail'),
          statusChangedAt: old,
          refreshedAt: old.subtract(const Duration(hours: 1)),
        ),
      );

      await container.read(favoritesProvider.future);
      await container.read(favoritesProvider.notifier).refreshStale();

      expect(refined, hasLength(10));
      expect(refined, isNot(contains('fresh')));
      // Oldest first; a failure keeps the old data.
      expect(refined.first, 'fail');
      final list = container.read(favoritesProvider).value!;
      expect(list.firstWhere((f) => f.id == 'fail').company.name, 'Firma fail');
      expect(list.where((f) => f.company.name.endsWith('(neu)')), hasLength(9));
      expect(container.read(favoritesRefreshingProvider), isFalse);
    });

    test('isFavoriteProvider follows the list', () async {
      await container.read(favoritesProvider.future);
      expect(container.read(isFavoriteProvider('ba:1')), isFalse);
      final notifier = container.read(favoritesProvider.notifier);
      await notifier.toggle(company('ba:1'));
      expect(container.read(isFavoriteProvider('ba:1')), isTrue);
      await notifier.toggle(company('ba:1'));
      expect(container.read(isFavoriteProvider('ba:1')), isFalse);
    });

    test('updateCompany stores fresh data and keeps status and note', () async {
      final notifier = container.read(favoritesProvider.notifier);
      final at = DateTime(2026, 11, 1);
      await repo.upsert(
        Favorite(
          company: company('ba:1', name: 'Otto'),
          status: ApplicationStatus.applied,
          note: 'Frau Meier',
          statusChangedAt: at,
          refreshedAt: at,
        ),
      );
      await container.read(favoritesProvider.future);

      await notifier.updateCompany(company('ba:1', name: 'Otto Group'));

      for (final f in [
        container.read(favoritesProvider).value!.single,
        (await repo.all()).single,
      ]) {
        expect(f.company.name, 'Otto Group');
        expect(f.status, ApplicationStatus.applied);
        expect(f.note, 'Frau Meier');
        expect(f.statusChangedAt, at);
        expect(f.refreshedAt.isAfter(at), isTrue);
      }
    });

    test('updateCompany ignores companies that are not saved', () async {
      final notifier = container.read(favoritesProvider.notifier);
      await notifier.updateCompany(company('ba:2'));
      expect(container.read(favoritesProvider).value, isEmpty);
      expect(await repo.all(), isEmpty);
    });
  });
}
