import 'package:test/test.dart';
import 'package:travo_server/matching.dart';
import 'package:travo_server/models.dart';
import 'package:travo_server/seed_data.dart';

void main() {
  group('Corridor & direction matching', () {
    test('keeps driver within corridor when pickup precedes drop', () {
      final driver = Driver(
        id: 'd1',
        name: 'Test Driver',
        type: 'car',
        corridorIndex: 1,
        route: [
          kPlaces['Miyapur']!,
          kPlaces['Kondapur']!,
          kPlaces['Gachibowli']!,
        ],
        departureMinutes: 510, // 8:30 AM
        days: [0, 1, 2, 3, 4],
        reliability: 90,
        trips: 120,
        seats: 2,
        verified: true,
        isWoman: false,
      );

      final req = RideRequest(
        pickup: kPlaces['Miyapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 510,
        flexMinutes: 20,
        corridorKm: 1.5,
      );

      final match = evaluateDriverMatch(driver, req);
      expect(match, isNotNull);
      expect(match!.overlapRatio, closeTo(1.0, 0.05));
    });

    test('rejects driver going in reverse direction', () {
      final driver = Driver(
        id: 'd2',
        name: 'Reverse Driver',
        type: 'car',
        corridorIndex: 1,
        route: [
          kPlaces['Miyapur']!,
          kPlaces['Kondapur']!,
          kPlaces['Gachibowli']!,
        ],
        departureMinutes: 510,
        days: [0, 1, 2, 3, 4],
        reliability: 95,
        trips: 200,
        seats: 2,
        verified: true,
        isWoman: false,
      );

      final req = RideRequest(
        pickup: kPlaces['Gachibowli']!,
        drop: kPlaces['Miyapur']!,
        timeMinutes: 510,
        flexMinutes: 30,
      );

      expect(evaluateDriverMatch(driver, req), isNull);
    });

    test('rejects driver when pickup or drop is outside corridorKm', () {
      final driver = Driver(
        id: 'd3',
        name: 'Corridor 1',
        type: 'car',
        corridorIndex: 1,
        route: [
          kPlaces['Miyapur']!,
          kPlaces['Kondapur']!,
          kPlaces['Gachibowli']!,
        ],
        departureMinutes: 510,
        days: [0, 1, 2, 3, 4],
        reliability: 90,
        trips: 100,
        seats: 2,
        verified: true,
        isWoman: false,
      );

      final req = RideRequest(
        pickup: kPlaces['Uppal']!, // far away (> 1.5 km)
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 510,
        flexMinutes: 30,
        corridorKm: 1.5,
      );

      expect(evaluateDriverMatch(driver, req), isNull);
    });
  });

  group('Time window filter', () {
    test('rejects driver outside flexMinutes and accepts within flexMinutes', () {
      final driver = Driver(
        id: 'd4',
        name: 'Time Driver',
        type: 'car',
        corridorIndex: 1,
        route: [kPlaces['Miyapur']!, kPlaces['Gachibowli']!],
        departureMinutes: 510, // 8:30 AM at Miyapur
        days: [0, 1, 2, 3, 4],
        reliability: 88,
        trips: 80,
        seats: 2,
        verified: true,
        isWoman: false,
      );

      final tightReq = RideRequest(
        pickup: kPlaces['Miyapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 535, // 25 min diff
        flexMinutes: 15,
        maxWaitMinutes: 30,
      );
      expect(evaluateDriverMatch(driver, tightReq), isNull);

      final wideReq = RideRequest(
        pickup: kPlaces['Miyapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 535,
        flexMinutes: 25,
        maxWaitMinutes: 30,
      );
      final match = evaluateDriverMatch(driver, wideReq);
      expect(match, isNotNull);
      expect(match!.timeGapMinutes, equals(25));
    });
  });

  group('Score ordering', () {
    test('ranks higher reliability and closer time fit higher', () {
      final better = Driver(
        id: 'd_better',
        name: 'Better Driver',
        type: 'car',
        corridorIndex: 1,
        route: [kPlaces['Miyapur']!, kPlaces['Gachibowli']!],
        departureMinutes: 512, // 2 min gap
        days: [0, 1, 2, 3, 4],
        reliability: 97,
        trips: 300,
        seats: 2,
        verified: true,
        isWoman: false,
      );
      final weaker = Driver(
        id: 'd_weaker',
        name: 'Weaker Driver',
        type: 'bike',
        corridorIndex: 1,
        route: [kPlaces['Miyapur']!, kPlaces['Gachibowli']!],
        departureMinutes: 528, // 18 min gap
        days: [0, 2, 4], // fewer days
        reliability: 65,
        trips: 50,
        seats: 1,
        verified: false,
        isWoman: false,
      );

      final req = RideRequest(
        pickup: kPlaces['Miyapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 510,
        flexMinutes: 25,
        maxWaitMinutes: 30,
        type: 'any',
        days: [0, 1, 2, 3, 4],
      );

      final ranked = findTopMatches([weaker, better], req);
      expect(ranked.length, equals(2));
      expect(ranked.first.driver.id, equals('d_better'));
      expect(ranked[0].score, greaterThan(ranked[1].score));
      expect(ranked.first.reason, contains('Passes your pickup at'));
      expect(ranked.first.reason, contains('97% reliable over 300 trips'));
    });

    test('custom weights change ranking order between reliable and punctual drivers', () {
      final punctual = Driver(
        id: 'd_punctual',
        name: 'Punctual Driver',
        type: 'car',
        corridorIndex: 1,
        route: [kPlaces['Miyapur']!, kPlaces['Gachibowli']!],
        departureMinutes: 510, // 0 min gap
        days: [0, 1, 2, 3, 4],
        reliability: 65,
        trips: 60,
        seats: 2,
        verified: true,
        isWoman: false,
      );
      final reliable = Driver(
        id: 'd_reliable',
        name: 'Reliable Driver',
        type: 'car',
        corridorIndex: 1,
        route: [kPlaces['Miyapur']!, kPlaces['Gachibowli']!],
        departureMinutes: 530, // 20 min gap
        days: [0, 1, 2, 3, 4],
        reliability: 99,
        trips: 350,
        seats: 2,
        verified: true,
        isWoman: false,
      );

      final timeHeavy = RideRequest(
        pickup: kPlaces['Miyapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 510,
        flexMinutes: 25,
        maxWaitMinutes: 30,
        weights: const ScoreWeights(
          overlap: 10,
          timeFit: 70,
          reliability: 5,
          lowDetour: 5,
          rideType: 10,
          waitingTime: 0,
        ),
      );
      final relHeavy = RideRequest(
        pickup: kPlaces['Miyapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 510,
        flexMinutes: 25,
        maxWaitMinutes: 30,
        weights: const ScoreWeights(
          overlap: 10,
          timeFit: 5,
          reliability: 70,
          lowDetour: 5,
          rideType: 10,
          waitingTime: 0,
        ),
      );

      expect(
        findTopMatches([punctual, reliable], timeHeavy).first.driver.id,
        equals('d_punctual'),
      );
      expect(
        findTopMatches([punctual, reliable], relHeavy).first.driver.id,
        equals('d_reliable'),
      );
    });

    test('seed data produces 24 deterministic drivers across 6 corridors', () {
      final a = createSeedDrivers(seed: 42);
      final b = createSeedDrivers(seed: 42);
      expect(a.length, equals(24));
      expect(a.map((d) => d.id).toList(), equals(b.map((d) => d.id).toList()));
      expect(a.map((d) => d.corridorIndex).toSet(), equals({1, 2, 3, 4, 5, 6}));
    });
  });
}
