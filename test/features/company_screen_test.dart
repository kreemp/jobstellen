import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/search_service.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/company_screen.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/features/company/share.dart';
import 'package:jobstellen/features/letter/letter_screen.dart';
import 'package:jobstellen/features/profession/profession_sheet.dart';
import 'package:jobstellen/data/sources/berufenet_client.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:jobstellen/features/results/company_card.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

/// Search controller holding a fixed outcome.
class FakeSearch extends SearchNotifier {
  FakeSearch(this.outcome);

  final SearchOutcome? outcome;

  @override
  FutureOr<SearchOutcome?> build() => outcome;
}

SearchOutcome outcomeOf(List<Company> companies) => SearchOutcome(
  withVacancies: [
    for (final c in companies)
      if (c.hasVacancies) c,
  ],
  initiative: [
    for (final c in companies)
      if (!c.hasVacancies) c,
  ],
  status: const {},
  canLoadMore: false,
  totalBa: 0,
  initiativeUnmatched: false,
);

Vacancy vacancy(
  String id, {
  VacancyType type = VacancyType.ausbildung,
  String? description,
}) => Vacancy(
  refId: id,
  source: SourceKind.ba,
  type: type,
  title: 'Kaufmann im E-Commerce $id',
  companyName: 'Otto Group',
  publishedAt: DateTime(2026, 11, 20),
  startDate: DateTime(2027, 8, 1),
  url: 'https://www.arbeitsagentur.de/jobsuche/jobdetail/$id',
  description: description,
  detailsLoaded: description != null,
);

const _refinedScore = ScoreResult(
  total: 72,
  parts: {
    ScoreComponent.hiring: 15,
    ScoreComponent.pay: 12,
    ScoreComponent.perspective: 15,
    ScoreComponent.transparency: 14,
    ScoreComponent.freshness: 10,
    ScoreComponent.known: 6,
  },
  applicable: {
    ScoreComponent.hiring,
    ScoreComponent.pay,
    ScoreComponent.perspective,
    ScoreComponent.transparency,
    ScoreComponent.freshness,
    ScoreComponent.known,
  },
  refined: true,
);

Company otto({
  List<Contact> contacts = const [],
  ScoreResult score = _refinedScore,
  String? website = 'https://www.otto.de',
  CompanyInfo? info,
}) => Company(
  id: 'ba:otto',
  name: 'Otto Group',
  distanceKm: 4.2,
  website: website,
  vacancies: [
    vacancy('10000-1', description: 'Wir bieten Übernahme.'),
    vacancy('10000-2', type: VacancyType.praktikum),
    vacancy('10000-3'),
  ],
  contacts: contacts,
  score: score,
  info: info,
  insights: const [
    Insight(key: 'uebernahme', positive: true, count: 1, total: 3),
    Insight(key: 'tarif', positive: true, count: 3, total: 3),
    Insight(key: 'shifts', positive: false, count: 2, total: 3),
  ],
);

const bakery = Company(
  id: 'osm:node/1',
  name: 'Bäckerei Schmidt',
  categoryKey: 'craft:bakery',
  score: ScoreResult(
    total: 47,
    parts: {ScoreComponent.transparency: 14, ScoreComponent.known: 0},
    applicable: {ScoreComponent.transparency, ScoreComponent.known},
    refined: true,
  ),
);

class Harness {
  Harness(this.repo, this.launched, this.router, {this.shared = const []});

  final FakeRepo repo;
  final List<Uri> launched;
  final GoRouter router;

  /// Texts handed to the share action.
  final List<String> shared;
}

class _MemoryDrafts implements LetterDraftStore {
  final drafts = <String, LetterDraft>{};

  @override
  Future<LetterDraft?> load(String companyId) async => drafts[companyId];

  @override
  Future<void> save(String companyId, LetterDraft draft) async =>
      drafts[companyId] = draft;
}

