import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/data/sources/html_source.dart';
import 'package:jobstellen/data/sources/photon_client.dart';
import 'package:jobstellen/domain/models.dart';

const _hamburg = CityPoint(name: 'Hamburg', lat: 53.5511, lon: 9.9937);

class _FakePhoton implements PhotonClient {
  /// Text -> point; unknown texts geocode to the Hamburg centre.
  final points = <String, CityPoint?>{};
  final failing = <String>{};

  /// Texts whose geocoding never finishes.
  final hanging = <String>{};
  final calls = <String>[];
  int _inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<CityPoint?> geocode(String text) async {
    calls.add(text);
    if (hanging.contains(text)) return Completer<CityPoint?>().future;
    _inFlight++;
    if (_inFlight > maxInFlight) maxInFlight = _inFlight;
    try {
      await Future<void>.delayed(Duration.zero);
      if (failing.contains(text)) throw StateError('geocode failed');
      return points.containsKey(text) ? points[text] : _hamburg;
    } finally {
      _inFlight--;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakePhoton photon;

  setUp(() => photon = _FakePhoton());

  List<String> places(int n) => [for (var i = 1; i <= n; i++) 'Ort $i'];

  test('geocodes distinct non-empty queries in batches', () async {
    photon.points['Ort 2'] = null; // unknown to Photon
    final r = await geocodeWithBudget(photon, [
      ...places(6),
      'Ort 1',
      '',
    ], batch: 4);

    expect(photon.calls, places(6));
    expect(photon.maxInFlight, 4);
    expect(r.geocoded, isTrue);
    expect(r.points.keys, places(6));
    expect(r.points['Ort 1'], _hamburg);
    expect(r.points.containsKey('Ort 2'), isTrue);
    expect(r.points['Ort 2'], isNull);
  });

  test('a failure stops after its batch: geocoded is false', () async {
    photon.failing.add('Ort 2');
    final r = await geocodeWithBudget(photon, places(9), batch: 4);

    expect(photon.calls, places(4));
    expect(r.geocoded, isFalse);
    expect(r.points['Ort 1'], _hamburg);
    expect(r.points['Ort 2'], isNull);
    expect(r.points.containsKey('Ort 5'), isFalse);
  });

  test('the budget bounds the batch in flight: geocoded is false', () async {
    photon.hanging.add('Ort 3');
    final watch = Stopwatch()..start();
    final r = await geocodeWithBudget(
      photon,
      places(9),
      budget: const Duration(milliseconds: 100),
      batch: 4,
    );

    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    expect(r.geocoded, isFalse);
    expect(photon.calls, places(4));
    expect(r.points, isEmpty);
  });

  test('an exhausted budget skips the remaining batches', () async {
    final r = await geocodeWithBudget(photon, places(3), budget: Duration.zero);
    expect(r.geocoded, isFalse);
    expect(photon.calls, isEmpty);
    expect(r.points, isEmpty);
  });

  test('no queries: nothing to do, geocoded', () async {
    final r = await geocodeWithBudget(photon, ['', '']);
    expect(r.geocoded, isTrue);
    expect(photon.calls, isEmpty);
  });
}
