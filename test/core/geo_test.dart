import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/core/geo.dart';

void main() {
  test('haversine Hamburg-Berlin ~ 255 km', () {
    final d = haversineKm(53.5511, 9.9937, 52.52, 13.405);
    expect(d, closeTo(255, 5));
  });
}
