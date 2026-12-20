class Waypoint {
  final String name;
  final double lat;
  final double lng;

  const Waypoint({
    required this.name,
    required this.lat,
    required this.lng,
  });

  factory Waypoint.fromJson(Map<String, dynamic> json) {
    return Waypoint(
      name: json['name'] as String,
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'lat': lat,
        'lng': lng,
      };
}

class Driver {
  final String id;
  final String name;
  final String type; // 'car' | 'bike'
  final int corridorIndex; // 1..6
  final List<Waypoint> route;
  final int departureMinutes; // minutes since midnight
  final List<int> days; // 0-5 for Mon-Sat
  final int reliability; // 0-100
  final int trips;
  final int seats;
  final bool verified;
  final bool isWoman;
  final bool active;
  final int delayMinutes;
  final List<List<double>> roadPath;

  const Driver({
    required this.id,
    required this.name,
    required this.type,
    required this.corridorIndex,
    required this.route,
    required this.departureMinutes,
    required this.days,
    required this.reliability,
    required this.trips,
    required this.seats,
    required this.verified,
    required this.isWoman,
    this.active = true,
    this.delayMinutes = 0,
    this.roadPath = const [],
  });

  Driver copyWith({
    List<Waypoint>? route,
    int? departureMinutes,
    int? seats,
    bool? active,
    int? delayMinutes,
    List<List<double>>? roadPath,
  }) {
    return Driver(
      id: id,
      name: name,
      type: type,
      corridorIndex: corridorIndex,
      route: route ?? this.route,
      departureMinutes: departureMinutes ?? this.departureMinutes,
      days: days,
      reliability: reliability,
      trips: trips,
      seats: seats ?? this.seats,
      verified: verified,
      isWoman: isWoman,
      active: active ?? this.active,
      delayMinutes: delayMinutes ?? this.delayMinutes,
      roadPath: roadPath ?? this.roadPath,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'corridorIndex': corridorIndex,
        'route': route.map((w) => w.toJson()).toList(),
        'departureMinutes': departureMinutes,
        'days': days,
        'reliability': reliability,
        'trips': trips,
        'seats': seats,
        'verified': verified,
        'isWoman': isWoman,
        'active': active,
        'delayMinutes': delayMinutes,
        'roadPath': roadPath.isNotEmpty
            ? roadPath
            : route.map((w) => [w.lat, w.lng]).toList(),
      };
}

class ScoreWeights {
  final double overlap;
  final double timeFit;
  final double reliability;
  final double lowDetour;
  final double rideType;
  final double waitingTime;

  const ScoreWeights({
    this.overlap = 30,
    this.timeFit = 20,
    this.reliability = 20,
    this.lowDetour = 10,
    this.rideType = 5,
    this.waitingTime = 15,
  });

  factory ScoreWeights.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ScoreWeights();
    return ScoreWeights(
      overlap: (json['overlap'] as num?)?.toDouble() ?? 30,
      timeFit: (json['timeFit'] as num?)?.toDouble() ?? 20,
      reliability: (json['reliability'] as num?)?.toDouble() ?? 20,
      lowDetour: (json['lowDetour'] as num?)?.toDouble() ?? 10,
      rideType: (json['rideType'] as num?)?.toDouble() ?? 5,
      waitingTime: (json['waitingTime'] as num?)?.toDouble() ?? 15,
    );
  }

  Map<String, dynamic> toJson() => {
        'overlap': overlap,
        'timeFit': timeFit,
        'reliability': reliability,
        'lowDetour': lowDetour,
        'rideType': rideType,
        'waitingTime': waitingTime,
      };
}

class RideRequest {
  final Waypoint pickup;
  final Waypoint drop;
  final int timeMinutes;
  final int flexMinutes;
  final int maxWaitMinutes;
  final String type; // 'car' | 'bike' | 'any'
  final List<int> days; // 0-5
  final int? returnTimeMinutes;
  final bool womenOnly;
  final bool verifiedOnly;
  final ScoreWeights weights;
  final double corridorKm;

  const RideRequest({
    required this.pickup,
    required this.drop,
    required this.timeMinutes,
    this.flexMinutes = 20,
    this.maxWaitMinutes = 10,
    this.type = 'any',
    this.days = const [0, 1, 2, 3, 4],
    this.returnTimeMinutes,
    this.womenOnly = false,
    this.verifiedOnly = false,
    this.weights = const ScoreWeights(),
    this.corridorKm = 1.5,
  });

  factory RideRequest.fromJson(Map<String, dynamic> json) {
    return RideRequest(
      pickup: Waypoint.fromJson(json['pickup'] as Map<String, dynamic>),
      drop: Waypoint.fromJson(json['drop'] as Map<String, dynamic>),
      timeMinutes: (json['timeMinutes'] as num).toInt(),
      flexMinutes: (json['flexMinutes'] as num?)?.toInt() ?? 20,
      maxWaitMinutes: (json['maxWaitMinutes'] as num?)?.toInt() ?? 10,
      type: (json['type'] as String?) ?? 'any',
      days: (json['days'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [0, 1, 2, 3, 4],
      returnTimeMinutes: (json['returnTimeMinutes'] as num?)?.toInt(),
      womenOnly: (json['womenOnly'] as bool?) ?? false,
      verifiedOnly: (json['verifiedOnly'] as bool?) ?? false,
      weights: ScoreWeights.fromJson(json['weights'] as Map<String, dynamic>?),
      corridorKm: (json['corridorKm'] as num?)?.toDouble() ?? 1.5,
    );
  }
}

class FactorScores {
  final double overlap; // 0..1
  final double timeFit; // 0..1
  final double reliability; // 0..1
  final double lowDetour; // 0..1
  final double rideType; // 0..1
  final double waitingTime; // 0..1

  const FactorScores({
    required this.overlap,
    required this.timeFit,
    required this.reliability,
    required this.lowDetour,
    required this.rideType,
    this.waitingTime = 1.0,
  });

  Map<String, dynamic> toJson() => {
        'overlap': overlap,
        'timeFit': timeFit,
        'reliability': reliability,
        'lowDetour': lowDetour,
        'rideType': rideType,
        'waitingTime': waitingTime,
      };
}

class PassengerBooking {
  final String id;
  final String name;
  final Waypoint pickup;
  final Waypoint drop;
  final int requestedDepartureMinutes;
  final int? maxWaitMinutes;
  final List<int> days;
  final double corridorKm;

  const PassengerBooking({
    required this.id,
    required this.name,
    required this.pickup,
    required this.drop,
    required this.requestedDepartureMinutes,
    this.maxWaitMinutes,
    this.days = const [0, 1, 2, 3, 4],
    this.corridorKm = 1.5,
  });

  factory PassengerBooking.fromJson(Map<String, dynamic> json) {
    return PassengerBooking(
      id: (json['id'] as String?) ?? 'pax',
      name: json['name'] as String,
      pickup: Waypoint.fromJson(json['pickup'] as Map<String, dynamic>),
      drop: Waypoint.fromJson(json['drop'] as Map<String, dynamic>),
      requestedDepartureMinutes:
          (json['requestedDepartureMinutes'] as num).toInt(),
      maxWaitMinutes: (json['maxWaitMinutes'] as num?)?.toInt(),
      days: (json['days'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [0, 1, 2, 3, 4],
      corridorKm: (json['corridorKm'] as num?)?.toDouble() ?? 1.5,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'pickup': pickup.toJson(),
        'drop': drop.toJson(),
        'requestedDepartureMinutes': requestedDepartureMinutes,
        if (maxWaitMinutes != null) 'maxWaitMinutes': maxWaitMinutes,
        'days': days,
        'corridorKm': corridorKm,
      };
}

class PassengerWaitDetail {
  final String passengerId;
  final String passengerName;
  final String pickupName;
  final String dropName;
  final int requestedDepartureMinutes;
  final int estimatedPickupMinutes;
  final int waitingMinutes;
  final int maxWaitLimitMinutes;
  final int signedDeltaMinutes; // positive = driver arrives after requested
  final bool isCurrentUser;

  const PassengerWaitDetail({
    required this.passengerId,
    required this.passengerName,
    required this.pickupName,
    this.dropName = '',
    required this.requestedDepartureMinutes,
    required this.estimatedPickupMinutes,
    required this.waitingMinutes,
    this.maxWaitLimitMinutes = 10,
    required this.signedDeltaMinutes,
    this.isCurrentUser = false,
  });

  Map<String, dynamic> toJson() => {
        'passengerId': passengerId,
        'passengerName': passengerName,
        'pickupName': pickupName,
        'dropName': dropName,
        'requestedDepartureMinutes': requestedDepartureMinutes,
        'estimatedPickupMinutes': estimatedPickupMinutes,
        'waitingMinutes': waitingMinutes,
        'maxWaitLimitMinutes': maxWaitLimitMinutes,
        'signedDeltaMinutes': signedDeltaMinutes,
        'isCurrentUser': isCurrentUser,
      };
}

class WaitingBreakdown {
  final int maxWaitLimitMinutes;
  final int userWaitingMinutes;
  final int groupMaxWaitMinutes;
  final double groupAvgWaitMinutes;
  final int proposedDriverDepartureMinutes;
  final List<PassengerWaitDetail> passengers;

  const WaitingBreakdown({
    required this.maxWaitLimitMinutes,
    required this.userWaitingMinutes,
    required this.groupMaxWaitMinutes,
    required this.groupAvgWaitMinutes,
    required this.proposedDriverDepartureMinutes,
    required this.passengers,
  });

  Map<String, dynamic> toJson() => {
        'maxWaitLimitMinutes': maxWaitLimitMinutes,
        'userWaitingMinutes': userWaitingMinutes,
        'groupMaxWaitMinutes': groupMaxWaitMinutes,
        'groupAvgWaitMinutes':
            double.parse(groupAvgWaitMinutes.toStringAsFixed(1)),
        'proposedDriverDepartureMinutes': proposedDriverDepartureMinutes,
        'passengers': passengers.map((p) => p.toJson()).toList(),
      };
}

class DepartureExclusion {
  final String targetId;
  final String targetName;
  final String kind; // 'driver_group' | 'passenger_cluster' | 'route'
  final int requestedMinutes;
  final int estimatedPickupMinutes;
  final int waitingMinutes;
  final int maxWaitLimitMinutes;
  final String reason;
  final int? suggestedDepartureMinutes;
  final String? suggestedSlotLabel;

  const DepartureExclusion({
    required this.targetId,
    required this.targetName,
    required this.kind,
    required this.requestedMinutes,
    required this.estimatedPickupMinutes,
    required this.waitingMinutes,
    required this.maxWaitLimitMinutes,
    required this.reason,
    this.suggestedDepartureMinutes,
    this.suggestedSlotLabel,
  });

  Map<String, dynamic> toJson() => {
        'targetId': targetId,
        'targetName': targetName,
        'kind': kind,
        'requestedMinutes': requestedMinutes,
        'estimatedPickupMinutes': estimatedPickupMinutes,
        'waitingMinutes': waitingMinutes,
        'maxWaitLimitMinutes': maxWaitLimitMinutes,
        'reason': reason,
        'suggestedDepartureMinutes': suggestedDepartureMinutes,
        'suggestedSlotLabel': suggestedSlotLabel,
      };
}

class AlternativeSlotSuggestion {
  final int departureMinutes;
  final String label;
  final String? driverId;
  final String? driverName;
  final int estimatedWaitMinutes;
  final String reason;

  const AlternativeSlotSuggestion({
    required this.departureMinutes,
    required this.label,
    this.driverId,
    this.driverName,
    required this.estimatedWaitMinutes,
    required this.reason,
  });

  Map<String, dynamic> toJson() => {
        'departureMinutes': departureMinutes,
        'label': label,
        'driverId': driverId,
        'driverName': driverName,
        'estimatedWaitMinutes': estimatedWaitMinutes,
        'reason': reason,
      };
}

class DepartureCluster {
  final String clusterId;
  final int groupNumber;
  final int corridorIndex;
  final String corridorName;
  final int proposedDepartureMinutes;
  final int totalWaitingMinutes;
  final int maxWaitingMinutes;
  final double avgWaitingMinutes;
  final String reason;
  final List<PassengerWaitDetail> passengers;

  const DepartureCluster({
    required this.clusterId,
    this.groupNumber = 1,
    required this.corridorIndex,
    this.corridorName = '',
    required this.proposedDepartureMinutes,
    this.totalWaitingMinutes = 0,
    required this.maxWaitingMinutes,
    required this.avgWaitingMinutes,
    this.reason = '',
    required this.passengers,
  });

  Map<String, dynamic> toJson() => {
        'clusterId': clusterId,
        'groupNumber': groupNumber,
        'corridorIndex': corridorIndex,
        'corridorName': corridorName,
        'proposedDepartureMinutes': proposedDepartureMinutes,
        'totalWaitingMinutes': totalWaitingMinutes,
        'maxWaitingMinutes': maxWaitingMinutes,
        'avgWaitingMinutes': double.parse(avgWaitingMinutes.toStringAsFixed(1)),
        'reason': reason,
        'passengers': passengers.map((p) => p.toJson()).toList(),
      };
}

class UnmatchedPassenger {
  final String passengerId;
  final String passengerName;
  final String pickupName;
  final String dropName;
  final int requestedDepartureMinutes;
  final int maxWaitLimitMinutes;
  final String reason;
  final List<AlternativeSlotSuggestion> suggestions;

  const UnmatchedPassenger({
    required this.passengerId,
    required this.passengerName,
    required this.pickupName,
    required this.dropName,
    required this.requestedDepartureMinutes,
    required this.maxWaitLimitMinutes,
    required this.reason,
    this.suggestions = const [],
  });

  Map<String, dynamic> toJson() => {
        'passengerId': passengerId,
        'passengerName': passengerName,
        'pickupName': pickupName,
        'dropName': dropName,
        'requestedDepartureMinutes': requestedDepartureMinutes,
        'maxWaitLimitMinutes': maxWaitLimitMinutes,
        'reason': reason,
        'suggestions': suggestions.map((s) => s.toJson()).toList(),
      };
}

class MatchResult {
  final Driver driver;
  final double score; // 0..100
  final int etaMinutes;
  final int timeGapMinutes;
  final double overlapRatio;
  final double detourKm;
  final double pickupDistanceKm;
  final double dropDistanceKm;
  final String nearestPickupWaypoint;
  final double nearestPickupWalkKm;
  final FactorScores factors;
  final String reason;
  final List<int> sharedDays;
  final WaitingBreakdown waitingBreakdown;

  const MatchResult({
    required this.driver,
    required this.score,
    required this.etaMinutes,
    required this.timeGapMinutes,
    required this.overlapRatio,
    required this.detourKm,
    required this.pickupDistanceKm,
    required this.dropDistanceKm,
    required this.nearestPickupWaypoint,
    required this.nearestPickupWalkKm,
    required this.factors,
    required this.reason,
    required this.sharedDays,
    required this.waitingBreakdown,
  });

  Map<String, dynamic> toJson() => {
        'driver': driver.toJson(),
        'score': double.parse(score.toStringAsFixed(1)),
        'etaMinutes': etaMinutes,
        'timeGapMinutes': timeGapMinutes,
        'overlapRatio': double.parse(overlapRatio.toStringAsFixed(3)),
        'detourKm': double.parse(detourKm.toStringAsFixed(2)),
        'pickupDistanceKm': double.parse(pickupDistanceKm.toStringAsFixed(2)),
        'dropDistanceKm': double.parse(dropDistanceKm.toStringAsFixed(2)),
        'nearestPickupWaypoint': nearestPickupWaypoint,
        'nearestPickupWalkKm':
            double.parse(nearestPickupWalkKm.toStringAsFixed(2)),
        'factors': factors.toJson(),
        'reason': reason,
        'sharedDays': sharedDays,
        'waitingBreakdown': waitingBreakdown.toJson(),
      };
}
