import 'dart:io';

import 'package:test/test.dart';
import 'package:travo_server/osrm_cache.dart';
import 'package:travo_server/seed_data.dart';

void main() {
  group('OsrmRouteCache', () {
    test('falls back to straight-line waypoints when offline and caches to disk', () async {
      final tempDir = await Directory.systemTemp.createTemp('travo_osrm_test_');
      final cacheFile = '${tempDir.path}/osrm_cache.json';

      try {
        final drivers = createSeedDrivers(seed: 42).take(3).toList();
        final cache = OsrmRouteCache(cacheFilePath: cacheFile);
        await cache.warmUpForDrivers(drivers, allowNetwork: false);

        expect(File(cacheFile).existsSync(), isTrue);
        for (final d in drivers) {
          final path = cache.getRoadPath(d.route);
          expect(path.length, equals(d.route.length));
          expect(path.first[0], closeTo(d.route.first.lat, 1e-6));
          expect(path.first[1], closeTo(d.route.first.lng, 1e-6));

          final withRoad = d.copyWith(roadPath: path);
          final json = withRoad.toJson();
          expect(json['roadPath'], isA<List>());
          expect((json['roadPath'] as List).length, equals(d.route.length));
        }

        // Reloading from disk restores cached entries without network
        final reloaded = OsrmRouteCache(cacheFilePath: cacheFile);
        await reloaded.loadFromDisk();
        expect(reloaded.entries.length, equals(cache.entries.length));
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });
}
