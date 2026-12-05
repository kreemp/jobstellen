import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/professions.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';
import 'package:jobstellen/features/saved/saved_searches.dart';
import 'package:jobstellen/features/search/city_field.dart';
import 'package:jobstellen/features/search/search_screen.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'saved_fakes.dart';

final _index = ProfessionIndex.fromJson(
  jsonDecode(File('assets/data/professions.json').readAsStringSync()) as List,
);

const _hamburg = CityPoint(
  name: 'Hamburg',
  state: 'Hamburg',
  lat: 53.55,
  lon: 10.0,
);
const _koeln = CityPoint(
  name: 'Köln',
  state: 'Nordrhein-Westfalen',
  lat: 50.94,
  lon: 6.96,
);

class FakePhoton implements PhotonClient {
  FakePhoton({this.cities = const [], this.reverseCity, this.fail = false});

  final List<CityPoint> cities;
  final CityPoint? reverseCity;
  final bool fail;
  final List<String> queries = [];
  final List<(double, double)> reversed = [];

  @override
  Future<List<CityPoint>> suggestCities(String q, {String lang = 'de'}) async {
    queries.add(q);
    if (fail) throw const SocketException('offline');
    return cities;
  }

  @override
  Future<CityPoint?> reverse(double lat, double lon) async {
    reversed.add((lat, lon));
    return reverseCity;
  }

  @override
  Future<CityPoint?> geocode(String text) async => null;
}

class FakeLocator implements DeviceLocator {
  FakeLocator(this.result);

  final LocateResult result;
  int calls = 0;

  @override
  Future<LocateResult> locate() async {
    calls++;
    return result;
  }
}

final _searched = <SearchQuery>[];

class FakeSearch extends SearchNotifier {
  @override
  Future<void> search(SearchQuery q) async => _searched.add(q);
}

String _cityPref(CityPoint c) => jsonEncode(c.toJson());

Future<SharedPreferences> pumpSearch(
  WidgetTester tester, {
  Locale locale = const Locale('ru'),
  Map<String, Object> prefs = const {},
  FakePhoton? photon,
  FakeLocator? locator,
  Size size = const Size(420, 1000),
  ThemeData? theme,
  FakeSavedRepo? savedRepo,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: AppRoutes.search,
    routes: [
      GoRoute(
        path: AppRoutes.search,
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: AppRoutes.results,
        builder: (context, state) => const Scaffold(body: Text('RESULTS')),
      ),
    ],
  );
  addTearDown(router.dispose);
  final fakePhoton = photon ?? FakePhoton();
  final repo = savedRepo ?? FakeSavedRepo();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        professionIndexProvider.overrideWith((ref) async => _index),
        photonClientProvider.overrideWith((ref) async => fakePhoton),
        searchControllerProvider.overrideWith(FakeSearch.new),
        savedSearchRepositoryProvider.overrideWith((ref) async => repo),
        savedSearchesProvider.overrideWith(() => SyncSavedSearches(repo)),
        deviceLocatorProvider.overrideWithValue(
          locator ?? FakeLocator(const LocateResult.unavailable()),
        ),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.light(),
        locale: locale,
        supportedLocales: supportedAppLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return sp;
}

final _profession = find.byKey(const Key('search.profession'));
final _city = find.byKey(const Key('search.city'));
final _submit = find.byKey(const Key('search.submit'));
final _gps = find.byKey(const Key('search.gps'));

FilledButton _submitButton(WidgetTester tester) => tester.widget<FilledButton>(
  find.descendant(of: _submit, matching: find.byType(FilledButton)),
);

Future<void> _tapSubmit(WidgetTester tester) async {
  await tester.ensureVisible(_submit);
  await tester.pumpAndSettle();
  await tester.tap(_submit);
  await tester.pumpAndSettle();
}

