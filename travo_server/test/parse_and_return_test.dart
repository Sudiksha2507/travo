import 'package:test/test.dart';
import 'package:travo_server/matching.dart';
import 'package:travo_server/models.dart';
import 'package:travo_server/nl_parser.dart';
import 'package:travo_server/seed_data.dart';

void main() {
  group('Natural language parser', () {
    test('parses places, time, daily schedule, and produces Understood line', () {
      final parsed = parseNaturalLanguageRequest(
        'Need a ride from Medchal to Gachibowli at 9 AM daily',
      );
      expect(parsed.request.pickup.name, equals('Medchal'));
      expect(parsed.request.drop.name, equals('Gachibowli'));
      expect(parsed.request.timeMinutes, equals(540));
      expect(parsed.request.days, equals([0, 1, 2, 3, 4, 5]));
      expect(parsed.understood, startsWith('Understood:'));
      expect(parsed.understood, contains('Medchal → Gachibowli'));
    });

    test('parses car/bike, flex minutes, return time, and safety flags', () {
      final parsed = parseNaturalLanguageRequest(
        'Verified women car from Kondapur to Gachibowli at 8:45 AM 15 min Mon Wed Fri return 6:15 PM',
      );
      expect(parsed.request.pickup.name, equals('Kondapur'));
      expect(parsed.request.drop.name, equals('Gachibowli'));
      expect(parsed.request.timeMinutes, equals(525));
      expect(parsed.request.flexMinutes, equals(15));
      expect(parsed.request.type, equals('car'));
      expect(parsed.request.days, equals([0, 2, 4]));
      expect(parsed.request.returnTimeMinutes, equals(1095));
      expect(parsed.request.womenOnly, isTrue);
      expect(parsed.request.verifiedOnly, isTrue);
    });
  });

  group('Return trip and safety filters', () {
    test('prefers same driver on reverse route ~9 hours later', () {
      final drivers = [
        Driver(
          id: 'd_same',
          name: 'Sneha Reddy',
          type: 'car',
          corridorIndex: 1,
          route: [
            kPlaces['Miyapur']!,
            kPlaces['Kondapur']!,
            kPlaces['Gachibowli']!,
          ],
          departureMinutes: 540, // 9:00 AM -> evening 18:00 (1080)
          days: [0, 1, 2, 3, 4],
          reliability: 95,
          trips: 220,
          seats: 2,
          verified: true,
          isWoman: true,
        ),
        Driver(
          id: 'd_other',
          name: 'Arjun Nair',
          type: 'car',
          corridorIndex: 1,
          route: [
            kPlaces['Miyapur']!,
            kPlaces['Kondapur']!,
            kPlaces['Gachibowli']!,
          ],
          departureMinutes: 545,
          days: [0, 1, 2, 3, 4],
          reliability: 88,
          trips: 110,
          seats: 2,
          verified: false,
          isWoman: false,
        ),
      ];

      final req = RideRequest(
        pickup: kPlaces['Miyapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 540,
        flexMinutes: 25,
        returnTimeMinutes: 1080,
        womenOnly: true,
        verifiedOnly: true,
      );

      final morning = findTopMatches(drivers, req);
      expect(morning.length, equals(1));
      expect(morning.first.driver.id, equals('d_same'));

      final ret = findReturnMatch(
        drivers,
        req,
        morningBest: morning.first,
      );
      expect(ret.sameReturnDriver, isTrue);
      expect(ret.returnMatch, isNotNull);
      expect(ret.returnMatch!.driver.id, equals('d_same'));
    });

    test('reports clearly when morning partner is not free for return window', () {
      final drivers = [
        Driver(
          id: 'd_morning',
          name: 'Ravi Kumar',
          type: 'car',
          corridorIndex: 1,
          route: [kPlaces['Miyapur']!, kPlaces['Gachibowli']!],
          departureMinutes: 460, // 7:40 AM -> evening 16:40 (1000)
          days: [0, 1, 2, 3, 4],
          reliability: 92,
          trips: 150,
          seats: 2,
          verified: true,
          isWoman: false,
        ),
        Driver(
          id: 'd_evening',
          name: 'Priya Sharma',
          type: 'car',
          corridorIndex: 1,
          route: [kPlaces['Miyapur']!, kPlaces['Gachibowli']!],
          departureMinutes: 570, // 9:30 AM -> evening 18:30 (1110)
          days: [0, 1, 2, 3, 4],
          reliability: 90,
          trips: 130,
          seats: 2,
          verified: true,
          isWoman: true,
        ),
      ];

      final req = RideRequest(
        pickup: kPlaces['Miyapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 465,
        flexMinutes: 20,
        returnTimeMinutes: 1110, // 6:30 PM -> Ravi not free, Priya is
      );

      final morning = findTopMatches(drivers, req);
      expect(morning.first.driver.id, equals('d_morning'));

      final ret = findReturnMatch(
        drivers,
        req,
        morningBest: morning.first,
      );
      expect(ret.sameReturnDriver, isFalse);
      expect(ret.returnMatch?.driver.id, equals('d_evening'));
      expect(ret.returnStatus, contains('Ravi Kumar is not free'));
    });
  });
}
