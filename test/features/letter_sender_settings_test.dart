import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/features/settings/settings_screen.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('settings edit "Мои данные для писем"', (tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer.test(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        installedVersionProvider.overrideWith((ref) async => '1.0.0'),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ru'),
          supportedLocales: supportedAppLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Мои данные для писем'), findsOneWidget);
    expect(find.text('Не заполнено'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings.sender')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('sender.name')),
      ' Lena Schulz ',
    );
    await tester.enterText(find.byKey(const Key('sender.street')), 'Weg 1');
    await tester.enterText(
      find.byKey(const Key('sender.plzCity')),
      '20095 Hamburg',
    );
    await tester.enterText(find.byKey(const Key('sender.phone')), '040 123');
    await tester.enterText(
      find.byKey(const Key('sender.email')),
      'lena@example.org',
    );
    await tester.tap(find.byKey(const Key('sender.save')));
    await tester.pumpAndSettle();

    expect(
      container.read(settingsProvider).sender,
      const SenderProfile(
        name: 'Lena Schulz',
        street: 'Weg 1',
        plzCity: '20095 Hamburg',
        phone: '040 123',
        email: 'lena@example.org',
      ),
    );
    expect(
      find.text('Lena Schulz · 20095 Hamburg · lena@example.org'),
      findsOneWidget,
    );

    // Persisted: a fresh notifier reads the same profile.
    final again = ProviderContainer.test(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    expect(again.read(settingsProvider).sender.city, 'Hamburg');
  });

  test('a broken stored profile falls back to empty', () async {
    SharedPreferences.setMockInitialValues({SettingsNotifier.kSender: '{oops'});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer.test(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    expect(c.read(settingsProvider).sender.isEmpty, isTrue);
  });
}
