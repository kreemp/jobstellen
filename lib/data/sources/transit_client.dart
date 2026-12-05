/// Public transport travel time from Transitous (api.transitous.org), a
/// community-run, keyless MOTIS router over the German GTFS data (DELFI).
/// One request per company page, cached for a week.
library;

import 'package:dio/dio.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/core/http.dart';

/// The quickest connection that arrives by 08:00 on the next weekday.
class TransitRoute {
  const TransitRoute({
    required this.minutes,
    required this.transfers,
    required this.lines,
    required this.walkOnly,
    this.departure,
  });

  /// Door to door, walking included.
  final int minutes;
  final int transfers;

  /// Line names in order ("U1", "Bus 19", "RE7"); empty when walking only.
  final List<String> lines;

  /// No vehicle: walking is the quickest (the place is close).
  final bool walkOnly;

  /// Departure of the connection (UTC); null for walking.
  final DateTime? departure;

  Map<String, Object?> toJson() => {
    'minutes': minutes,
    'transfers': transfers,
    'lines': lines,
    'walkOnly': walkOnly,
    'departure': departure?.toIso8601String(),
  };

  factory TransitRoute.fromJson(Map<String, dynamic> j) => TransitRoute(
    minutes: j['minutes'] as int,
    transfers: j['transfers'] as int,
    lines: (j['lines'] as List).cast<String>(),
    walkOnly: j['walkOnly'] as bool,
    departure: j['departure'] == null
        ? null
        : DateTime.parse(j['departure'] as String),
  );
}

/// Last Sunday of [month] in [year], 01:00 UTC: the EU daylight saving
/// switch.
DateTime _euSwitch(int year, int month) {
  final last = DateTime.utc(year, month + 1, 0);
  return DateTime.utc(year, month, last.day - last.weekday % 7, 1);
}

/// 08:00 German time on the next weekday: [nowUtc]'s German date when it is a
/// weekday before 06:00 there, else a later day; in UTC.
DateTime nextCommuteArrival(DateTime nowUtc) {
  int offsetHours(DateTime utc) =>
      !utc.isBefore(_euSwitch(utc.year, 3)) &&
          utc.isBefore(_euSwitch(utc.year, 10))
      ? 2
      : 1;
  final local = nowUtc.add(Duration(hours: offsetHours(nowUtc)));
  var day = DateTime.utc(local.year, local.month, local.day);
  if (local.hour >= 6) day = day.add(const Duration(days: 1));
  while (day.weekday > DateTime.friday) {
    day = day.add(const Duration(days: 1));
  }
  // The offset of that morning (a DST switch may lie in between).
  final guess = DateTime.utc(day.year, day.month, day.day, 7);
  return DateTime.utc(day.year, day.month, day.day, 8 - offsetHours(guess));
}

class TransitClient {
  TransitClient(this._dio, this._cache);

  final Dio _dio;
  final CacheStore _cache;

  static const _base = 'https://api.transitous.org/api/v1/plan';
  static const _ttl = Duration(days: 7);
  static const _noRouteTtl = Duration(days: 1);

  /// The quickest public transport connection from the origin to the
  /// destination, arriving by 08:00 on the next weekday; null when there is
  /// none. Throws on network errors.
  Future<TransitRoute?> route({
    required double fromLat,
    required double fromLon,
    required double toLat,
    required double toLon,
    DateTime? now,
  }) async {
    String p(double lat, double lon) =>
        '${lat.toStringAsFixed(5)},${lon.toStringAsFixed(5)}';
    final key =
        'transit:v1:${fromLat.toStringAsFixed(3)},${fromLon.toStringAsFixed(3)}'
        '|${toLat.toStringAsFixed(3)},${toLon.toStringAsFixed(3)}';
    try {
      final cached = await _cache.getJson(key);
      if (cached is Map) {
        if (cached['none'] == true) return null;
        return TransitRoute.fromJson(cached.cast<String, dynamic>());
      }
    } catch (_) {
      // corrupt row: treat as miss
    }

    final arrival = nextCommuteArrival((now ?? DateTime.now()).toUtc());
    final data = await limitedRetry(
      () async => (await _dio.get<Object?>(
        _base,
        queryParameters: {
          'fromPlace': p(fromLat, fromLon),
          'toPlace': p(toLat, toLon),
          'time': arrival.toIso8601String(),
          'arriveBy': true,
          'numItineraries': 3,
        },
      )).data,
      attempts: 2,
      retryIf: isTransientDioError,
    );
    final route = parseTransitPlan(data);
    try {
      await _cache.putJson(
        key,
        route?.toJson() ?? {'none': true},
        route == null ? _noRouteTtl : _ttl,
      );
    } catch (_) {
      // a cache write failure must not discard a good result
    }
    return route;
  }
}

/// The quickest itinerary of a MOTIS `plan` response (fewer transfers on a
/// tie); a direct walk when there is no transit itinerary or the walk is
/// quicker. Null when the response has neither.
TransitRoute? parseTransitPlan(Object? data) {
  if (data is! Map) return null;
  TransitRoute? best;
  void consider(Object? it) {
    if (it is! Map) return;
    final seconds = (it['duration'] as num?)?.toInt();
    if (seconds == null) return;
    final legs = [
      for (final l in it['legs'] as List? ?? const [])
        if (l is Map) l,
    ];
    final rides = [
      for (final l in legs)
        if (l['mode'] != 'WALK') l,
    ];
    final route = TransitRoute(
      minutes: (seconds / 60).ceil(),
      transfers: rides.isEmpty
          ? 0
          : (it['transfers'] as num?)?.toInt() ?? rides.length - 1,
      lines: [for (final l in rides) _lineName(l)],
      walkOnly: rides.isEmpty,
      departure: rides.isEmpty
          ? null
          : DateTime.tryParse(it['startTime'] as String? ?? ''),
    );
    final b = best;
    if (b == null ||
        route.minutes < b.minutes ||
        (route.minutes == b.minutes && route.transfers < b.transfers)) {
      best = route;
    }
  }

  for (final it in data['itineraries'] as List? ?? const []) {
    consider(it);
  }
  for (final it in data['direct'] as List? ?? const []) {
    consider(it);
  }
  return best;
}

String _lineName(Map leg) {
  // Trains come as "RB31 (81613)": the train number is noise here.
  final short = ((leg['routeShortName'] as String?) ?? '')
      .replaceFirst(RegExp(r'\s*\(\d+\)$'), '')
      .trim();
  final mode = leg['mode'] as String? ?? '';
  if (short.isEmpty) return _modeName(mode);
  // "19" alone says little: "Bus 19"; "U1", "S3", "RE7" stay as they are.
  if (RegExp(r'^\d+$').hasMatch(short)) {
    final m = _modeName(mode);
    return m.isEmpty ? short : '$m $short';
  }
  return short;
}

String _modeName(String mode) => switch (mode) {
  'BUS' || 'COACH' => 'Bus',
  'TRAM' => 'Tram',
  'SUBWAY' || 'METRO' => 'U',
  'SUBURBAN' => 'S',
  'FERRY' => 'Fähre',
  'REGIONAL_RAIL' || 'REGIONAL_FAST_RAIL' => 'RB',
  'HIGHSPEED_RAIL' || 'LONG_DISTANCE' || 'NIGHT_RAIL' || 'RAIL' => 'Zug',
  _ => '',
};
