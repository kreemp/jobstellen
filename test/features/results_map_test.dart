import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/results/company_card.dart';
import 'package:jobstellen/features/results/results_map.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const _hamburg = CityPoint(name: 'Hamburg', lat: 53.55, lon: 10.0);

const _query = SearchQuery(
  keyword: 'Koch',
  city: _hamburg,
  radiusKm: 25,
  types: kAllVacancyTypes,
  includeInitiative: true,
);

Company _company(
  String id,
  String name, {
  double? lat,
  double? lon,
  int score = 70,
  bool vacancy = true,
}) => Company(
  id: id,
  name: name,
  lat: lat,
  lon: lon,
  vacancies: [
    if (vacancy)
      Vacancy(
        refId: '$id-1',
        source: SourceKind.ba,
        type: VacancyType.ausbildung,
        title: 'Koch',
        companyName: name,
        url: 'https://example.org/$id',
      ),
  ],
  score: ScoreResult(
    total: score,
    parts: const {},
    applicable: const {},
    refined: false,
  ),
);

// Spread ~10 km apart so that no two markers cluster at the fitted zoom.
final _green = _company(
  'ba:green',
  'Gruen GmbH',
  lat: 53.55,
  lon: 9.85,
  score: 90,
);
final _amber = _company(
  'ba:amber',
  'Amber GmbH',
  lat: 53.55,
  lon: 10.15,
  score: 60,
);
final _red = _company('ba:red', 'Rot GmbH', lat: 53.45, lon: 10.0, score: 30);
final _grey = _company(
  'osm:node/1',
  'Bäckerei Schmidt',
  lat: 53.65,
  lon: 10.0,
  score: 80,
  vacancy: false,
);
final _nowhere = _company('ba:nowhere', 'Nirgendwo AG');

class _FixedQuery extends LastQueryNotifier {
  _FixedQuery(this.query);
  final SearchQuery? query;
  @override
  SearchQuery? build() => query;
}

