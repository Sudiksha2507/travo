import 'dart:math';

import 'departure_clustering.dart';
import 'models.dart';

const double _kRefLatRad = 17.45 * pi / 180.0;
const double _kKmPerLat = 111.32;
final double _kKmPerLng = 111.32 * cos(_kRefLatRad);
const double _kAverageSpeedKmh = 24.0;
const List<String> _kDayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

class Point2D {
  final double x;
  final double y;

  const Point2D(this.x, this.y);
}

class PolylineProjection {
  final double distanceKm;
  final double alongKm;

  const PolylineProjection({
    required this.distanceKm,
    required this.alongKm,
  });
}

Point2D toPlaneKm(Waypoint w) {
  return Point2D(
    (w.lng - 78.42) * _kKmPerLng,
    (w.lat - 17.45) * _kKmPerLat,
  );
}

double distanceKm(Waypoint a, Waypoint b) {
  final pa = toPlaneKm(a);
  final pb = toPlaneKm(b);
  final dx = pb.x - pa.x;
  final dy = pb.y - pa.y;
  return sqrt(dx * dx + dy * dy);
}

PolylineProjection projectOntoPolyline(Waypoint point, List<Waypoint> route) {
  if (route.isEmpty) {
    return const PolylineProjection(distanceKm: double.infinity, alongKm: 0);
  }
  if (route.length == 1) {
    return PolylineProjection(
      distanceKm: distanceKm(point, route.first),
      alongKm: 0,
    );
  }

  final p = toPlaneKm(point);
  double bestDist = double.infinity;
  double bestAlong = 0;
  double cumulativeKm = 0;

  for (var i = 0; i < route.length - 1; i++) {
    final a = toPlaneKm(route[i]);
    final b = toPlaneKm(route[i + 1]);
    final abx = b.x - a.x;
    final aby = b.y - a.y;
    final segLenSq = abx * abx + aby * aby;
    final segLen = sqrt(segLenSq);

    double t = 0;
    if (segLenSq > 1e-12) {
      t = (((p.x - a.x) * abx + (p.y - a.y) * aby) / segLenSq).clamp(0.0, 1.0);
    }

    final projX = a.x + t * abx;
    final projY = a.y + t * aby;
    final dx = p.x - projX;
    final dy = p.y - projY;
    final dist = sqrt(dx * dx + dy * dy);

    if (dist < bestDist) {
      bestDist = dist;
      bestAlong = cumulativeKm + t * segLen;
    }

    cumulativeKm += segLen;
  }

  return PolylineProjection(distanceKm: bestDist, alongKm: bestAlong);
}

({String name, double distanceKm}) nearestWaypoint(
  Waypoint point,
  List<Waypoint> route,
) {
  var bestName = route.first.name;
  var bestDist = double.infinity;
  for (final wp in route) {
    final d = distanceKm(point, wp);
    if (d < bestDist) {
      bestDist = d;
      bestName = wp.name;
    }
  }
  return (name: bestName, distanceKm: bestDist);
}

String formatTimeMinutes(int minutes) {
  final normalized = ((minutes % 1440) + 1440) % 1440;
  final hour24 = normalized ~/ 60;
  final min = normalized % 60;
  final suffix = hour24 >= 12 ? 'PM' : 'AM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return '$hour12:${min.toString().padLeft(2, '0')} $suffix';
}

