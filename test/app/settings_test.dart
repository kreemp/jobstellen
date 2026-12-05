import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> makeContainer({
  Map<String, Object> initial = const {},
  Locale system = const Locale('en', 'US'),
  bool resetPrefs = true,
}) async {
  if (resetPrefs) SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  return ProviderContainer.test(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      systemLocaleProvider.overrideWithValue(system),
    ],
  );
}

CityPoint city(String name, {String? plz}) =>
    CityPoint(name: name, plz: plz, lat: 53.55, lon: 10.0);

void main() {
  group('locale', () {
    test('en when system is en; de for an unsupported language', () async {
      final c = await makeContainer(system: const Locale('en', 'US'));
      expect(c.read(settingsProvider).locale, isNull);
      expect(c.read(appLocaleProvider), const Locale('en'));
      expect(c.read(contentLangProvider), 'en');
      expect(resolveAppLocale(null, const Locale('uk')), const Locale('uk'));
      expect(resolveAppLocale(null, const Locale('fr')), const Locale('de'));
    });

    test('ru when system ru', () async {
      final c = await makeContainer(system: const Locale('ru', 'RU'));
      expect(c.read(appLocaleProvider), const Locale('ru'));
      expect(c.read(contentLangProvider), 'ru');
    });

    test('de when system de', () async {
      final c = await makeContainer(system: const Locale('de', 'AT'));
      expect(c.read(appLocaleProvider), const Locale('de'));
    });

    test('chosen locale wins over system and persists', () async {
      final c = await makeContainer(system: const Locale('ru'));
      c.read(settingsProvider.notifier).setLocale(const Locale('de'));
      expect(c.read(appLocaleProvider), const Locale('de'));
      expect(c.read(contentLangProvider), 'de');

      final again = await makeContainer(
        system: const Locale('ru'),
        resetPrefs: false,
      );
      expect(again.read(settingsProvider).locale, const Locale('de'));

      again.read(settingsProvider.notifier).setLocale(null);
      final third = await makeContainer(
        system: const Locale('ru'),
        resetPrefs: false,
      );
      expect(third.read(settingsProvider).locale, isNull);
      expect(third.read(appLocaleProvider), const Locale('ru'));
    });

    test('unsupported stored locale is ignored', () async {
      final c = await makeContainer(initial: {'settings.locale': 'fr'});
      expect(c.read(settingsProvider).locale, isNull);
    });
  });

  group('persistence', () {
    test('settings persist reduceMotion', () async {
      final c = await makeContainer();
      expect(c.read(settingsProvider).reduceMotion, isFalse);
      c.read(settingsProvider.notifier).setReduceMotion(true);
      expect(c.read(settingsProvider).reduceMotion, isTrue);

      final again = await makeContainer(resetPrefs: false);
      expect(again.read(settingsProvider).reduceMotion, isTrue);
    });

    test('settings persist themeMode', () async {
      final c = await makeContainer();
      expect(c.read(settingsProvider).themeMode, ThemeMode.system);
      c.read(settingsProvider.notifier).setThemeMode(ThemeMode.dark);

      final again = await makeContainer(resetPrefs: false);
      expect(again.read(settingsProvider).themeMode, ThemeMode.dark);
    });

    test('recent queries: newest first, deduped, max 5', () async {
      final c = await makeContainer();
      final n = c.read(settingsProvider.notifier);
      for (final q in ['Koch', 'Bäcker', 'IT', 'Pflege', 'MFA', 'Tischler']) {
        n.addRecentQuery(q);
      }
      n.addRecentQuery('  pflege ');
      n.addRecentQuery('   ');
      expect(c.read(settingsProvider).recentQueries, [
        'pflege',
        'Tischler',
        'MFA',
        'IT',
        'Bäcker',
      ]);

      final again = await makeContainer(resetPrefs: false);
      expect(
        again.read(settingsProvider).recentQueries,
        c.read(settingsProvider).recentQueries,
      );
    });

    test('recent cities: newest first, deduped, max 5', () async {
      final c = await makeContainer();
      final n = c.read(settingsProvider.notifier);
      for (final name in ['Hamburg', 'Köln', 'Berlin', 'Bremen', 'Kiel']) {
        n.addRecentCity(city(name));
      }
      n.addRecentCity(city('Hamburg'));
      n.addRecentCity(city('Lübeck', plz: '23552'));
      expect(c.read(settingsProvider).recentCities.map((p) => p.name), [
        'Lübeck',
        'Hamburg',
        'Kiel',
        'Bremen',
        'Berlin',
      ]);

      final again = await makeContainer(resetPrefs: false);
      final restored = again.read(settingsProvider).recentCities;
      expect(restored.map((p) => p.name).toList(), [
        'Lübeck',
        'Hamburg',
        'Kiel',
        'Bremen',
        'Berlin',
      ]);
      expect(restored.first.plz, '23552');
    });

    test('corrupt stored values fall back to defaults', () async {
      final c = await makeContainer(
        initial: {
          'settings.themeMode': 'neon',
          'settings.recentCities': ['{not json', '{"name":"Kiel"}'],
        },
      );
      final s = c.read(settingsProvider);
      expect(s.themeMode, ThemeMode.system);
      expect(s.recentCities, isEmpty);
    });
  });

  group('enabledSources', () {
    test('default is all sources', () async {
      final c = await makeContainer();
      expect(c.read(settingsProvider).enabledSources, kAllSources);
    });

    test('enabledSources persists and ignores unknown names', () async {
      final c = await makeContainer();
      final n = c.read(settingsProvider.notifier);
      n.setSourceEnabled(SourceKind.ihk, false);
      n.setSourceEnabled(SourceKind.osm, false);
      expect(
        c.read(settingsProvider).enabledSources,
        kAllSources.difference({SourceKind.ihk, SourceKind.osm}),
      );
      final again = await makeContainer(resetPrefs: false);
      expect(
        again.read(settingsProvider).enabledSources,
        kAllSources.difference({SourceKind.ihk, SourceKind.osm}),
      );
      final withUnknown = await makeContainer(
        initial: {
          'settings.enabledSources': ['ba', 'futuresource', 'careers'],
        },
      );
      // Written by v1.3: the sources added since then are on.
      expect(withUnknown.read(settingsProvider).enabledSources, {
        SourceKind.ba,
        SourceKind.careers,
        SourceKind.azubi,
        SourceKind.azubiyo,
      });
    });

    test('a source switched off stays off; a newer source starts on', () async {
      final c = await makeContainer(
        initial: {
          'settings.enabledSources': ['ba', 'osm'],
          'settings.knownSources': [
            for (final k in SourceKind.values)
              if (k != SourceKind.azubiyo) k.name,
          ],
        },
      );
      expect(c.read(settingsProvider).enabledSources, {
        SourceKind.ba,
        SourceKind.osm,
        SourceKind.azubiyo,
      });
    });

    test('last vacancy source cannot be disabled', () async {
      final c = await makeContainer(
        initial: {
          'settings.enabledSources': ['ba', 'osm'],
          'settings.knownSources': [for (final k in SourceKind.values) k.name],
        },
      );
      final n = c.read(settingsProvider.notifier);
      n.setSourceEnabled(SourceKind.ba, false);
      expect(c.read(settingsProvider).enabledSources, {
        SourceKind.ba,
        SourceKind.osm,
      });
      n.setSourceEnabled(SourceKind.ihk, true);
      n.setSourceEnabled(SourceKind.ba, false);
      expect(c.read(settingsProvider).enabledSources, {
        SourceKind.ihk,
        SourceKind.osm,
      });
    });
  });
}
