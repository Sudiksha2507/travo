class Place {
  final String name;
  final double lat;
  final double lng;

  const Place({
    required this.name,
    required this.lat,
    required this.lng,
  });

  factory Place.fromJson(Map<String, dynamic> json) {
    return Place(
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

class DriverInfo {
  final String id;
  final String name;
  final String type;
  final int corridorIndex;
  final List<Place> route;
  final int departureMinutes;
  final List<int> days;
  final int reliability;
  final int trips;
  final int seats;
  final bool verified;
  final bool isWoman;
  final bool active;
  final int delayMinutes;
  final List<List<double>> roadPath;

  const DriverInfo({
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

  factory DriverInfo.fromJson(Map<String, dynamic> json) {
    final rawRoad = json['roadPath'] as List<dynamic>?;
    return DriverInfo(
      id: json['id'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
      corridorIndex: (json['corridorIndex'] as num).toInt(),
      route: (json['route'] as List<dynamic>)
          .map((e) => Place.fromJson(e as Map<String, dynamic>))
          .toList(),
      departureMinutes: (json['departureMinutes'] as num).toInt(),
      days: (json['days'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
      reliability: (json['reliability'] as num).toInt(),
      trips: (json['trips'] as num).toInt(),
      seats: (json['seats'] as num).toInt(),
      verified: json['verified'] as bool,
      isWoman: json['isWoman'] as bool,
      active: (json['active'] as bool?) ?? true,
      delayMinutes: (json['delayMinutes'] as num?)?.toInt() ?? 0,
      roadPath: rawRoad == null
          ? const []
          : rawRoad
              .map(
                (pt) => (pt as List<dynamic>)
                    .map((n) => (n as num).toDouble())
                    .toList(),
              )
              .toList(),
    );
  }
}

class FactorScores {
  final double overlap;
  final double timeFit;
  final double reliability;
  final double lowDetour;
  final double rideType;
  final double waitingTime;

  const FactorScores({
    required this.overlap,
    required this.timeFit,
    required this.reliability,
    required this.lowDetour,
    required this.rideType,
    this.waitingTime = 1.0,
  });

  factory FactorScores.fromJson(Map<String, dynamic> json) {
    return FactorScores(
      overlap: (json['overlap'] as num).toDouble(),
      timeFit: (json['timeFit'] as num).toDouble(),
      reliability: (json['reliability'] as num).toDouble(),
      lowDetour: (json['lowDetour'] as num).toDouble(),
      rideType: (json['rideType'] as num).toDouble(),
      waitingTime: (json['waitingTime'] as num?)?.toDouble() ?? 1.0,
    );
  }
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
  final int signedDeltaMinutes;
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

  factory PassengerWaitDetail.fromJson(Map<String, dynamic> json) {
    return PassengerWaitDetail(
      passengerId: json['passengerId'] as String,
      passengerName: json['passengerName'] as String,
      pickupName: json['pickupName'] as String,
      dropName: (json['dropName'] as String?) ?? '',
      requestedDepartureMinutes:
          (json['requestedDepartureMinutes'] as num).toInt(),
      estimatedPickupMinutes:
          (json['estimatedPickupMinutes'] as num).toInt(),
      waitingMinutes: (json['waitingMinutes'] as num).toInt(),
      maxWaitLimitMinutes: (json['maxWaitLimitMinutes'] as num?)?.toInt() ?? 10,
      signedDeltaMinutes: (json['signedDeltaMinutes'] as num).toInt(),
      isCurrentUser: (json['isCurrentUser'] as bool?) ?? false,
    );
  }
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

  factory WaitingBreakdown.fromJson(Map<String, dynamic> json) {
    return WaitingBreakdown(
      maxWaitLimitMinutes: (json['maxWaitLimitMinutes'] as num).toInt(),
      userWaitingMinutes: (json['userWaitingMinutes'] as num).toInt(),
      groupMaxWaitMinutes: (json['groupMaxWaitMinutes'] as num).toInt(),
      groupAvgWaitMinutes: (json['groupAvgWaitMinutes'] as num).toDouble(),
      proposedDriverDepartureMinutes:
          (json['proposedDriverDepartureMinutes'] as num).toInt(),
      passengers: (json['passengers'] as List<dynamic>)
          .map((e) => PassengerWaitDetail.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DepartureExclusion {
  final String targetId;
  final String targetName;
  final String kind;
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

  factory DepartureExclusion.fromJson(Map<String, dynamic> json) {
    return DepartureExclusion(
      targetId: json['targetId'] as String,
      targetName: json['targetName'] as String,
      kind: json['kind'] as String,
      requestedMinutes: (json['requestedMinutes'] as num).toInt(),
      estimatedPickupMinutes:
          (json['estimatedPickupMinutes'] as num).toInt(),
      waitingMinutes: (json['waitingMinutes'] as num).toInt(),
      maxWaitLimitMinutes: (json['maxWaitLimitMinutes'] as num).toInt(),
      reason: json['reason'] as String,
      suggestedDepartureMinutes:
          (json['suggestedDepartureMinutes'] as num?)?.toInt(),
      suggestedSlotLabel: json['suggestedSlotLabel'] as String?,
    );
  }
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

  factory AlternativeSlotSuggestion.fromJson(Map<String, dynamic> json) {
    return AlternativeSlotSuggestion(
      departureMinutes: (json['departureMinutes'] as num).toInt(),
      label: json['label'] as String,
      driverId: json['driverId'] as String?,
      driverName: json['driverName'] as String?,
      estimatedWaitMinutes: (json['estimatedWaitMinutes'] as num).toInt(),
      reason: json['reason'] as String,
    );
  }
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

  factory DepartureCluster.fromJson(Map<String, dynamic> json) {
    return DepartureCluster(
      clusterId: json['clusterId'] as String,
      groupNumber: (json['groupNumber'] as num?)?.toInt() ?? 1,
      corridorIndex: (json['corridorIndex'] as num).toInt(),
      corridorName: (json['corridorName'] as String?) ?? '',
      proposedDepartureMinutes:
          (json['proposedDepartureMinutes'] as num).toInt(),
      totalWaitingMinutes: (json['totalWaitingMinutes'] as num?)?.toInt() ?? 0,
      maxWaitingMinutes: (json['maxWaitingMinutes'] as num).toInt(),
      avgWaitingMinutes: (json['avgWaitingMinutes'] as num).toDouble(),
      reason: (json['reason'] as String?) ?? '',
      passengers: (json['passengers'] as List<dynamic>)
          .map((e) => PassengerWaitDetail.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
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

  factory UnmatchedPassenger.fromJson(Map<String, dynamic> json) {
    final rawSuggestions = json['suggestions'] as List<dynamic>? ?? const [];
    return UnmatchedPassenger(
      passengerId: json['passengerId'] as String,
      passengerName: json['passengerName'] as String,
      pickupName: json['pickupName'] as String,
      dropName: json['dropName'] as String,
      requestedDepartureMinutes:
          (json['requestedDepartureMinutes'] as num).toInt(),
      maxWaitLimitMinutes: (json['maxWaitLimitMinutes'] as num).toInt(),
      reason: json['reason'] as String,
      suggestions: rawSuggestions
          .map(
            (e) =>
                AlternativeSlotSuggestion.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class ClusteringResponse {
  final List<DepartureCluster> clusters;
  final List<UnmatchedPassenger> unmatchedPassengers;
  final List<DepartureExclusion> exclusions;
  final List<AlternativeSlotSuggestion> suggestions;

  const ClusteringResponse({
    required this.clusters,
    this.unmatchedPassengers = const [],
    required this.exclusions,
    required this.suggestions,
  });

  factory ClusteringResponse.fromJson(Map<String, dynamic> json) {
    final rawUnmatched =
        json['unmatchedPassengers'] as List<dynamic>? ?? const [];
    return ClusteringResponse(
      clusters: (json['clusters'] as List<dynamic>)
          .map((e) => DepartureCluster.fromJson(e as Map<String, dynamic>))
          .toList(),
      unmatchedPassengers: rawUnmatched
          .map((e) => UnmatchedPassenger.fromJson(e as Map<String, dynamic>))
          .toList(),
      exclusions: (json['exclusions'] as List<dynamic>)
          .map((e) => DepartureExclusion.fromJson(e as Map<String, dynamic>))
          .toList(),
      suggestions: (json['suggestions'] as List<dynamic>)
          .map(
            (e) =>
                AlternativeSlotSuggestion.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class PoolPassengerDraft {
  final String id;
  String name;
  Place pickup;
  Place drop;
  int requestedMinutes;
  int maxWaitMinutes;

  PoolPassengerDraft({
    required this.id,
    required this.name,
    required this.pickup,
    required this.drop,
    required this.requestedMinutes,
    this.maxWaitMinutes = 10,
  });

  Map<String, dynamic> toJson(List<int> days, double corridorKm) => {
        'id': id,
        'name': name,
        'pickup': pickup.toJson(),
        'drop': drop.toJson(),
        'requestedDepartureMinutes': requestedMinutes,
        'maxWaitMinutes': maxWaitMinutes,
        'days': days,
        'corridorKm': corridorKm,
      };
}

enum TripStatus { upcoming, previous, cancelled }

class SavedTrip {
  final String id;
  final MatchResult match;
  final Place pickup;
  final Place drop;
  final TripStatus status;
  final String dateLabel;
  final MatchResult? returnMatch;
  final String? returnStatus;
  final bool shared;
  final String? cancelReason;

  const SavedTrip({
    required this.id,
    required this.match,
    required this.pickup,
    required this.drop,
    required this.status,
    required this.dateLabel,
    this.returnMatch,
    this.returnStatus,
    this.shared = false,
    this.cancelReason,
  });

  SavedTrip copyWith({
    TripStatus? status,
    bool? shared,
    String? cancelReason,
  }) {
    return SavedTrip(
      id: id,
      match: match,
      pickup: pickup,
      drop: drop,
      status: status ?? this.status,
      dateLabel: dateLabel,
      returnMatch: returnMatch,
      returnStatus: returnStatus,
      shared: shared ?? this.shared,
      cancelReason: cancelReason ?? this.cancelReason,
    );
  }
}

class MatchResult {
  final DriverInfo driver;
  final double score;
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
    this.waitingBreakdown = const WaitingBreakdown(
      maxWaitLimitMinutes: 10,
      userWaitingMinutes: 0,
      groupMaxWaitMinutes: 0,
      groupAvgWaitMinutes: 0,
      proposedDriverDepartureMinutes: 540,
      passengers: [],
    ),
  });

  factory MatchResult.fromJson(Map<String, dynamic> json) {
    final rawBreakdown = json['waitingBreakdown'] as Map<String, dynamic>?;
    return MatchResult(
      driver: DriverInfo.fromJson(json['driver'] as Map<String, dynamic>),
      score: (json['score'] as num).toDouble(),
      etaMinutes: (json['etaMinutes'] as num).toInt(),
      timeGapMinutes: (json['timeGapMinutes'] as num).toInt(),
      overlapRatio: (json['overlapRatio'] as num).toDouble(),
      detourKm: (json['detourKm'] as num).toDouble(),
      pickupDistanceKm: (json['pickupDistanceKm'] as num).toDouble(),
      dropDistanceKm: (json['dropDistanceKm'] as num).toDouble(),
      nearestPickupWaypoint: json['nearestPickupWaypoint'] as String,
      nearestPickupWalkKm: (json['nearestPickupWalkKm'] as num).toDouble(),
      factors: FactorScores.fromJson(json['factors'] as Map<String, dynamic>),
      reason: json['reason'] as String,
      sharedDays: (json['sharedDays'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
      waitingBreakdown: rawBreakdown == null
          ? const WaitingBreakdown(
              maxWaitLimitMinutes: 10,
              userWaitingMinutes: 0,
              groupMaxWaitMinutes: 0,
              groupAvgWaitMinutes: 0,
              proposedDriverDepartureMinutes: 540,
              passengers: [],
            )
          : WaitingBreakdown.fromJson(rawBreakdown),
    );
  }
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

  ScoreWeights copyWith({
    double? overlap,
    double? timeFit,
    double? reliability,
    double? lowDetour,
    double? rideType,
    double? waitingTime,
  }) {
    return ScoreWeights(
      overlap: overlap ?? this.overlap,
      timeFit: timeFit ?? this.timeFit,
      reliability: reliability ?? this.reliability,
      lowDetour: lowDetour ?? this.lowDetour,
      rideType: rideType ?? this.rideType,
      waitingTime: waitingTime ?? this.waitingTime,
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

class RideMatchResponse {
  final List<MatchResult> matches;
  final MatchResult? returnMatch;
  final bool sameReturnDriver;
  final String? returnStatus;
  final List<DepartureExclusion> exclusions;
  final List<AlternativeSlotSuggestion> suggestions;

  const RideMatchResponse({
    required this.matches,
    this.returnMatch,
    this.sameReturnDriver = false,
    this.returnStatus,
    this.exclusions = const [],
    this.suggestions = const [],
  });

  factory RideMatchResponse.fromJson(Map<String, dynamic> json) {
    final list = json['matches'] as List<dynamic>;
    final rawReturn = json['returnMatch'] as Map<String, dynamic>?;
    final rawExclusions = json['exclusions'] as List<dynamic>? ?? const [];
    final rawSuggestions = json['suggestions'] as List<dynamic>? ?? const [];
    return RideMatchResponse(
      matches: list
          .map((e) => MatchResult.fromJson(e as Map<String, dynamic>))
          .toList(),
      returnMatch:
          rawReturn == null ? null : MatchResult.fromJson(rawReturn),
      sameReturnDriver: (json['sameReturnDriver'] as bool?) ?? false,
      returnStatus: json['returnStatus'] as String?,
      exclusions: rawExclusions
          .map((e) => DepartureExclusion.fromJson(e as Map<String, dynamic>))
          .toList(),
      suggestions: rawSuggestions
          .map(
            (e) =>
                AlternativeSlotSuggestion.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class ParsedRequestResponse {
  final Place pickup;
  final Place drop;
  final int timeMinutes;
  final int flexMinutes;
  final int maxWaitMinutes;
  final String type;
  final List<int> days;
  final int? returnTimeMinutes;
  final bool womenOnly;
  final bool verifiedOnly;
  final String understood;

  const ParsedRequestResponse({
    required this.pickup,
    required this.drop,
    required this.timeMinutes,
    required this.flexMinutes,
    this.maxWaitMinutes = 10,
    required this.type,
    required this.days,
    this.returnTimeMinutes,
    required this.womenOnly,
    required this.verifiedOnly,
    required this.understood,
  });

  factory ParsedRequestResponse.fromJson(Map<String, dynamic> json) {
    final req = json['request'] as Map<String, dynamic>;
    return ParsedRequestResponse(
      pickup: Place.fromJson(req['pickup'] as Map<String, dynamic>),
      drop: Place.fromJson(req['drop'] as Map<String, dynamic>),
      timeMinutes: (req['timeMinutes'] as num).toInt(),
      flexMinutes: (req['flexMinutes'] as num).toInt(),
      maxWaitMinutes: (req['maxWaitMinutes'] as num?)?.toInt() ?? 10,
      type: req['type'] as String,
      days: (req['days'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
      returnTimeMinutes: (req['returnTimeMinutes'] as num?)?.toInt(),
      womenOnly: (req['womenOnly'] as bool?) ?? false,
      verifiedOnly: (req['verifiedOnly'] as bool?) ?? false,
      understood: json['understood'] as String,
    );
  }
}

class CorridorDensity {
  final int corridorIndex;
  final String name;
  final List<String> stops;
  final int activeDrivers;
  final int totalDrivers;
  final int riders;
  final int delayMinutes;
  final int seatsLeft;

  const CorridorDensity({
    required this.corridorIndex,
    required this.name,
    required this.stops,
    required this.activeDrivers,
    required this.totalDrivers,
    required this.riders,
    required this.delayMinutes,
    required this.seatsLeft,
  });

  factory CorridorDensity.fromJson(Map<String, dynamic> json) {
    return CorridorDensity(
      corridorIndex: (json['corridorIndex'] as num).toInt(),
      name: json['name'] as String,
      stops: (json['stops'] as List<dynamic>).map((e) => e as String).toList(),
      activeDrivers: (json['activeDrivers'] as num).toInt(),
      totalDrivers: (json['totalDrivers'] as num).toInt(),
      riders: (json['riders'] as num).toInt(),
      delayMinutes: (json['delayMinutes'] as num).toInt(),
      seatsLeft: (json['seatsLeft'] as num).toInt(),
    );
  }
}

class DisruptionResponse {
  final String event;
  final List<String> steps;
  final int affectedCount;
  final List<MatchResult> matches;
  final MatchResult? returnMatch;
  final bool sameReturnDriver;
  final String? returnStatus;
  final String todayOnlyNote;
  final List<DriverInfo> drivers;
  final List<CorridorDensity> density;
  final List<DepartureExclusion> exclusions;
  final List<AlternativeSlotSuggestion> suggestions;

  const DisruptionResponse({
    required this.event,
    required this.steps,
    required this.affectedCount,
    required this.matches,
    this.returnMatch,
    this.sameReturnDriver = false,
    this.returnStatus,
    required this.todayOnlyNote,
    required this.drivers,
    required this.density,
    this.exclusions = const [],
    this.suggestions = const [],
  });

  factory DisruptionResponse.fromJson(Map<String, dynamic> json) {
    final rawReturn = json['returnMatch'] as Map<String, dynamic>?;
    final rawExclusions = json['exclusions'] as List<dynamic>? ?? const [];
    final rawSuggestions = json['suggestions'] as List<dynamic>? ?? const [];
    return DisruptionResponse(
      event: json['event'] as String,
      steps: (json['steps'] as List<dynamic>).map((e) => e as String).toList(),
      affectedCount: (json['affectedCount'] as num).toInt(),
      matches: (json['matches'] as List<dynamic>)
          .map((e) => MatchResult.fromJson(e as Map<String, dynamic>))
          .toList(),
      returnMatch:
          rawReturn == null ? null : MatchResult.fromJson(rawReturn),
      sameReturnDriver: (json['sameReturnDriver'] as bool?) ?? false,
      returnStatus: json['returnStatus'] as String?,
      todayOnlyNote: json['todayOnlyNote'] as String,
      drivers: (json['drivers'] as List<dynamic>)
          .map((e) => DriverInfo.fromJson(e as Map<String, dynamic>))
          .toList(),
      density: (json['density'] as List<dynamic>)
          .map((e) => CorridorDensity.fromJson(e as Map<String, dynamic>))
          .toList(),
      exclusions: rawExclusions
          .map((e) => DepartureExclusion.fromJson(e as Map<String, dynamic>))
          .toList(),
      suggestions: rawSuggestions
          .map(
            (e) =>
                AlternativeSlotSuggestion.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class LiveDriverState {
  final String id;
  final String name;
  final String type;
  final int corridorIndex;
  final double lat;
  final double lng;
  final double heading;
  final String status; // waiting | en route | arrived | cancelled | late
  final int delayMinutes;

  const LiveDriverState({
    required this.id,
    required this.name,
    required this.type,
    required this.corridorIndex,
    required this.lat,
    required this.lng,
    required this.heading,
    required this.status,
    this.delayMinutes = 0,
  });

  factory LiveDriverState.fromJson(Map<String, dynamic> json) {
    return LiveDriverState(
      id: json['id'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
      corridorIndex: (json['corridorIndex'] as num).toInt(),
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      heading: (json['heading'] as num).toDouble(),
      status: json['status'] as String,
      delayMinutes: (json['delayMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}