({
  MatchResult? match,
  DepartureExclusion? exclusion,
  AlternativeSlotSuggestion? suggestion,
}) _evaluateDriverDetailed(
  Driver driver,
  RideRequest request, {
  List<PassengerBooking> coPassengers = const [],
  bool collectExclusion = false,
}) {
  if (!driver.active) return (match: null, exclusion: null, suggestion: null);
  if (driver.seats <= 0) return (match: null, exclusion: null, suggestion: null);
  if (request.womenOnly && !driver.isWoman) {
    return (match: null, exclusion: null, suggestion: null);
  }
  if (request.verifiedOnly && !driver.verified) {
    return (match: null, exclusion: null, suggestion: null);
  }
  if (request.type != 'any' && driver.type != request.type) {
    return (match: null, exclusion: null, suggestion: null);
  }
  if (driver.route.length < 2) {
    return (match: null, exclusion: null, suggestion: null);
  }

  final sharedDays = request.days
      .where((d) => driver.days.contains(d))
      .toList()
    ..sort();
  if (request.days.isNotEmpty && sharedDays.isEmpty) {
    return (match: null, exclusion: null, suggestion: null);
  }

  final pickupProj = projectOntoPolyline(request.pickup, driver.route);
  final dropProj = projectOntoPolyline(request.drop, driver.route);

  if (pickupProj.distanceKm > request.corridorKm ||
      dropProj.distanceKm > request.corridorKm) {
    return (match: null, exclusion: null, suggestion: null);
  }

  final alongTripKm = dropProj.alongKm - pickupProj.alongKm;
  if (alongTripKm < 0.5) {
    return (match: null, exclusion: null, suggestion: null);
  }

  final etaMinutes = driver.departureMinutes +
      ((pickupProj.alongKm / _kAverageSpeedKmh) * 60.0).round();
  final timeGapMinutes = (etaMinutes - request.timeMinutes).abs();

  final clusterCheck = evaluateDriverClusterCompatibility(
    driver: driver,
    request: request,
    pickupAlongKm: pickupProj.alongKm,
    coPassengers: coPassengers,
  );

  // If outside flexMinutes OR exceeds maxWaitMinutes, reject; optionally emit
  // departure-time incompatibility diagnostic if within a reasonable 60-min window.
  if (timeGapMinutes > request.flexMinutes || !clusterCheck.compatible) {
    if (collectExclusion && timeGapMinutes <= max(request.flexMinutes, 60)) {
      if (!clusterCheck.compatible) {
        return (
          match: null,
          exclusion: clusterCheck.exclusion,
          suggestion: clusterCheck.suggestion,
        );
      }
      // Outside flexMinutes while within 60-min diagnostic window
      final int maxWait = max(0, request.maxWaitMinutes);
      final int shift = min<int>(maxWait, request.flexMinutes);
      final int suggestedDep = etaMinutes >= request.timeMinutes
          ? etaMinutes - shift
          : etaMinutes + shift;
      final dir = etaMinutes >= request.timeMinutes ? 'after' : 'before';
      final msg =
          '${driver.name} (${driver.type.toUpperCase()}, C${driver.corridorIndex}) '
          'passes ${request.pickup.name} at ${formatTimeMinutes(etaMinutes)} '
          '($timeGapMinutes min $dir your time, outside ±${request.flexMinutes} min window).';
      return (
        match: null,
        exclusion: DepartureExclusion(
          targetId: driver.id,
          targetName: driver.name,
          kind: 'driver_group',
          requestedMinutes: request.timeMinutes,
          estimatedPickupMinutes: etaMinutes,
          waitingMinutes: timeGapMinutes,
          maxWaitLimitMinutes: maxWait,
          reason: msg,
          suggestedDepartureMinutes: suggestedDep,
          suggestedSlotLabel:
              'Try ${formatTimeMinutes(suggestedDep)} to ride with ${driver.name}',
        ),
        suggestion: AlternativeSlotSuggestion(
          departureMinutes: suggestedDep,
          label: formatTimeMinutes(suggestedDep),
          driverId: driver.id,
          driverName: driver.name,
          estimatedWaitMinutes: (etaMinutes - suggestedDep).abs(),
          reason:
              'Try ${formatTimeMinutes(suggestedDep)} to ride with ${driver.name} '
              '(pickup ${formatTimeMinutes(etaMinutes)}, ${(etaMinutes - suggestedDep).abs()} min wait)',
        ),
      );
    }
    return (match: null, exclusion: null, suggestion: null);
  }

  final directKm = distanceKm(request.pickup, request.drop);
  final overlapRatio =
      directKm <= 0.001 ? 1.0 : min(1.0, alongTripKm / directKm);

  final dayShare = request.days.isEmpty
      ? 1.0
      : (0.5 + 0.5 * (sharedDays.length / request.days.length));
  final rawTimeFit =
      (1.0 - (timeGapMinutes / (request.flexMinutes + 1))).clamp(0.0, 1.0);
  final timeFit = (rawTimeFit * dayShare).clamp(0.0, 1.0);

  final detourKm = pickupProj.distanceKm + dropProj.distanceKm;
  final lowDetour = request.corridorKm <= 0
      ? 0.0
      : max(0.0, 1.0 - detourKm / (request.corridorKm * 2.0));

  final rideTypeScore = request.type == driver.type
      ? 1.0
      : (request.type == 'any' ? (driver.type == 'car' ? 1.0 : 0.8) : 0.0);

  final reliabilityScore = (driver.reliability / 100.0).clamp(0.0, 1.0);

  final breakdown = clusterCheck.breakdown;
  final denom = max(1, request.maxWaitMinutes) + 1;
  final userWaitScore =
      (1.0 - (breakdown.userWaitingMinutes / denom)).clamp(0.0, 1.0);
  final groupAvgScore =
      (1.0 - (breakdown.groupAvgWaitMinutes / denom)).clamp(0.0, 1.0);
  final waitingScore = coPassengers.isEmpty
      ? userWaitScore
      : (0.7 * userWaitScore + 0.3 * groupAvgScore).clamp(0.0, 1.0);

  final w = request.weights;
  final weightSum = w.overlap +
      w.timeFit +
      w.reliability +
      w.lowDetour +
      w.rideType +
      w.waitingTime;
  final score = weightSum <= 0
      ? 0.0
      : 100.0 *
          (w.overlap * overlapRatio +
              w.timeFit * timeFit +
              w.reliability * reliabilityScore +
              w.lowDetour * lowDetour +
              w.rideType * rideTypeScore +
              w.waitingTime * waitingScore) /
          weightSum;

  final nearest = nearestWaypoint(request.pickup, driver.route);
  final dayLabels = sharedDays.map((d) => _kDayNames[d]).join(', ');
  final overlapPct = (overlapRatio * 100).round();
  final etaLabel = formatTimeMinutes(etaMinutes);
  final coCount = coPassengers.length;
  final waitSummary = coCount > 0
      ? '${breakdown.userWaitingMinutes} min wait ($coCount co-passenger${coCount == 1 ? '' : 's'}, max group wait ${breakdown.groupMaxWaitMinutes} min).'
      : '${breakdown.userWaitingMinutes} min wait (limit ${request.maxWaitMinutes} min).';
  final reason =
      'Passes your pickup at $etaLabel, $timeGapMinutes min from your time. '
      '$waitSummary '
      'Covers $overlapPct% of your trip with a ${detourKm.toStringAsFixed(1)} km detour. '
      'Rides $dayLabels. ${driver.reliability}% reliable over ${driver.trips} trips.';

  return (
    match: MatchResult(
      driver: driver,
      score: score,
      etaMinutes: etaMinutes,
      timeGapMinutes: timeGapMinutes,
      overlapRatio: overlapRatio,
      detourKm: detourKm,
      pickupDistanceKm: pickupProj.distanceKm,
      dropDistanceKm: dropProj.distanceKm,
      nearestPickupWaypoint: nearest.name,
      nearestPickupWalkKm: nearest.distanceKm,
      factors: FactorScores(
        overlap: overlapRatio,
        timeFit: timeFit,
        reliability: reliabilityScore,
        lowDetour: lowDetour,
        rideType: rideTypeScore,
        waitingTime: waitingScore,
      ),
      reason: reason,
      sharedDays: sharedDays,
      waitingBreakdown: breakdown,
    ),
    exclusion: null,
    suggestion: null,
  );
}

