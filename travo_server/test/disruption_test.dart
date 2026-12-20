import 'package:test/test.dart';
import 'package:travo_server/models.dart';
import 'package:travo_server/seed_data.dart';
import 'package:travo_server/twin_state.dart';

void main() {
  group('TwinState disruption handling', () {
    test('driver_cancels runs Watcher/Simulator/Planner and promotes backup', () {
      final twin = TwinState();
      final req = RideRequest(
        pickup: kPlaces['Kondapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 550,
        flexMinutes: 25,
        maxWaitMinutes: 15,
      );

      final initial = twin.match(req);
      expect(initial.length, equals(3));
      final topId = initial.first.driver.id;
      final backupId = initial[1].driver.id;

      final result = twin.applyDisruption(
        event: 'driver_cancels',
        driverId: topId,
        selectedDriverId: topId,
        userRequest: req,
      );

      expect(result.steps.length, equals(3));
      expect(result.steps[0], startsWith('Watcher:'));
      expect(result.steps[1], startsWith('Simulator:'));
      expect(result.steps[2], startsWith('Planner:'));
      expect(result.affectedCount, greaterThanOrEqualTo(1));
      expect(
        result.updatedMatches.any((m) => m.driver.id == topId),
        isFalse,
      );
      expect(result.updatedMatches.first.driver.id, equals(backupId));

      twin.reset();
      expect(
        twin.effectiveDrivers.where((d) => d.active).length,
        equals(24),
      );
    });

    test('driver_late adds +15 min delay and updates ETA', () {
      final twin = TwinState();
      final req = RideRequest(
        pickup: kPlaces['Kondapur']!,
        drop: kPlaces['Gachibowli']!,
        timeMinutes: 550,
        flexMinutes: 25,
        maxWaitMinutes: 15,
      );
      final initial = twin.match(req);
      final topId = initial.first.driver.id;

      final result = twin.applyDisruption(
        event: 'driver_late',
        driverId: topId,
        selectedDriverId: topId,
        userRequest: req,
      );

      expect(result.steps.length, equals(3));
      expect(result.steps[0], contains('+15 min late'));
      final delayedDriver =
          result.drivers.firstWhere((d) => d.id == topId);
      expect(delayedDriver.delayMinutes, equals(15));
    });

    test('corridor_slows adds +20 min delay in density and reset clears it', () {
      final twin = TwinState();
      final result = twin.applyDisruption(
        event: 'corridor_slows',
        corridorIndex: 1,
      );

      expect(result.steps.length, equals(3));
      expect(result.steps[0], contains('Corridor 1'));
      final c1 = result.density.firstWhere((c) => c['corridorIndex'] == 1);
      expect(c1['delayMinutes'], equals(20));

      twin.reset();
      final resetC1 =
          twin.getDensity().firstWhere((c) => c['corridorIndex'] == 1);
      expect(resetC1['delayMinutes'], equals(0));
    });
  });
}