void main() {
  setUp(_searched.clear);

  testWidgets("typing 'пов' shows Koch suggestion", (tester) async {
    await pumpSearch(tester);
    await tester.enterText(_profession, 'пов');
    await tester.pumpAndSettle();
    expect(find.text('Повар'), findsOneWidget);
    // Secondary line in the other language.
    expect(find.text('Koch/Köchin'), findsOneWidget);
  });

  testWidgets('selecting ru suggestion sets German query value', (
    tester,
  ) async {
    await pumpSearch(
      tester,
      prefs: {
        'settings.recentCities': [_cityPref(_hamburg)],
      },
    );
    await tester.enterText(_profession, 'пов');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Повар'));
    await tester.pumpAndSettle();

    expect(find.text('В запрос уйдёт: Koch/Köchin'), findsOneWidget);
    await _tapSubmit(tester);

    expect(_searched, hasLength(1));
    expect(_searched.single.keyword, 'Koch/Köchin');
    expect(_searched.single.professionId, 'koch');
  });

  testWidgets('free text is sent trimmed, without a profession id', (
    tester,
  ) async {
    final sp = await pumpSearch(
      tester,
      prefs: {
        'settings.recentCities': [_cityPref(_hamburg)],
      },
    );
    await tester.enterText(_profession, '  Gärtnerei Nord ');
    await tester.pumpAndSettle();
    await _tapSubmit(tester);
    expect(_searched.single.keyword, 'Gärtnerei Nord');
    expect(_searched.single.professionId, isNull);
    expect(sp.getStringList('settings.recentQueries'), ['Gärtnerei Nord']);
  });

  testWidgets('search disabled without city', (tester) async {
    await pumpSearch(tester);
    expect(_submitButton(tester).onPressed, isNull);
    expect(find.text('Сначала выберите город'), findsOneWidget);
    // Typing without choosing a suggestion does not pick a city.
    await tester.enterText(_city, 'Hamb');
    await tester.pump();
    expect(_submitButton(tester).onPressed, isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('submit calls controller with radius 25, both, '
      'includeInitiative true', (tester) async {
    final sp = await pumpSearch(
      tester,
      prefs: {
        'settings.recentCities': [_cityPref(_hamburg), _cityPref(_koeln)],
      },
    );
    // The last used city is restored.
    expect(
      find.descendant(of: _city, matching: find.text('Hamburg')),
      findsOneWidget,
    );
    expect(_submitButton(tester).onPressed, isNotNull);
    await _tapSubmit(tester);

    final q = _searched.single;
    expect(q.radiusKm, 25);
    expect(q.types, kAllVacancyTypes);
    expect(q.includeInitiative, isTrue);
    expect(q.keyword, isNull);
    expect(q.professionId, isNull);
    expect(q.city.name, 'Hamburg');
    expect(find.text('RESULTS'), findsOneWidget);
    final saved = sp.getStringList('settings.recentCities')!;
    expect(jsonDecode(saved.first)['name'], 'Hamburg');
  });

  testWidgets('controls change the query: radius, type, initiative, '
      'recent city chip', (tester) async {
    await pumpSearch(
      tester,
      prefs: {
        'settings.recentCities': [_cityPref(_hamburg), _cityPref(_koeln)],
      },
    );
    final chip = find.widgetWithText(ChoiceChip, 'Köln');
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.min, 5);
    expect(slider.max, 100);
    expect(slider.divisions, 19);
    slider.onChanged!(50);
    await tester.pumpAndSettle();
    expect(find.text('50 км'), findsWidgets);

    // All types start selected: deselect Ausbildung and Duales Studium.
    await tester.tap(find.text('Ausbildung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duales Studium'));
    await tester.pumpAndSettle();
    final toggle = find.byType(Switch);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await _tapSubmit(tester);

    final q = _searched.single;
    expect(q.city.name, 'Köln');
    expect(q.radiusKm, 50);
    expect(q.types, {VacancyType.praktikum});
    expect(q.includeInitiative, isFalse);
  });

  testWidgets('city suggestions are debounced 350 ms and need 2 chars', (
    tester,
  ) async {
    final photon = FakePhoton(cities: const [_hamburg]);
    await pumpSearch(tester, photon: photon);

    await tester.enterText(_city, 'H');
    await tester.pump(const Duration(milliseconds: 500));
    expect(photon.queries, isEmpty);

    await tester.enterText(_city, 'Ha');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(_city, 'Ham');
    await tester.pump(const Duration(milliseconds: 300));
    expect(photon.queries, isEmpty);
    await tester.pump(const Duration(milliseconds: 60));
    expect(photon.queries, ['Ham']);
    await tester.pumpAndSettle();

    final option = find
        .descendant(
          of: find.byKey(const Key('search.citySuggestions')),
          // Title; the state line below also reads "Hamburg".
          matching: find.text('Hamburg'),
        )
        .first;
    expect(option, findsOneWidget);
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(_submitButton(tester).onPressed, isNotNull);

    // Editing the text drops the chosen city again.
    await tester.enterText(_city, 'Hamburg-Nord');
    await tester.pump();
    expect(_submitButton(tester).onPressed, isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('photon failure shows an inline message', (tester) async {
    await pumpSearch(tester, photon: FakePhoton(fail: true));
    await tester.enterText(_city, 'Ham');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(
      find.text('Не удалось загрузить подсказки городов.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('GPS denied hides the location button', (tester) async {
    final locator = FakeLocator(const LocateResult.unavailable());
    await pumpSearch(tester, locator: locator);
    expect(_gps, findsOneWidget);
    await tester.ensureVisible(_gps);
    await tester.tap(_gps);
    await tester.pumpAndSettle();
    expect(locator.calls, 1);
    expect(_gps, findsNothing);
    expect(_submitButton(tester).onPressed, isNull);
  });

  testWidgets('GPS fix is reverse-geocoded into the city', (tester) async {
    final photon = FakePhoton(
      reverseCity: const CityPoint(
        name: 'Hamburg',
        plz: '20095',
        lat: 53.5499,
        lon: 9.9998,
      ),
    );
    final locator = FakeLocator(const LocateResult.ok(53.551, 10.002));
    await pumpSearch(tester, photon: photon, locator: locator);
    await tester.ensureVisible(_gps);
    await tester.tap(_gps);
    await tester.pumpAndSettle();

    expect(photon.reversed, [(53.551, 10.002)]);
    expect(
      find.descendant(of: _city, matching: find.text('20095 Hamburg')),
      findsOneWidget,
    );
    await _tapSubmit(tester);
    expect(_searched.single.city.name, 'Hamburg');
    expect(_searched.single.city.lat, 53.551);
  });

  testWidgets('de locale labels', (tester) async {
    await pumpSearch(tester, locale: const Locale('de'));
    expect(find.text('Wunschberuf oder Stelle'), findsOneWidget);
    expect(find.text('Ort oder PLZ'), findsOneWidget);
    expect(find.text('Umkreis'), findsOneWidget);
    expect(find.text('Mehrfachauswahl möglich.'), findsOneWidget);
    expect(find.text('Firmen ohne Stellenangebote'), findsOneWidget);
    expect(find.text('Suchen'), findsOneWidget);
    expect(find.text('Mein Standort'), findsOneWidget);

    await tester.enterText(_profession, 'koc');
    await tester.pumpAndSettle();
    // German label first, Russian secondary.
    expect(find.text('Koch/Köchin'), findsOneWidget);
    expect(find.text('Повар'), findsOneWidget);
  });

  testWidgets('fits a 360 px wide phone without overflow', (tester) async {
    await pumpSearch(
      tester,
      size: const Size(360, 740),
      prefs: {
        'settings.recentCities': [_cityPref(_hamburg), _cityPref(_koeln)],
      },
    );
    expect(tester.takeException(), isNull);
    await tester.enterText(_profession, 'пов');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('filters', () {
    final next = DateTime.now().year + 1;
    final filters = find.byKey(const Key('search.filters'));

    Future<void> open(WidgetTester tester) async {
      await tester.ensureVisible(filters);
      await tester.tap(filters);
      await tester.pumpAndSettle();
    }

    Future<void> choose(WidgetTester tester, String key) async {
      final chip = find.byKey(Key(key));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    testWidgets('collapsed by default; chosen filters go into the query and '
        'are remembered', (tester) async {
      final sp = await pumpSearch(
        tester,
        prefs: {
          'settings.recentCities': [_cityPref(_hamburg)],
        },
      );
      expect(find.text('Фильтры'), findsOneWidget);
      expect(find.text('Начало обучения'), findsNothing);

      await open(tester);
      expect(find.text('Начало обучения'), findsOneWidget);
      expect(find.text('Мой аттестат'), findsOneWidget);
      expect(find.text('Любое'), findsOneWidget);
      expect(find.text('Не важно'), findsOneWidget);
      for (var y = next - 1; y <= next + 1; y++) {
        expect(find.byKey(Key('search.filterYear.$y')), findsOneWidget);
      }
      expect(find.text('Hauptschulabschluss'), findsOneWidget);
      expect(find.text('Realschulabschluss (Mittlere Reife)'), findsOneWidget);
      expect(find.text('Abitur (Fachhochschulreife)'), findsOneWidget);
      expect(
        find.text('Вакансии без этих данных не скрываются'),
        findsOneWidget,
      );

      await choose(tester, 'search.filterYear.$next');
      await choose(tester, 'search.filterSchool.realschule');
      // The header summarises the choice.
      expect(find.text('$next · Realschule'), findsOneWidget);
      expect(sp.getInt('filters.startYear'), next);
      expect(sp.getString('filters.mySchool'), 'realschule');

      await _tapSubmit(tester);
      expect(_searched.single.startYear, next);
      expect(_searched.single.mySchool, SchoolLevel.realschule);
    });

    testWidgets('"any" clears a filter', (tester) async {
      final sp = await pumpSearch(
        tester,
        prefs: {
          'settings.recentCities': [_cityPref(_hamburg)],
          'filters.startYear': next,
          'filters.mySchool': 'abitur',
        },
      );
      expect(find.text('$next · Abitur'), findsOneWidget);
      await open(tester);
      await choose(tester, 'search.filterYear.any');
      await choose(tester, 'search.filterSchool.any');
      expect(sp.containsKey('filters.startYear'), isFalse);
      expect(sp.containsKey('filters.mySchool'), isFalse);
      await _tapSubmit(tester);
      expect(_searched.single.startYear, isNull);
      expect(_searched.single.mySchool, isNull);
    });

    testWidgets('remembered filters are used; a past year is dropped', (
      tester,
    ) async {
      await pumpSearch(
        tester,
        prefs: {
          'settings.recentCities': [_cityPref(_hamburg)],
          'filters.startYear': next - 3,
          'filters.mySchool': 'hauptschule',
        },
      );
      await _tapSubmit(tester);
      expect(_searched.single.startYear, isNull);
      expect(_searched.single.mySchool, SchoolLevel.hauptschule);
    });

    testWidgets('de labels', (tester) async {
      await pumpSearch(tester, locale: const Locale('de'));
      await open(tester);
      expect(find.text('Filter'), findsOneWidget);
      expect(find.text('Ausbildungsbeginn'), findsOneWidget);
      expect(find.text('Beliebig'), findsOneWidget);
      expect(find.text('Mein Schulabschluss'), findsOneWidget);
      expect(find.text('Egal'), findsOneWidget);
      expect(
        find.text('Stellen ohne diese Angabe bleiben sichtbar'),
        findsOneWidget,
      );
    });

    testWidgets('open filters fit a 360 px phone', (tester) async {
      await pumpSearch(tester, size: const Size(360, 740));
      await open(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('saved searches', () {
    const bremen = CityPoint(
      name: 'Bremen',
      plz: '28195',
      lat: 53.08,
      lon: 8.8,
    );
    final koch = SavedSearch(
      id: 's-koch',
      query: const SearchQuery(
        keyword: 'Koch/Köchin',
        professionId: 'koch',
        city: bremen,
        radiusKm: 50,
        types: {VacancyType.ausbildung},
        includeInitiative: false,
        startYear: 2027,
        mySchool: SchoolLevel.realschule,
      ),
      createdAt: DateTime(2026, 12, 2),
      lastRunAt: DateTime(2026, 12, 2, 18),
    );
    final any = SavedSearch(
      id: 's-any',
      query: const SearchQuery(
        city: _koeln,
        radiusKm: 25,
        types: kAllVacancyTypes,
        includeInitiative: true,
      ),
      createdAt: DateTime(2026, 12, 1),
    );
    final list = find.byKey(const Key('saved.list'));

    testWidgets('no list without saved searches', (tester) async {
      await pumpSearch(tester);
      expect(list, findsNothing);
      expect(find.text('Сохранённые поиски'), findsNothing);
    });

    testWidgets('lists summary and last run', (tester) async {
      await pumpSearch(tester, savedRepo: FakeSavedRepo([koch, any]));
      await tester.ensureVisible(list);
      expect(find.text('Сохранённые поиски'), findsOneWidget);
      expect(
        find.text(
          'Koch/Köchin · 28195 Bremen · 50 км · Ausbildung · 2027 · Realschule',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Последний запуск: '
          '${DateFormat.yMMMd('ru').format(DateTime(2026, 12, 2))}',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Все профессии · Köln · 25 км · Все типы'),
        findsOneWidget,
      );
      expect(find.text('Ещё не запускался'), findsOneWidget);
    });

    testWidgets('tap fills the form and runs the saved query', (tester) async {
      final sp = await pumpSearch(
        tester,
        savedRepo: FakeSavedRepo([koch]),
        prefs: {
          'settings.recentCities': [_cityPref(_hamburg)],
        },
      );
      final tile = find.byKey(const Key('saved.tile.s-koch'));
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      final q = _searched.single;
      expect(q.keyword, 'Koch/Köchin');
      expect(q.professionId, 'koch');
      expect(q.city.name, 'Bremen');
      expect(q.radiusKm, 50);
      expect(q.types, {VacancyType.ausbildung});
      expect(q.includeInitiative, isFalse);
      expect(q.startYear, 2027);
      expect(q.mySchool, SchoolLevel.realschule);
      expect(find.text('RESULTS'), findsOneWidget);
      expect(sp.getInt('filters.startYear'), 2027);

      // Back on the form: it shows the saved search.
      final router = GoRouter.of(tester.element(find.text('RESULTS')));
      router.pop();
      await tester.pumpAndSettle();
      // The dictionary profession is restored (label in the UI language),
      // so re-running keeps the same search and offers profession info.
      expect(
        find.descendant(of: _profession, matching: find.text('Повар')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('search.professionInfo')), findsOneWidget);
      expect(
        find.descendant(of: _city, matching: find.text('28195 Bremen')),
        findsOneWidget,
      );
      expect(find.text('50 км'), findsWidgets);
    });

    testWidgets('✕ and swipe remove a saved search', (tester) async {
      final repo = FakeSavedRepo([koch, any]);
      await pumpSearch(tester, savedRepo: repo);
      final remove = find.byKey(const Key('saved.remove.s-koch'));
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(repo.items.map((s) => s.id), ['s-any']);
      expect(find.byKey(const Key('saved.tile.s-koch')), findsNothing);

      final tile = find.byKey(const Key('saved.tile.s-any'));
      await tester.ensureVisible(tile);
      await tester.drag(tile, const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(repo.items, isEmpty);
      expect(list, findsNothing);
    });
  });
}
