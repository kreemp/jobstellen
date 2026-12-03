/// Shared pieces for vacancy sources that read public HTML pages.
library;

import 'dart:async';

import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:jobstellen/domain/models.dart';

/// The page no longer has the expected structure (for example the results
/// container is missing): the source is broken, not just empty.
class ParseFailed implements Exception {
  const ParseFailed(this.message);

  final String message;

  @override
  String toString() => 'ParseFailed: $message';
}

/// Runs requests to one site strictly one after another, each starting at
/// least [spacing] after the previous one ended (also across searches).
class SequentialGate {
  SequentialGate({
    this.spacing = const Duration(seconds: 1),
    this._delay = Future.delayed,
    this._now = DateTime.now,
  });

  final Duration spacing;
  final Future<void> Function(Duration) _delay;
  final DateTime Function() _now;

  /// End of the last request.
  DateTime? _last;
  Future<void> _tail = Future.value();

  Future<T> run<T>(Future<T> Function() request) {
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    return () async {
      try {
        await previous;
        final last = _last;
        if (last != null) {
          final wait = spacing - _now().difference(last);
          if (wait > Duration.zero) await _delay(wait);
        }
        try {
          return await request();
        } finally {
          _last = _now();
        }
      } finally {
        done.complete();
      }
    }();
  }
}

/// Geocodes the distinct, non-empty [queries] with [photon], [batch] at a
/// time, within [budget] overall: the deadline is checked before each batch
/// and bounds the batch in flight. A null point means unknown, failed or not
/// reached. After a batch with a failure (Photon unreachable) or when the
/// budget runs out, the rest is skipped and `geocoded` is false: the caller
/// must not cache such a degraded result.
Future<({Map<String, CityPoint?> points, bool geocoded})> geocodeWithBudget(
  PhotonClient photon,
  Iterable<String> queries, {
  Duration budget = const Duration(seconds: 6),
  int batch = 4,
}) async {
  final distinct = queries.where((q) => q.isNotEmpty).toSet().toList();
  final points = <String, CityPoint?>{};
  final watch = Stopwatch()..start();
  var geocoded = true;
  for (var i = 0; i < distinct.length; i += batch) {
    final left = budget - watch.elapsed;
    if (left <= Duration.zero) {
      geocoded = false;
      break;
    }
    final part = distinct.skip(i).take(batch).toList();
    final List<({CityPoint? point, bool failed})> results;
    try {
      results = await Future.wait(part.map((q) => _geocodeOne(photon, q)))
          .timeout(left);
    } on TimeoutException {
      geocoded = false;
      break;
    }
    for (var j = 0; j < part.length; j++) {
      points[part[j]] = results[j].point;
    }
    if (results.any((r) => r.failed)) {
      geocoded = false;
      break;
    }
  }
  return (points: points, geocoded: geocoded);
}

Future<({CityPoint? point, bool failed})> _geocodeOne(
  PhotonClient photon,
  String query,
) async {
  try {
    return (point: await photon.geocode(query), failed: false);
  } catch (_) {
    return (point: null, failed: true);
  }
}
