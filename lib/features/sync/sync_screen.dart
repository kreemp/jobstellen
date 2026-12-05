/// Settings → "Transfer data": moves favorites, saved searches, hidden
/// companies, letter drafts and the sender details between two devices in
/// the same Wi-Fi. One shows a QR code, the other scans it (or, on a PC,
/// pastes the code); both end up with the data of both.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:jobstellen/features/hidden/hidden_companies.dart';
import 'package:jobstellen/features/saved/saved_searches.dart';
import 'package:jobstellen/features/sync/sync_bundle.dart';
import 'package:jobstellen/features/sync/sync_crypto.dart';
import 'package:jobstellen/features/sync/sync_transport.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Whether this platform has a QR scanner (the PC only shows the code).
bool get canScanSyncCode =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

enum _Stage { menu, host, scan, paste, working, done, failed }

class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  var _stage = _Stage.menu;
  SyncHost? _host;
  SyncStats? _stats;
  String? _error;
  final _paste = TextEditingController();
  String? _pasteError;
  var _scanned = false;

  /// The app's provider container: a transfer that is under way finishes
  /// even when the screen goes away (e.g. the Settings tab is tapped again).
  late ProviderContainer _container;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container = ProviderScope.containerOf(context, listen: false);
    // In a tab that is not shown: no camera, no open port.
    if (!TickerMode.valuesOf(context).enabled &&
        (_stage == _Stage.scan || _stage == _Stage.host)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _back();
      });
    }
  }

  @override
  void dispose() {
    // While an exchange runs the host finishes it and closes itself.
    if (_stage != _Stage.working) unawaited(_host?.close());
    _paste.dispose();
    super.dispose();
  }

  Future<SyncStore> _store() async =>
      SyncStore((await _container.read(cacheStoreProvider.future)).db);

  Future<Map<String, Object?>> _export() async =>
      (await _store()).export(_container.read(settingsProvider).sender);

  /// Merges [bundle] here and refreshes what is on screen elsewhere.
  Future<SyncStats> _import(Map<String, Object?> bundle) async {
    final c = _container;
    final (stats, sender) = await (await _store()).merge(
      bundle,
      c.read(settingsProvider).sender,
    );
    if (stats.sender) c.read(settingsProvider.notifier).setSender(sender);
    if (stats.favorites > 0) c.invalidate(favoritesProvider);
    if (stats.hidden > 0) c.invalidate(hiddenCompaniesProvider);
    if (stats.savedSearches > 0) c.invalidate(savedSearchesProvider);
    return stats;
  }

  void _set(_Stage stage, {SyncStats? stats, String? error}) {
    if (!mounted) return;
    setState(() {
      _stage = stage;
      _stats = stats;
      _error = error;
    });
  }

  String _failureText(AppLocalizations l, Object e) => switch (e) {
    SyncException(failure: SyncFailure.unreachable) => l.syncFailedUnreachable,
    SyncException(failure: SyncFailure.rejected) => l.syncFailedRejected,
    SyncException(failure: SyncFailure.incompatible) ||
    FormatException() => l.syncFailedIncompatible,
    TimeoutException() => l.syncFailedTimeout,
    _ => l.syncFailedBroken,
  };

  Future<void> _startHost() async {
    if (_stage != _Stage.menu) return; // a second tap during the fade
    final l = context.l10n;
    _set(_Stage.working);
    SyncStats? stats;
    final SyncHost? host;
    try {
      host = await SyncHost.start((guest) async {
        if (mounted) setState(() => _stage = _Stage.working);
        // Our data as it was, then theirs merged in: the guest merges ours.
        final mine = await _export();
        stats = await _import(guest);
        return mine;
      });
    } catch (e) {
      _set(_Stage.failed, error: l.syncFailedBroken);
      return;
    }
    if (host == null) {
      _set(_Stage.failed, error: l.syncNoNetwork);
      return;
    }
    if (!mounted) {
      unawaited(host.close());
      return;
    }
    _host = host;
    _set(_Stage.host);
    try {
      await host.done;
      _set(_Stage.done, stats: stats);
    } catch (e) {
      if (_host != host) return; // closed by leaving the stage
      _set(_Stage.failed, error: _failureText(l, e));
    } finally {
      if (_host == host) _host = null;
    }
  }

  Future<void> _runGuest(SyncInvite invite) async {
    if (_stage != _Stage.scan && _stage != _Stage.paste) return;
    final l = context.l10n;
    _set(_Stage.working);
    try {
      final theirs = await syncWithHost(invite, await _export());
      _set(_Stage.done, stats: await _import(theirs));
    } catch (e) {
      _set(_Stage.failed, error: _failureText(l, e));
    }
  }

  void _onScan(BarcodeCapture capture) {
    if (_scanned) return;
    for (final b in capture.barcodes) {
      final invite = SyncInvite.parse(b.rawValue ?? '');
      if (invite != null) {
        _scanned = true;
        unawaited(_runGuest(invite));
        return;
      }
    }
  }

  void _submitPaste() {
    final invite = SyncInvite.parse(_paste.text);
    if (invite == null) {
      setState(() => _pasteError = context.l10n.syncPasteInvalid);
      return;
    }
    unawaited(_runGuest(invite));
  }

  /// From the menu to scanning or pasting (not while another stage fades in).
  void _open(_Stage stage) {
    if (_stage != _Stage.menu) return;
    setState(() {
      _scanned = false;
      _stage = stage;
    });
  }

  void _back() {
    final host = _host;
    _host = null;
    unawaited(host?.close());
    setState(() {
      _stage = _Stage.menu;
      _scanned = false;
      _pasteError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final wide = MediaQuery.sizeOf(context).width >= AppTokens.railBreakpoint;
    final side = wide ? AppTokens.gutterWide : AppTokens.gutter;
    final busy = _stage == _Stage.working;

    return PopScope(
      canPop: _stage == _Stage.menu || _stage == _Stage.done,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) _back();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l.syncTitle)),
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
                AnimatedSwitcher(
                  duration: AppTokens.durMedium,
                  switchInCurve: AppTokens.curveEnter,
                  switchOutCurve: AppTokens.curveExit,
                  child: KeyedSubtree(
                    key: ValueKey(_stage),
                    child: switch (_stage) {
                      _Stage.menu => _menu(l),
                      _Stage.host => _hostView(l),
                      _Stage.scan => _scanView(l),
                      _Stage.paste => _pasteView(l),
                      _Stage.working => _workingView(l),
                      _Stage.done => _doneView(l),
                      _Stage.failed => _failedView(l),
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _muted(String text) => Text(
    text,
    style: context.textStyles.bodyMedium!.copyWith(
      color: context.colors.onSurfaceVariant,
    ),
  );

  Widget _menu(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _muted(l.syncIntro),
      const SizedBox(height: AppTokens.spaceLg),
      _ActionCard(
        key: const Key('sync.show'),
        icon: Icons.qr_code_2_rounded,
        title: l.syncShowCode,
        subtitle: l.syncShowCodeHint,
        onTap: _startHost,
      ),
      const SizedBox(height: AppTokens.spaceMd),
      if (canScanSyncCode)
        _ActionCard(
          key: const Key('sync.scan'),
          icon: Icons.qr_code_scanner_rounded,
          title: l.syncScan,
          subtitle: l.syncScanHint,
          onTap: () => _open(_Stage.scan),
        ),
      if (canScanSyncCode)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('sync.pasteInstead'),
            onPressed: () => _open(_Stage.paste),
            icon: const Icon(Icons.content_paste_rounded, size: 18),
            label: Text(l.syncPaste),
          ),
        )
      else
        _ActionCard(
          key: const Key('sync.paste'),
          icon: Icons.content_paste_rounded,
          title: l.syncPaste,
          subtitle: l.syncPasteHint,
          onTap: () => _open(_Stage.paste),
        ),
      const SizedBox(height: AppTokens.spaceLg),
      _muted(l.syncSameWifi),
    ],
  );

  Widget _hostView(AppLocalizations l) {
    final code = _host?.invite.encode() ?? '';
    return Column(
      children: [
        _muted(l.syncHostHint),
        const SizedBox(height: AppTokens.spaceLg),
        DecoratedBox(
          decoration: const BoxDecoration(
            // The code stays dark on white in both themes, for the camera.
            color: Colors.white,
            borderRadius: AppTokens.brLg,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            child: QrImageView(
              key: const Key('sync.qr'),
              data: code,
              size: 240,
              padding: EdgeInsets.zero,
              backgroundColor: Colors.white,
              errorCorrectionLevel: QrErrorCorrectLevel.M,
              semanticsLabel: l.syncShowCode,
            ),
          ),
        ),
        const SizedBox(height: AppTokens.spaceLg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppTokens.spaceMd),
            Text(l.syncWaiting),
          ],
        ),
        const SizedBox(height: AppTokens.spaceSm),
        TextButton.icon(
          key: const Key('sync.copy'),
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            await Clipboard.setData(ClipboardData(text: code));
            messenger.showSnackBar(SnackBar(content: Text(l.syncCodeCopied)));
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: Text(l.syncCopyCode),
        ),
        if (defaultTargetPlatform == TargetPlatform.windows) ...[
          const SizedBox(height: AppTokens.spaceSm),
          _muted(l.syncFirewallHint),
        ],
        const SizedBox(height: AppTokens.spaceSm),
        TextButton(onPressed: _back, child: Text(l.actionCancel)),
      ],
    );
  }

  Widget _scanView(AppLocalizations l) => Column(
    children: [
      _muted(l.syncScanAim),
      const SizedBox(height: AppTokens.spaceLg),
      ClipRRect(
        borderRadius: AppTokens.brLg,
        child: SizedBox.square(
          dimension: 300,
          child: MobileScanner(
            onDetect: _onScan,
            errorBuilder: (context, error) => ColoredBox(
              color: context.colors.surfaceContainerHighest,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.spaceLg),
                  child: Text(
                    error.errorCode == MobileScannerErrorCode.permissionDenied
                        ? l.syncCameraDenied
                        : l.syncCameraFailed,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: AppTokens.spaceLg),
      TextButton(onPressed: _back, child: Text(l.actionCancel)),
    ],
  );

  Widget _pasteView(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _muted(l.syncPasteHelp),
      const SizedBox(height: AppTokens.spaceLg),
      TextField(
        key: const Key('sync.pasteField'),
        controller: _paste,
        autofocus: true,
        decoration: InputDecoration(
          labelText: l.syncPasteLabel,
          errorText: _pasteError,
          suffixIcon: IconButton(
            tooltip: l.syncPaste,
            icon: const Icon(Icons.content_paste_rounded),
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              if (data?.text != null) _paste.text = data!.text!.trim();
            },
          ),
        ),
        onChanged: (_) {
          if (_pasteError != null) setState(() => _pasteError = null);
        },
        onSubmitted: (_) => _submitPaste(),
      ),
      const SizedBox(height: AppTokens.spaceLg),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(onPressed: _back, child: Text(l.actionCancel)),
          const SizedBox(width: AppTokens.spaceSm),
          FilledButton(
            key: const Key('sync.connect'),
            onPressed: _submitPaste,
            child: Text(l.syncConnect),
          ),
        ],
      ),
    ],
  );

  Widget _workingView(AppLocalizations l) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppTokens.space3xl),
    child: Column(
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: AppTokens.spaceLg),
        Text(l.syncWorking),
      ],
    ),
  );

  Widget _doneView(AppLocalizations l) {
    final s = _stats ?? const SyncStats();
    final t = context.textStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.check_circle_rounded, color: context.colors.primary),
            const SizedBox(width: AppTokens.spaceMd),
            Text(
              l.syncDone,
              key: const Key('sync.done'),
              style: t.titleMedium!.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceMd),
        if (s.isEmpty)
          _muted(l.syncNothingNew)
        else ...[
          _muted(l.syncReceived),
          const SizedBox(height: AppTokens.spaceSm),
          if (s.favorites > 0) Text('• ${l.syncStatFavorites(s.favorites)}'),
          if (s.savedSearches > 0)
            Text('• ${l.syncStatSearches(s.savedSearches)}'),
          if (s.hidden > 0) Text('• ${l.syncStatHidden(s.hidden)}'),
          if (s.letters > 0) Text('• ${l.syncStatLetters(s.letters)}'),
          if (s.sender) Text('• ${l.syncStatSender}'),
        ],
        const SizedBox(height: AppTokens.spaceSm),
        _muted(l.syncBothHint),
        const SizedBox(height: AppTokens.spaceLg),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: Text(l.syncClose),
          ),
        ),
      ],
    );
  }

  Widget _failedView(AppLocalizations l) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, color: context.colors.error),
          const SizedBox(width: AppTokens.spaceMd),
          Expanded(child: Text(_error ?? l.syncFailedBroken)),
        ],
      ),
      const SizedBox(height: AppTokens.spaceLg),
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton(onPressed: _back, child: Text(l.syncTryAgain)),
      ),
    ],
  );
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: AppTokens.brLg,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: AppTokens.brMd,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.spaceMd),
                  child: Icon(icon, color: c.onPrimaryContainer, size: 28),
                ),
              ),
              const SizedBox(width: AppTokens.spaceLg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.textStyles.titleMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceXs),
                    Text(
                      subtitle,
                      style: context.textStyles.bodyMedium!.copyWith(
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
