/// "Поделиться": a company or a vacancy as short text through the system
/// share sheet; where that is unavailable the text is copied instead.
library;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Shares [text] (with an optional [subject] for mail apps). Throws when the
/// platform cannot share.
typedef ShareAction = Future<void> Function(String text, {String? subject});

/// Overridable in tests (no platform channel there).
final shareActionProvider = Provider<ShareAction>(
  (ref) => (text, {subject}) async {
    final result = await SharePlus.instance.share(
      ShareParams(text: text, subject: subject),
    );
    if (result.status == ShareResultStatus.unavailable) {
      throw StateError('share unavailable');
    }
  },
);

/// Opens the share sheet for [text]; on failure copies it and says so.
Future<void> shareText(
  BuildContext context,
  String text, {
  String? subject,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final copied = context.l10n.shareCopied;
  final share = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(shareActionProvider);
  try {
    await share(text, subject: subject);
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(copied)));
  }
}

/// "22179 Hamburg" in an address → "Hamburg"; null when there is no PLZ.
String? cityOf(String? address) {
  final m = RegExp(r'\b\d{5}\s+([^,\d][^,]*)').firstMatch(address ?? '');
  final city = m?.group(1)?.trim();
  return city == null || city.isEmpty ? null : city;
}

/// Name, professions, city, link (website, else the first ad) and the
/// "found with Jobstellen" line.
String companyShareText(AppLocalizations l, Company c) {
  final professions = <String>{
    for (final v in c.vacancies)
      if (v.profession?.trim() case final p? when p.isNotEmpty) p,
  }.take(3);
  final link =
      websiteUri(c.website ?? c.info?.website) ??
      c.vacancies.map((v) => webUri(v.url)).nonNulls.firstOrNull;
  return [
    c.name.trim(),
    if (professions.isNotEmpty) professions.join(', '),
    ?(cityOf(c.address) ??
        c.vacancies.map((v) => cityOf(v.address)).nonNulls.firstOrNull),
    if (link != null) link.toString(),
    l.shareFooter,
  ].join('\n');
}

/// Title, profession, company and city, the ad's link and the footer.
String vacancyShareText(AppLocalizations l, Vacancy v) {
  final profession = v.profession?.trim();
  final city = cityOf(v.address);
  final link = webUri(v.url);
  return [
    v.title.trim(),
    if (profession != null && profession.isNotEmpty && profession != v.title)
      profession,
    [v.companyName.trim(), ?city].where((s) => s.isNotEmpty).join(', '),
    if (link != null) link.toString(),
    l.shareFooter,
  ].join('\n');
}
