import 'package:flutter_test/flutter_test.dart';
import 'package:jobstellen/data/sources/transit_client.dart';

Map<String, Object?> leg(String mode, {String? line}) => {
  'mode': mode,
  'routeShortName': ?line,
};

void main() {
  group('nextCommuteArrival', () {
    test('a weekday evening gives 08:00 next morning (winter: 07:00 UTC)', () {
      // Wednesday 2026-12-02, 18:00 in Germany.
      expect(
        nextCommuteArrival(DateTime.utc(2026, 12, 2, 17)),
        DateTime.utc(2026, 12, 3, 7),
      );
    });

    test('early morning keeps the same day', () {
      expect(
        nextCommuteArrival(DateTime.utc(2026, 12, 3, 4)),
        DateTime.utc(2026, 12, 3, 7),
      );
    });

    test('Friday evening and the weekend give Monday', () {
      expect(
        nextCommuteArrival(DateTime.utc(2026, 12, 4, 18)),
        DateTime.utc(2026, 12, 7, 7),
      );
      expect(
        nextCommuteArrival(DateTime.utc(2026, 12, 5, 10)),
        DateTime.utc(2026, 12, 7, 7),
      );
    });

    test('summer time: 08:00 is 06:00 UTC', () {
      expect(
        nextCommuteArrival(DateTime.utc(2026, 7, 1, 12)),
        DateTime.utc(2026, 7, 2, 6),
      );
    });

    test('the weekend of the spring switch', () {
      // Saturday 2027-03-27 (winter) → Monday 2027-03-29 (summer time).
      expect(
        nextCommuteArrival(DateTime.utc(2027, 3, 27, 12)),
        DateTime.utc(2027, 3, 29, 6),
      );
    });
  });

  group('parseTransitPlan', () {
    test('takes the quickest itinerary and names its lines', () {
      final r = parseTransitPlan({
        'itineraries': [
          {
            'duration': 1380,
            'transfers': 1,
            'startTime': '2026-12-07T06:31:00Z',
            'legs': [
              leg('WALK'),
              leg('SUBWAY', line: 'U1'),
              leg('BUS', line: '19'),
              leg('WALK'),
            ],
          },
          {
            'duration': 1080,
            'transfers': 0,
            'startTime': '2026-12-07T06:38:00Z',
            'legs': [leg('WALK'), leg('BUS', line: '19'), leg('WALK')],
          },
        ],
        'direct': <Object?>[],
      })!;
      expect(r.minutes, 18);
      expect(r.transfers, 0);
      expect(r.lines, ['Bus 19']);
      expect(r.walkOnly, isFalse);
      expect(r.departure, DateTime.utc(2026, 12, 7, 6, 38));
    });

    test('a quicker direct walk wins', () {
      final r = parseTransitPlan({
        'itineraries': [
          {
            'duration': 900,
            'transfers': 0,
            'legs': [leg('WALK'), leg('TRAM', line: 'M4'), leg('WALK')],
          },
        ],
        'direct': [
          {
            'duration': 600,
            'legs': [leg('WALK')],
          },
        ],
      })!;
      expect(r.walkOnly, isTrue);
      expect(r.minutes, 10);
      expect(r.lines, isEmpty);
    });

    test('train numbers are dropped from line names', () {
      final r = parseTransitPlan({
        'itineraries': [
          {
            'duration': 4380,
            'transfers': 1,
            'legs': [
              leg('REGIONAL_RAIL', line: 'RE80 (11452)'),
              leg('BUS', line: '10'),
            ],
          },
        ],
      })!;
      expect(r.lines, ['RE80', 'Bus 10']);
    });

    test('nothing found gives null', () {
      expect(parseTransitPlan({'itineraries': [], 'direct': []}), isNull);
      expect(parseTransitPlan('oops'), isNull);
    });

    test('round-trips through JSON', () {
      const r = TransitRoute(
        minutes: 35,
        transfers: 1,
        lines: ['S3', 'Bus 5'],
        walkOnly: false,
      );
      final back = TransitRoute.fromJson(r.toJson());
      expect(back.minutes, 35);
      expect(back.lines, ['S3', 'Bus 5']);
    });
  });
}
