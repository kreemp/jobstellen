/// User preferences, persisted in shared_preferences.
library;

import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const supportedAppLocales = [
  Locale('ru'),
  Locale('de'),
  Locale('en'),
  Locale('uk'),
];

const _maxRecent = 5;

/// The applicant's own details for Anschreiben; kept only on the device.
class SenderProfile {
  const SenderProfile({
    this.name = '',
    this.street = '',
    this.plzCity = '',
    this.phone = '',
    this.email = '',
  });

  final String name;
  final String street;

  /// "20095 Hamburg".
  final String plzCity;
  final String phone;
  final String email;

  bool get isEmpty =>
      name.trim().isEmpty &&
      street.trim().isEmpty &&
      plzCity.trim().isEmpty &&
      phone.trim().isEmpty &&
      email.trim().isEmpty;

  /// The place for the date line: [plzCity] without the PLZ.
  String get city => plzCity.replaceFirst(RegExp(r'^\s*\d{4,5}\s*'), '').trim();

  Map<String, String> toJson() => {
    'name': name,
    'street': street,
    'plzCity': plzCity,
    'phone': phone,
    'email': email,
  };

  factory SenderProfile.fromJson(Map<String, dynamic> j) {
    String s(String k) => j[k] is String ? j[k] as String : '';
    return SenderProfile(
      name: s('name'),
      street: s('street'),
      plzCity: s('plzCity'),
      phone: s('phone'),
      email: s('email'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SenderProfile &&
      other.name == name &&
      other.street == street &&
      other.plzCity == plzCity &&
      other.phone == phone &&
      other.email == email;

  @override
  int get hashCode => Object.hash(name, street, plzCity, phone, email);
}

class AppSettings {
  const AppSettings({
    this.locale,
    this.themeMode = ThemeMode.system,
    this.reduceMotion = false,
    this.recentQueries = const [],
    this.recentCities = const [],
    this.enabledSources = kAllSources,
    this.sender = const SenderProfile(),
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

  /// "Мои данные для писем".
  final SenderProfile sender;

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? reduceMotion,
    List<String>? recentQueries,
    List<CityPoint>? recentCities,
    Set<SourceKind>? enabledSources,
    SenderProfile? sender,
  }) => AppSettings(
    locale: locale,
    themeMode: themeMode ?? this.themeMode,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    recentQueries: recentQueries ?? this.recentQueries,
    recentCities: recentCities ?? this.recentCities,
    enabledSources: enabledSources ?? this.enabledSources,
    sender: sender ?? this.sender,
  );

  AppSettings withLocale(Locale? locale) => AppSettings(
    locale: locale,
    themeMode: themeMode,
    reduceMotion: reduceMotion,
    recentQueries: recentQueries,
    recentCities: recentCities,
    enabledSources: enabledSources,
    sender: sender,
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

/// The chosen locale, else the system one if the app has it, else German.
Locale resolveAppLocale(Locale? chosen, Locale system) =>
    chosen ??
    supportedAppLocales
        .where((l) => l.languageCode == system.languageCode)
        .firstOrNull ??
    const Locale('de');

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

  /// The sources the app knew when [kEnabledSources] was written: one added
  /// later starts switched on.
  static const kKnownSources = 'settings.knownSources';

  /// Sources up to v1.3, before [kKnownSources] existed.
  static const _sourcesBefore14 = {
    'ba',
    'arbeitnow',
    'osm',
    'ihk',
    'ausbildungde',
    'careers',
  };
  static const kSender = 'settings.sender';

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
      enabledSources: _decodeSources(
        p.getStringList(kEnabledSources),
        p.getStringList(kKnownSources),
      ),
      sender: _decodeSender(p.getString(kSender)),
    );
  }

  /// Unknown names are ignored; a missing value, or one without any vacancy
  /// source, means "all sources". Sources not in [known] (added in a later
  /// version) are on.
  static Set<SourceKind> _decodeSources(
    List<String>? names,
    List<String>? known,
  ) {
    if (names == null) return kAllSources;
    final knew = known?.toSet() ?? _sourcesBefore14;
    final set = {
      for (final k in SourceKind.values)
        if (names.contains(k.name) || !knew.contains(k.name)) k,
    };
    return set.any(kVacancySources.contains) ? set : kAllSources;
  }

  static SenderProfile _decodeSender(String? raw) {
    if (raw == null) return const SenderProfile();
    try {
      return SenderProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const SenderProfile();
    }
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
    _prefs.setStringList(kKnownSources, [
      for (final k in SourceKind.values) k.name,
    ]);
  }

  /// Saves the details for Anschreiben (trimmed).
  void setSender(SenderProfile sender) {
    final p = SenderProfile(
      name: sender.name.trim(),
      street: sender.street.trim(),
      plzCity: sender.plzCity.trim(),
      phone: sender.phone.trim(),
      email: sender.email.trim(),
    );
    state = state.copyWith(sender: p);
    _prefs.setString(kSender, jsonEncode(p.toJson()));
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
