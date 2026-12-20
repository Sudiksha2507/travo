import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/ride_models.dart';

class TravoApi {
  final http.Client _client;

  TravoApi({http.Client? client}) : _client = client ?? http.Client();

  Uri _uri(String path) => Uri.parse('${ApiConfig.baseUrl}$path');

  Future<List<Place>> fetchPlaces() async {
    final response = await _client.get(_uri('/places'));
    if (response.statusCode != 200) {
      throw Exception('Failed to load places (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final list = data['places'] as List<dynamic>;
    return list
        .map((e) => Place.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<DriverInfo>> fetchDrivers() async {
    final response = await _client.get(_uri('/drivers'));
    if (response.statusCode != 200) {
      throw Exception('Failed to load drivers (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final list = data['drivers'] as List<dynamic>;
    return list
        .map((e) => DriverInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ParsedRequestResponse> parseNaturalRequest(String text) async {
    final response = await _client.post(
      _uri('/parse'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'text': text}),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to parse request (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return ParsedRequestResponse.fromJson(data);
  }

  Future<RideMatchResponse> matchRides({
    required Place pickup,
    required Place drop,
    required int timeMinutes,
    required int flexMinutes,
    int maxWaitMinutes = 10,
    required String type,
    required List<int> days,
    int? returnTimeMinutes,
    bool womenOnly = false,
    bool verifiedOnly = false,
    ScoreWeights weights = const ScoreWeights(),
    double corridorKm = 1.5,
  }) async {
    final payload = {
      'pickup': pickup.toJson(),
      'drop': drop.toJson(),
      'timeMinutes': timeMinutes,
      'flexMinutes': flexMinutes,
      'maxWaitMinutes': maxWaitMinutes,
      'type': type,
      'days': days,
      'returnTimeMinutes': returnTimeMinutes,
      'womenOnly': womenOnly,
      'verifiedOnly': verifiedOnly,
      'weights': weights.toJson(),
      'corridorKm': corridorKm,
    };

    final response = await _client.post(
      _uri('/match'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(payload),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to match rides (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return RideMatchResponse.fromJson(data);
  }

  Future<List<CorridorDensity>> fetchDensity() async {
    final response = await _client.get(_uri('/density'));
    if (response.statusCode != 200) {
      throw Exception('Failed to load density (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final list = data['corridors'] as List<dynamic>;
    return list
        .map((e) => CorridorDensity.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DisruptionResponse> triggerDisruption({
    required String event,
    String? driverId,
    int? corridorIndex,
    String? selectedDriverId,
    Place? pickup,
    Place? drop,
    int? timeMinutes,
    int? flexMinutes,
    int maxWaitMinutes = 10,
    String? type,
    List<int>? days,
    int? returnTimeMinutes,
    bool womenOnly = false,
    bool verifiedOnly = false,
    ScoreWeights? weights,
    double? corridorKm,
  }) async {
    final Map<String, dynamic>? reqPayload = (pickup != null &&
            drop != null &&
            timeMinutes != null &&
            flexMinutes != null &&
            type != null &&
            days != null)
        ? {
            'pickup': pickup.toJson(),
            'drop': drop.toJson(),
            'timeMinutes': timeMinutes,
            'flexMinutes': flexMinutes,
            'maxWaitMinutes': maxWaitMinutes,
            'type': type,
            'days': days,
            'returnTimeMinutes': returnTimeMinutes,
            'womenOnly': womenOnly,
            'verifiedOnly': verifiedOnly,
            'weights': (weights ?? const ScoreWeights()).toJson(),
            'corridorKm': corridorKm ?? 1.5,
          }
        : null;

    final response = await _client.post(
      _uri('/disrupt'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({
        'event': event,
        'driverId': driverId,
        'corridorIndex': corridorIndex,
        'selectedDriverId': selectedDriverId,
        'request': reqPayload,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to trigger disruption (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return DisruptionResponse.fromJson(data);
  }

  Future<({List<DriverInfo> drivers, List<CorridorDensity> density})>
      resetTwin() async {
    final response = await _client.post(_uri('/reset'));
    if (response.statusCode != 200) {
      throw Exception('Failed to reset twin (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final drivers = (data['drivers'] as List<dynamic>)
        .map((e) => DriverInfo.fromJson(e as Map<String, dynamic>))
        .toList();
    final density = (data['density'] as List<dynamic>)
        .map((e) => CorridorDensity.fromJson(e as Map<String, dynamic>))
        .toList();
    return (drivers: drivers, density: density);
  }

  Future<ClusteringResponse> clusterPassengers({
    int? corridorIndex,
    required int maxWaitMinutes,
    required List<Map<String, dynamic>> passengers,
    int maxSeats = 4,
    double corridorKm = 1.5,
  }) async {
    final response = await _client.post(
      _uri('/cluster'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({
        if (corridorIndex != null && corridorIndex > 0)
          'corridorIndex': corridorIndex,
        'maxWaitMinutes': maxWaitMinutes,
        'maxSeats': maxSeats,
        'corridorKm': corridorKm,
        'passengers': passengers,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to cluster passengers (${response.statusCode})');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return ClusteringResponse.fromJson(data);
  }

  Future<void> updateSimControl({int? speed, int? jumpToMinutes}) async {
    final response = await _client.post(
      _uri('/sim/control'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({
        'speed': ?speed,
        'jumpToMinutes': ?jumpToMinutes,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to update sim control (${response.statusCode})');
    }
  }
}
