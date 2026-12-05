import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/app.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/insights.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/professions.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  required Size size,
  Locale system = const Locale('ru'),
  Map<String, Object> prefs = const {},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _tester = tester;
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        systemLocaleProvider.overrideWithValue(system),
        // The search screen reads these; keep the shell tests off the
        // SQLite cache and the network.
        professionIndexProvider.overrideWith(
          (ref) async => ProfessionIndex.fromJson(const []),
        ),
        searchControllerProvider.overrideWith(_IdleSearch.new),
        favoritesProvider.overrideWith(_NoFavorites.new),
      ],
      child: const JobstellenApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// An empty favorites list without the SQLite database.
class _NoFavorites extends FavoritesNotifier {
  @override
  Future<List<Favorite>> build() async => const [];
}

/// Records nothing and never touches the network.
class _IdleSearch extends SearchNotifier {
  @override
  Future<void> search(SearchQuery q) async {}
}

Map<String, dynamic> readArb(String name) =>
    jsonDecode(File('lib/l10n/$name').readAsStringSync())
        as Map<String, dynamic>;

/// Every insight key produced by lib/domain/insights.dart.
const allInsightKeys = [
  'uebernahme', 'tarif', 'bonus_pay', 'vacation', 'ticket', 'training', //
  'canteen', 'homeoffice', 'device', 'pension', 'fitness', 'mentor',
  'pay_given', 'shifts', 'no_pay', 'temp_agency', 'private_agency', 'far',
  'no_contact', 'stale',
];

const _search = 'Поиск';
const _favorites = 'Избранное';
const _settings = 'Настройки';
const _tabTitles = [_search, _favorites, _settings];

Finder appBarTitle(String text) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(text));

