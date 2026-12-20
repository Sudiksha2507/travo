import 'dart:math';

import 'matching.dart';
import 'models.dart';
import 'seed_data.dart';

const double _kAvgSpeedKmh = 24.0;

class ClusteringResult {
  final List<DepartureCluster> clusters;
  final List<UnmatchedPassenger> unmatchedPassengers;
  final List<DepartureExclusion> exclusions;
  final List<AlternativeSlotSuggestion> suggestions;

  const ClusteringResult({
    required this.clusters,
    this.unmatchedPassengers = const [],
    required this.exclusions,
    required this.suggestions,
  });

  Map<String, dynamic> toJson() => {
        'clusters': clusters.map((c) => c.toJson()).toList(),
        'unmatchedPassengers':
            unmatchedPassengers.map((u) => u.toJson()).toList(),
        'exclusions': exclusions.map((e) => e.toJson()).toList(),
        'suggestions': suggestions.map((s) => s.toJson()).toList(),
      };
}

class _ProjectedPassenger {
  final PassengerBooking booking;
  final double alongKm;
  final int pickupOffsetMinutes;
  final int impliedStartMinutes;
  final int maxWaitLimit;

  const _ProjectedPassenger({
    required this.booking,
    required this.alongKm,
    required this.pickupOffsetMinutes,
    required this.impliedStartMinutes,
    required this.maxWaitLimit,
  });
}

PassengerWaitDetail computePassengerWait({
  required String passengerId,
  required String passengerName,
  required String pickupName,
  String dropName = '',
  required int requestedDepartureMinutes,
  required int proposedDriverDepartureMinutes,
  required double pickupAlongKm,
  int maxWaitLimitMinutes = 10,
  bool isCurrentUser = false,
}) {
  final travelOffset = ((pickupAlongKm / _kAvgSpeedKmh) * 60.0).round();
  final estimatedPickup = proposedDriverDepartureMinutes + travelOffset;
  final signedDelta = estimatedPickup - requestedDepartureMinutes;
  return PassengerWaitDetail(
    passengerId: passengerId,
    passengerName: passengerName,
    pickupName: pickupName,
    dropName: dropName,
    requestedDepartureMinutes: requestedDepartureMinutes,
    estimatedPickupMinutes: estimatedPickup,
    waitingMinutes: signedDelta.abs(),
    maxWaitLimitMinutes: maxWaitLimitMinutes,
    signedDeltaMinutes: signedDelta,
    isCurrentUser: isCurrentUser,
  );
}

