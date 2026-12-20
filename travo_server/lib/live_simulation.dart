import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'matching.dart';
import 'models.dart';
import 'twin_state.dart';

const double _kSimSpeedKmh = 24.0;
const double _kSimKmPerMin = _kSimSpeedKmh / 60.0; // 0.4 km/min
const double _kRefCosLat = 0.95398; // cos(17.45 deg)

class DriverLivePosition {
  final String id;
  final String name;
  final String type;
  final int corridorIndex;
  final double lat;
  final double lng;
  final double heading; // degrees clockwise from North (0..360)
  final String status; // waiting | en route | arrived | cancelled | late
  final int delayMinutes;

  const DriverLivePosition({
    required this.id,
    required this.name,
    required this.type,
    required this.corridorIndex,
    required this.lat,
    required this.lng,
    required this.heading,
    required this.status,
    required this.delayMinutes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'corridorIndex': corridorIndex,
        'lat': double.parse(lat.toStringAsFixed(6)),
        'lng': double.parse(lng.toStringAsFixed(6)),
        'heading': double.parse(heading.toStringAsFixed(1)),
        'status': status,
        'delayMinutes': delayMinutes,
      };
}

double computeBearingDeg(double lat1, double lng1, double lat2, double lng2) {
  final dx = (lng2 - lng1) * _kRefCosLat;
  final dy = lat2 - lat1;
  if (dx.abs() < 1e-9 && dy.abs() < 1e-9) return 0.0;
  final rad = atan2(dx, dy); // 0 = North, pi/2 = East
  return (rad * 180.0 / pi + 360.0) % 360.0;
}

DriverLivePosition computeDriverLivePosition(
  Driver driver,
  double simMinutes,
) {
  final path = driver.roadPath.length >= 2
      ? driver.roadPath
      : driver.route.map((w) => [w.lat, w.lng]).toList();

  if (path.length < 2) {
    final w = driver.route.isNotEmpty
        ? driver.route.first
        : const Waypoint(name: 'Hyd', lat: 17.43, lng: 78.43);
    return DriverLivePosition(
      id: driver.id,
      name: driver.name,
      type: driver.type,
      corridorIndex: driver.corridorIndex,
      lat: w.lat,
      lng: w.lng,
      heading: 0,
      status: driver.active ? 'waiting' : 'cancelled',
      delayMinutes: driver.delayMinutes,
    );
  }

  final initialHeading = computeBearingDeg(
    path[0][0],
    path[0][1],
    path[1][0],
    path[1][1],
  );

  if (!driver.active) {
    return DriverLivePosition(
      id: driver.id,
      name: driver.name,
      type: driver.type,
      corridorIndex: driver.corridorIndex,
      lat: path.first[0],
      lng: path.first[1],
      heading: initialHeading,
      status: 'cancelled',
      delayMinutes: driver.delayMinutes,
    );
  }

  final elapsedMin = simMinutes - driver.departureMinutes;
  if (elapsedMin < 0) {
    return DriverLivePosition(
      id: driver.id,
      name: driver.name,
      type: driver.type,
      corridorIndex: driver.corridorIndex,
      lat: path.first[0],
      lng: path.first[1],
      heading: initialHeading,
      status: driver.delayMinutes > 0 ? 'late' : 'waiting',
      delayMinutes: driver.delayMinutes,
    );
  }

  final segLengths = <double>[];
  var totalKm = 0.0;
  for (var i = 0; i < path.length - 1; i++) {
    final d = distanceKm(
      Waypoint(name: '', lat: path[i][0], lng: path[i][1]),
      Waypoint(name: '', lat: path[i + 1][0], lng: path[i + 1][1]),
    );
    segLengths.add(d);
    totalKm += d;
  }

  final travelledKm = elapsedMin * _kSimKmPerMin;
  if (travelledKm >= totalKm || totalKm < 1e-6) {
    final last = path.length - 1;
    final endHeading = computeBearingDeg(
      path[last - 1][0],
      path[last - 1][1],
      path[last][0],
      path[last][1],
    );
    return DriverLivePosition(
      id: driver.id,
      name: driver.name,
      type: driver.type,
      corridorIndex: driver.corridorIndex,
      lat: path.last[0],
      lng: path.last[1],
      heading: endHeading,
      status: 'arrived',
      delayMinutes: driver.delayMinutes,
    );
  }

  var remaining = travelledKm;
  for (var i = 0; i < segLengths.length; i++) {
    final len = segLengths[i];
    if (remaining <= len || i == segLengths.length - 1) {
      final t = len <= 1e-9 ? 0.0 : (remaining / len).clamp(0.0, 1.0);
      final lat = path[i][0] + t * (path[i + 1][0] - path[i][0]);
      final lng = path[i][1] + t * (path[i + 1][1] - path[i][1]);
      final heading = computeBearingDeg(
        path[i][0],
        path[i][1],
        path[i + 1][0],
        path[i + 1][1],
      );
      return DriverLivePosition(
        id: driver.id,
        name: driver.name,
        type: driver.type,
        corridorIndex: driver.corridorIndex,
        lat: lat,
        lng: lng,
        heading: heading,
        status: driver.delayMinutes > 0 ? 'late' : 'en route',
        delayMinutes: driver.delayMinutes,
      );
    }
    remaining -= len;
  }

  return DriverLivePosition(
    id: driver.id,
    name: driver.name,
    type: driver.type,
    corridorIndex: driver.corridorIndex,
    lat: path.last[0],
    lng: path.last[1],
    heading: initialHeading,
    status: 'arrived',
    delayMinutes: driver.delayMinutes,
  );
}

class LiveSimulationHub {
  final TwinState twin;
  double clockMinutes;
  int speed;
  final Set<WebSocketChannel> _clients = {};
  final List<Map<String, dynamic>> _pendingEvents = [];
  Timer? _timer;

