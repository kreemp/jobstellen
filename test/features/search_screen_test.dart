import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/professions.dart';
import 'package:jobstellen/features/search/city_field.dart';
import 'package:jobstellen/features/search/search_screen.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        professionIndexProvider.overrideWith((ref) async => _index),
        photonClientProvider.overrideWith((ref) async => fakePhoton),
        searchControllerProvider.overrideWith(FakeSearch.new),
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
    expect(q.types, TypeFilter.both);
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

    await tester.tap(find.text('Praktikum'));
    await tester.pumpAndSettle();
    final toggle = find.byType(Switch);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await _tapSubmit(tester);

    final q = _searched.single;
    expect(q.city.name, 'Köln');
    expect(q.radiusKm, 50);
    expect(q.types, TypeFilter.praktikum);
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
    expect(find.text('Beides'), findsOneWidget);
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
}
