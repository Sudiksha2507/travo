import 'dart:convert';
import 'dart:io';

import 'models.dart';

/// Fetches and caches real road polylines from OSRM for each driver's route.
/// Falls back to straight-line waypoint segments if OSRM is unreachable.
class OsrmRouteCache {
  final String cacheFilePath;
  final Duration requestTimeout;
  final Map<String, List<List<double>>> _cache = {};

  OsrmRouteCache({
    this.cacheFilePath = 'osrm_routes_cache.json',
    this.requestTimeout = const Duration(seconds: 4),
  });

  static String routeKey(List<Waypoint> route) {
    return route
        .map((w) => '${w.lat.toStringAsFixed(5)},${w.lng.toStringAsFixed(5)}')
        .join('|');
  }

  static List<List<double>> straightLineFallback(List<Waypoint> route) {
    return route.map((w) => [w.lat, w.lng]).toList();
  }

  Future<void> loadFromDisk() async {
    final file = File(cacheFilePath);
    if (!await file.exists()) return;
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      for (final entry in decoded.entries) {
        final pts = (entry.value as List<dynamic>)
            .map(
              (pt) => (pt as List<dynamic>)
                  .map((n) => (n as num).toDouble())
                  .toList(),
            )
            .toList();
        if (pts.length >= 2) {
          _cache[entry.key] = pts;
        }
      }
    } catch (_) {
      // Ignore corrupt cache and re-populate
    }
  }

  Future<void> saveToDisk() async {
    try {
      final file = File(cacheFilePath);
      await file.writeAsString(jsonEncode(_cache));
    } catch (_) {
      // Non-fatal if disk is read-only
    }
  }

  List<List<double>> getRoadPath(List<Waypoint> route) {
    final key = routeKey(route);
    return _cache[key] ?? straightLineFallback(route);
  }

  Future<void> warmUpForDrivers(
    List<Driver> drivers, {
    bool allowNetwork = true,
  }) async {
    await loadFromDisk();
    var updated = false;

    final client = allowNetwork ? HttpClient() : null;
    if (client != null) {
      client.connectionTimeout = requestTimeout;
    }

    try {
      for (final driver in drivers) {
        if (driver.route.length < 2) continue;
        final key = routeKey(driver.route);
        if (_cache.containsKey(key)) continue;

        List<List<double>>? fetched;
        if (client != null) {
          fetched = await _fetchOsrmRoute(client, driver.route);
        }
        _cache[key] = fetched ?? straightLineFallback(driver.route);
        updated = true;
      }
    } finally {
      client?.close(force: true);
    }

    if (updated) {
      await saveToDisk();
    }
  }

  Future<List<List<double>>?> _fetchOsrmRoute(
    HttpClient client,
    List<Waypoint> route,
  ) async {
    final coords = route.map((w) => '${w.lng},${w.lat}').join(';');
    final uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/$coords'
      '?overview=full&geometries=geojson',
    );
    try {
      final req = await client.getUrl(uri).timeout(requestTimeout);
      req.headers.set('User-Agent', 'TravoServer/1.0');
      final res = await req.close().timeout(requestTimeout);
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join().timeout(requestTimeout);
      final json = jsonDecode(body) as Map<String, dynamic>;
      final routes = json['routes'] as List<dynamic>?;
      if (routes == null || routes.isEmpty) return null;
      final geometry =
          (routes.first as Map<String, dynamic>)['geometry'] as Map<String, dynamic>?;
      final rawCoords = geometry?['coordinates'] as List<dynamic>?;
      if (rawCoords == null || rawCoords.length < 2) return null;

      // GeoJSON is [lng, lat] -> convert to [lat, lng]
      return rawCoords.map((c) {
        final pair = c as List<dynamic>;
        return [(pair[1] as num).toDouble(), (pair[0] as num).toDouble()];
      }).toList();
    } catch (_) {
      return null;
    }
  }

  Map<String, List<List<double>>> get entries => Map.unmodifiable(_cache);
}
