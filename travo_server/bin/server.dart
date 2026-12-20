import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_cors_headers/shelf_cors_headers.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';

import 'package:travo_server/departure_clustering.dart';
import 'package:travo_server/live_simulation.dart';
import 'package:travo_server/matching.dart';
import 'package:travo_server/models.dart';
import 'package:travo_server/nl_parser.dart';
import 'package:travo_server/osrm_cache.dart';
import 'package:travo_server/seed_data.dart';
import 'package:travo_server/twin_state.dart';

Response _jsonResponse(Object data, {int status = 200}) {
  return Response(
    status,
    body: jsonEncode(data),
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Router buildRouter(TwinState twin, {LiveSimulationHub? liveHub}) {
  final router = Router();

  router.get('/health', (Request request) {
    final drivers = twin.effectiveDrivers;
    return _jsonResponse({
      'status': 'ok',
      'drivers': drivers.length,
      'activeDrivers': drivers.where((d) => d.active).length,
    });
  });

  router.get('/places', (Request request) {
    final places = kPlaces.values.map((w) => w.toJson()).toList();
    return _jsonResponse({'places': places});
  });

  router.get('/drivers', (Request request) {
    return _jsonResponse({
      'drivers': twin.effectiveDrivers.map((d) => d.toJson()).toList(),
    });
  });

  router.get('/density', (Request request) {
    return _jsonResponse({
      'corridors': twin.getDensity(),
    });
  });

  router.post('/match', (Request request) async {
    try {
      final raw = await request.readAsString();
      final body = jsonDecode(raw) as Map<String, dynamic>;
      final rideRequest = RideRequest.fromJson(body);
      final diag = twin.matchWithDiagnostics(rideRequest, limit: 3);
      final matches = diag.matches;
      final ret = findReturnMatch(
        twin.effectiveDrivers,
        rideRequest,
        morningBest: matches.isNotEmpty ? matches.first : null,
      );
      return _jsonResponse({
        'matches': matches.map((m) => m.toJson()).toList(),
        'returnMatch': ret.returnMatch?.toJson(),
        'sameReturnDriver': ret.sameReturnDriver,
        'returnStatus': ret.returnStatus,
        'exclusions': diag.exclusions.map((e) => e.toJson()).toList(),
        'suggestions': diag.suggestions.map((s) => s.toJson()).toList(),
      });
    } catch (e) {
      return _jsonResponse({'error': 'Invalid request: $e'}, status: 400);
    }
  });

  router.post('/cluster', (Request request) async {
    try {
      final raw = await request.readAsString();
      final body = jsonDecode(raw) as Map<String, dynamic>;
      final corridorIndex = (body['corridorIndex'] as num?)?.toInt();
      final maxWaitMinutes = (body['maxWaitMinutes'] as num?)?.toInt() ?? 10;
      final maxSeats = (body['maxSeats'] as num?)?.toInt() ?? 4;
      final corridorKm = (body['corridorKm'] as num?)?.toDouble() ?? 1.5;

      final passengers = (body['passengers'] as List<dynamic>)
          .map((e) => PassengerBooking.fromJson(e as Map<String, dynamic>))
          .toList();

      final ClusteringResult result;
      if (body['route'] is List) {
        final corridorRoute = (body['route'] as List<dynamic>)
            .map((e) => Waypoint.fromJson(e as Map<String, dynamic>))
            .toList();
        result = clusterCorridorPassengers(
          passengers: passengers,
          corridorRoute: corridorRoute,
          corridorIndex: corridorIndex ?? 1,
          maxWaitMinutes: maxWaitMinutes,
          maxSeats: maxSeats,
          defaultCorridorKm: corridorKm,
          availableDrivers: twin.effectiveDrivers,
        );
      } else {
        result = clusterMultiCorridorPassengers(
          passengers: passengers,
          corridorIndex: corridorIndex,
          maxWaitMinutes: maxWaitMinutes,
          maxSeats: maxSeats,
          defaultCorridorKm: corridorKm,
          availableDrivers: twin.effectiveDrivers,
        );
      }
      return _jsonResponse(result.toJson());
    } catch (e) {
      return _jsonResponse({'error': 'Invalid cluster request: $e'}, status: 400);
    }
  });

  router.post('/parse', (Request request) async {
    try {
      final raw = await request.readAsString();
      final body = jsonDecode(raw) as Map<String, dynamic>;
      final text = (body['text'] as String?) ?? '';
      if (text.trim().isEmpty) {
        return _jsonResponse({'error': 'Text is required'}, status: 400);
      }
      final envFlag =
          bool.tryParse(Platform.environment['TRAVO_USE_LLM'] ?? '') ?? false;
      final useLlm = (body['useLlm'] as bool?) ?? envFlag;
      final parsed = parseNaturalLanguageRequest(text, useLlm: useLlm);
      return _jsonResponse(parsed.toJson());
    } catch (e) {
      return _jsonResponse({'error': 'Invalid parse input: $e'}, status: 400);
    }
  });

  router.post('/disrupt', (Request request) async {
    try {
      final raw = await request.readAsString();
      final body = jsonDecode(raw) as Map<String, dynamic>;
      final event = body['event'] as String;
      final driverId = body['driverId'] as String?;
      final corridorIndex = (body['corridorIndex'] as num?)?.toInt();
      final selectedDriverId = body['selectedDriverId'] as String?;
      final requestJson = body['request'] as Map<String, dynamic>?;
      final userRequest =
          requestJson == null ? null : RideRequest.fromJson(requestJson);

      final result = twin.applyDisruption(
        event: event,
        driverId: driverId,
        corridorIndex: corridorIndex,
        userRequest: userRequest,
        selectedDriverId: selectedDriverId,
      );
      liveHub?.recordEvent(
        event: event,
        steps: result.steps,
        driverId: driverId ?? selectedDriverId,
        corridorIndex: corridorIndex,
      );
      return _jsonResponse(result.toJson());
    } catch (e) {
      return _jsonResponse({'error': 'Invalid disrupt event: $e'}, status: 400);
    }
  });

  router.post('/reset', (Request request) {
    twin.reset();
    liveHub?.recordEvent(
      event: 'reset',
      steps: const ['Planner: all 24 drivers restored to active schedule.'],
    );
    return _jsonResponse({
      'status': 'reset',
      'drivers': twin.effectiveDrivers.map((d) => d.toJson()).toList(),
      'density': twin.getDensity(),
    });
  });

  router.post('/sim/control', (Request request) async {
    try {
      final raw = await request.readAsString();
      final body = jsonDecode(raw) as Map<String, dynamic>;
      if (body['speed'] is num) {
        liveHub?.setSpeed((body['speed'] as num).toInt());
      }
      if (body['jumpToMinutes'] is num) {
        liveHub?.jumpTo((body['jumpToMinutes'] as num).toInt());
      }
      return _jsonResponse(
        liveHub?.buildSnapshot(drainEvents: false) ?? {'status': 'ok'},
      );
    } catch (e) {
      return _jsonResponse({'error': 'Invalid sim control: $e'}, status: 400);
    }
  });

  if (liveHub != null) {
    router.get(
      '/live',
      webSocketHandler((webSocket, _) {
        liveHub.addClient(webSocket);
      }),
    );
  }

  return router;
}

Future<void> main(List<String> args) async {
  final baseDrivers = createSeedDrivers(seed: 42);
  final osrmCache = OsrmRouteCache();
  await osrmCache.warmUpForDrivers(baseDrivers);
  final cachedDrivers = baseDrivers
      .map((d) => d.copyWith(roadPath: osrmCache.getRoadPath(d.route)))
      .toList();

  final twin = TwinState(baseDrivers: cachedDrivers);
  final liveHub = LiveSimulationHub(twin: twin)..start();
  final router = buildRouter(twin, liveHub: liveHub);

  final handler = const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(corsHeaders())
      .addHandler(router.call);

  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  print('Travo server listening on http://localhost:${server.port}');
}
