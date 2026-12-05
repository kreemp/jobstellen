/// "Getting there": public transport time from the user's address (from
/// "My details for letters") or, without one, from the search centre to the
/// company, arriving by 08:00 on a weekday. One Transitous request when the
/// company page opens; a link opens the full route in a maps app.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/sources/transit_client.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// Where the trip starts.
class CommuteOrigin {
  const CommuteOrigin({
    required this.lat,
    required this.lon,
    required this.label,
    required this.home,
  });

  final double lat;
  final double lon;

  /// The address or the search city.
  final String label;

  /// From the user's own address (else from the search centre).
  final bool home;

  @override
  bool operator ==(Object other) =>
      other is CommuteOrigin &&
      other.lat == lat &&
      other.lon == lon &&
      other.home == home &&
      other.label == label;

  @override
  int get hashCode => Object.hash(lat, lon, home, label);
}

final transitClientProvider = FutureProvider<TransitClient>(
  (ref) async => TransitClient(
    ref.watch(dioProvider),
    await ref.watch(cacheStoreProvider.future),
  ),
  retry: (_, _) => null,
);

/// The user's address geocoded by Photon when it has a town, else the
/// centre of the last search; null without either. Resolved again for each
/// company page (the geocode is cached), so a failed geocode is retried.
final commuteOriginProvider = FutureProvider.autoDispose<CommuteOrigin?>((
  ref,
) async {
  final sender = ref.watch(settingsProvider.select((s) => s.sender));
  final street = sender.street.trim(), town = sender.plzCity.trim();
  if (town.isNotEmpty) {
    final address = [street, town].where((s) => s.isNotEmpty).join(', ');
    try {
      final photon = await ref.watch(photonClientProvider.future);
      final p = await photon.geocode(address);
      if (p != null) {
        return CommuteOrigin(
          lat: p.lat,
          lon: p.lon,
          label: address,
          home: true,
        );
      }
    } catch (_) {
      // fall back to the search centre
    }
  }
  final city = ref.watch(lastQueryProvider)?.city;
  if (city == null) return null;
  return CommuteOrigin(
    lat: city.lat,
    lon: city.lon,
    label: city.name,
    home: false,
  );
}, retry: (_, _) => null);

/// The route to a destination `(lat, lon)` from [commuteOriginProvider].
final commuteProvider = FutureProvider.autoDispose
    .family<TransitRoute?, (double, double)>((ref, to) async {
      final origin = await ref.watch(commuteOriginProvider.future);
      if (origin == null) return null;
      final client = await ref.watch(transitClientProvider.future);
      return client.route(
        fromLat: origin.lat,
        fromLon: origin.lon,
        toLat: to.$1,
        toLon: to.$2,
      );
    }, retry: (_, _) => null);

/// Google Maps directions by public transport (opens the maps app where
/// one is installed).
Uri transitDirectionsUri(CommuteOrigin? from, double toLat, double toLon) =>
    Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      if (from != null) 'origin': '${from.lat},${from.lon}',
      'destination': '$toLat,$toLon',
      'travelmode': 'transit',
    });

/// "35 мин" / "1 ч 05 мин".
String commuteDuration(AppLocalizations l, int minutes) => minutes < 60
    ? l.commuteMinutes(minutes)
    : l.commuteHours(minutes ~/ 60, (minutes % 60).toString().padLeft(2, '0'));

/// "35 мин · 1 пересадка" / "12 мин пешком".
String commuteSummary(AppLocalizations l, TransitRoute r) => r.walkOnly
    ? l.commuteWalk(commuteDuration(l, r.minutes))
    : [
        commuteDuration(l, r.minutes),
        r.transfers == 0 ? l.commuteDirect : l.commuteTransfers(r.transfers),
      ].join(' · ');

class CommuteCard extends ConsumerWidget {
  const CommuteCard({super.key, required this.lat, required this.lon});

  final double lat;
  final double lon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final origin = ref.watch(commuteOriginProvider);
    final route = ref.watch(commuteProvider((lat, lon)));
    final from = origin.value;
    final muted = t.bodySmall!.copyWith(color: c.onSurfaceVariant);

    final Widget main;
    if (origin.isLoading || route.isLoading) {
      main = Row(
        children: [
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: AppTokens.spaceMd),
          Text(l.commuteLoading, style: t.bodyMedium),
        ],
      );
    } else if (from == null) {
      main = Text(l.commuteNoOrigin, style: t.bodyMedium);
    } else if (route.hasError) {
      main = Text(l.commuteFailed, style: t.bodyMedium);
    } else if (route.value == null) {
      main = Text(l.commuteNone, style: t.bodyMedium);
    } else {
      final r = route.value!;
      main = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            commuteSummary(l, r),
            key: const Key('commute.summary'),
            style: t.titleMedium!.copyWith(fontWeight: FontWeight.w700),
          ),
          if (r.lines.isNotEmpty) ...[
            const SizedBox(height: AppTokens.spaceXs),
            Wrap(
              spacing: AppTokens.spaceXs,
              runSpacing: AppTokens.spaceXs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (i, line) in r.lines.indexed) ...[
                  if (i > 0)
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: c.onSurfaceVariant,
                    ),
                  _LineChip(line),
                ],
              ],
            ),
          ],
        ],
      );
    }

    return DecoratedBox(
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.directions_transit_rounded, color: c.primary),
                const SizedBox(width: AppTokens.spaceMd),
                Expanded(
                  child: AnimatedSize(
                    duration: AppTokens.durMedium,
                    curve: AppTokens.curveStandard,
                    alignment: Alignment.topLeft,
                    child: main,
                  ),
                ),
              ],
            ),
            if (from != null) ...[
              const SizedBox(height: AppTokens.spaceSm),
              Text(
                from.home
                    ? l.commuteFromHome(from.label)
                    : l.commuteFromCenter(from.label),
                style: muted,
              ),
              Text(l.commuteArrival, style: muted),
            ],
            const SizedBox(height: AppTokens.spaceSm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('commute.open'),
                onPressed: () => openExternal(
                  context,
                  ref,
                  transitDirectionsUri(from, lat, lon),
                ),
                icon: const Icon(Icons.map_outlined, size: 18),
                label: Text(l.commuteOpenRoute),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LineChip extends StatelessWidget {
  const _LineChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.primaryContainer,
      borderRadius: const BorderRadius.all(Radius.circular(AppTokens.radiusXs)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceSm,
        vertical: 2,
      ),
      child: Text(
        text,
        style: context.textStyles.labelMedium!.copyWith(
          color: context.colors.onPrimaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