MatchResult? evaluateDriverMatch(
  Driver driver,
  RideRequest request, {
  List<PassengerBooking> coPassengers = const [],
}) {
  return _evaluateDriverDetailed(
    driver,
    request,
    coPassengers: coPassengers,
  ).match;
}

({
  List<MatchResult> matches,
  List<DepartureExclusion> exclusions,
  List<AlternativeSlotSuggestion> suggestions,
}) findTopMatchesWithDiagnostics(
  List<Driver> drivers,
  RideRequest request, {
  Map<String, List<PassengerBooking>> coPassengersByDriver = const {},
  int limit = 3,
}) {
  final matches = <MatchResult>[];
  final exclusions = <DepartureExclusion>[];
  final suggestions = <AlternativeSlotSuggestion>[];

  for (final driver in drivers) {
    final detailed = _evaluateDriverDetailed(
      driver,
      request,
      coPassengers: coPassengersByDriver[driver.id] ?? const [],
      collectExclusion: true,
    );
    if (detailed.match != null) {
      matches.add(detailed.match!);
    } else {
      if (detailed.exclusion != null) exclusions.add(detailed.exclusion!);
      if (detailed.suggestion != null) suggestions.add(detailed.suggestion!);
    }
  }

  matches.sort((a, b) {
    final scoreCmp = b.score.compareTo(a.score);
    if (scoreCmp != 0) return scoreCmp;
    final waitCmp = a.waitingBreakdown.userWaitingMinutes
        .compareTo(b.waitingBreakdown.userWaitingMinutes);
    if (waitCmp != 0) return waitCmp;
    final gapCmp = a.timeGapMinutes.compareTo(b.timeGapMinutes);
    if (gapCmp != 0) return gapCmp;
    final relCmp = b.driver.reliability.compareTo(a.driver.reliability);
    if (relCmp != 0) return relCmp;
    return a.driver.id.compareTo(b.driver.id);
  });

  exclusions.sort((a, b) => a.waitingMinutes.compareTo(b.waitingMinutes));
  suggestions.sort((a, b) {
    final dA = (a.departureMinutes - request.timeMinutes).abs();
    final dB = (b.departureMinutes - request.timeMinutes).abs();
    return dA.compareTo(dB);
  });

  return (
    matches: matches.length <= limit ? matches : matches.sublist(0, limit),
    exclusions: exclusions,
    suggestions: suggestions.take(3).toList(),
  );
}