({
  bool compatible,
  WaitingBreakdown breakdown,
  DepartureExclusion? exclusion,
  AlternativeSlotSuggestion? suggestion,
}) evaluateDriverClusterCompatibility({
  required Driver driver,
  required RideRequest request,
  required double pickupAlongKm,
  required List<PassengerBooking> coPassengers,
}) {
  final maxLimit = max(0, request.maxWaitMinutes);
  final userDetail = computePassengerWait(
    passengerId: 'you',
    passengerName: 'You',
    pickupName: request.pickup.name,
    dropName: request.drop.name,
    requestedDepartureMinutes: request.timeMinutes,
    proposedDriverDepartureMinutes: driver.departureMinutes,
    pickupAlongKm: pickupAlongKm,
    maxWaitLimitMinutes: maxLimit,
    isCurrentUser: true,
  );

  final passengerDetails = <PassengerWaitDetail>[userDetail];
  PassengerWaitDetail? worstViolator =
      userDetail.waitingMinutes > maxLimit ? userDetail : null;

  for (final co in coPassengers) {
    final coLimit = max(0, co.maxWaitMinutes ?? maxLimit);
    final coProj = projectOntoPolyline(co.pickup, driver.route);
    final coDetail = computePassengerWait(
      passengerId: co.id,
      passengerName: co.name,
      pickupName: co.pickup.name,
      dropName: co.drop.name,
      requestedDepartureMinutes: co.requestedDepartureMinutes,
      proposedDriverDepartureMinutes: driver.departureMinutes,
      pickupAlongKm: coProj.alongKm,
      maxWaitLimitMinutes: coLimit,
      isCurrentUser: false,
    );
    passengerDetails.add(coDetail);
    if (coDetail.waitingMinutes > coLimit &&
        (worstViolator == null ||
            coDetail.waitingMinutes > worstViolator.waitingMinutes)) {
      worstViolator = coDetail;
    }
  }

  final groupMaxWait = passengerDetails
      .map((p) => p.waitingMinutes)
      .fold<int>(0, (prev, w) => max(prev, w));
  final groupAvgWait = passengerDetails.isEmpty
      ? 0.0
      : passengerDetails.map((p) => p.waitingMinutes).reduce((a, b) => a + b) /
          passengerDetails.length;

  final breakdown = WaitingBreakdown(
    maxWaitLimitMinutes: maxLimit,
    userWaitingMinutes: userDetail.waitingMinutes,
    groupMaxWaitMinutes: groupMaxWait,
    groupAvgWaitMinutes: groupAvgWait,
    proposedDriverDepartureMinutes: driver.departureMinutes,
    passengers: passengerDetails,
  );

  if (worstViolator == null) {
    return (
      compatible: true,
      breakdown: breakdown,
      exclusion: null,
      suggestion: null,
    );
  }

  final pickupEta = userDetail.estimatedPickupMinutes;
  final suggestedDep = pickupEta >= request.timeMinutes
      ? pickupEta - maxLimit
      : pickupEta + maxLimit;
  final suggestedWait = (pickupEta - suggestedDep).abs();
  final suggestedLabel =
      'Try ${formatTimeMinutes(suggestedDep)} to ride with ${driver.name} '
      '(pickup ${formatTimeMinutes(pickupEta)}, $suggestedWait min wait)';

  final String reason;
  if (worstViolator.isCurrentUser) {
    final dir = userDetail.signedDeltaMinutes >= 0 ? 'after' : 'before';
    reason =
        '${driver.name} (${driver.type.toUpperCase()}, C${driver.corridorIndex}) '
        'passes ${request.pickup.name} at ${formatTimeMinutes(pickupEta)} '
        '(${userDetail.waitingMinutes} min $dir your ${formatTimeMinutes(request.timeMinutes)} request), '
        'exceeding the $maxLimit min max waiting limit.';
  } else {
    reason =
        '${driver.name} (${driver.type.toUpperCase()}, C${driver.corridorIndex}) '
        'excluded because co-passenger ${worstViolator.passengerName} would wait '
        '${worstViolator.waitingMinutes} min (> ${worstViolator.maxWaitLimitMinutes} min limit).';
  }

  return (
    compatible: false,
    breakdown: breakdown,
    exclusion: DepartureExclusion(
      targetId: driver.id,
      targetName: driver.name,
      kind: 'driver_group',
      requestedMinutes: request.timeMinutes,
      estimatedPickupMinutes: pickupEta,
      waitingMinutes: worstViolator.waitingMinutes,
      maxWaitLimitMinutes: worstViolator.maxWaitLimitMinutes,
      reason: reason,
      suggestedDepartureMinutes:
          worstViolator.isCurrentUser ? suggestedDep : null,
      suggestedSlotLabel: worstViolator.isCurrentUser ? suggestedLabel : null,
    ),
    suggestion: worstViolator.isCurrentUser
        ? AlternativeSlotSuggestion(
            departureMinutes: suggestedDep,
            label: formatTimeMinutes(suggestedDep),
            driverId: driver.id,
            driverName: driver.name,
            estimatedWaitMinutes: suggestedWait,
            reason: suggestedLabel,
          )
        : null,
  );
}

