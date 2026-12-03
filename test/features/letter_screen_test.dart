import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/share.dart';
import 'package:jobstellen/features/letter/letter_screen.dart';
import 'package:jobstellen/features/letter/letter_templates.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryDrafts implements LetterDraftStore {
  final drafts = <String, LetterDraft>{};

  @override
  Future<LetterDraft?> load(String companyId) async => drafts[companyId];

  @override
  Future<void> save(String companyId, LetterDraft draft) async =>
      drafts[companyId] = draft;
}

final company = Company(
  id: 'ba:otto',
  name: 'Otto Group',
  address: 'Werner-Otto-Straße 1-7, 22179 Hamburg',
  contacts: const [
    Contact(
      kind: ContactKind.person,
      value: 'Frau Anna Müller',
      source: ContactSource.vacancyText,
    ),
  ],
  vacancies: [
    Vacancy(
      refId: 'v1',
      source: SourceKind.ba,
      type: VacancyType.ausbildung,
      title: 'Ausbildung Kaufmann im E-Commerce',
      profession: 'Kaufmann/-frau - E-Commerce',
      companyName: 'Otto Group',
      url: 'https://example.org/v1',
    ),
  ],
);

class Harness {
  Harness(this.drafts, this.prefs, this.shared);

  final MemoryDrafts drafts;
  final SharedPreferences prefs;
  final List<String> shared;
}

Future<Harness> pumpLetter(
  WidgetTester tester, {
  MemoryDrafts? drafts,
  Map<String, Object> prefs = const {},
}) async {
  tester.view.physicalSize = const Size(600, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final store = drafts ?? MemoryDrafts();
  final shared = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        letterDraftStoreProvider.overrideWithValue(store),
        shareActionProvider.overrideWithValue((text, {subject}) async {
          shared.add(text);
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
        home: LetterScreen(company: company),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return Harness(store, sp, shared);
}

String letterText(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const Key('letter.text')))
    .controller!
    .text;

void main() {
  testWidgets('starts from the Ausbildung template for the vacancy', (
    tester,
  ) async {
    await pumpLetter(tester);
    final text = letterText(tester);
    expect(
      text,
      contains(
        'Bewerbung um einen Ausbildungsplatz als Kaufmann/-frau - E-Commerce',
      ),
    );
    expect(text, contains('Otto Group\nFrau Anna Müller'));
    expect(text, contains('Sehr geehrte Frau Müller,'));
    // No sender yet: the banner offers to fill it in.
    expect(find.byKey(const Key('letter.sender.banner')), findsOneWidget);
  });

  testWidgets('switching the template replaces an unedited text', (
    tester,
  ) async {
    final h = await pumpLetter(tester);
    await tester.tap(find.text('Initiativbewerbung'));
    await tester.pumpAndSettle();
    expect(letterText(tester), contains('Initiativbewerbung'));
    expect(h.drafts.drafts['ba:otto']!.kind, LetterKind.initiativ);
  });

  testWidgets('an edited text is replaced only after confirmation', (
    tester,
  ) async {
    final h = await pumpLetter(tester);
    await tester.enterText(find.byKey(const Key('letter.text')), 'Mein Text');
    await tester.pump(const Duration(milliseconds: 500));
    expect(h.drafts.drafts['ba:otto']!.text, 'Mein Text');

    await tester.tap(find.text('Praktikum'));
    await tester.pumpAndSettle();
    expect(find.text('Заменить текст?'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(letterText(tester), 'Mein Text');

    await tester.tap(find.text('Praktikum'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('letter.replace.confirm')));
    await tester.pumpAndSettle();
    expect(letterText(tester), contains('Praktikumsplatz'));
  });

  testWidgets('a saved draft is restored', (tester) async {
    final drafts = MemoryDrafts()
      ..drafts['ba:otto'] = const LetterDraft(
        kind: LetterKind.praktikum,
        text: 'Gespeichert',
      );
    await pumpLetter(tester, drafts: drafts);
    expect(letterText(tester), 'Gespeichert');
    final kind = tester.widget<SegmentedButton<LetterKind>>(
      find.byKey(const Key('letter.kind')),
    );
    expect(kind.selected, {LetterKind.praktikum});
  });

  testWidgets('sender details are saved and filled in', (tester) async {
    final h = await pumpLetter(tester);
    await tester.tap(find.byKey(const Key('letter.sender.banner')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('sender.name')), 'Lena Schulz');
    await tester.enterText(
      find.byKey(const Key('sender.plzCity')),
      '20095 Hamburg',
    );
    await tester.tap(find.byKey(const Key('sender.save')));
    await tester.pumpAndSettle();

    final text = letterText(tester);
    expect(text, startsWith('Lena Schulz\n20095 Hamburg'));
    expect(text, contains(RegExp(r'Hamburg, \d\d\.\d\d\.\d{4}')));
    expect(find.byKey(const Key('letter.sender.banner')), findsNothing);
    expect(
      h.prefs.getString(SettingsNotifier.kSender),
      contains('Lena Schulz'),
    );
  });

  testWidgets('share sends the current text', (tester) async {
    final h = await pumpLetter(tester);
    await tester.tap(find.byKey(const Key('letter.share')));
    await tester.pumpAndSettle();
    expect(h.shared.single, letterText(tester));
  });

  testWidgets('sender profile survives a restart', (tester) async {
    await pumpLetter(
      tester,
      prefs: {
        SettingsNotifier.kSender:
            '{"name":"Max Mustermann","street":"Hauptstr. 1",'
            '"plzCity":"10115 Berlin","phone":"","email":"max@example.org"}',
      },
    );
    final text = letterText(tester);
    expect(
      text,
      startsWith(
        'Max Mustermann\nHauptstr. 1\n10115 Berlin\nE-Mail: max@example.org',
      ),
    );
    expect(text, contains('Mit freundlichen Grüßen\n\nMax Mustermann'));
  });
}
