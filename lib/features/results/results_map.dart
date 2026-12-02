/// The map view of the results: OSM tiles, clustered markers coloured by
/// rating, the search-radius circle and a mini card for the tapped company.
/// Built only while the "map" view is selected, so no tile is requested in
/// list mode.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/core/http.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/results/company_card.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Builds the tile layer. Tests override it with an empty widget so that no
/// HTTP request is made.
final mapTileLayerProvider = Provider<Widget Function()>(
  (ref) =>
      () => TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'de.jobstellen.app',
        // The same User-Agent as every other request of the app.
        tileProvider: NetworkTileProvider(
          headers: {'User-Agent': appUserAgent},
        ),
      ),
);

/// Marker colour: grey without vacancies (or without a score), otherwise by
/// stars: ≥ 4 green, ≥ 2.5 amber, below red. The OSM tiles are light in
/// every theme, so callers pass the saturated light palette ([mapPinPalette]).
Color markerColor(Company c, AppPalette p) {
  final score = c.score;
  if (!c.hasVacancies || score == null) return p.initiative;
  final stars = score.stars;
  if (stars >= 4) return p.ratingHigh;
  if (stars >= 2.5) return p.ratingMid;
  return p.ratingLow;
}

/// Pins sit on always-light tiles: the saturated light palette in both themes.
const mapPinPalette = AppPalette.light;

/// Dark outline that keeps every pin colour legible on the tiles.
const _pinOutline = Color(0xB30F172A);

const _pinSize = 40.0;
const _germany = LatLng(51.16, 10.45);

class ResultsMap extends ConsumerStatefulWidget {
  const ResultsMap({super.key, required this.companies});

  /// Every company of the result set; those without coordinates are counted
  /// in a chip instead of being drawn.
  final List<Company> companies;

  @override
  ConsumerState<ResultsMap> createState() => _ResultsMapState();
}

class _ResultsMapState extends ConsumerState<ResultsMap> {
  /// Selected company id. Pins listen to it themselves, so a selection does
  /// not touch [_markers] (which would re-cluster the layer).
  final _selectedId = ValueNotifier<String?>(null);

  /// Cached until the companies change.
  List<Marker>? _markers;
  List<Company>? _markersFor;
  List<Company> _placed = const [];

  @override
  void dispose() {
    _selectedId.dispose();
    super.dispose();
  }

  Company? get _selected {
    for (final c in widget.companies) {
      if (c.id == _selectedId.value) return c;
    }
    return null;
  }

  List<Marker> _buildMarkers(String Function(Company) label) {
    if (_markers != null && identical(_markersFor, widget.companies)) {
      return _markers!;
    }
    _markersFor = widget.companies;
    _placed = [
      for (final c in widget.companies)
        if (c.lat != null && c.lon != null) c,
    ];
    return _markers = [
      for (final c in _placed)
        Marker(
          key: ValueKey('marker-${c.id}'),
          point: LatLng(c.lat!, c.lon!),
          width: _pinSize,
          height: _pinSize,
          child: MapPin(
            key: Key('map.marker.${c.id}'),
            color: markerColor(c, mapPinPalette),
            selectedId: _selectedId,
            id: c.id,
            semanticLabel: label(c),
            onTap: () => setState(() => _selectedId.value = c.id),
          ),
        ),
    ];
  }

  MapOptions _options(SearchQuery? query, List<Company> placed) {
    void clear(TapPosition _, LatLng _) {
      if (_selectedId.value != null) setState(() => _selectedId.value = null);
    }

    const padding = EdgeInsets.all(32);
    final bounds = _initialBounds(query, placed);
    if (bounds == null) {
      final one = placed.length == 1
          ? LatLng(placed.first.lat!, placed.first.lon!)
          : null;
      return MapOptions(
        initialCenter: one ?? _germany,
        initialZoom: one == null ? 6 : 13,
        onTap: clear,
        interactionOptions: _interaction,
      );
    }
    return MapOptions(
      initialCameraFit: CameraFit.bounds(bounds: bounds, padding: padding),
      onTap: clear,
      interactionOptions: _interaction,
    );
  }

  static const _interaction = InteractionOptions(
    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
  );

