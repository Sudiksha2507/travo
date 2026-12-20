import 'package:test/test.dart';
import 'package:travo_server/live_simulation.dart';
import 'package:travo_server/models.dart';
import 'package:travo_server/seed_data.dart';
import 'package:travo_server/twin_state.dart';

void main() {
  group('LiveSimulationHub & driver position interpolation', () {
    test('computes waiting, en route, arrived, late, and cancelled states', () {
      final driver = Driver(
        id: 'drv_sim',
        name: 'Ravi Kumar',
        type: 'car',
        corridorIndex: 1,
        route: [kPlaces['Miyapur']!, kPlaces['Gachibowli']!],
        departureMinutes: 510, // 8:30 AM
        days: [0, 1, 2, 3, 4],
        reliability: 94,
        trips: 200,
        seats: 2,
        verified: true,
        isWoman: false,
      );

      final waiting = computeDriverLivePosition(driver, 500);
      expect(waiting.status, equals('waiting'));
      expect(waiting.lat, closeTo(kPlaces['Miyapur']!.lat, 1e-5));

      final enRoute = computeDriverLivePosition(driver, 515);
      expect(enRoute.status, equals('en route'));
      expect(enRoute.lat, lessThan(kPlaces['Miyapur']!.lat));
      expect(enRoute.lat, greaterThan(kPlaces['Gachibowli']!.lat));
      expect(enRoute.heading, inInclusiveRange(0, 360));

      final arrived = computeDriverLivePosition(driver, 600);
      expect(arrived.status, equals('arrived'));
      expect(arrived.lat, closeTo(kPlaces['Gachibowli']!.lat, 1e-5));

      final late = computeDriverLivePosition(
        driver.copyWith(delayMinutes: 15),
        515,
      );
      expect(late.status, equals('late'));

      final cancelled = computeDriverLivePosition(
        driver.copyWith(active: false),
        515,
      );
      expect(cancelled.status, equals('cancelled'));
    });

    test('simulation clock advances by speed and jumps to target time', () {
      final twin = TwinState();
      final hub = LiveSimulationHub(twin: twin, clockMinutes: 500, speed: 1);

      hub.setSpeed(5);
      hub.tick();
      expect(hub.clockMinutes, equals(505));

      hub.jumpTo(510);
      final snap = hub.buildSnapshot();
      expect(snap['clockMinutes'], equals(510));
      expect(snap['clockLabel'], equals('8:30 AM'));
      expect((snap['drivers'] as List).length, equals(24));
    });
  });
}
