import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:jobstellen/features/favorites/favorites_screen.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeRepo implements FavoritesRepository {
  FakeRepo(List<Favorite> items) : items = {for (final f in items) f.id: f};

  final Map<String, Favorite> items;

  @override
  Database get db => throw UnimplementedError();

  @override
  Future<List<Favorite>> all() async => items.values.toList();

  @override
  Future<void> upsert(Favorite f) async => items[f.id] = f;

  @override
  Future<void> remove(String companyId) async => items.remove(companyId);

  @override
  Future<bool> contains(String companyId) async => items.containsKey(companyId);
}

final _now = DateTime.now();

Favorite fav(
  String id,
  String name,
  ApplicationStatus status, {
  String note = '',
}) => Favorite(
  company: Company(id: id, name: name),
  status: status,
  note: note,
  statusChangedAt: _now,
  refreshedAt: _now,
);

Future<FakeRepo> pumpFavorites(
  WidgetTester tester,
  List<Favorite> items,
) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = FakeRepo(items);
  final router = GoRouter(
    initialLocation: AppRoutes.favorites,
    routes: [
      GoRoute(
        path: AppRoutes.favorites,
        builder: (context, state) => const FavoritesScreen(),
      ),
      GoRoute(
        path: '/favorites/company/:id',
        builder: (context, state) =>
            Scaffold(body: Text('COMPANY ${state.pathParameters['id']}')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        favoritesRepositoryProvider.overrideWith((ref) => repo),
        favoriteRefinerProvider.overrideWithValue((c) async => c),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('de')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('screen groups by status', (tester) async {
    await pumpFavorites(tester, [
      fav('c', 'Rejected GmbH', ApplicationStatus.rejected),
      fav('a', 'Interest AG', ApplicationStatus.interested),
      fav('b', 'Applied KG', ApplicationStatus.applied),
    ]);
    double top(String status) =>
        tester.getTopLeft(find.byKey(Key('favorites.header.$status'))).dy;
    expect(top('interested'), lessThan(top('applied')));
    expect(top('applied'), lessThan(top('rejected')));
    // Empty sections are not shown.
    expect(find.byKey(const Key('favorites.header.interview')), findsNothing);
    expect(find.text('Interest AG'), findsOneWidget);

    // A section collapses.
    await tester.tap(find.byKey(const Key('favorites.header.applied')));
    await tester.pumpAndSettle();
    expect(find.text('Applied KG'), findsNothing);
    expect(find.text('Interest AG'), findsOneWidget);
  });

  testWidgets('swipe remove + undo restores', (tester) async {
    final repo = await pumpFavorites(tester, [
      fav('a', 'Interest AG', ApplicationStatus.interested, note: 'Notiz 1'),
    ]);
    await tester.drag(find.text('Interest AG'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Interest AG'), findsNothing);
    expect(repo.items, isEmpty);
    expect(find.byType(SnackBar), findsOneWidget);

    await tester.tap(find.text('Отменить'));
    await tester.pumpAndSettle();
    expect(find.text('Interest AG'), findsOneWidget);
    expect(repo.items['a']?.note, 'Notiz 1');
  });

  testWidgets('status menu and note editing persist', (tester) async {
    final repo = await pumpFavorites(tester, [
      fav('a', 'Interest AG', ApplicationStatus.interested),
    ]);
    await tester.tap(find.byKey(const Key('favorites.statusMenu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Собеседование').last);
    await tester.pumpAndSettle();
    expect(repo.items['a']!.status, ApplicationStatus.interview);
    expect(find.byKey(const Key('favorites.header.interview')), findsOneWidget);

    await tester.tap(find.byKey(const Key('favorites.note')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('favorites.noteField')),
      'Rückruf Montag',
    );
    await tester.tap(find.byKey(const Key('favorites.noteSave')));
    await tester.pumpAndSettle();
    expect(repo.items['a']!.note, 'Rückruf Montag');
    expect(find.text('Rückruf Montag'), findsOneWidget);
  });

  testWidgets('empty state shows a hint', (tester) async {
    await pumpFavorites(tester, []);
    expect(find.text('Пока пусто'), findsOneWidget);
  });
}
