/// Opening links from the company page: website, vacancy, `tel:` and
/// `mailto:` all go to the external app; failures are reported in a
/// SnackBar.
library;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a URI outside the app; resolves to false when nothing handled it.
typedef LinkLauncher = Future<bool> Function(Uri uri);

/// Overridable in tests.
final linkLauncherProvider = Provider<LinkLauncher>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// Opens [uri] externally; shows "could not open the link" when that fails.
Future<void> openExternal(BuildContext context, WidgetRef ref, Uri uri) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final failed = context.l10n.linkOpenFailed;
  var ok = false;
  try {
    ok = await ref.read(linkLauncherProvider)(uri);
  } catch (_) {
    ok = false;
  }
  if (!ok) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failed)));
  }
}

/// Copies [text] and confirms with a SnackBar.
Future<void> copyToClipboard(BuildContext context, String text) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final copied = context.l10n.actionCopied;
  await Clipboard.setData(ClipboardData(text: text));
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(copied)));
}

/// A website as found in the data ("otto.de", "https://www.otto.de/") as an
/// http(s) URI; null when it cannot be one.
Uri? websiteUri(String? raw) {
  final s = raw?.trim() ?? '';
  if (s.isEmpty) return null;
  final withScheme = RegExp(r'^https?://', caseSensitive: false).hasMatch(s)
      ? s
      : 'https://$s';
  final uri = Uri.tryParse(withScheme);
  return uri == null || uri.host.isEmpty ? null : uri;
}

/// [raw] as an absolute http(s) URI; null for anything else (empty,
/// relative, other schemes).
Uri? webUri(String? raw) {
  final uri = Uri.tryParse(raw?.trim() ?? '');
  if (uri == null || uri.host.isEmpty) return null;
  return uri.isScheme('http') || uri.isScheme('https') ? uri : null;
}

/// "otto.de" for "https://www.otto.de/karriere".
String websiteHost(Uri uri) =>
    uri.host.startsWith('www.') ? uri.host.substring(4) : uri.host;

/// The external action of a contact: `tel:`, `mailto:` or the website;
/// null for a person's name.
Uri? contactUri(Contact c) => switch (c.kind) {
  ContactKind.phone =>
    c.normalizedValue.isEmpty
        ? null
        : Uri(scheme: 'tel', path: c.normalizedValue),
  ContactKind.email => Uri(scheme: 'mailto', path: c.value.trim()),
  ContactKind.website => websiteUri(c.value),
  ContactKind.person => null,
};