({
  bool feasible,
  int startMin,
  int startMax,
  int optimalStart,
  int totalWait,
  int maxWait,
  List<PassengerWaitDetail> details,
}) _evaluateGroupSchedule(List<_ProjectedPassenger> group) {
  var startMin = -1000000;
  var startMax = 1000000;

  for (final m in group) {
    startMin = max(startMin, m.impliedStartMinutes - m.maxWaitLimit);
    startMax = min(startMax, m.impliedStartMinutes + m.maxWaitLimit);
  }

  if (startMin > startMax) {
    return (
      feasible: false,
      startMin: startMin,
      startMax: startMax,
      optimalStart: 0,
      totalWait: 1 << 29,
      maxWait: 1 << 29,
      details: const [],
    );
  }

  // Optimal start minimizing total waiting time sum_i |s - implied_i|
  // subject to s in [startMin, startMax] is the median clamped to [startMin, startMax].
  final sortedImplied = group.map((m) => m.impliedStartMinutes).toList()..sort();
  final mid = sortedImplied.length ~/ 2;
  final medianStart = sortedImplied.length.isOdd
      ? sortedImplied[mid]
      : ((sortedImplied[mid - 1] + sortedImplied[mid]) / 2.0).round();
  final optimalStart = medianStart.clamp(startMin, startMax);

  final details = group
      .map(
        (m) => computePassengerWait(
          passengerId: m.booking.id,
          passengerName: m.booking.name,
          pickupName: m.booking.pickup.name,
          dropName: m.booking.drop.name,
          requestedDepartureMinutes: m.booking.requestedDepartureMinutes,
          proposedDriverDepartureMinutes: optimalStart,
          pickupAlongKm: m.alongKm,
          maxWaitLimitMinutes: m.maxWaitLimit,
        ),
      )
      .toList();

  final totalWait =
      details.fold<int>(0, (sum, d) => sum + d.waitingMinutes);
  final maxWait =
      details.fold<int>(0, (prev, d) => max(prev, d.waitingMinutes));

  return (
    feasible: true,
    startMin: startMin,
    startMax: startMax,
    optimalStart: optimalStart,
    totalWait: totalWait,
    maxWait: maxWait,
    details: details,
  );
}

bool _shareDays(List<_ProjectedPassenger> group) {
  if (group.isEmpty) return true;
  final firstDays = group.first.booking.days;
  if (firstDays.isEmpty) return true;
  return firstDays.any((d) => group.every((m) => m.booking.days.contains(d)));
}

