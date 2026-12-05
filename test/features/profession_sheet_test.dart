import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/sources/berufenet_client.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/features/profession/profession_name.dart';
import 'package:jobstellen/features/profession/profession_sheet.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const koch = ProfessionInfo(
  id: 3726,
  title: 'Koch/Köchin',
  facts: {'Ausbildungsart': 'Duale Ausbildung im Gastgewerbe'},
  duration: '3 Jahre',
  whatYouDo: 'Köche und Köchinnen stellen Speisepläne auf.',
  requirements: 'Rechtlich ist keine bestimmte Vorbildung vorgeschrieben.',
  schoolBackground: '31 Prozent verfügten über einen mittleren Abschluss.',
  payGermany: '1. Ausbildungsjahr: 950 € bis 1.200 €',
  payByState: {'ham': '1. Ausbildungsjahr: 1.200 €'},
);

/// The latest query, fixed for the test.
class FixedQuery extends LastQueryNotifier {
  FixedQuery(this.query);

  final SearchQuery? query;

  @override
  SearchQuery? build() => query;
}

SearchQuery queryIn(String state) => SearchQuery(
  city: CityPoint(name: 'X', state: state, lat: 53.5, lon: 10),
  radiusKm: 25,
  types: kAllVacancyTypes,
  includeInitiative: false,
);

Future<List<Uri>> pumpSheet(
  WidgetTester tester, {
  required FutureOr<ProfessionInfo?> Function(String name) lookup,
  String? state,
}) async {
  tester.view.physicalSize = const Size(500, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final launched = <Uri>[];
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        professionInfoProvider.overrideWith((ref, name) async => lookup(name)),
        lastQueryProvider.overrideWith(
          () => FixedQuery(state == null ? null : queryIn(state)),
        ),
        linkLauncherProvider.overrideWithValue((uri) async {
          launched.add(uri);
          return true;
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('de')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showProfessionInfo(context, 'Koch/Köchin'),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  return launched;
}

void main() {
  group('professionNameOf', () {
    Vacancy v(String title, {String? profession}) => Vacancy(
      refId: '1',
      source: SourceKind.ihk,
      type: VacancyType.ausbildung,
      title: title,
      profession: profession,
      companyName: 'X',
      url: '',
    );

    test('profession first', () {
      expect(
        professionNameOf(v('Egal', profession: 'Koch/Köchin')),
        'Koch/Köchin',
      );
    });

    test('cleans a typical title', () {
      expect(professionNameOf(v('Ausbildung zum Koch (m/w/d) 2027')), 'Koch');
      expect(
        professionNameOf(v('Ausbildung 2027 - Kaufmann im Einzelhandel m/w/d')),
        'Kaufmann im Einzelhandel',
      );
      expect(
        professionNameOf(v('Fachinformatiker für Systemintegration')),
        'Fachinformatiker für Systemintegration',
      );
    });

    test('long or numeric titles are not a profession', () {
      expect(
        professionNameOf(
          v('Wir suchen dich für unser tolles Team in der Innenstadt'),
        ),
        isNull,
      );
      expect(professionNameOf(v('Stelle 12345')), isNull);
    });
  });

  testWidgets('shows the profile with the Bundesland pay', (tester) async {
    final launched = await pumpSheet(
      tester,
      lookup: (_) => koch,
      state: 'Hamburg',
    );
    await tester.pumpAndSettle();
    expect(find.text('О профессии'), findsOneWidget);
    expect(find.text('Koch/Köchin'), findsOneWidget);
    expect(find.text('3 Jahre'), findsOneWidget);
    expect(find.text('Что делают в этой профессии'), findsOneWidget);
    expect(
      find.text('Köche und Köchinnen stellen Speisepläne auf.'),
      findsOneWidget,
    );
    expect(find.text('Требования для поступления'), findsOneWidget);
    expect(find.text('Какое образование у начинающих'), findsOneWidget);
    expect(find.text('Оплата во время обучения (Hamburg)'), findsOneWidget);
    expect(find.text('1. Ausbildungsjahr: 1.200 €'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('profession.berufenet')));
    await tester.tap(find.byKey(const Key('profession.berufenet')));
    await tester.pumpAndSettle();
    expect(launched, [
      Uri.parse('https://web.arbeitsagentur.de/berufenet/beruf/3726'),
    ]);
  });

  testWidgets('without a search state the pay is for Germany', (tester) async {
    await pumpSheet(tester, lookup: (_) => koch);
    await tester.pumpAndSettle();
    expect(find.text('Оплата во время обучения (Германия)'), findsOneWidget);
    expect(find.text('1. Ausbildungsjahr: 950 € bis 1.200 €'), findsOneWidget);
  });

  testWidgets('skeleton while loading', (tester) async {
    final done = Completer<ProfessionInfo?>();
    await pumpSheet(tester, lookup: (_) => done.future);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('profession.loading')), findsOneWidget);
    done.complete(koch);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profession.loading')), findsNothing);
    expect(find.text('3 Jahre'), findsOneWidget);
  });

  testWidgets('no info', (tester) async {
    await pumpSheet(tester, lookup: (_) => null);
    await tester.pumpAndSettle();
    expect(
      find.text('В BERUFENET нет сведений о профессии «Koch/Köchin».'),
      findsOneWidget,
    );
  });

  testWidgets('error with retry', (tester) async {
    var calls = 0;
    await pumpSheet(
      tester,
      lookup: (_) {
        calls++;
        if (calls == 1) throw Exception('offline');
        return koch;
      },
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Не удалось загрузить сведения о профессии'),
      findsOneWidget,
    );
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('3 Jahre'), findsOneWidget);
  });
}