  /// The radius circle around the searched city, else the markers.
  LatLngBounds? _initialBounds(SearchQuery? query, List<Company> placed) {
    if (query != null) {
      final r = query.radiusKm.toDouble();
      final dLat = r / 111.32;
      final dLon = r / (111.32 * math.cos(query.city.lat * math.pi / 180));
      return LatLngBounds(
        LatLng(query.city.lat - dLat, query.city.lon - dLon),
        LatLng(query.city.lat + dLat, query.city.lon + dLon),
      );
    }
    if (placed.length < 2) return null;
    return LatLngBounds.fromPoints([
      for (final c in placed) LatLng(c.lat!, c.lon!),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(lastQueryProvider);
    final tiles = ref.watch(mapTileLayerProvider);
    final p = context.palette;
    final l = context.l10n;
    final stars = NumberFormat('0.0', l.localeName);
    final markers = _buildMarkers(
      (c) => c.score == null
          ? c.name
          : '${c.name}, ${stars.format(c.score!.stars)}',
    );
    final placed = _placed;
    final skipped = widget.companies.length - placed.length;
    final selected = _selected;
    final moving = motionEnabled(context);

    final scheme = context.colors;
    return Stack(
      children: [
        FlutterMap(
          options: _options(query, placed),
          children: [
            tiles(),
            if (query != null)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: LatLng(query.city.lat, query.city.lon),
                    radius: query.radiusKm * 1000.0,
                    useRadiusInMeter: true,
                    color: scheme.primary.withValues(alpha: 0.08),
                    borderColor: scheme.primary.withValues(alpha: 0.6),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),
            MarkerClusterLayerWidget(
              options: MarkerClusterLayerOptions(
                markers: markers,
                maxClusterRadius: 60,
                size: const Size.square(44),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(48),
                centerMarkerOnClick: false,
                animationsOptions: moving
                    ? const AnimationsOptions()
                    : const AnimationsOptions(
                        zoom: Duration.zero,
                        fitBound: Duration.zero,
                        centerMarker: Duration.zero,
                        spiderfy: Duration.zero,
                      ),
                builder: (context, cluster) => _ClusterBubble(
                  count: cluster.length,
                  color: scheme.primary,
                  onColor: scheme.onPrimary,
                ),
              ),
            ),
            RichAttributionWidget(
              alignment: AttributionAlignment.bottomLeft,
              showFlutterMapAttribution: false,
              attributions: [
                TextSourceAttribution(
                  '© OpenStreetMap',
                  onTap: () => launchUrl(
                    Uri.parse('https://www.openstreetmap.org/copyright'),
                  ),
                ),
              ],
            ),
          ],
        ),
        if (skipped > 0)
          Positioned(
            top: AppTokens.spaceMd,
            left: AppTokens.spaceMd,
            child: Material(
              color: Theme.of(context).cardColor,
              elevation: 2,
              shape: const StadiumBorder(),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.spaceMd,
                  vertical: AppTokens.spaceXs + 2,
                ),
                child: Text(
                  l.mapNoCoords(skipped),
                  style: context.textStyles.labelMedium,
                ),
              ),
            ),
          ),
        Positioned(
          left: AppTokens.spaceMd,
          right: AppTokens.spaceMd,
          bottom: AppTokens.space2xl,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: AnimatedSwitcher(
                duration: fade(context, AppTokens.durMedium),
                switchInCurve: AppTokens.curveStandard,
                switchOutCurve: AppTokens.curveStandard,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: moving
                      ? SlideTransition(
                          position: animation.drive(
                            Tween(
                              begin: const Offset(0, 0.15),
                              end: Offset.zero,
                            ),
                          ),
                          child: child,
                        )
                      : child,
                ),
                child: selected == null
                    ? const SizedBox.shrink(key: ValueKey('none'))
                    : DecoratedBox(
                        key: ValueKey('mini-${selected.id}'),
                        decoration: BoxDecoration(
                          borderRadius: AppTokens.brLg,
                          boxShadow: p.raisedShadow,
                        ),
                        child: CompanyCard(
                          selected,
                          compact: true,
                          hero: false,
                          onTap: () =>
                              context.push(AppRoutes.company(selected.id)),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A teardrop-free, round pin: a coloured disc with a white ring.
class MapPin extends StatelessWidget {
  const MapPin({
    super.key,
    required this.color,
    required this.onTap,
    required this.semanticLabel,
    required this.id,
    required this.selectedId,
  });

  final Color color;
  final String id;
  final ValueListenable<String?> selectedId;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Align(
          alignment: Alignment.center,
          child: ValueListenableBuilder<String?>(
            valueListenable: selectedId,
            builder: (context, selected, _) {
              final size = selected == id ? 28.0 : 22.0;
              return AnimatedContainer(
                duration: fade(context, AppTokens.durFast),
                curve: AppTokens.curveStandard,
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: _pinOutline, width: 2),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ClusterBubble extends StatelessWidget {
  const _ClusterBubble({
    required this.count,
    required this.color,
    required this.onColor,
  });

  final int count;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: onColor.withValues(alpha: 0.85), width: 2.5),
      ),
      child: Center(
        child: Text(
          '$count',
          style: context.textStyles.labelLarge!.copyWith(
            color: onColor,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