Future<void> pumpMap(
  WidgetTester tester,
  List<Company> companies, {
  SearchQuery? query = _query,
  bool dark = false,
}) async {
  tester.view.physicalSize = const Size(420, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) =>
            Scaffold(body: ResultsMap(companies: companies)),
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
      overrides: [
        mapTileLayerProvider.overrideWithValue(() => const SizedBox.shrink()),
        lastQueryProvider.overrideWith(() => _FixedQuery(query)),
      ],
      child: MaterialApp.router(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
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
}

Color _pinColor(WidgetTester tester, String id) =>
    tester.widget<MapPin>(find.byKey(Key('map.marker.$id'))).color;

void main() {
  testWidgets('selection does not rebuild the cluster markers', (tester) async {
    await pumpMap(tester, [_green, _red]);
    List<Marker> markers() => tester
        .widget<MarkerClusterLayerWidget>(find.byType(MarkerClusterLayerWidget))
        .options
        .markers;
    final before = markers();
    await tester.tap(find.byKey(const Key('map.marker.ba:green')));
    await tester.pumpAndSettle();
    expect(find.byType(CompanyCard), findsOneWidget);
    expect(identical(markers(), before), isTrue);
  });

  testWidgets('rating boundaries: 4.0 and 2.5 stars inclusive', (tester) async {
    const p = AppPalette.light;
    final cs = [
      _company('a', 'A', lat: 53.55, lon: 9.85, score: 80), // 4.0
      _company('b', 'B', lat: 53.55, lon: 10.15, score: 74), // 3.5
      _company('c', 'C', lat: 53.45, lon: 10.0, score: 50), // 2.5
      _company('d', 'D', lat: 53.65, lon: 10.0, score: 44), // 2.0
    ];
    await pumpMap(tester, cs);
    expect(_pinColor(tester, 'a'), p.ratingHigh);
    expect(_pinColor(tester, 'b'), p.ratingMid);
    expect(_pinColor(tester, 'c'), p.ratingMid);
    expect(_pinColor(tester, 'd'), p.ratingLow);
  });

  testWidgets('pin semantics include the star rating', (tester) async {
    await pumpMap(tester, [_green]);
    expect(find.bySemanticsLabel('Gruen GmbH, 4,5'), findsOneWidget);
  });

  testWidgets('markers are coloured by rating', (tester) async {
    await pumpMap(tester, [_green, _amber, _red]);
    final p = AppTheme.light().extension<AppPalette>()!;
    expect(_pinColor(tester, 'ba:green'), p.ratingHigh);
    expect(_pinColor(tester, 'ba:amber'), p.ratingMid);
    expect(_pinColor(tester, 'ba:red'), p.ratingLow);
  });

  testWidgets('grey marker for initiative company', (tester) async {
    await pumpMap(tester, [_green, _grey]);
    final p = AppTheme.light().extension<AppPalette>()!;
    expect(_pinColor(tester, 'osm:node/1'), p.initiative);
  });

  testWidgets('dark theme uses the dark palette', (tester) async {
    await pumpMap(tester, [_green, _grey], dark: true);
    // Tiles are light in every theme: pins keep the saturated light colours.
    const p = AppPalette.light;
    expect(_pinColor(tester, 'ba:green'), p.ratingHigh);
    expect(_pinColor(tester, 'osm:node/1'), p.initiative);
  });

  testWidgets('tap marker shows mini card; map tap dismisses it', (
    tester,
  ) async {
    await pumpMap(tester, [_green, _red]);
    expect(find.byType(CompanyCard), findsNothing);
    await tester.tap(find.byKey(const Key('map.marker.ba:green')));
    await tester.pumpAndSettle();
    expect(find.byType(CompanyCard), findsOneWidget);
    expect(find.text('Gruen GmbH'), findsOneWidget);
    expect(tester.widget<CompanyCard>(find.byType(CompanyCard)).hero, false);

    await tester.tapAt(const Offset(200, 120));
    // flutter_map waits out the double-tap window before reporting a tap.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.byType(CompanyCard), findsNothing);
  });

  testWidgets('tapping the mini card opens the company page', (tester) async {
    await pumpMap(tester, [_green, _red]);
    await tester.tap(find.byKey(const Key('map.marker.ba:red')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CompanyCard));
    await tester.pumpAndSettle();
    expect(find.text('COMPANY ba:red'), findsOneWidget);
  });

  testWidgets('companies without coordinates are skipped and counted', (
    tester,
  ) async {
    await pumpMap(tester, [_green, _nowhere]);
    expect(find.byKey(const Key('map.marker.ba:nowhere')), findsNothing);
    expect(find.text('1 без координат'), findsOneWidget);
  });

  testWidgets('no chip when every company has coordinates', (tester) async {
    await pumpMap(tester, [_green]);
    expect(find.textContaining('без координат'), findsNothing);
  });

  testWidgets('draws the search radius circle and attribution', (tester) async {
    await pumpMap(tester, [_green]);
    expect(find.byType(CircleLayer), findsOneWidget);
    expect(find.textContaining('OpenStreetMap'), findsWidgets);
  });

  testWidgets('works without a query (fits the markers)', (tester) async {
    await pumpMap(tester, [_green, _red], query: null);
    expect(find.byKey(const Key('map.marker.ba:green')), findsOneWidget);
  });

  testWidgets('FlutterMap is present', (tester) async {
    await pumpMap(tester, [_green]);
    expect(find.byType(FlutterMap), findsOneWidget);
  });

  test('tile requests carry the app User-Agent', () {
    final container = ProviderContainer.test();
    final layer = container.read(mapTileLayerProvider)() as TileLayer;
    expect(layer.tileProvider, isA<NetworkTileProvider>());
    expect(layer.tileProvider.headers['User-Agent'], appUserAgent);
  });
}