Future<void> tapTab(
  WidgetTester tester,
  Type nav,
  String label, {
  bool settle = true,
}) async {
  await tester.tap(
    find.descendant(of: find.byType(nav), matching: find.text(label)),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

/// Product of all FadeTransition opacities above the screen's title.
double branchOpacity(WidgetTester tester, String title) {
  var o = 1.0;
  for (final f in tester.widgetList<FadeTransition>(
    find.ancestor(
      of: appBarTitle(title),
      matching: find.byType(FadeTransition),
    ),
  )) {
    o *= f.opacity.value;
  }
  return o;
}

/// [title]'s screen is on top, fully opaque and tappable; the other tabs'
/// screens are offstage.
void expectOnlyVisible(String title) {
  expect(appBarTitle(title).hitTestable(), findsOneWidget, reason: title);
  for (final other in _tabTitles.where((t) => t != title)) {
    expect(appBarTitle(other), findsNothing, reason: '$other still shown');
  }
  final tester = _tester!;
  expect(branchOpacity(tester, title), 1.0);
}

WidgetTester? _tester;

/// Every `{placeholder}` used in an ARB message (top-level ICU arguments).
Set<String> placeholdersOf(String message) =>
    RegExp(r'\{([A-Za-z_]\w*)\s*[,}]')
        .allMatches(message)
        .map((m) => m.group(1)!)
        .toSet();

void main() {
  group('shell', () {
    testWidgets('shell shows NavigationRail at 1000px and NavigationBar at '
        '400px', (tester) async {
      await pumpApp(tester, size: const Size(1000, 800));
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      await pumpApp(tester, size: const Size(400, 800));
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    });

    testWidgets('tabs switch the visible screen in every direction', (
      tester,
    ) async {
      await pumpApp(tester, size: const Size(400, 800));
      expectOnlyVisible(_search);
      for (final next in [
        _settings, _search, _favorites, _settings, _favorites, _search, //
      ]) {
        await tapTab(tester, NavigationBar, next);
        expectOnlyVisible(next);
      }
      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.selectedIndex, 0);
    });

    testWidgets('rail switches the visible screen', (tester) async {
      await pumpApp(tester, size: const Size(1000, 800));
      await tapTab(tester, NavigationRail, _favorites);
      expectOnlyVisible(_favorites);
      await tapTab(tester, NavigationRail, _search);
      expectOnlyVisible(_search);
    });

    testWidgets('tab change cross-fades: outgoing stays until fade ends', (
      tester,
    ) async {
      await pumpApp(tester, size: const Size(400, 800));
      await tapTab(tester, NavigationBar, _settings, settle: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(appBarTitle(_search), findsOneWidget);
      final mid = branchOpacity(tester, _settings);
      expect(mid, greaterThan(0));
      expect(mid, lessThan(1));
      // 250 ms fade: still running at 160 ms.
      await tester.pump(const Duration(milliseconds: 60));
      expect(appBarTitle(_search), findsOneWidget);
      await tester.pumpAndSettle();
      expectOnlyVisible(_settings);
    });

    testWidgets('reduced motion: tab fade finishes within 150 ms', (
      tester,
    ) async {
      await pumpApp(
        tester,
        size: const Size(400, 800),
        prefs: {'settings.reduceMotion': true},
      );
      await tapTab(tester, NavigationBar, _settings, settle: false);
      await tester.pump(const Duration(milliseconds: 151));
      await tester.pump();
      expectOnlyVisible(_settings);
    });

    for (final reduced in [false, true]) {
      testWidgets(
        'pushed page: ${reduced ? 'fade only, <= 150 ms' : 'fade '
                  'and slide'}',
        (tester) async {
          await pumpApp(
            tester,
            size: const Size(400, 800),
            prefs: {
              'settings.reduceMotion': reduced,
              // A last used city enables the search button.
              'settings.recentCities': [
                jsonEncode(
                  const CityPoint(
                    name: 'Hamburg',
                    lat: 53.55,
                    lon: 10,
                  ).toJson(),
                ),
              ],
            },
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Найти'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          final title = appBarTitle('Результаты');
          expect(title, findsOneWidget);
          final route = ModalRoute.of(tester.element(title))!;
          // Only transitions that are running right now (the shell's own
          // root page has finished transitions above every screen).
          bool running(Animation<Object?> a) => a.isAnimating;
          final slides = tester
              .widgetList<SlideTransition>(
                find.ancestor(
                  of: title,
                  matching: find.byType(SlideTransition),
                ),
              )
              .where((t) => running(t.position));
          final scales = tester
              .widgetList<ScaleTransition>(
                find.ancestor(
                  of: title,
                  matching: find.byType(ScaleTransition),
                ),
              )
              .where((t) => running(t.scale));
          if (reduced) {
            expect(
              route.transitionDuration,
              lessThanOrEqualTo(const Duration(milliseconds: 150)),
            );
            expect(slides, isEmpty);
            expect(scales, isEmpty);
          } else {
            expect(route.transitionDuration, const Duration(milliseconds: 320));
            expect(slides, isNotEmpty);
          }
          await tester.pumpAndSettle();
          expect(title.hitTestable(), findsOneWidget);
        },
      );
    }

    testWidgets('English UI when system locale is English', (tester) async {
      await pumpApp(
        tester,
        size: const Size(1000, 800),
        system: const Locale('en'),
      );
      expect(find.text('Search'), findsWidgets);
      expect(find.text('Settings'), findsWidgets);
    });

    testWidgets('Ukrainian UI when system locale is Ukrainian', (tester) async {
      await pumpApp(
        tester,
        size: const Size(1000, 800),
        system: const Locale('uk', 'UA'),
      );
      expect(find.text('Пошук'), findsWidgets);
      expect(find.text('Налаштування'), findsWidgets);
    });

    testWidgets('German UI when the system language is not supported', (
      tester,
    ) async {
      await pumpApp(
        tester,
        size: const Size(1000, 800),
        system: const Locale('fr'),
      );
      expect(find.text('Suche'), findsWidgets);
      expect(find.text('Favoriten'), findsWidgets);
      expect(find.text('Einstellungen'), findsWidgets);
    });

    testWidgets('reduceMotion setting disables motion app-wide', (
      tester,
    ) async {
      await pumpApp(
        tester,
        size: const Size(400, 800),
        prefs: {'settings.reduceMotion': true},
      );
      final ctx = tester.element(find.byType(NavigationBar));
      expect(motionEnabled(ctx), isFalse);
      expect(motion(ctx, const Duration(milliseconds: 300)), Duration.zero);
    });
  });

  group('l10n', () {
    for (final lang in ['de', 'en', 'uk']) {
      test('app_ru.arb and app_$lang.arb have the same keys', () {
        final ru = readArb('app_ru.arb').keys.where((k) => !k.startsWith('@'));
        final other = readArb('app_$lang.arb').keys
            .where((k) => !k.startsWith('@'));
        expect(
          other.toSet().containsAll(ru),
          isTrue,
          reason: 'missing in $lang: ${ru.toSet().difference(other.toSet())}',
        );
        expect(
          ru.toSet().containsAll(other),
          isTrue,
          reason: 'missing in ru: ${other.toSet().difference(ru.toSet())}',
        );
      });
    }

    test('ARB placeholders match between ru and de, en, uk', () {
      final ru = readArb('app_ru.arb');
      final others = {
        for (final lang in ['de', 'en', 'uk']) lang: readArb('app_$lang.arb'),
      };
      for (final key in ru.keys.where((k) => !k.startsWith('@'))) {
        final used = placeholdersOf(ru[key] as String);
        for (final MapEntry(key: lang, value: arb) in others.entries) {
          expect(
            placeholdersOf(arb[key] as String),
            used,
            reason: 'placeholders of $key in $lang',
          );
        }
        final declared =
            ((ru['@$key'] as Map<String, dynamic>?)?['placeholders']
                    as Map<String, dynamic>?)
                ?.keys
                .toSet() ??
            <String>{};
        expect(used, declared, reason: 'declared placeholders of $key');
      }
    });

    test('labels exist for every insight key and score component', () async {
      final ru = await AppLocalizations.delegate.load(const Locale('ru'));
      final de = await AppLocalizations.delegate.load(const Locale('de'));
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final uk = await AppLocalizations.delegate.load(const Locale('uk'));
      final ruleKeys = insightRules.map((r) => r.key).toSet();
      expect(allInsightKeys.toSet().containsAll(ruleKeys), isTrue);
      for (final l in [ru, de, en, uk]) {
        for (final k in allInsightKeys) {
          expect(insightLabel(l, k), isNot(k), reason: 'insight $k');
        }
        for (final c in ScoreComponent.values) {
          expect(scoreComponentLabel(l, c), isNotEmpty);
        }
      }
      expect(insightLabel(ru, 'uebernahme'), contains('Übernahme'));
    });

    test(
      'osmCategoryLabel: known keys localized, unknown give raw value',
      () async {
        final ru = await AppLocalizations.delegate.load(const Locale('ru'));
        final de = await AppLocalizations.delegate.load(const Locale('de'));
        expect(osmCategoryLabel(de, 'craft:bakery'), 'Bäckerei');
        expect(osmCategoryLabel(ru, 'shop:hairdresser'), 'Парикмахерская');
        expect(osmCategoryLabel(de, 'craft:clockmaker'), 'clockmaker');
        expect(osmCategoryLabel(de, 'weird'), 'weird');
        expect(knownOsmCategoryKeys.length, greaterThanOrEqualTo(40));
        for (final k in knownOsmCategoryKeys) {
          expect(osmCategoryLabel(ru, k), isNot(k.split(':').last));
        }
      },
    );
  });
}
