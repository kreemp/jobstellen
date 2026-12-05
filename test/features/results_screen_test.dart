import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/search_service.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/results/company_card.dart';
import 'package:jobstellen/features/results/results_map.dart';
import 'package:jobstellen/features/results/results_screen.dart';
import 'package:jobstellen/features/results/skeleton.dart';
import 'package:jobstellen/features/results/star_rating.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';
import 'package:jobstellen/features/saved/saved_searches.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'saved_fakes.dart';

const _hamburg = CityPoint(name: 'Hamburg', lat: 53.55, lon: 10.0);

const _query = SearchQuery(
  keyword: 'Koch',
  city: _hamburg,
  radiusKm: 25,
  types: kAllVacancyTypes,
  includeInitiative: true,
);

Vacancy _vacancy(String company, int i, VacancyType type) => Vacancy(
  refId: '$company-$i',
  source: SourceKind.ba,
  type: type,
  title: 'Koch $i',
  companyName: company,
  url: 'https://example.org/$company/$i',
);

Company _company(
  String id,
  String name, {
  int ausbildung = 0,
  int praktikum = 0,
  double? distanceKm,
  int score = 70,
  List<Insight> insights = const [],
  String? categoryKey,
}) => Company(
  id: id,
  name: name,
  distanceKm: distanceKm,
  categoryKey: categoryKey,
  vacancies: [
    for (var i = 0; i < ausbildung; i++)
      _vacancy(name, i, VacancyType.ausbildung),
    for (var i = 0; i < praktikum; i++)
      _vacancy(name, 100 + i, VacancyType.praktikum),
  ],
  score: ScoreResult(
    total: score,
    parts: const {},
    applicable: const {},
    refined: false,
  ),
  insights: insights,
);

final _otto = _company(
  'ba:otto',
  'Otto Group',
  ausbildung: 3,
  praktikum: 2,
  distanceKm: 2.14,
  score: 90,
  insights: const [
    Insight(key: 'uebernahme', positive: true, count: 2, total: 5),
    Insight(key: 'tarif', positive: true, count: 1, total: 5),
    Insight(key: 'ticket', positive: true, count: 1, total: 5),
    Insight(key: 'shifts', positive: false, count: 1, total: 5),
  ],
);
final _hotel = _company(
  'ba:hotel',
  'Hotel Atlantic',
  ausbildung: 1,
  distanceKm: 0.8,
  score: 60,
  insights: const [
    Insight(key: 'shifts', positive: false, count: 1, total: 1),
    Insight(key: 'tarif', positive: true, count: 1, total: 1),
  ],
);
final _bakery = _company(
  'osm:node/1',
  'Bäckerei Schmidt',
  distanceKm: 1.2,
  score: 30,
  categoryKey: 'craft:bakery',
);
final _cafe = _company(
  'osm:node/2',
  'Café Paris',
  distanceKm: 3.3,
  score: 20,
  categoryKey: 'amenity:cafe',
);

SearchOutcome _outcome({
  List<Company>? withVacancies,
  List<Company>? initiative,
  Map<SourceKind, SourceStatus>? status,
  bool canLoadMore = false,
  bool initiativeUnmatched = false,
  bool initiativePending = false,
}) => SearchOutcome(
  withVacancies: withVacancies ?? [_otto, _hotel],
  initiative: initiative ?? [_bakery, _cafe],
  status:
      status ??
      const {
        SourceKind.ba: SourceStatus.ok,
        SourceKind.arbeitnow: SourceStatus.ok,
        SourceKind.osm: SourceStatus.ok,
      },
  canLoadMore: canLoadMore,
  totalBa: 4,
  initiativeUnmatched: initiativeUnmatched,
  initiativePending: initiativePending,
);

/// Search controller whose initial state comes from [initial]; records
/// the calls the screen makes.
class FakeResults extends SearchNotifier {
  FakeResults(this.initial, {this.loadMoreError});

  final FutureOr<SearchOutcome?> Function() initial;
  final Object? loadMoreError;
  final searched = <SearchQuery>[];
  int loadMoreCalls = 0;

  @override
  FutureOr<SearchOutcome?> build() => initial();

  @override
  Future<void> search(SearchQuery q) async => searched.add(q);

  /// Replaces the results, as a late initiative does.
  void emit(SearchOutcome o) => state = AsyncData(o);

