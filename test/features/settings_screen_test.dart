import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/config.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/update_checker.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:jobstellen/features/settings/about_screen.dart';
import 'package:jobstellen/features/settings/settings_screen.dart';
import 'package:jobstellen/features/sync/sync_screen.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeChecker implements UpdateChecker {
  _FakeChecker(this.result);

  /// Returned, or thrown when it is an Exception.
  final Object? result;

  @override
  String get owner => 'me';

  @override
  String get repo => 'jobstellen';

  @override
  Future<UpdateInfo?> check(String currentVersion) async {
    final r = result;
    if (r is Exception) throw r;
    return r as UpdateInfo?;
  }
}

final _update = UpdateInfo(
  version: '1.2.0',
  notes: 'Новая карта',
  apkUrl: Uri.parse('https://example.com/Jobstellen.apk'),
  exeUrl: Uri.parse('https://example.com/JobstellenSetup.exe'),
  pageUrl: Uri.parse('https://example.com/release'),
);

Future<void> _pump(
  WidgetTester tester, {
  CacheStore? cache,
  Object? checkResult,
  TargetPlatform platform = TargetPlatform.android,
  List<Uri>? opened,
  Locale system = const Locale('ru'),
}) async {
  tester.view.physicalSize = const Size(500, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: AppRoutes.settings,
    routes: [
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.about,
        builder: (context, state) => const AboutScreen(),
      ),
      GoRoute(
        path: AppRoutes.sync,
        builder: (context, state) => const SyncScreen(),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        systemLocaleProvider.overrideWithValue(system),
        installedVersionProvider.overrideWith((ref) async => '1.0.0'),
        updatePlatformProvider.overrideWithValue(platform),
        updateCheckerProvider.overrideWithValue(_FakeChecker(checkResult)),
        linkLauncherProvider.overrideWithValue((uri) async {
          opened?.add(uri);
          return true;
        }),
        if (cache != null)
          cacheStoreProvider.overrideWith((ref) async => cache),
      ],
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: AppTheme.light(),
          locale: ref.watch(appLocaleProvider),
          supportedLocales: supportedAppLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('language switch changes texts to de', (tester) async {
    await _pump(tester);
    expect(find.text('Настройки'), findsOneWidget);
    expect(find.text('Версия 1.0.0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings.language')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deutsch').last);
    await tester.pumpAndSettle();

    expect(find.text('Einstellungen'), findsOneWidget);
    expect(find.text('Настройки'), findsNothing);
    expect(find.text('Version 1.0.0'), findsOneWidget);
    expect(find.text('Nach Updates suchen'), findsOneWidget);
  });

  testWidgets('clear cache keeps favorites', (tester) async {
    final cache = await tester.runAsync(
      () => CacheStore.open(path: inMemoryDatabasePath),
    );
    final repo = FavoritesRepository(cache!.db);
    final now = DateTime.now();
    await tester.runAsync(() async {
      await cache.putJson('search:x', {'a': 1}, const Duration(hours: 1));
      await repo.upsert(
        Favorite(
          company: const Company(id: 'c1', name: 'Otto'),
          statusChangedAt: now,
          refreshedAt: now,
        ),
      );
    });
    await _pump(tester, cache: cache);

    await tester.tap(find.text('Очистить кэш'));
    await tester.pumpAndSettle();
    expect(find.text('Очистить кэш?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Очистить кэш'),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Кэш очищен'), findsOneWidget);
    expect(await tester.runAsync(() => cache.getJson('search:x')), isNull);
    final favs = await tester.runAsync(repo.all);
    expect(favs!.map((f) => f.id), ['c1']);
  });

  testWidgets('clear cache can be cancelled', (tester) async {
    final cache = await tester.runAsync(
      () => CacheStore.open(path: inMemoryDatabasePath),
    );
    await tester.runAsync(
      () => cache!.putJson('k', {'a': 1}, const Duration(hours: 1)),
    );
    await _pump(tester, cache: cache);
    await tester.tap(find.text('Очистить кэш'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(() => cache!.getJson('k')), isNotNull);
    expect(find.text('Кэш очищен'), findsNothing);
  });

  group('update check', () {
    testWidgets('newer version opens dialog; Android downloads the apk', (
      tester,
    ) async {
      final opened = <Uri>[];
      await _pump(tester, checkResult: _update, opened: opened);
      await tester.ensureVisible(find.text('Проверить обновления'));
      await tester.tap(find.text('Проверить обновления'));
      await tester.pumpAndSettle();
      expect(find.text('Доступна версия 1.2.0'), findsOneWidget);
      expect(find.text('Новая карта'), findsOneWidget);
      await tester.tap(find.text('Скачать'));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('https://example.com/Jobstellen.apk')]);
    });

    testWidgets('Windows downloads the installer', (tester) async {
      final opened = <Uri>[];
      await _pump(
        tester,
        checkResult: _update,
        opened: opened,
        platform: TargetPlatform.windows,
      );
      await tester.ensureVisible(find.text('Проверить обновления'));
      await tester.tap(find.text('Проверить обновления'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Скачать'));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('https://example.com/JobstellenSetup.exe')]);
    });

    testWidgets('missing asset falls back to the release page', (tester) async {
      final opened = <Uri>[];
      await _pump(
        tester,
        checkResult: UpdateInfo(
          version: '1.2.0',
          notes: '',
          pageUrl: Uri.parse('https://example.com/release'),
        ),
        opened: opened,
      );
      await tester.ensureVisible(find.text('Проверить обновления'));
      await tester.tap(find.text('Проверить обновления'));
      await tester.pumpAndSettle();
      expect(
        find.text('В этом релизе нет файла для вашего устройства.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Открыть страницу релиза'));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('https://example.com/release')]);
    });

    testWidgets('an asset link that is not http(s) is not opened', (
      tester,
    ) async {
      final opened = <Uri>[];
      await _pump(
        tester,
        checkResult: UpdateInfo(
          version: '1.2.0',
          notes: '',
          apkUrl: Uri.parse('file:///sdcard/evil.apk'),
          pageUrl: Uri.parse('javascript:alert(1)'),
        ),
        opened: opened,
      );
      await tester.ensureVisible(find.text('Проверить обновления'));
      await tester.tap(find.text('Проверить обновления'));
      await tester.pumpAndSettle();
      expect(
        find.text('В этом релизе нет файла для вашего устройства.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Открыть страницу релиза'));
      await tester.pumpAndSettle();
      expect(opened, [
        Uri.https('github.com', '/$githubOwner/$githubRepo/releases/latest'),
      ]);
    });

    for (final (name, result, text) in <(String, Object?, String)>[
      ('up to date', null, 'У вас последняя версия'),
      (
        'not configured',
        const UpdatesNotConfigured(),
        'Обновления пока не настроены',
      ),
      ('no releases', const NoReleasesYet(), 'Опубликованных версий пока нет'),
      (
        'rate limited',
        const UpdatesRateLimited(),
        'GitHub временно ограничил запросы. Попробуйте позже.',
      ),
      (
        'network error',
        Exception('offline'),
        'Не удалось проверить обновления. Проверьте подключение к интернету.',
      ),
    ]) {
      testWidgets('shows message: $name', (tester) async {
        await _pump(tester, checkResult: result);
        await tester.ensureVisible(find.text('Проверить обновления'));
        await tester.tap(find.text('Проверить обновления'));
        await tester.pumpAndSettle();
        expect(find.text(text), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
      });
    }
  });

  testWidgets('sources page shows weights and sources in ru and de', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Источники данных и как считается рейтинг'));
    await tester.pumpAndSettle();
    expect(find.text('Как считается рейтинг'), findsOneWidget);
    for (final (key, w) in ratingWeights) {
      expect(
        tester.widget<Text>(find.byKey(ValueKey('weight-$key'))).data,
        '$w',
      );
    }
    expect(ratingWeights.fold<int>(0, (a, b) => a + b.$2), 100);
    await tester.scrollUntilVisible(
      find.textContaining('Нет ИИ'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Нет ИИ'), findsOneWidget);
  });

  testWidgets('sources page in German', (tester) async {
    await _pump(tester, system: const Locale('de'));
    await tester.tap(find.text('Datenquellen und Bewertung'));
    await tester.pumpAndSettle();
    expect(find.text('So entsteht die Bewertung'), findsOneWidget);
    expect(find.text('Gewicht'), findsOneWidget);
  });

  group('source toggles', () {
    Finder tile(SourceKind k) => find.byKey(Key('settings.source.${k.name}'));

    Future<void> tapSource(WidgetTester tester, SourceKind k) async {
      await tester.ensureVisible(tile(k));
      await tester.tap(tile(k));
      await tester.pumpAndSettle();
    }

    Set<SourceKind> enabled(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)))
            .read(settingsProvider)
            .enabledSources;

    testWidgets('toggling a source persists', (tester) async {
      await _pump(tester);
      expect(find.text('Источники поиска'), findsOneWidget);
      await tapSource(tester, SourceKind.ihk);
      expect(enabled(tester).contains(SourceKind.ihk), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getStringList(SettingsNotifier.kEnabledSources),
        isNot(contains('ihk')),
      );
      await tapSource(tester, SourceKind.ihk);
      expect(enabled(tester).contains(SourceKind.ihk), isTrue);
    });

    testWidgets('last vacancy source cannot be disabled', (tester) async {
      await _pump(tester);
      for (final k in [
        SourceKind.ba,
        SourceKind.arbeitnow,
        SourceKind.ihk,
        SourceKind.azubi,
        SourceKind.azubiyo,
      ]) {
        await tapSource(tester, k);
      }
      expect(enabled(tester).contains(SourceKind.ausbildungde), isTrue);
      final sw = tester.widget<SwitchListTile>(tile(SourceKind.ausbildungde));
      expect(sw.onChanged, isNull);
      expect(
        find.text('Должен остаться хотя бы один источник вакансий'),
        findsOneWidget,
      );
      await tapSource(tester, SourceKind.ausbildungde);
      expect(enabled(tester).contains(SourceKind.ausbildungde), isTrue);
      // Non-vacancy sources stay switchable.
      await tapSource(tester, SourceKind.osm);
      expect(enabled(tester).contains(SourceKind.osm), isFalse);
    });
  });

  testWidgets('transfer screen: phone scans, PC pastes the code', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('settings.sync')));
    await tester.pumpAndSettle();
    expect(find.text('Перенос данных'), findsOneWidget);
    expect(find.byKey(const Key('sync.show')), findsOneWidget);
    expect(find.byKey(const Key('sync.scan')), findsOneWidget);
    expect(find.byKey(const Key('sync.paste')), findsNothing);

    GoRouter.of(tester.element(find.byType(SyncScreen))).pop();
    await tester.pumpAndSettle();
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await tester.tap(find.byKey(const Key('settings.sync')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sync.scan')), findsNothing);
      await tester.tap(find.byKey(const Key('sync.paste')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('sync.pasteField')), 'hello');
      await tester.tap(find.byKey(const Key('sync.connect')));
      await tester.pumpAndSettle();
      expect(find.text('Это не код переноса Jobstellen.'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('about page lists new sources (ru, de)', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Источники данных и как считается рейтинг'));
    await tester.pumpAndSettle();
    for (final t in [
      'IHK Azubi-Stellenmarkt',
      'ausbildung.de',
      'azubi.de',
      'AZUBIYO',
      'Карьерные',
    ]) {
      await tester.scrollUntilVisible(
        find.textContaining(t),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining(t), findsOneWidget);
    }
  });

  testWidgets('about page lists new sources in German', (tester) async {
    await _pump(tester, system: const Locale('de'));
    await tester.tap(find.text('Datenquellen und Bewertung'));
    await tester.pumpAndSettle();
    for (final t in [
      'IHK Azubi-Stellenmarkt',
      'ausbildung.de',
      'Karriereseiten',
    ]) {
      await tester.scrollUntilVisible(
        find.textContaining(t),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining(t), findsOneWidget);
    }
  });
}
