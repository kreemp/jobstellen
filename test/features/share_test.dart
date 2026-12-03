import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/share.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/app_localizations_de.dart';
import 'package:jobstellen/l10n/app_localizations_ru.dart';
import 'package:material_ui/material_ui.dart';

final vacancy = Vacancy(
  refId: '1',
  source: SourceKind.ba,
  type: VacancyType.ausbildung,
  title: 'Ausbildung Koch (m/w/d)',
  profession: 'Koch/Köchin',
  companyName: 'Hotel Atlantic',
  address: 'An der Alster 72, 20099 Hamburg',
  url: 'https://www.arbeitsagentur.de/jobsuche/jobdetail/1',
);

void main() {
  final ru = AppLocalizationsRu();
  final de = AppLocalizationsDe();

  test('city is read after the PLZ', () {
    expect(cityOf('An der Alster 72, 20099 Hamburg'), 'Hamburg');
    expect(cityOf('20099 Hamburg-Altona'), 'Hamburg-Altona');
    expect(cityOf('Hamburg'), isNull);
    expect(cityOf(null), isNull);
  });

  test('vacancy text: title, profession, company and city, link, footer', () {
    expect(
      vacancyShareText(ru, vacancy),
      'Ausbildung Koch (m/w/d)\n'
      'Koch/Köchin\n'
      'Hotel Atlantic, Hamburg\n'
      'https://www.arbeitsagentur.de/jobsuche/jobdetail/1\n'
      'Найдено в Jobstellen',
    );
    expect(vacancyShareText(de, vacancy), endsWith('Gefunden mit Jobstellen'));
  });

  test('company text prefers the website, else the first ad', () {
    final c = Company(
      id: 'ba:atlantic',
      name: 'Hotel Atlantic',
      website: 'hotel-atlantic.de',
      vacancies: [vacancy],
    );
    expect(
      companyShareText(ru, c),
      'Hotel Atlantic\nKoch/Köchin\nHamburg\nhttps://hotel-atlantic.de\n'
      'Найдено в Jobstellen',
    );
    final noSite = Company(
      id: 'x',
      name: 'Hotel Atlantic',
      vacancies: [vacancy],
    );
    expect(
      companyShareText(ru, noSite),
      contains('https://www.arbeitsagentur.de/jobsuche/jobdetail/1'),
    );
    const bare = Company(id: 'y', name: 'Bäckerei');
    expect(companyShareText(de, bare), 'Bäckerei\nGefunden mit Jobstellen');
  });

  Future<void> pumpButton(WidgetTester tester, ShareAction action) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [shareActionProvider.overrideWithValue(action)],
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
                onPressed: () => shareText(context, 'hello', subject: 'S'),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shareText hands the text to the share action', (tester) async {
    final shared = <(String, String?)>[];
    await pumpButton(tester, (text, {subject}) async {
      shared.add((text, subject));
    });
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(shared, [('hello', 'S')]);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('failure copies the text and says so', (tester) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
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
    await pumpButton(tester, (text, {subject}) async {
      throw UnsupportedError('no share');
    });
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(clipboard, 'hello');
    expect(
      find.text('Поделиться не удалось — текст скопирован'),
      findsOneWidget,
    );
  });
}