  @override
  Future<void> loadMore() async {
    loadMoreCalls++;
    final error = loadMoreError;
    if (error != null) throw error;
  }
}

class FixedQuery extends LastQueryNotifier {
  FixedQuery(this.query);

  final SearchQuery? query;

  @override
  SearchQuery? build() => query;
}

Future<FakeResults> pumpResults(
  WidgetTester tester,
  FutureOr<SearchOutcome?> Function() initial, {
  SearchQuery? query = _query,
  bool disableAnimations = false,
  Object? loadMoreError,
  Size size = const Size(420, 1400),
  bool settle = true,
  FakeSavedRepo? savedRepo,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = FakeResults(initial, loadMoreError: loadMoreError);
  final repo = savedRepo ?? FakeSavedRepo();
  final router = GoRouter(
    initialLocation: AppRoutes.results,
    routes: [
      GoRoute(
        path: AppRoutes.search,
        builder: (context, state) => const Scaffold(body: Text('SEARCH')),
      ),
      GoRoute(
        path: AppRoutes.results,
        builder: (context, state) => const ResultsScreen(),
      ),
      GoRoute(
        path: '/company/:id',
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
        searchControllerProvider.overrideWith(() => fake),
        mapTileLayerProvider.overrideWithValue(() => const SizedBox.shrink()),
        lastQueryProvider.overrideWith(() => FixedQuery(query)),
        savedSearchRepositoryProvider.overrideWith((ref) async => repo),
        savedSearchesProvider.overrideWith(() => SyncSavedSearches(repo)),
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: disableAnimations),
          child: child!,
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return fake;
}

double _top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

/// Fill of the first card's stars as currently drawn.
double _starRowValue(WidgetTester tester) =>
    tester.widget<StarRow>(find.byType(StarRow).first).value;

final _initiativeHeader = find.byKey(const Key('results.initiativeHeader'));
final _initiativePending = find.byKey(const Key('results.initiativePending'));

SearchOutcome _pending({List<Company>? withVacancies}) => _outcome(
  withVacancies: withVacancies,
  initiative: const [],
  initiativePending: true,
  status: const {
    SourceKind.ba: SourceStatus.ok,
    SourceKind.arbeitnow: SourceStatus.ok,
    SourceKind.osm: SourceStatus.pending,
  },
);

void main() {
  testWidgets('renders vacancies before initiative header', (tester) async {
    await pumpResults(tester, () => _outcome());

    expect(find.text('Инициативная заявка (2)'), findsOneWidget);
    final otto = _top(tester, find.text('Otto Group'));
    final hotel = _top(tester, find.text('Hotel Atlantic'));
    final header = _top(tester, _initiativeHeader);
    final bakery = _top(tester, find.text('Bäckerei Schmidt'));
    expect(otto, lessThan(hotel));
    expect(hotel, lessThan(header));
    expect(header, lessThan(bakery));
    // Initiative cards show the badge and the category, not vacancy counts.
    expect(find.text('Пекарня'), findsOneWidget);
    expect(find.text('Кафе'), findsOneWidget);
    expect(find.text('Инициативная заявка'), findsNWidgets(2));
  });

  testWidgets('initiative collapsed when initiativeUnmatched', (tester) async {
    await pumpResults(tester, () => _outcome(initiativeUnmatched: true));

    expect(find.text('Инициативная заявка (2)'), findsOneWidget);
    expect(
      find.text('Не подобрано по профессии, показаны все компании рядом'),
      findsOneWidget,
    );
    expect(find.text('Bäckerei Schmidt'), findsNothing);
    expect(find.text('Otto Group'), findsOneWidget);

    await tester.tap(_initiativeHeader);
    await tester.pumpAndSettle();
    expect(find.text('Bäckerei Schmidt'), findsOneWidget);
    expect(find.text('Café Paris'), findsOneWidget);

    await tester.tap(_initiativeHeader);
    await tester.pumpAndSettle();
    expect(find.text('Bäckerei Schmidt'), findsNothing);
  });

  group('pending initiative', () {
    testWidgets('progress header, then the normal header', (tester) async {
      final fake = await pumpResults(tester, () => _pending(), settle: false);
      await tester.pump(const Duration(seconds: 1));

      expect(_initiativePending, findsOneWidget);
      expect(find.text('Ищем компании поблизости…'), findsOneWidget);
      expect(
        find.descendant(
          of: _initiativePending,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(_initiativeHeader, findsNothing);
      expect(find.text('Otto Group'), findsOneWidget);
      expect(
        _top(tester, find.text('Hotel Atlantic')),
        lessThan(_top(tester, _initiativePending)),
      );

      fake.emit(_outcome());
      await tester.pumpAndSettle();

      expect(_initiativePending, findsNothing);
      expect(find.text('Ищем компании поблизости…'), findsNothing);
      expect(find.text('Инициативная заявка (2)'), findsOneWidget);
      expect(find.text('Bäckerei Schmidt'), findsOneWidget);
    });

    testWidgets('no vacancies yet: list with the pending header, not the '
        'empty state', (tester) async {
      await pumpResults(
        tester,
        () => _pending(withVacancies: const []),
        settle: false,
      );
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Ищем компании поблизости…'), findsOneWidget);
      expect(find.text('Ничего не найдено'), findsNothing);
    });

    testWidgets('a late failure shows the OSM banner', (tester) async {
      final fake = await pumpResults(tester, () => _pending(), settle: false);
      await tester.pump(const Duration(seconds: 1));

      fake.emit(_pending().initiativeFailed());
      await tester.pumpAndSettle();

      expect(_initiativePending, findsNothing);
      expect(
        find.text('Компании без вакансий временно недоступны.'),
        findsOneWidget,
      );
    });

    testWidgets('static when motion is reduced', (tester) async {
      await pumpResults(
        tester,
        () => _pending(),
        disableAnimations: true,
        settle: false,
      );
      await tester.pump();

      expect(find.text('Ищем компании поблизости…'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('shows source failed banner', (tester) async {
    await pumpResults(
      tester,
      () => _outcome(
        status: const {
          SourceKind.ba: SourceStatus.ok,
          SourceKind.arbeitnow: SourceStatus.failed,
          SourceKind.osm: SourceStatus.skipped,
        },
      ),
    );
    expect(find.text('Вакансии Arbeitnow сейчас недоступны.'), findsOneWidget);
    expect(
      find.text('Вакансии Bundesagentur für Arbeit сейчас недоступны.'),
      findsNothing,
    );
    expect(
      find.text('Компании без вакансий временно недоступны.'),
      findsNothing,
    );
  });

  testWidgets('banner for failed IHK', (tester) async {
    await pumpResults(
      tester,
      () => _outcome(
        status: const {
          SourceKind.ba: SourceStatus.ok,
          SourceKind.ihk: SourceStatus.failed,
          SourceKind.ausbildungde: SourceStatus.skipped,
        },
      ),
    );
    expect(
      find.text('Вакансии IHK Azubi-Stellenmarkt сейчас недоступны.'),
      findsOneWidget,
    );
    expect(
      find.text('Вакансии ausbildung.de сейчас недоступны.'),
      findsNothing,
    );
  });

  testWidgets('empty state text', (tester) async {
    await pumpResults(
      tester,
      () => _outcome(withVacancies: const [], initiative: const []),
    );
    expect(find.text('Ничего не найдено'), findsOneWidget);
    expect(
      find.text('Увеличьте радиус или уберите профессию из запроса.'),
      findsOneWidget,
    );
    expect(find.byType(CompanyCard), findsNothing);
  });

  testWidgets('retry button on SearchFailed', (tester) async {
    final fake = await pumpResults(tester, () => throw const SearchFailed());
    expect(find.text('Поиск не удался'), findsOneWidget);
    final retry = find.widgetWithText(FilledButton, 'Повторить');
    expect(retry, findsOneWidget);

    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(fake.searched, [same(_query)]);
  });

  testWidgets('no animations when disableAnimations', (tester) async {
    await pumpResults(
      tester,
      () => _outcome(),
      disableAnimations: true,
      settle: false,
    );
    // The very first frame is final: nothing left to settle.
    expect(tester.hasRunningAnimations, isFalse);
    expect(await tester.pumpAndSettle(), 1);
    final stars = tester.widget<StarRating>(find.byType(StarRating).first);
    expect(stars.stars, 4.5);
    expect(_starRowValue(tester), 4.5);
    for (final o in tester.widgetList<Opacity>(
      find.ancestor(
        of: find.byType(CompanyCard),
        matching: find.byType(Opacity),
      ),
    )) {
      expect(o.opacity, 1);
    }
  });

  testWidgets('cards cascade in when motion is enabled', (tester) async {
    await pumpResults(tester, () => _outcome(), settle: false);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isTrue);
    // Stars of the first card are still filling.
    expect(_starRowValue(tester), lessThan(4.5));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    expect(_starRowValue(tester), 4.5);
  });

  testWidgets('loading shows skeletons; static when motion is reduced', (
    tester,
  ) async {
    final never = Completer<SearchOutcome?>();
    await pumpResults(
      tester,
      () => never.future,
      disableAnimations: true,
      settle: false,
    );
    await tester.pump();
    expect(find.byType(SkeletonCard), findsWidgets);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('header summarises the query; card shows counts, distance '
      'and at most 3 insight chips, positives first', (tester) async {
    await pumpResults(tester, () => _outcome());
    expect(find.text('Koch · Hamburg · 25 км · Все типы'), findsOneWidget);
    expect(find.text('4 компании'), findsOneWidget);

    final otto = find.ancestor(
      of: find.text('Otto Group'),
      matching: find.byType(CompanyCard),
    );
    Finder inOtto(String text) =>
        find.descendant(of: otto, matching: find.text(text));
    expect(inOtto('3 Ausbildung · 2 Praktikum'), findsOneWidget);
    expect(inOtto('2,1 км'), findsOneWidget);
    expect(inOtto('4,5'), findsOneWidget);
    expect(inOtto('Übernahme после обучения'), findsOneWidget);
    expect(inOtto('Оплата по Tarif'), findsOneWidget);
    expect(inOtto('Jobticket или Deutschlandticket'), findsOneWidget);
    expect(inOtto('Смены, выходные или ночи'), findsNothing);

    // Hotel: the positive chip comes before the negative one.
    final tarif = find.descendant(
      of: find.ancestor(
        of: find.text('Hotel Atlantic'),
        matching: find.byType(CompanyCard),
      ),
      matching: find.text('Оплата по Tarif'),
    );
    final shifts = find.text('Смены, выходные или ночи');
    final a = tester.getTopLeft(tarif), b = tester.getTopLeft(shifts);
    // Reading order: same line and further left, or on an earlier line.
    expect(a.dy < b.dy || (a.dy == b.dy && a.dx < b.dx), isTrue);
  });

  testWidgets('sort menu re-sorts through the controller', (tester) async {
    final fake = await pumpResults(tester, () => _outcome());
    await tester.tap(find.byKey(const Key('results.sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('По расстоянию').last);
    await tester.pumpAndSettle();
    expect(fake.state.value!.sort, SortMode.distance);
    // Hotel (0.8 km) now comes before Otto (2.1 km).
    expect(
      _top(tester, find.text('Hotel Atlantic')),
      lessThan(_top(tester, find.text('Otto Group'))),
    );
  });

  testWidgets('load more failure shows a snackbar and keeps results', (
    tester,
  ) async {
    final fake = await pumpResults(
      tester,
      () => _outcome(canLoadMore: true),
      loadMoreError: Exception('offline'),
    );
    final button = find.text('Загрузить ещё');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(fake.loadMoreCalls, 1);
    expect(
      find.text('Не удалось загрузить ещё. Попробуйте снова.'),
      findsOneWidget,
    );
    expect(find.text('Otto Group'), findsOneWidget);
  });

  testWidgets('no load more button without more pages', (tester) async {
    await pumpResults(tester, () => _outcome());
    expect(find.text('Загрузить ещё'), findsNothing);
  });

  testWidgets('tapping a card opens the company page', (tester) async {
    await pumpResults(tester, () => _outcome());
    await tester.tap(find.text('Hotel Atlantic'));
    await tester.pumpAndSettle();
    expect(find.text('COMPANY ba:hotel'), findsOneWidget);
  });

  testWidgets('map not built in list mode', (tester) async {
    await pumpResults(tester, () => _outcome());
    expect(find.byType(FlutterMap), findsNothing);
    expect(find.byType(ResultsMap), findsNothing);
  });

  testWidgets('list/map toggle switches to the map and back', (tester) async {
    await pumpResults(tester, () => _outcome());
    await tester.tap(find.byKey(const Key('results.viewMap')));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(CompanyCard), findsNothing);
    await tester.tap(find.byKey(const Key('results.viewList')));
    await tester.pumpAndSettle();
    expect(find.text('Otto Group'), findsOneWidget);
  });

  testWidgets('fits a 360 px phone and renders a long list lazily', (
    tester,
  ) async {
    final many = [
      for (var i = 0; i < 300; i++)
        _company(
          'ba:$i',
          'Firma Nummer $i mit sehr langem Namen GmbH & Co. KG',
          ausbildung: 1,
          praktikum: 1,
          distanceKm: i / 10,
        ),
    ];
    await pumpResults(
      tester,
      () => _outcome(withVacancies: many),
      size: const Size(360, 740),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(CompanyCard).evaluate().length, lessThan(30));
  });

  group('filters and saved searches', () {
    testWidgets('header lists the active filters', (tester) async {
      await pumpResults(
        tester,
        () => _outcome(),
        query: _query.copyWith(
          startYear: 2027,
          mySchool: SchoolLevel.realschule,
        ),
      );
      expect(
        find.textContaining(
          '25 км · Все типы · 2027 · Realschule',
          findRichText: true,
        ),
        findsOneWidget,
      );
    });

    testWidgets('save and unsave the search from the header', (tester) async {
      final repo = FakeSavedRepo();
      await pumpResults(
        tester,
        () => _outcome(),
        savedRepo: repo,
        size: const Size(900, 1400),
      );
      final save = find.byKey(const Key('results.save'));
      expect(
        find.descendant(of: save, matching: find.text('Сохранить поиск')),
        findsOneWidget,
      );

      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(repo.items, hasLength(1));
      expect(sameSearch(repo.items.single.query, _query), isTrue);
      expect(
        find.descendant(of: save, matching: find.text('Сохранено')),
        findsOneWidget,
      );
      // The results on screen count as seen: nothing is "new" yet.
      expect(repo.seenSets[repo.items.single.id], contains('Otto Group-0'));
      expect(find.byKey(const Key('card.new')), findsNothing);

      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(repo.items, isEmpty);
      expect(
        find.descendant(of: save, matching: find.text('Сохранить поиск')),
        findsOneWidget,
      );
    });

    testWidgets('narrow window: the save button is an icon; a snack bar '
        'confirms', (tester) async {
      final repo = FakeSavedRepo();
      await pumpResults(
        tester,
        // Initiative badges do not fit 360 px in the test font.
        () => _outcome(initiative: const []),
        size: const Size(360, 900),
        savedRepo: repo,
      );
      final save = find.byKey(const Key('results.save'));
      expect(save, findsOneWidget);
      expect(
        find.descendant(of: save, matching: find.text('Сохранить поиск')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Поиск сохранён'), findsOneWidget);
      expect(repo.items, hasLength(1));
    });

    testWidgets('vacancies not seen before get an "N новых" chip', (
      tester,
    ) async {
      final saved = SavedSearch(
        id: 's1',
        query: _query,
        createdAt: DateTime(2026, 12, 1),
        lastRunAt: DateTime(2026, 12, 2),
      );
      final repo = FakeSavedRepo([saved]);
      // Otto's vacancies 0 and 100 are new, the rest was seen.
      repo.seenSets['s1'] = {
        'Otto Group-1',
        'Otto Group-2',
        'Otto Group-101',
        'Hotel Atlantic-0',
      };
      await pumpResults(tester, () => _outcome(), savedRepo: repo);

      final chip = find.byKey(const Key('card.new'));
      expect(chip, findsOneWidget);
      expect(
        find.descendant(of: chip, matching: find.text('2 новых')),
        findsOneWidget,
      );
      final otto = find.ancestor(
        of: find.text('Otto Group'),
        matching: find.byType(CompanyCard),
      );
      expect(find.descendant(of: otto, matching: chip), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('results.save')),
          matching: find.byIcon(Icons.star_rounded),
        ),
        findsOneWidget,
      );
      // Everything shown is now seen; the markers stay for this session.
      expect(
        repo.seenSets['s1'],
        containsAll(['Otto Group-0', 'Otto Group-100']),
      );
    });
  });
}
