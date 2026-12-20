import 'package:test/test.dart';
import 'package:travo_server/departure_clustering.dart';
import 'package:travo_server/matching.dart';
import 'package:travo_server/models.dart';
import 'package:travo_server/seed_data.dart';

void main() {
  final corridor1Route =
      kCorridors[0].map((name) => kPlaces[name]!).toList();

  group('Smart Departure Clustering', () {
    test(
      'four passengers with 15-minute departure intervals split so no one exceeds 10-minute wait',
      () {
        final passengers = [
          PassengerBooking(
            id: 'p1',
            name: 'Aarav',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 480, // 8:00 AM
          ),
          PassengerBooking(
            id: 'p2',
            name: 'Bhavna',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 495, // 8:15 AM
          ),
          PassengerBooking(
            id: 'p3',
            name: 'Charan',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 510, // 8:30 AM
          ),
          PassengerBooking(
            id: 'p4',
            name: 'Diya',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 525, // 8:45 AM
          ),
        ];

        final result = clusterCorridorPassengers(
          passengers: passengers,
          corridorRoute: corridor1Route,
          corridorIndex: 1,
          maxWaitMinutes: 10,
          maxSeats: 4,
        );

        // Should NOT lump all 4 into 1 cluster (45-min span causes ~22-23 min waits).
        expect(result.clusters.length, equals(2));
        expect(result.clusters[0].passengers.length, equals(2));
        expect(result.clusters[1].passengers.length, equals(2));

        for (final cluster in result.clusters) {
          expect(cluster.maxWaitingMinutes, lessThanOrEqualTo(10));
          for (final p in cluster.passengers) {
            expect(p.waitingMinutes, lessThanOrEqualTo(10));
          }
        }

        expect(result.exclusions, isNotEmpty);
        expect(result.exclusions.first.reason, contains('max wait limit'));
      },
    );

    test(
      'passengers within acceptable waiting window cluster together across corridor stops',
      () {
        // Miyapur -> Kondapur is ~10-11 min at 24 km/h.
        // Requested times differ by 15 min (8:00 vs 8:15), which a naive
        // earliest-vs-latest check would reject, but actual individual waits
        // under an 8:02 AM route start are only ~2 min each!
        final passengers = [
          PassengerBooking(
            id: 'p_miyapur',
            name: 'Aarav',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Gachibowli']!,
            requestedDepartureMinutes: 480, // 8:00 AM
          ),
          PassengerBooking(
            id: 'p_kondapur',
            name: 'Bhavna',
            pickup: kPlaces['Kondapur']!,
            drop: kPlaces['Gachibowli']!,
            requestedDepartureMinutes: 495, // 8:15 AM
          ),
        ];

        final result = clusterCorridorPassengers(
          passengers: passengers,
          corridorRoute: corridor1Route,
          corridorIndex: 1,
          maxWaitMinutes: 10,
        );

        expect(result.clusters.length, equals(1));
        expect(result.clusters.first.passengers.length, equals(2));
        expect(result.clusters.first.maxWaitingMinutes, lessThanOrEqualTo(4));
        expect(result.exclusions, isEmpty);
      },
    );

    test(
      'rejects driver group when requesting passenger or co-passenger exceeds maxWaitMinutes',
      () {
        final driver = Driver(
          id: 'drv_test',
          name: 'Ravi Kumar',
          type: 'car',
          corridorIndex: 1,
          route: corridor1Route,
          departureMinutes: 510, // 8:30 AM at Miyapur
          days: [0, 1, 2, 3, 4],
          reliability: 92,
          trips: 180,
          seats: 3,
          verified: true,
          isWoman: false,
        );

        // User wants 8:15 AM at Miyapur -> driver arrives at 8:30 AM -> 15 min wait (> 10)
        final reqExceeds = RideRequest(
          pickup: kPlaces['Miyapur']!,
          drop: kPlaces['Gachibowli']!,
          timeMinutes: 495, // 8:15 AM
          flexMinutes: 30,
          maxWaitMinutes: 10,
        );

        final diag = findTopMatchesWithDiagnostics([driver], reqExceeds);
        expect(diag.matches, isEmpty);
        expect(diag.exclusions.length, equals(1));
        expect(diag.exclusions.first.waitingMinutes, equals(15));
        expect(diag.exclusions.first.reason, contains('exceeding the 10 min'));

        // Co-passenger exceeding maxWaitMinutes also rejects the group even if user wait is 0
        final reqZeroUserWait = RideRequest(
          pickup: kPlaces['Miyapur']!,
          drop: kPlaces['Gachibowli']!,
          timeMinutes: 510, // 8:30 AM (0 min wait for user)
          flexMinutes: 20,
          maxWaitMinutes: 10,
        );
        final lateCoPassenger = PassengerBooking(
          id: 'co_1',
          name: 'Esha',
          pickup: kPlaces['Miyapur']!,
          drop: kPlaces['Gachibowli']!,
          requestedDepartureMinutes: 492, // 18 min wait (> 10)
        );
        final coDiag = findTopMatchesWithDiagnostics(
          [driver],
          reqZeroUserWait,
          coPassengersByDriver: {'drv_test': [lateCoPassenger]},
        );
        expect(coDiag.matches, isEmpty);
        expect(coDiag.exclusions.length, equals(1));
        expect(coDiag.exclusions.first.reason, contains('co-passenger Esha'));
      },
    );

    test(
      'suggests valid alternative departure slots when passenger cannot join existing group',
      () {
        final driver = Driver(
          id: 'drv_alt',
          name: 'Nikhil Patel',
          type: 'car',
          corridorIndex: 1,
          route: corridor1Route,
          departureMinutes: 540, // 9:00 AM
          days: [0, 1, 2, 3, 4],
          reliability: 88,
          trips: 140,
          seats: 2,
          verified: true,
          isWoman: false,
        );

        final req = RideRequest(
          pickup: kPlaces['Miyapur']!,
          drop: kPlaces['Gachibowli']!,
          timeMinutes: 520, // 8:40 AM -> 20 min wait (> 10)
          flexMinutes: 30,
          maxWaitMinutes: 10,
        );

        final diag = findTopMatchesWithDiagnostics([driver], req);
        expect(diag.matches, isEmpty);
        expect(diag.suggestions, isNotEmpty);

        final suggestedTime = diag.suggestions.first.departureMinutes;
        expect(diag.suggestions.first.estimatedWaitMinutes, lessThanOrEqualTo(10));

        // Applying the suggested departure time joins the driver within maxWaitMinutes
        final retried = findTopMatchesWithDiagnostics(
          [driver],
          RideRequest(
            pickup: req.pickup,
            drop: req.drop,
            timeMinutes: suggestedTime,
            flexMinutes: req.flexMinutes,
            maxWaitMinutes: req.maxWaitMinutes,
          ),
        );
        expect(retried.matches.length, equals(1));
        expect(
          retried.matches.first.waitingBreakdown.userWaitingMinutes,
          lessThanOrEqualTo(10),
        );
      },
    );

    test(
      'calculates individual estimated pickup times, waiting times, and waiting factor score',
      () {
        final pickupProj = projectOntoPolyline(kPlaces['Kondapur']!, corridor1Route);
        final travelMin = ((pickupProj.alongKm / 24.0) * 60.0).round();

        final lowWaitDriver = Driver(
          id: 'drv_low_wait',
          name: 'Low Wait Driver',
          type: 'car',
          corridorIndex: 1,
          route: corridor1Route,
          departureMinutes: 540, // 9:00 AM
          days: [0, 1, 2, 3, 4],
          reliability: 90,
          trips: 150,
          seats: 2,
          verified: true,
          isWoman: false,
        );
        final higherWaitDriver = Driver(
          id: 'drv_high_wait',
          name: 'Higher Wait Driver',
          type: 'car',
          corridorIndex: 1,
          route: corridor1Route,
          departureMinutes: 548, // 9:08 AM (+8 min wait)
          days: [0, 1, 2, 3, 4],
          reliability: 90,
          trips: 150,
          seats: 2,
          verified: true,
          isWoman: false,
        );

        final expectedKondapurEta = 540 + travelMin;
        final req = RideRequest(
          pickup: kPlaces['Kondapur']!,
          drop: kPlaces['Gachibowli']!,
          timeMinutes: expectedKondapurEta, // exact 0 min wait for lowWaitDriver
          flexMinutes: 20,
          maxWaitMinutes: 10,
        );

        final coPassenger = PassengerBooking(
          id: 'co_miyapur',
          name: 'Aarav',
          pickup: kPlaces['Miyapur']!,
          drop: kPlaces['Gachibowli']!,
          requestedDepartureMinutes: 536, // 4 min wait for 9:00 AM departure
        );

        final matches = findTopMatches(
          [higherWaitDriver, lowWaitDriver],
          req,
          coPassengersByDriver: {
            'drv_low_wait': [coPassenger],
          },
        );

        expect(matches.length, equals(2));
        expect(matches.first.driver.id, equals('drv_low_wait'));

        final wb = matches.first.waitingBreakdown;
        expect(wb.userWaitingMinutes, equals(0));
        expect(wb.groupMaxWaitMinutes, equals(4));
        expect(wb.groupAvgWaitMinutes, equals(2.0));
        expect(wb.passengers.length, equals(2));
        expect(wb.passengers[0].estimatedPickupMinutes, equals(expectedKondapurEta));
        expect(wb.passengers[1].estimatedPickupMinutes, equals(540));
        expect(wb.passengers[1].waitingMinutes, equals(4));

        expect(
          matches[0].factors.waitingTime,
          greaterThan(matches[1].factors.waitingTime),
        );
      },
    );

    test(
      '8:00, 8:10, 8:15, 8:45 AM example pools first three with minimum total wait and leaves 8:45 unmatched with alternatives',
      () {
        final passengers = [
          PassengerBooking(
            id: 'p1',
            name: 'Passenger 1',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 480, // 8:00 AM
            maxWaitMinutes: 10,
          ),
          PassengerBooking(
            id: 'p2',
            name: 'Passenger 2',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 490, // 8:10 AM
            maxWaitMinutes: 10,
          ),
          PassengerBooking(
            id: 'p3',
            name: 'Passenger 3',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 495, // 8:15 AM
            maxWaitMinutes: 10,
          ),
          PassengerBooking(
            id: 'p4',
            name: 'Passenger 4',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 525, // 8:45 AM
            maxWaitMinutes: 10,
          ),
        ];

        final result = clusterMultiCorridorPassengers(
          passengers: passengers,
          maxSeats: 4,
          availableDrivers: createSeedDrivers(seed: 42),
        );

        expect(result.clusters.length, equals(1));
        final g1 = result.clusters.first;
        expect(g1.groupNumber, equals(1));
        expect(g1.passengers.length, equals(3));
        // Optimal start is 8:10 AM (490) -> waits: 10, 0, 5 -> total = 15 min
        expect(g1.proposedDepartureMinutes, equals(490));
        expect(g1.totalWaitingMinutes, equals(15));
        expect(g1.maxWaitingMinutes, equals(10));
        expect(g1.reason, contains('Grouped 3 compatible passengers'));

        expect(result.unmatchedPassengers.length, equals(1));
        final u = result.unmatchedPassengers.first;
        expect(u.passengerName, equals('Passenger 4'));
        expect(u.reason, contains('could not join Group 1'));
        expect(u.suggestions, isNotEmpty);
      },
    );

    test(
      'respects individual per-passenger maxWaitMinutes limits',
      () {
        final passengers = [
          PassengerBooking(
            id: 'p1',
            name: 'Strict Rider',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 480, // 8:00 AM
            maxWaitMinutes: 4, // strict 4-min limit
          ),
          PassengerBooking(
            id: 'p2',
            name: 'Flex Rider 1',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 490, // 8:10 AM
            maxWaitMinutes: 15,
          ),
          PassengerBooking(
            id: 'p3',
            name: 'Flex Rider 2',
            pickup: kPlaces['Miyapur']!,
            drop: kPlaces['Financial District']!,
            requestedDepartureMinutes: 495, // 8:15 AM
            maxWaitMinutes: 10, // [485..505] -> cannot intersect [476..484]
          ),
        ];

        final result = clusterMultiCorridorPassengers(
          passengers: passengers,
          maxSeats: 4,
        );

        // Strict Rider (480, maxWait 4 -> [476..484]) cannot pool with 490+495;
        // Flex Rider 1 & 2 pool together (total wait 5 min), Strict Rider stays unmatched.
        expect(result.clusters.length, equals(1));
        expect(
          result.clusters.first.passengers.map((p) => p.passengerName).toList(),
          equals(['Flex Rider 1', 'Flex Rider 2']),
        );
        expect(result.unmatchedPassengers.length, equals(1));
        expect(
          result.unmatchedPassengers.first.passengerName,
          equals('Strict Rider'),
        );
      },
    );
  });
}