  LiveSimulationHub({
    required this.twin,
    this.clockMinutes = 495.0, // 8:15 AM
    this.speed = 1,
  });

  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      tick();
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    for (final c in _clients.toList()) {
      c.sink.close();
    }
    _clients.clear();
  }

  void addClient(WebSocketChannel channel) {
    _clients.add(channel);
    channel.sink.add(jsonEncode(buildSnapshot()));
    channel.stream.listen(
      (message) {
        try {
          final data = jsonDecode(message as String) as Map<String, dynamic>;
          if (data['speed'] is num) {
            setSpeed((data['speed'] as num).toInt());
          }
          if (data['jumpToMinutes'] is num) {
            jumpTo((data['jumpToMinutes'] as num).toInt());
          }
        } catch (_) {
          // Ignore malformed client messages
        }
      },
      onDone: () => _clients.remove(channel),
      onError: (_) => _clients.remove(channel),
    );
  }

  void setSpeed(int newSpeed) {
    if (newSpeed == 1 || newSpeed == 5 || newSpeed == 10) {
      speed = newSpeed;
      broadcast();
    }
  }

  void jumpTo(int minutes) {
    clockMinutes = (minutes % 1440).toDouble();
    broadcast();
  }

  void recordEvent({
    required String event,
    required List<String> steps,
    String? driverId,
    int? corridorIndex,
  }) {
    _pendingEvents.add({
      'event': event,
      'steps': steps,
      'driverId': driverId,
      'corridorIndex': corridorIndex,
      'clockMinutes': clockMinutes.round(),
    });
    broadcast();
  }

  void tick() {
    clockMinutes += speed;
    if (clockMinutes >= 720) {
      // Keep within morning commute window (7:30 AM - 12:00 PM) for continuous demo
      clockMinutes = 450.0;
    }
    broadcast();
  }

  Map<String, dynamic> buildSnapshot({bool drainEvents = true}) {
    final drivers = twin.effectiveDrivers;
    final liveDrivers = drivers
        .map((d) => computeDriverLivePosition(d, clockMinutes))
        .map((p) => p.toJson())
        .toList();
    final events = List<Map<String, dynamic>>.from(_pendingEvents);
    if (drainEvents) {
      _pendingEvents.clear();
    }
    final mins = clockMinutes.round();
    return {
      'type': 'tick',
      'clockMinutes': mins,
      'clockLabel': formatTimeMinutes(mins),
      'speed': speed,
      'drivers': liveDrivers,
      'events': events,
    };
  }

  void broadcast() {
    if (_clients.isEmpty) {
      _pendingEvents.clear();
      return;
    }
    final payload = jsonEncode(buildSnapshot(drainEvents: true));
    for (final client in _clients.toList()) {
      try {
        client.sink.add(payload);
      } catch (_) {
        _clients.remove(client);
      }
    }
  }
}
