/// Settings tab: language, theme, reduced motion, cache, data sources page,
/// version and the manual update check.
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/config.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/update_checker.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/features/hidden/hidden_companies.dart';
import 'package:jobstellen/features/letter/sender_profile_dialog.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The installed version; falls back to [appVersion] when it is unavailable.
final installedVersionProvider = FutureProvider<String>((ref) async {
  try {
    final v = (await PackageInfo.fromPlatform()).version;
    return v.isEmpty ? appVersion : v;
  } catch (_) {
    return appVersion;
  }
}, retry: (_, _) => null);

/// The platform whose installer the update dialog offers. Overridable in
/// tests.
final updatePlatformProvider = Provider<TargetPlatform>(
  (ref) => defaultTargetPlatform,
);

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _checking = false;

  Future<void> _clearCache() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.settingsClearCacheConfirmTitle),
        content: Text(l.settingsClearCacheConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.settingsClearCache),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await (await ref.read(cacheStoreProvider.future)).clear();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.settingsCacheCleared)));
    } catch (_) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.errorGeneric)));
    }
  }

  Future<void> _checkUpdates() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

    setState(() => _checking = true);
    UpdateInfo? info;
    String? message;
    try {
      final current = await ref.read(installedVersionProvider.future);
      info = await ref.read(updateCheckerProvider).check(current);
      if (info == null) message = l.updateUpToDate;
    } on UpdatesNotConfigured {
      message = l.updateNotConfigured;
    } on NoReleasesYet {
      message = l.updateNoReleases;
    } on UpdatesRateLimited {
      message = l.updateRateLimited;
    } on DioException {
      message = l.updateFailed;
    } catch (_) {
      message = l.updateFailed;
    }
    if (!mounted) return;
    setState(() => _checking = false);
    if (info != null) {
      await _showUpdate(info);
    } else if (message != null) {
      say(message);
    }
  }

  Future<void> _showUpdate(UpdateInfo info) {
    final l = context.l10n;
    final platform = ref.read(updatePlatformProvider);
    // Only absolute http(s) links from the release data are opened.
    final page =
        webUri(info.pageUrl.toString()) ??
        Uri.https('github.com', '/$githubOwner/$githubRepo/releases/latest');
    final (Uri? asset, bool needsAsset) = switch (platform) {
      TargetPlatform.android => (webUri(info.apkUrl?.toString()), true),
      TargetPlatform.windows => (webUri(info.exeUrl?.toString()), true),
      _ => (page, false),
    };
    final missing = needsAsset && asset == null;
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.updateAvailableTitle(info.version)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (info.notes.isNotEmpty) ...[
                Text(
                  l.updateChangelog,
                  style: dialogContext.textStyles.titleSmall,
                ),
                const SizedBox(height: AppTokens.spaceXs),
                Text(info.notes),
              ],
              if (missing) ...[
                const SizedBox(height: AppTokens.spaceMd),
                Text(l.updateNoAsset),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l.updateLater),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              openExternal(context, ref, missing ? page : asset!);
            },
            child: Text(missing ? l.updateOpenPage : l.updateDownload),
          ),
        ],
      ),
    );
  }

  Widget _sourceSwitch(
    AppLocalizations l,
    SourceKind s,
    Set<SourceKind> enabled,
    SettingsNotifier notifier,
  ) {
    final on = enabled.contains(s);
    final last =
        on &&
        kVacancySources.contains(s) &&
        !enabled.any((e) => e != s && kVacancySources.contains(e));
    final note = switch (s) {
      SourceKind.ihk ||
      SourceKind.ausbildungde ||
      SourceKind.azubi ||
      SourceKind.azubiyo => l.settingsSourceNoteScraped,
      SourceKind.osm => l.settingsSourceOsmNote,
      SourceKind.careers => l.settingsSourceCareersNote,
      _ => null,
    };
    final subtitle = last ? l.settingsSourceLastHint : note;
    return SwitchListTile(
      key: Key('settings.source.${s.name}'),
      contentPadding: EdgeInsets.zero,
      title: Text(sourceLabel(l, s)),
      subtitle: subtitle == null ? null : Text(subtitle),
      value: on,
      onChanged: last ? null : (v) => notifier.setSourceEnabled(s, v),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final version = ref.watch(installedVersionProvider).value ?? appVersion;
    final wide = MediaQuery.sizeOf(context).width >= AppTokens.railBreakpoint;
    final side = wide ? AppTokens.gutterWide : AppTokens.gutter;
    final c = context.colors;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l.settingsTitle),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppTokens.maxContentWidth,
          ),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              side,
              AppTokens.spaceSm,
              side,
              AppTokens.space3xl,
            ),
            children: [
              _Group(
                title: l.settingsLanguage,
                child: DropdownButtonFormField<String>(
                  key: const Key('settings.language'),
                  initialValue: settings.locale?.languageCode ?? 'system',
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.translate_rounded),
                  ),
                  items: [
                    for (final (code, name) in [
                      ('system', l.settingsLanguageSystem),
                      ('ru', l.languageRussian),
                      ('de', l.languageGerman),
                      ('en', l.languageEnglish),
                      ('uk', l.languageUkrainian),
                    ])
                      DropdownMenuItem(value: code, child: Text(name)),
                  ],
                  onChanged: (code) => notifier.setLocale(
                    code == null || code == 'system' ? null : Locale(code),
                  ),
                ),
              ),
              _Group(
                title: l.settingsTheme,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text(l.themeSystem),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(l.themeLight),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(l.themeDark),
                    ),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (s) => notifier.setThemeMode(s.first),
                ),
              ),
              _Group(
                title: l.settingsSourcesTitle,
                child: Column(
                  children: [
                    // Vacancy sources first, then company sites, then OSM.
                    for (final s in const [
                      SourceKind.ba,
                      SourceKind.arbeitnow,
                      SourceKind.ihk,
                      SourceKind.ausbildungde,
                      SourceKind.azubi,
                      SourceKind.azubiyo,
                      SourceKind.careers,
                      SourceKind.osm,
                    ])
                      _sourceSwitch(l, s, settings.enabledSources, notifier),
                  ],
                ),
              ),
              _Group(
                title: l.letterSenderTitle,
                child: ListTile(
                  key: const Key('settings.sender'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.badge_outlined),
                  title: Text(senderSummary(context, settings.sender)),
                  subtitle: Text(l.letterSenderHint),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => showSenderProfileDialog(context),
                ),
              ),
              _Group(
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.settingsReduceMotion),
                      subtitle: Text(l.settingsReduceMotionHint),
                      value: settings.reduceMotion,
                      onChanged: notifier.setReduceMotion,
                    ),
                    ListTile(
                      key: const Key('settings.hidden'),
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.visibility_off_outlined),
                      title: Text(l.hiddenTitle),
                      subtitle: Text(
                        l.hiddenCount(ref.watch(hiddenListProvider).length),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(AppRoutes.hidden),
                    ),
                    ListTile(
                      key: const Key('settings.sync'),
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.sync_alt_rounded),
                      title: Text(l.syncTitle),
                      subtitle: Text(l.syncSettingsHint),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(AppRoutes.sync),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.delete_sweep_outlined),
                      title: Text(l.settingsClearCache),
                      subtitle: Text(l.settingsClearCacheHint),
                      onTap: _clearCache,
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.info_outline_rounded),
                      title: Text(l.settingsAbout),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(AppRoutes.about),
                    ),
                  ],
                ),
              ),
              _Group(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.settingsVersion(version),
                      style: context.textStyles.bodyMedium!.copyWith(
                        color: c.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: _checking ? null : _checkUpdates,
                        icon: _checking
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.system_update_alt_rounded),
                        label: Text(
                          _checking ? l.updateChecking : l.settingsCheckUpdates,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: AppTokens.brLg,
        boxShadow: context.palette.cardShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Semantics(
                header: true,
                child: Text(
                  title!,
                  style: context.textStyles.titleSmall!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
            ],
            Material(
              type: MaterialType.transparency,
              child: SizedBox(width: double.infinity, child: child),
            ),
          ],
        ),
      ),
    ),
  );
}