ClusteringResult clusterCorridorPassengers({
  required List<PassengerBooking> passengers,
  required List<Waypoint> corridorRoute,
  int corridorIndex = 1,
  int maxWaitMinutes = 10,
  int maxSeats = 4,
  double defaultCorridorKm = 1.5,
  List<Driver> availableDrivers = const [],
}) {
  final defaultLimit = max(0, maxWaitMinutes);
  final corridorName = corridorRoute.isNotEmpty
      ? '${corridorRoute.first.name} – ${corridorRoute.last.name}'
      : 'Corridor $corridorIndex';

  final compatible = <_ProjectedPassenger>[];
  final unmatched = <UnmatchedPassenger>[];
  final exclusions = <DepartureExclusion>[];
  final suggestions = <AlternativeSlotSuggestion>[];

  for (final p in passengers) {
    final limit = max(0, p.maxWaitMinutes ?? defaultLimit);
    final effCorridorKm = p.corridorKm > 0 ? p.corridorKm : defaultCorridorKm;
    final pickupProj = projectOntoPolyline(p.pickup, corridorRoute);
    final dropProj = projectOntoPolyline(p.drop, corridorRoute);

    if (pickupProj.distanceKm > effCorridorKm ||
        dropProj.distanceKm > effCorridorKm ||
        (dropProj.alongKm - pickupProj.alongKm) < 0.5) {
      final msg =
          '${p.name} (${p.pickup.name} → ${p.drop.name}) does not match '
          'Corridor $corridorIndex ($corridorName) direction or ${effCorridorKm.toStringAsFixed(1)} km corridor.';
      exclusions.add(
        DepartureExclusion(
          targetId: p.id,
          targetName: p.name,
          kind: 'route',
          requestedMinutes: p.requestedDepartureMinutes,
          estimatedPickupMinutes: p.requestedDepartureMinutes,
          waitingMinutes: 0,
          maxWaitLimitMinutes: limit,
          reason: msg,
        ),
      );
      unmatched.add(
        UnmatchedPassenger(
          passengerId: p.id,
          passengerName: p.name,
          pickupName: p.pickup.name,
          dropName: p.drop.name,
          requestedDepartureMinutes: p.requestedDepartureMinutes,
          maxWaitLimitMinutes: limit,
          reason: msg,
        ),
      );
      continue;
    }

    final offsetMin = ((pickupProj.alongKm / _kAvgSpeedKmh) * 60.0).round();
    compatible.add(
      _ProjectedPassenger(
        booking: p,
        alongKm: pickupProj.alongKm,
        pickupOffsetMinutes: offsetMin,
        impliedStartMinutes: p.requestedDepartureMinutes - offsetMin,
        maxWaitLimit: limit,
      ),
    );
  }

  compatible.sort(
    (a, b) => a.impliedStartMinutes.compareTo(b.impliedStartMinutes),
  );

  // Dynamic programming over impliedStartMinutes to partition passengers into:
  // - multi-passenger pooled clusters (size 2..maxSeats) minimizing total wait
  // - solo passengers (size 1) only when pooling is infeasible or worse
  final n = compatible.length;
  final dpCost = List<int>.filled(n + 1, 1 << 29);
  final dpPrev = List<int>.filled(n + 1, -1);
  dpCost[0] = 0;

  const int soloPenalty = 500; // strongly prefer valid pools over solo riders
  const int groupPenalty = 5; // prefer fewer groups when total wait ties

  for (var end = 1; end <= n; end++) {
    for (var start = max(0, end - maxSeats); start < end; start++) {
      final slice = compatible.sublist(start, end);
      if (!_shareDays(slice)) continue;
      final eval = _evaluateGroupSchedule(slice);
      if (!eval.feasible) continue;

      final segmentCost = slice.length == 1
          ? soloPenalty
          : (eval.totalWait + groupPenalty);
      final candidateCost = dpCost[start] + segmentCost;
      if (candidateCost < dpCost[end]) {
        dpCost[end] = candidateCost;
        dpPrev[end] = start;
      }
    }
  }

  final partitionedGroups = <List<_ProjectedPassenger>>[];
  var cursor = n;
  while (cursor > 0) {
    final prev = dpPrev[cursor];
    if (prev < 0) break;
    partitionedGroups.add(compatible.sublist(prev, cursor));
    cursor = prev;
  }
  final orderedGroups = partitionedGroups.reversed.toList();

  final clusters = <DepartureCluster>[];
  final soloCandidates = <_ProjectedPassenger>[];

  for (final group in orderedGroups) {
    if (group.length == 1) {
      soloCandidates.add(group.first);
      continue;
    }

    final eval = _evaluateGroupSchedule(group);
    final groupNum = clusters.length + 1;
    final details = eval.details;
    final avgW = details.isEmpty ? 0.0 : eval.totalWait / details.length;

    final startLabel = formatTimeMinutes(eval.optimalStart);
    final reason =
        'Grouped ${details.length} compatible passengers along $corridorName '
        'with route start at $startLabel — total wait ${eval.totalWait} min '
        '(max individual wait ${eval.maxWait} min, all within limits).';

    clusters.add(
      DepartureCluster(
        clusterId: 'cluster_$groupNum',
        groupNumber: groupNum,
        corridorIndex: corridorIndex,
        corridorName: corridorName,
        proposedDepartureMinutes: eval.optimalStart,
        totalWaitingMinutes: eval.totalWait,
        maxWaitingMinutes: eval.maxWait,
        avgWaitingMinutes: avgW,
        reason: reason,
        passengers: details,
      ),
    );
  }

  // Explain why adjacent pooled clusters were separated rather than merged
  for (var i = 0; i < clusters.length - 1; i++) {
    final cA = clusters[i];
    final cB = clusters[i + 1];
    final gA = orderedGroups.firstWhere(
      (g) => g.any((m) => m.booking.id == cA.passengers.first.passengerId),
    );
    final gB = orderedGroups.firstWhere(
      (g) => g.any((m) => m.booking.id == cB.passengers.first.passengerId),
    );
    final combined = [...gA, ...gB];
    final minImp = combined.map((m) => m.impliedStartMinutes).reduce(min);
    final maxImp = combined.map((m) => m.impliedStartMinutes).reduce(max);
    final midStart = ((minImp + maxImp) / 2.0).round();
    var worstWait = 0;
    var worstName = cB.passengers.first.passengerName;
    var worstLimit = defaultLimit;
    for (final m in combined) {
      final w = (midStart - m.impliedStartMinutes).abs();
      if (w > worstWait) {
        worstWait = w;
        worstName = m.booking.name;
        worstLimit = m.maxWaitLimit;
      }
    }
    if (combined.length > maxSeats) {
      exclusions.add(
        DepartureExclusion(
          targetId: cB.clusterId,
          targetName: 'Group ${cB.groupNumber}',
          kind: 'passenger_cluster',
          requestedMinutes: cB.proposedDepartureMinutes,
          estimatedPickupMinutes: cA.proposedDepartureMinutes,
          waitingMinutes: worstWait,
          maxWaitLimitMinutes: worstLimit,
          reason:
              'Group ${cB.groupNumber} kept separate from Group ${cA.groupNumber}: '
              'vehicle seat limit ($maxSeats) or schedule gap would exceed capacity.',
        ),
      );
    } else if (worstWait > worstLimit) {
      exclusions.add(
        DepartureExclusion(
          targetId: cB.clusterId,
          targetName: 'Group ${cB.groupNumber}',
          kind: 'passenger_cluster',
          requestedMinutes: cB.proposedDepartureMinutes,
          estimatedPickupMinutes: cA.proposedDepartureMinutes,
          waitingMinutes: worstWait,
          maxWaitLimitMinutes: worstLimit,
          reason:
              'Group ${cB.groupNumber} (${formatTimeMinutes(cB.proposedDepartureMinutes)}) '
              'separated from Group ${cA.groupNumber} (${formatTimeMinutes(cA.proposedDepartureMinutes)}): '
              'merging causes $worstName to wait $worstWait min (> $worstLimit min max wait limit).',
        ),
      );
    }
  }

  // Build detailed explanations & alternative slot suggestions for unmatched solo passengers
  for (final solo in soloCandidates) {
    final reqMin = solo.booking.requestedDepartureMinutes;
    final limit = solo.maxWaitLimit;
    final soloSuggestions = <AlternativeSlotSuggestion>[];

    String exclusionReason;
    if (clusters.isNotEmpty) {
      // Find the closest existing cluster to explain why merging failed
      DepartureCluster? nearestCluster;
      var minDiff = 1 << 29;
      for (final c in clusters) {
        final diff =
            (c.proposedDepartureMinutes + solo.pickupOffsetMinutes - reqMin)
                .abs();
        if (diff < minDiff) {
          minDiff = diff;
          nearestCluster = c;
        }
      }

      final targetCluster = nearestCluster!;
      final originalGroup = orderedGroups.firstWhere(
        (g) => g.length >= 2 && g.any((m) => m.booking.id == targetCluster.passengers.first.passengerId),
      );
      final combined = [...originalGroup, solo];
      final combinedEval = _evaluateGroupSchedule(combined);

      // Find which passenger would violate their limit under midpoint compromise
      final minImp = combined.map((m) => m.impliedStartMinutes).reduce(min);
      final maxImp = combined.map((m) => m.impliedStartMinutes).reduce(max);
      final compromiseStart = ((minImp + maxImp) / 2.0).round();
      var worstWait = minDiff;
      var worstName = solo.booking.name;
      var worstLimit = limit;
      for (final m in combined) {
        final w = (compromiseStart - m.impliedStartMinutes).abs();
        if (w > m.maxWaitLimit && w >= worstWait) {
          worstWait = w;
          worstName = m.booking.name;
          worstLimit = m.maxWaitLimit;
        }
      }
      assert(!combinedEval.feasible || combined.length > maxSeats);

      final groupEval = _evaluateGroupSchedule(originalGroup);
      final targetImplied = solo.impliedStartMinutes > groupEval.startMax
          ? groupEval.startMax + limit
          : groupEval.startMin - limit;
      final shiftDep = targetImplied + solo.pickupOffsetMinutes;
      final estPickup =
          groupEval.optimalStart + solo.pickupOffsetMinutes;
      final shiftWait = (estPickup - shiftDep).abs().clamp(0, limit);

      final slotLabel = formatTimeMinutes(shiftDep);
      final altReason =
          'Shift ${solo.booking.name} from ${formatTimeMinutes(reqMin)} to $slotLabel '
          'to join Group ${targetCluster.groupNumber} (pickup ${formatTimeMinutes(estPickup)}, '
          '$shiftWait min wait).';

      soloSuggestions.add(
        AlternativeSlotSuggestion(
          departureMinutes: shiftDep,
          label: slotLabel,
          driverId: targetCluster.clusterId,
          driverName: 'Group ${targetCluster.groupNumber}',
          estimatedWaitMinutes: shiftWait,
          reason: altReason,
        ),
      );
      suggestions.add(soloSuggestions.first);

      exclusionReason =
          '${solo.booking.name} (${formatTimeMinutes(reqMin)} at ${solo.booking.pickup.name}) '
          'could not join Group ${targetCluster.groupNumber} (departs ${formatTimeMinutes(targetCluster.proposedDepartureMinutes)}): '
          'merging causes $worstName to wait $worstWait min (> $worstLimit min max wait limit).';

      exclusions.add(
        DepartureExclusion(
          targetId: solo.booking.id,
          targetName: solo.booking.name,
          kind: 'passenger_cluster',
          requestedMinutes: reqMin,
          estimatedPickupMinutes: estPickup,
          waitingMinutes: worstWait,
          maxWaitLimitMinutes: worstLimit,
          reason: exclusionReason,
          suggestedDepartureMinutes: shiftDep,
          suggestedSlotLabel: altReason,
        ),
      );
    } else {
      exclusionReason =
          '${solo.booking.name} (${formatTimeMinutes(reqMin)} at ${solo.booking.pickup.name}) '
          'has no compatible co-passengers within a $limit min waiting window.';
      exclusions.add(
        DepartureExclusion(
          targetId: solo.booking.id,
          targetName: solo.booking.name,
          kind: 'passenger_cluster',
          requestedMinutes: reqMin,
          estimatedPickupMinutes: reqMin,
          waitingMinutes: 0,
          maxWaitLimitMinutes: limit,
          reason: exclusionReason,
        ),
      );
    }

    // Also suggest an existing active Travo driver if one serves this passenger
    if (availableDrivers.isNotEmpty) {
      final soloReq = RideRequest(
        pickup: solo.booking.pickup,
        drop: solo.booking.drop,
        timeMinutes: reqMin,
        flexMinutes: max(25, limit + 15),
        maxWaitMinutes: max(limit, 15),
        days: solo.booking.days,
        corridorKm: solo.booking.corridorKm,
      );
      final driverMatches = findTopMatches(availableDrivers, soloReq, limit: 1);
      if (driverMatches.isNotEmpty) {
        final m = driverMatches.first;
        final drvSuggestion = AlternativeSlotSuggestion(
          departureMinutes: m.etaMinutes,
          label: formatTimeMinutes(m.etaMinutes),
          driverId: m.driver.id,
          driverName: m.driver.name,
          estimatedWaitMinutes: m.waitingBreakdown.userWaitingMinutes,
          reason:
              'Ride with ${m.driver.name} (${m.driver.type.toUpperCase()}) '
              'passing ${solo.booking.pickup.name} at ${formatTimeMinutes(m.etaMinutes)} '
              '(${m.waitingBreakdown.userWaitingMinutes} min wait)',
        );
        soloSuggestions.add(drvSuggestion);
        suggestions.add(drvSuggestion);
      }
    }

    unmatched.add(
      UnmatchedPassenger(
        passengerId: solo.booking.id,
        passengerName: solo.booking.name,
        pickupName: solo.booking.pickup.name,
        dropName: solo.booking.drop.name,
        requestedDepartureMinutes: reqMin,
        maxWaitLimitMinutes: limit,
        reason: exclusionReason,
        suggestions: soloSuggestions,
      ),
    );
  }

  return ClusteringResult(
    clusters: clusters,
    unmatchedPassengers: unmatched,
    exclusions: exclusions,
    suggestions: suggestions,
  );
}

