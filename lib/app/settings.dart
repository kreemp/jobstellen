/// User preferences, persisted in shared_preferences.
library;

import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const supportedAppLocales = [Locale('ru'), Locale('de')];

const _maxRecent = 5;

class AppSettings {
  const AppSettings({
    this.locale,
    this.themeMode = ThemeMode.system,
    this.reduceMotion = false,
    this.recentQueries = const [],
    this.recentCities = const [],
    this.enabledSources = kAllSources,
  });

  /// Chosen UI language; `null` follows the system.
  final Locale? locale;
  final ThemeMode themeMode;

  /// "Меньше анимаций": only short fades remain.
  final bool reduceMotion;

  /// Newest first, at most 5.
  final List<String> recentQueries;

  /// Newest first, at most 5.
  final List<CityPoint> recentCities;

  /// Sources asked for in a search (all by default).
  final Set<SourceKind> enabledSources;

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? reduceMotion,
    List<String>? recentQueries,
    List<CityPoint>? recentCities,
    Set<SourceKind>? enabledSources,
  }) => AppSettings(
    locale: locale,
    themeMode: themeMode ?? this.themeMode,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    recentQueries: recentQueries ?? this.recentQueries,
    recentCities: recentCities ?? this.recentCities,
    enabledSources: enabledSources ?? this.enabledSources,
  );

  AppSettings withLocale(Locale? locale) => AppSettings(
    locale: locale,
    themeMode: themeMode,
    reduceMotion: reduceMotion,
    recentQueries: recentQueries,
    recentCities: recentCities,
    enabledSources: enabledSources,
  );
}

/// Overridden in `main` (and tests) with a loaded instance, so settings are
/// available synchronously on the first frame.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError(
    'sharedPreferencesProvider must be overridden with a loaded instance',
  ),
);

/// The device locale. The app invalidates it when the system locale changes.
final systemLocaleProvider = Provider<Locale>(
  (ref) => PlatformDispatcher.instance.locale,
);

/// The chosen locale, else the system one if it is Russian, else German.
Locale resolveAppLocale(Locale? chosen, Locale system) =>
    chosen ??
    (system.languageCode == 'ru' ? const Locale('ru') : const Locale('de'));

/// Effective UI locale.
final appLocaleProvider = Provider<Locale>(
  (ref) => resolveAppLocale(
    ref.watch(settingsProvider.select((s) => s.locale)),
    ref.watch(systemLocaleProvider),
  ),
);

class SettingsNotifier extends Notifier<AppSettings> {
  static const kLocale = 'settings.locale';
  static const kThemeMode = 'settings.themeMode';
  static const kReduceMotion = 'settings.reduceMotion';
  static const kRecentQueries = 'settings.recentQueries';
  static const kRecentCities = 'settings.recentCities';
  static const kEnabledSources = 'settings.enabledSources';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppSettings build() {
    final p = ref.watch(sharedPreferencesProvider);
    final code = p.getString(kLocale);
    final mode = p.getString(kThemeMode);
    return AppSettings(
      locale: supportedAppLocales
          .where((l) => l.languageCode == code)
          .firstOrNull,
      themeMode:
          ThemeMode.values.where((m) => m.name == mode).firstOrNull ??
          ThemeMode.system,
      reduceMotion: p.getBool(kReduceMotion) ?? false,
      recentQueries: (p.getStringList(kRecentQueries) ?? const [])
          .take(_maxRecent)
          .toList(),
      recentCities: [
        for (final raw in p.getStringList(kRecentCities) ?? const <String>[])
          ?_decodeCity(raw),
      ].take(_maxRecent).toList(),
      enabledSources: _decodeSources(p.getStringList(kEnabledSources)),
    );
  }

  /// Unknown names are ignored; a missing value, or one without any vacancy
  /// source, means "all sources".
  static Set<SourceKind> _decodeSources(List<String>? names) {
    if (names == null) return kAllSources;
    final set = {
      for (final k in SourceKind.values)
        if (names.contains(k.name)) k,
    };
    return set.any(kVacancySources.contains) ? set : kAllSources;
  }

  static CityPoint? _decodeCity(String raw) {
    try {
      return CityPoint.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  void setLocale(Locale? locale) {
    state = state.withLocale(locale);
    if (locale == null) {
      _prefs.remove(kLocale);
    } else {
      _prefs.setString(kLocale, locale.languageCode);
    }
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    _prefs.setString(kThemeMode, mode.name);
  }

  void setReduceMotion(bool value) {
    state = state.copyWith(reduceMotion: value);
    _prefs.setBool(kReduceMotion, value);
  }

  /// Enables or disables [source]. Disabling the last remaining vacancy source
  /// (BA, Arbeitnow, IHK, ausbildung.de) is refused.
  void setSourceEnabled(SourceKind source, bool enabled) {
    final next = {...state.enabledSources};
    if (enabled) {
      next.add(source);
    } else {
      next.remove(source);
      if (!next.any(kVacancySources.contains)) return;
    }
    state = state.copyWith(enabledSources: next);
    _prefs.setStringList(kEnabledSources, [for (final k in next) k.name]);
  }

  /// Puts [query] first; a case-insensitive duplicate is replaced.
  void addRecentQuery(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    final list = [
      q,
      ...state.recentQueries.where((e) => e.toLowerCase() != q.toLowerCase()),
    ].take(_maxRecent).toList();
    state = state.copyWith(recentQueries: list);
    _prefs.setStringList(kRecentQueries, list);
  }

  /// Puts [city] first; an entry with the same name and PLZ is replaced.
  void addRecentCity(CityPoint city) {
    String id(CityPoint c) => '${c.name.toLowerCase()}|${c.plz ?? ''}';
    final list = [
      city,
      ...state.recentCities.where((c) => id(c) != id(city)),
    ].take(_maxRecent).toList();
    state = state.copyWith(recentCities: list);
    _prefs.setStringList(kRecentCities, [
      for (final c in list) jsonEncode(c.toJson()),
    ]);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