List<MatchResult> findTopMatches(
  List<Driver> drivers,
  RideRequest request, {
  Map<String, List<PassengerBooking>> coPassengersByDriver = const {},
  int limit = 3,
}) {
  return findTopMatchesWithDiagnostics(
    drivers,
    request,
    coPassengersByDriver: coPassengersByDriver,
    limit: limit,
  ).matches;
}

({MatchResult? returnMatch, bool sameReturnDriver, String? returnStatus})
    findReturnMatch(
  List<Driver> drivers,
  RideRequest request, {
  MatchResult? morningBest,
}) {
  final returnTime = request.returnTimeMinutes;
  if (returnTime == null) {
    return (
      returnMatch: null,
      sameReturnDriver: false,
      returnStatus: null,
    );
  }

  final reverseRequest = RideRequest(
    pickup: request.drop,
    drop: request.pickup,
    timeMinutes: returnTime,
    flexMinutes: request.flexMinutes,
    type: request.type,
    days: request.days,
    returnTimeMinutes: null,
    womenOnly: request.womenOnly,
    verifiedOnly: request.verifiedOnly,
    weights: request.weights,
    corridorKm: request.corridorKm,
  );

  // Return departure is ~9 hours (540 min) after morning departure on reversed route
  final reversedDrivers = drivers
      .map(
        (d) => d.copyWith(
          route: d.route.reversed.toList(),
          roadPath: d.roadPath.isNotEmpty
              ? d.roadPath.reversed.toList()
              : const [],
          departureMinutes: d.departureMinutes + 540,
        ),
      )
      .toList();

  if (morningBest != null) {
    final sameDriver = reversedDrivers
        .where((d) => d.id == morningBest.driver.id)
        .firstOrNull;
    if (sameDriver != null) {
      final sameMatch = evaluateDriverMatch(sameDriver, reverseRequest);
      if (sameMatch != null) {
        return (
          returnMatch: sameMatch,
          sameReturnDriver: true,
          returnStatus:
              'Same partner (${morningBest.driver.name}) is free for your return trip around ${formatTimeMinutes(sameMatch.etaMinutes)}.',
        );
      }
    }
  }

  final altMatches = findTopMatches(reversedDrivers, reverseRequest, limit: 1);
  if (altMatches.isNotEmpty) {
    final alt = altMatches.first;
    final prefix = morningBest == null
        ? ''
        : '${morningBest.driver.name} is not free at ${formatTimeMinutes(returnTime)}. ';
    return (
      returnMatch: alt,
      sameReturnDriver: false,
      returnStatus: '${prefix}Return partner matched: ${alt.driver.name}.',
    );
  }

  final notFreeMsg = morningBest == null
      ? 'No return partner found around ${formatTimeMinutes(returnTime)}. Try widening flexibility.'
      : '${morningBest.driver.name} is not free at ${formatTimeMinutes(returnTime)}, and no other return partner matched.';
  return (
    returnMatch: null,
    sameReturnDriver: false,
    returnStatus: notFreeMsg,
  );
}