Future<Harness> pumpCompany(
  WidgetTester tester, {
  required String id,
  List<Company> listed = const [],
  required FutureOr<Company?> Function() details,
  List<Favorite> favorites = const [],
  bool launchSucceeds = true,
  bool settle = true,
  Size size = const Size(420, 2400),
  Widget home = const Scaffold(body: Text('SEARCH')),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = FakeRepo(favorites);
  final launched = <Uri>[];
  final shared = <String>[];
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: AppRoutes.search,
    routes: [
      GoRoute(path: AppRoutes.search, builder: (context, state) => home),
      GoRoute(
        path: '/company/:id',
        builder: (context, state) =>
            CompanyScreen(id: state.pathParameters['id']!),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        searchControllerProvider.overrideWith(
          () => FakeSearch(listed.isEmpty ? null : outcomeOf(listed)),
        ),
        companyProvider.overrideWith((ref, _) async => details()),
        favoritesRepositoryProvider.overrideWith((ref) => repo),
        linkLauncherProvider.overrideWithValue((uri) async {
          launched.add(uri);
          return launchSucceeds;
        }),
        sharedPreferencesProvider.overrideWithValue(prefs),
        shareActionProvider.overrideWithValue((text, {subject}) async {
          shared.add(text);
        }),
        letterDraftStoreProvider.overrideWithValue(_MemoryDrafts()),
        professionInfoProvider.overrideWith(
          (ref, name) async =>
              ProfessionInfo(id: 1, title: name, duration: '3 Jahre'),
        ),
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
  router.push(AppRoutes.company(id));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
  }
  return Harness(repo, launched, router, shared: shared);
}

void main() {
  testWidgets('shows pros and cons with counts', (tester) async {
    final c = otto();
    await pumpCompany(tester, id: c.id, listed: [c], details: () => c);
    expect(find.text('Плюсы'), findsOneWidget);
    expect(find.text('Минусы'), findsOneWidget);
    expect(find.text('Übernahme после обучения'), findsOneWidget);
    expect(find.text('Смены, выходные или ночи'), findsOneWidget);
    expect(find.text('1 из 3'), findsOneWidget);
    expect(find.text('2 из 3'), findsOneWidget);
    // The count is shown whenever the company has several vacancies.
    expect(find.text('3 из 3'), findsOneWidget);
    // Refined: no "предварительная".
    expect(find.textContaining('предварительная'), findsNothing);
  });

  testWidgets(
    'breakdown shows only applicable components for initiative company',
    (tester) async {
      await pumpCompany(
        tester,
        id: bakery.id,
        listed: [bakery],
        details: () => bakery,
      );
      await tester.ensureVisible(find.text('Почему такая оценка'));
      await tester.tap(find.text('Почему такая оценка'));
      await tester.pumpAndSettle();
      expect(find.text('Прозрачность'), findsOneWidget);
      expect(find.text('Известность'), findsOneWidget);
      expect(find.text('14 из 25'), findsOneWidget);
      expect(find.text('0 из 10'), findsOneWidget);
      expect(find.text('Активность найма'), findsNothing);
      expect(find.text('Оплата'), findsNothing);
      expect(find.text('Свежесть'), findsNothing);
      expect(
        find.text('Мало данных: учтены только прозрачность и известность.'),
        findsOneWidget,
      );
      expect(find.textContaining('Оценка по открытым данным'), findsWidgets);
      // Initiative companies say so instead of listing vacancies.
      expect(
        find.text(
          'Вакансий сейчас нет, но можно отправить инициативную заявку.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('no contacts → fallback buttons', (tester) async {
    final c = otto();
    final h = await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
    );
    expect(find.text('Контакты не найдены'), findsOneWidget);
    final site = find.byKey(const Key('company.fallback.website'));
    final job = find.byKey(const Key('company.fallback.vacancy'));
    expect(site, findsOneWidget);
    expect(job, findsOneWidget);
    expect(
      find.descendant(of: site, matching: find.text('Сайт')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: job, matching: find.text('Вакансия')),
      findsOneWidget,
    );
    await tester.ensureVisible(job);
    await tester.tap(job);
    await tester.pump();
    expect(h.launched.single.toString(), c.vacancies.first.url);
    await tester.tap(site);
    await tester.pump();
    expect(h.launched.last.toString(), 'https://www.otto.de');
  });

  testWidgets('no contacts and no website → only the vacancy button', (
    tester,
  ) async {
    final c = otto(website: null);
    await pumpCompany(tester, id: c.id, listed: [c], details: () => c);
    expect(find.byKey(const Key('company.fallback.website')), findsNothing);
    expect(find.byKey(const Key('company.fallback.vacancy')), findsOneWidget);
  });

  testWidgets('email contact has mailto action', (tester) async {
    final c = otto(
      contacts: const [
        Contact(
          kind: ContactKind.email,
          value: 'ausbildung@otto.de',
          source: ContactSource.website,
        ),
        Contact(
          kind: ContactKind.phone,
          value: '+49 40 6461-0',
          source: ContactSource.vacancyText,
        ),
      ],
    );
    final h = await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
    );
    expect(find.text('Контакты не найдены'), findsNothing);
    expect(find.text('ausbildung@otto.de'), findsOneWidget);
    expect(find.text('с сайта компании'), findsOneWidget);
    expect(find.text('из текста вакансии'), findsOneWidget);

    await tester.ensureVisible(find.text('Написать'));
    await tester.tap(find.text('Написать'));
    await tester.pump();
    expect(h.launched.single, Uri.parse('mailto:ausbildung@otto.de'));

    await tester.tap(find.text('Позвонить'));
    await tester.pump();
    expect(h.launched.last, Uri.parse('tel:+494064610'));
  });

  testWidgets('copy puts the contact on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final c = otto(
      contacts: const [
        Contact(
          kind: ContactKind.email,
          value: 'ausbildung@otto.de',
          source: ContactSource.osm,
        ),
      ],
    );
    await pumpCompany(tester, id: c.id, listed: [c], details: () => c);
    await tester.ensureVisible(find.text('Копировать'));
    await tester.tap(find.text('Копировать'));
    await tester.pump();
    expect(copied, 'ausbildung@otto.de');
    expect(find.text('Скопировано'), findsOneWidget);
  });

  testWidgets('a link that does not open shows a message', (tester) async {
    final c = otto();
    await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
      launchSucceeds: false,
    );
    final job = find.byKey(const Key('company.fallback.vacancy'));
    await tester.ensureVisible(job);
    await tester.tap(job);
    await tester.pump();
    expect(find.text('Не удалось открыть ссылку'), findsOneWidget);
  });

  testWidgets('preliminary label when not refined', (tester) async {
    final c = otto(score: _refinedScore.copyWith(refined: false));
    await pumpCompany(tester, id: c.id, listed: [c], details: () => c);
    expect(find.textContaining('предварительная'), findsWidgets);
  });

  testWidgets('list data shows at once, skeletons until refined', (
    tester,
  ) async {
    final listed = otto();
    final completer = Completer<Company?>();
    await pumpCompany(
      tester,
      id: listed.id,
      listed: [listed],
      details: () => completer.future,
      settle: false,
    );
    expect(find.text('Otto Group'), findsWidgets);
    expect(find.text('Вакансии (3)'), findsOneWidget);
    expect(find.byKey(const Key('company.skeleton.about')), findsOneWidget);
    expect(find.byKey(const Key('company.skeleton.contacts')), findsOneWidget);

    completer.complete(
      listed.copyWith(
        info: const CompanyInfo(
          wikidataId: 'Q563470',
          industry: 'Онлайн-торговля',
          employees: 41000,
          summary:
              'Die Otto Group ist ein Handels- und Dienstleistungskonzern.',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('company.skeleton.about')), findsNothing);
    expect(
      find.text('Die Otto Group ist ein Handels- und Dienstleistungskonzern.'),
      findsOneWidget,
    );
    expect(find.textContaining('Wikipedia'), findsOneWidget);
    expect(find.textContaining('41'), findsWidgets);
  });

  testWidgets('company without Wikidata says no data', (tester) async {
    final c = otto();
    await pumpCompany(tester, id: c.id, listed: [c], details: () => c);
    expect(find.text('О компании'), findsOneWidget);
    expect(find.text('Нет данных'), findsOneWidget);
  });

  testWidgets('vacancy expands to its description and links to BA', (
    tester,
  ) async {
    final c = otto();
    final h = await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
    );
    expect(find.text('Kaufmann im E-Commerce 10000-1'), findsOneWidget);
    expect(find.text('Wir bieten Übernahme.'), findsNothing);
    await tester.ensureVisible(find.text('Показать описание'));
    await tester.tap(find.text('Показать описание'));
    await tester.pumpAndSettle();
    expect(find.text('Wir bieten Übernahme.'), findsOneWidget);

    final ba = find.text('На arbeitsagentur.de');
    expect(ba, findsNWidgets(3));
    await tester.ensureVisible(ba.first);
    await tester.tap(ba.first);
    await tester.pump();
    expect(h.launched.single.toString(), c.vacancies.first.url);
  });

  testWidgets('avatar and name carry the card hero tags', (tester) async {
    final c = otto();
    await pumpCompany(tester, id: c.id, listed: [c], details: () => c);
    final tags = tester
        .widgetList<Hero>(find.byType(Hero))
        .map((h) => h.tag)
        .toSet();
    expect(tags, contains(companyAvatarHeroTag(c.id)));
    expect(tags, contains(companyNameHeroTag(c.id)));
  });

  testWidgets('favorite toggle adds the company and offers a status', (
    tester,
  ) async {
    final c = otto();
    final h = await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
    );
    expect(find.byKey(const Key('company.status')), findsNothing);
    await tester.tap(find.byKey(const Key('company.favorite')));
    await tester.pumpAndSettle();
    expect(h.repo.items.keys, [c.id]);
    expect(find.byKey(const Key('company.status')), findsOneWidget);
    expect(find.text('Интересно'), findsOneWidget);

    await tester.tap(find.byKey(const Key('company.status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Собеседование').last);
    await tester.pumpAndSettle();
    expect(h.repo.items[c.id]!.status, ApplicationStatus.interview);

    await tester.tap(find.byKey(const Key('company.favorite')));
    await tester.pumpAndSettle();
    expect(h.repo.items, isEmpty);
    expect(find.byKey(const Key('company.status')), findsNothing);
  });

  testWidgets('favorite opened outside the search shows the saved copy', (
    tester,
  ) async {
    final c = otto();
    final now = DateTime.now();
    await pumpCompany(
      tester,
      id: c.id,
      details: () => null,
      favorites: [
        Favorite(
          company: c,
          status: ApplicationStatus.applied,
          statusChangedAt: now,
          refreshedAt: now,
        ),
      ],
    );
    expect(find.text('Otto Group'), findsWidgets);
    expect(find.text('Отправил'), findsOneWidget);
  });

  testWidgets('unknown company → not-found state with back button', (
    tester,
  ) async {
    await pumpCompany(tester, id: 'ba:missing', details: () => null);
    expect(find.text('Компания не найдена. Повторите поиск.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('company.notFound.back')));
    await tester.pumpAndSettle();
    expect(find.text('SEARCH'), findsOneWidget);
  });

  testWidgets('fits a 360 px phone', (tester) async {
    final c = otto(
      contacts: const [
        Contact(
          kind: ContactKind.email,
          value: 'ausbildung.hamburg@otto-group-karriere.de',
          label: 'Ansprechpartnerin Ausbildung',
          source: ContactSource.website,
        ),
        Contact(
          kind: ContactKind.website,
          value: 'https://www.otto.de/unternehmen/de/karriere',
          source: ContactSource.wikidata,
        ),
        Contact(
          kind: ContactKind.person,
          value: 'Frau Dr. Alexandra Mustermann-Schneider',
          source: ContactSource.vacancyText,
        ),
      ],
      info: const CompanyInfo(
        wikidataId: 'Q563470',
        description: 'deutscher Handels- und Dienstleistungskonzern',
        industry: 'Versandhandel und Onlinehandel',
        employees: 41000,
        summary: 'Die Otto Group ist ein weltweit tätiger Konzern.',
      ),
    ).copyWith(address: 'Werner-Otto-Straße 1-7, 22179 Hamburg');
    await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
      size: const Size(360, 3200),
    );
    await tester.tap(find.byKey(const Key('company.favorite')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('company.breakdown.toggle')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Werner-Otto-Straße 1-7, 22179 Hamburg'), findsOneWidget);
    expect(find.text('otto.de'), findsOneWidget);
  });

  testWidgets('content is at most 760 px wide on a desktop window', (
    tester,
  ) async {
    final c = otto();
    await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
      size: const Size(1400, 1600),
    );
    final about = find.text('Нет данных');
    final card = find.ancestor(of: about, matching: find.byType(DecoratedBox));
    final width = tester.getSize(card.last).width;
    expect(width, lessThanOrEqualTo(760));
    expect(width, greaterThan(600));
    final left = tester.getTopLeft(card.last).dx;
    expect(left, closeTo((1400 - 760) / 2, 1));
  });

  testWidgets('avatar and name fly from the results card', (tester) async {
    final c = otto();
    await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
      settle: false,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.only(top: 300),
          child: CompanyCard(c),
        ),
      ),
    );
    // Mid-flight: the shuttles are drawn in the overlay without errors.
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Вакансии (3)'), findsOneWidget);
  });

  testWidgets('few-data note only when just transparency and known apply', (
    tester,
  ) async {
    final c = otto(
      score: const ScoreResult(
        total: 40,
        parts: {ScoreComponent.hiring: 15, ScoreComponent.transparency: 14},
        applicable: {ScoreComponent.hiring, ScoreComponent.transparency},
        refined: true,
      ),
    );
    await pumpCompany(tester, id: c.id, listed: [c], details: () => c);
    await tester.ensureVisible(find.text('Почему такая оценка'));
    await tester.tap(find.text('Почему такая оценка'));
    await tester.pumpAndSettle();
    expect(find.text('Активность найма'), findsOneWidget);
    expect(find.text('Прозрачность'), findsOneWidget);
    expect(find.text('Оплата'), findsNothing);
    expect(
      find.textContaining('только прозрачность и известность'),
      findsNothing,
    );
  });

  testWidgets('opening a favorite stores its refined copy', (tester) async {
    final preliminary = otto(score: _refinedScore.copyWith(refined: false));
    final refined = otto().copyWith(name: 'Otto Group (refined)');
    final at = DateTime(2026, 11, 1);
    final h = await pumpCompany(
      tester,
      id: preliminary.id,
      listed: [preliminary],
      details: () => refined,
      favorites: [
        Favorite(
          company: preliminary,
          status: ApplicationStatus.interview,
          note: 'Anrufen',
          statusChangedAt: at,
          refreshedAt: at,
        ),
      ],
    );
    final stored = h.repo.items[preliminary.id]!;
    expect(stored.company.name, 'Otto Group (refined)');
    expect(stored.company.score!.refined, isTrue);
    expect(stored.status, ApplicationStatus.interview);
    expect(stored.note, 'Anrufen');
    expect(stored.statusChangedAt, at);
    expect(stored.refreshedAt.isAfter(at), isTrue);
  });

  testWidgets('a refined company that is not saved stays unsaved', (
    tester,
  ) async {
    final c = otto();
    final h = await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
    );
    expect(h.repo.items, isEmpty);
  });

  testWidgets('vacancies without a web link have no link button', (
    tester,
  ) async {
    final base = otto();
    final c = base.copyWith(
      vacancies: [
        base.vacancies[0].copyWith(url: ''),
        base.vacancies[1].copyWith(url: 'javascript:alert(1)'),
        base.vacancies[2],
      ],
    );
    final h = await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
    );
    expect(find.byKey(const Key('company.vacancy.open')), findsOneWidget);
    // The contacts fallback uses the first vacancy with a web link.
    final job = find.byKey(const Key('company.fallback.vacancy'));
    await tester.ensureVisible(job);
    await tester.tap(job);
    await tester.pump();
    expect(h.launched.single.toString(), base.vacancies[2].url);
  });

  testWidgets('vacancy with 3 links shows also-on links and opens them', (
    tester,
  ) async {
    final base = otto();
    final v = base.vacancies[0].copyWith(
      source: SourceKind.ihk,
      url: 'https://www.ihk-lehrstellen.de/a',
      links: const [
        VacancyLink(
          source: SourceKind.ihk,
          url: 'https://www.ihk-lehrstellen.de/a',
        ),
        VacancyLink(
          source: SourceKind.ba,
          url: 'https://www.arbeitsagentur.de/b',
        ),
        VacancyLink(
          source: SourceKind.ausbildungde,
          url: 'https://www.ausbildung.de/c',
        ),
      ],
    );
    final c = base.copyWith(vacancies: [v]);
    final h = await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
    );
    expect(find.text('На IHK'), findsOneWidget);
    expect(find.text('Также на:'), findsOneWidget);
    expect(find.byKey(const Key('company.vacancy.also.ihk')), findsNothing);
    final ba = find.byKey(const Key('company.vacancy.also.ba'));
    final ab = find.byKey(const Key('company.vacancy.also.ausbildungde'));
    expect(ba, findsOneWidget);
    expect(ab, findsOneWidget);
    await tester.ensureVisible(ab);
    await tester.tap(ab);
    await tester.pump();
    expect(h.launched.single.toString(), 'https://www.ausbildung.de/c');
  });

  testWidgets('share button shares the company text', (tester) async {
    final c = otto();
    final h = await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
    );
    await tester.tap(find.byKey(const Key('company.share')));
    await tester.pumpAndSettle();
    expect(h.shared, hasLength(1));
    expect(h.shared.single, startsWith('Otto Group\n'));
    expect(h.shared.single, contains('https://www.otto.de'));
    expect(h.shared.single, endsWith('Найдено в Jobstellen'));
  });

  testWidgets('each vacancy can be shared', (tester) async {
    final c = otto();
    final h = await pumpCompany(
      tester,
      id: c.id,
      listed: [c],
      details: () => c,
    );
    final share = find.byKey(const Key('company.vacancy.share')).first;
    await tester.ensureVisible(share);
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(h.shared.single, startsWith('Kaufmann im E-Commerce 10000-1\n'));
    expect(
      h.shared.single,
      contains('https://www.arbeitsagentur.de/jobsuche/jobdetail/10000-1'),
    );
  });

  testWidgets('Anschreiben opens the letter editor', (tester) async {
    final c = otto(
      contacts: const [
        Contact(
          kind: ContactKind.person,
          value: 'Herr Max Schmidt',
          source: ContactSource.website,
        ),
      ],
    );
    await pumpCompany(tester, id: c.id, listed: [c], details: () => c);
    await tester.tap(find.byKey(const Key('company.letter')));
    await tester.pumpAndSettle();
    expect(find.byType(LetterScreen), findsOneWidget);
    final text = tester
        .widget<TextField>(find.byKey(const Key('letter.text')))
        .controller!
        .text;
    expect(text, contains('Sehr geehrter Herr Schmidt,'));
  });

  testWidgets('vacancy with a profession opens "О профессии"', (tester) async {
    final base = otto();
    final c = base.copyWith(
      vacancies: [
        Vacancy(
          refId: 'p1',
          source: SourceKind.ba,
          type: VacancyType.ausbildung,
          title: 'Ausbildung 2027 (m/w/d)',
          profession: 'Kaufmann/-frau - E-Commerce',
          companyName: 'Otto Group',
          url: 'https://www.arbeitsagentur.de/jobsuche/jobdetail/p1',
        ),
      ],
    );
    await pumpCompany(tester, id: c.id, listed: [c], details: () => c);
    expect(find.byKey(const Key('company.vacancy.profession')), findsOneWidget);
    final about = find.byKey(const Key('company.vacancy.profession')).first;
    await tester.ensureVisible(about);
    await tester.tap(about);
    await tester.pumpAndSettle();
    expect(find.byType(ProfessionInfoView), findsOneWidget);
    expect(find.text('3 Jahre'), findsOneWidget);
  });
}