ClusteringResult clusterMultiCorridorPassengers({
  required List<PassengerBooking> passengers,
  int? corridorIndex,
  int maxWaitMinutes = 10,
  int maxSeats = 4,
  double defaultCorridorKm = 1.5,
  List<Driver> availableDrivers = const [],
}) {
  if (corridorIndex != null &&
      corridorIndex >= 1 &&
      corridorIndex <= kCorridors.length) {
    final route =
        kCorridors[corridorIndex - 1].map((n) => kPlaces[n]!).toList();
    return clusterCorridorPassengers(
      passengers: passengers,
      corridorRoute: route,
      corridorIndex: corridorIndex,
      maxWaitMinutes: maxWaitMinutes,
      maxSeats: maxSeats,
      defaultCorridorKm: defaultCorridorKm,
      availableDrivers: availableDrivers,
    );
  }

  // Auto-assign passengers to compatible corridors (greedy set cover by corridor coverage)
  final remaining = List<PassengerBooking>.from(passengers);
  final corridorBuckets = <int, List<PassengerBooking>>{};

  while (remaining.isNotEmpty) {
    var bestCorridor = -1;
    var bestMatches = <PassengerBooking>[];
    var bestDetour = double.infinity;

    for (var c = 1; c <= kCorridors.length; c++) {
      final route = kCorridors[c - 1].map((n) => kPlaces[n]!).toList();
      final matched = <PassengerBooking>[];
      var detourSum = 0.0;
      for (final p in remaining) {
        final km = p.corridorKm > 0 ? p.corridorKm : defaultCorridorKm;
        final pProj = projectOntoPolyline(p.pickup, route);
        final dProj = projectOntoPolyline(p.drop, route);
        if (pProj.distanceKm <= km &&
            dProj.distanceKm <= km &&
            (dProj.alongKm - pProj.alongKm) >= 0.5) {
          matched.add(p);
          detourSum += pProj.distanceKm + dProj.distanceKm;
        }
      }
      if (matched.length > bestMatches.length ||
          (matched.length == bestMatches.length &&
              matched.isNotEmpty &&
              detourSum < bestDetour)) {
        bestCorridor = c;
        bestMatches = matched;
        bestDetour = detourSum;
      }
    }

    if (bestCorridor == -1 || bestMatches.isEmpty) {
      break;
    }

    corridorBuckets[bestCorridor] = bestMatches;
    final matchedIds = bestMatches.map((m) => m.id).toSet();
    remaining.removeWhere((p) => matchedIds.contains(p.id));
  }

  final allClusters = <DepartureCluster>[];
  final allUnmatched = <UnmatchedPassenger>[];
  final allExclusions = <DepartureExclusion>[];
  final allSuggestions = <AlternativeSlotSuggestion>[];

  for (final entry in corridorBuckets.entries) {
    final cIdx = entry.key;
    final route = kCorridors[cIdx - 1].map((n) => kPlaces[n]!).toList();
    final res = clusterCorridorPassengers(
      passengers: entry.value,
      corridorRoute: route,
      corridorIndex: cIdx,
      maxWaitMinutes: maxWaitMinutes,
      maxSeats: maxSeats,
      defaultCorridorKm: defaultCorridorKm,
      availableDrivers: availableDrivers,
    );

    for (final cluster in res.clusters) {
      final gNum = allClusters.length + 1;
      allClusters.add(
        DepartureCluster(
          clusterId: 'cluster_$gNum',
          groupNumber: gNum,
          corridorIndex: cluster.corridorIndex,
          corridorName: cluster.corridorName,
          proposedDepartureMinutes: cluster.proposedDepartureMinutes,
          totalWaitingMinutes: cluster.totalWaitingMinutes,
          maxWaitingMinutes: cluster.maxWaitingMinutes,
          avgWaitingMinutes: cluster.avgWaitingMinutes,
          reason: cluster.reason,
          passengers: cluster.passengers,
        ),
      );
    }
    allUnmatched.addAll(res.unmatchedPassengers);
    allExclusions.addAll(res.exclusions);
    allSuggestions.addAll(res.suggestions);
  }

  for (final p in remaining) {
    final limit = max(0, p.maxWaitMinutes ?? maxWaitMinutes);
    final msg =
        '${p.name} (${p.pickup.name} → ${p.drop.name}) has no matching Hyderabad corridor route.';
    allExclusions.add(
      DepartureExclusion(
        targetId: p.id,
        targetName: p.name,
        kind: 'route',
        requestedMinutes: p.requestedDepartureMinutes,
        estimatedPickupMinutes: p.requestedDepartureMinutes,
        waitingMinutes: 0,
        maxWaitLimitMinutes: limit,
        reason: msg,
      ),
    );
    allUnmatched.add(
      UnmatchedPassenger(
        passengerId: p.id,
        passengerName: p.name,
        pickupName: p.pickup.name,
        dropName: p.drop.name,
        requestedDepartureMinutes: p.requestedDepartureMinutes,
        maxWaitLimitMinutes: limit,
        reason: msg,
      ),
    );
  }

  return ClusteringResult(
    clusters: allClusters,
    unmatchedPassengers: allUnmatched,
    exclusions: allExclusions,
    suggestions: allSuggestions,
  );
}
