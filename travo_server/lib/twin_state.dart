import 'dart:math';

import 'matching.dart';
import 'models.dart';
import 'seed_data.dart';

class StandingRider {
  final String id;
  final String name;
  final String standingDriverId;
  String todayDriverId;
  final RideRequest request;

  StandingRider({
    required this.id,
    required this.name,
    required this.standingDriverId,
    required this.request,
  }) : todayDriverId = standingDriverId;
}

class DisruptionResult {
  final String event;
  final List<String> steps;
  final int affectedCount;
  final List<MatchResult> updatedMatches;
  final MatchResult? returnMatch;
  final bool sameReturnDriver;
  final String? returnStatus;
  final String todayOnlyNote;
  final List<Driver> drivers;
  final List<Map<String, dynamic>> density;
  final List<DepartureExclusion> exclusions;
  final List<AlternativeSlotSuggestion> suggestions;

  const DisruptionResult({
    required this.event,
    required this.steps,
    required this.affectedCount,
    required this.updatedMatches,
    required this.returnMatch,
    this.sameReturnDriver = false,
    this.returnStatus,
    required this.todayOnlyNote,
    required this.drivers,
    required this.density,
    this.exclusions = const [],
    this.suggestions = const [],
  });

  Map<String, dynamic> toJson() => {
        'event': event,
        'steps': steps,
        'affectedCount': affectedCount,
        'matches': updatedMatches.map((m) => m.toJson()).toList(),
        'returnMatch': returnMatch?.toJson(),
        'sameReturnDriver': sameReturnDriver,
        'returnStatus': returnStatus,
        'todayOnlyNote': todayOnlyNote,
        'drivers': drivers.map((d) => d.toJson()).toList(),
        'density': density,
        'exclusions': exclusions.map((e) => e.toJson()).toList(),
        'suggestions': suggestions.map((s) => s.toJson()).toList(),
      };
}

class TwinState {
  final List<Driver> _baseDrivers;
  final Set<String> _cancelledDriverIds = {};
  final Map<String, int> _driverDelays = {};
  final Map<int, int> _corridorDelays = {};
  final List<StandingRider> _standingRiders = [];

  TwinState({List<Driver>? baseDrivers})
      : _baseDrivers = baseDrivers ?? createSeedDrivers(seed: 42) {
    _seedStandingRiders();
  }

  void reset() {
    _cancelledDriverIds.clear();
    _driverDelays.clear();
    _corridorDelays.clear();
    _standingRiders.clear();
    _seedStandingRiders();
  }

  void _seedStandingRiders() {
    // Seed standing commuter riders across all 6 corridors without exhausting
    // every driver's seats so alternatives remain available in the twin.
    const sampleNames = [
      'Aarav',
      'Bhavna',
      'Charan',
      'Diya',
      'Esha',
      'Farhan',
      'Gauri',
      'Harsh',
      'Ishaan',
      'Jaya',
      'Kiran',
      'Lavanya',
    ];
    var nameIdx = 0;

    for (var corridor = 1; corridor <= kCorridors.length; corridor++) {
      final corridorDrivers =
          _baseDrivers.where((d) => d.corridorIndex == corridor).toList();
      if (corridorDrivers.isEmpty) continue;

      // Pick up to 2 drivers on this corridor (prefer cars with >= 2 seats)
      final multiSeat =
          corridorDrivers.where((d) => d.seats >= 2).take(2).toList();
      final targets = multiSeat.isNotEmpty
          ? multiSeat
          : corridorDrivers.take(1).toList();

      for (final d in targets) {
        final pickupIdx = d.route.length >= 3 && (nameIdx % 2 == 1) ? 1 : 0;
        final pickup = d.route[pickupIdx];
        final drop = d.route.last;
        final pickupProj = projectOntoPolyline(pickup, d.route);
        final etaAtPickup =
            d.departureMinutes + ((pickupProj.alongKm / 24.0) * 60.0).round();
        const requestOffsets = [-3, 2, -2, 4, 1, -4];
        final riderOffset = requestOffsets[nameIdx % requestOffsets.length];
        final riderName = sampleNames[nameIdx % sampleNames.length];
        nameIdx++;
        _standingRiders.add(
          StandingRider(
            id: 'rdr_${nameIdx.toString().padLeft(2, '0')}',
            name: riderName,
            standingDriverId: d.id,
            request: RideRequest(
              pickup: pickup,
              drop: drop,
              timeMinutes: etaAtPickup + riderOffset,
              flexMinutes: 25,
              maxWaitMinutes: 10,
              type: 'any',
              days: List<int>.from(d.days),
            ),
          ),
        );
      }
    }
  }

  int _ridersOnDriverToday(String driverId) {
    return _standingRiders.where((r) => r.todayDriverId == driverId).length;
  }

  List<Driver> get effectiveDrivers {
    return _baseDrivers.map((d) {
      final isActive = !_cancelledDriverIds.contains(d.id);
      final delay =
          (_driverDelays[d.id] ?? 0) + (_corridorDelays[d.corridorIndex] ?? 0);
      final used = _ridersOnDriverToday(d.id);
      final remainingSeats = max(0, d.seats - used);
      // Keep at least 1 seat when only 1 standing rider was seeded on a 1-seat
      // fallback driver, otherwise use remainingSeats.
      final seats = d.seats >= 2 ? max(1, remainingSeats) : remainingSeats;
      return d.copyWith(
        active: isActive,
        delayMinutes: delay,
        departureMinutes: d.departureMinutes + delay,
        seats: seats,
      );
    }).toList();
  }

  Map<String, List<PassengerBooking>> get coPassengersByDriver {
    final map = <String, List<PassengerBooking>>{};
    for (final r in _standingRiders) {
      map.putIfAbsent(r.todayDriverId, () => []).add(
            PassengerBooking(
              id: r.id,
              name: r.name,
              pickup: r.request.pickup,
              drop: r.request.drop,
              requestedDepartureMinutes: r.request.timeMinutes,
              days: r.request.days,
              corridorKm: r.request.corridorKm,
            ),
          );
    }
    return map;
  }

  ({
    List<MatchResult> matches,
    List<DepartureExclusion> exclusions,
    List<AlternativeSlotSuggestion> suggestions,
  }) matchWithDiagnostics(RideRequest request, {int limit = 3}) {
    return findTopMatchesWithDiagnostics(
      effectiveDrivers,
      request,
      coPassengersByDriver: coPassengersByDriver,
      limit: limit,
    );
  }

  List<MatchResult> match(RideRequest request, {int limit = 3}) {
    return findTopMatches(
      effectiveDrivers,
      request,
      coPassengersByDriver: coPassengersByDriver,
      limit: limit,
    );
  }

  List<Map<String, dynamic>> getDensity() {
    final drivers = effectiveDrivers;
    final result = <Map<String, dynamic>>[];

    for (var i = 0; i < kCorridors.length; i++) {
      final corridorIdx = i + 1;
      final stops = kCorridors[i];
      final onCorridor =
          drivers.where((d) => d.corridorIndex == corridorIdx).toList();
      final activeDrivers = onCorridor.where((d) => d.active).toList();
      final driverIds = onCorridor.map((d) => d.id).toSet();
      final riderCount = _standingRiders
          .where((r) => driverIds.contains(r.todayDriverId))
          .length;
      final seatsLeft =
          activeDrivers.fold<int>(0, (sum, d) => sum + d.seats);

      result.add({
        'corridorIndex': corridorIdx,
        'name': '${stops.first} – ${stops.last}',
        'stops': stops,
        'activeDrivers': activeDrivers.length,
        'totalDrivers': onCorridor.length,
        'riders': riderCount,
        'delayMinutes': _corridorDelays[corridorIdx] ?? 0,
        'seatsLeft': seatsLeft,
      });
    }
    return result;
  }

  DisruptionResult applyDisruption({
    required String event,
    String? driverId,
    int? corridorIndex,
    RideRequest? userRequest,
    String? selectedDriverId,
  }) {
    final steps = <String>[];

    if (event == 'driver_cancels') {
      final target = _resolveDriver(driverId ?? selectedDriverId);
      _cancelledDriverIds.add(target.id);

      final affectedStanding = _standingRiders
          .where((r) => r.todayDriverId == target.id)
          .toList();
      final userAffected =
          selectedDriverId != null && selectedDriverId == target.id;
      final affectedTotal =
          affectedStanding.length + (userAffected ? 1 : 0);

      steps.add(
        'Watcher: ${target.name} cancelled, '
        '$affectedTotal rider${affectedTotal == 1 ? '' : 's'} affected'
        '${userAffected ? ' (including your trip)' : ''}.',
      );

      final sim = _simulateAlternatives(
        affectedStanding: affectedStanding,
        userRequest: userRequest,
        excludeDriverId: target.id,
        originalCorridor: target.corridorIndex,
        originalType: target.type,
      );
      steps.add(sim.simulatorLine);

      // Planner applies today-only reassignments without modifying standingDriverId
      for (final item in sim.standingReplacements.entries) {
        item.key.todayDriverId = item.value.driver.id;
      }
      steps.add(sim.plannerLine);

      final diag = userRequest == null
          ? (
              matches: <MatchResult>[],
              exclusions: <DepartureExclusion>[],
              suggestions: <AlternativeSlotSuggestion>[],
            )
          : _matchWithFallbackDiagnostics(userRequest);
      final updatedMatches = diag.matches;
      final ret = userRequest == null
          ? (returnMatch: null, sameReturnDriver: false, returnStatus: null)
          : findReturnMatch(
              effectiveDrivers,
              userRequest,
              morningBest:
                  updatedMatches.isNotEmpty ? updatedMatches.first : null,
            );

      return DisruptionResult(
        event: event,
        steps: steps,
        affectedCount: affectedTotal,
        updatedMatches: updatedMatches,
        returnMatch: ret.returnMatch,
        sameReturnDriver: ret.sameReturnDriver,
        returnStatus: ret.returnStatus,
        todayOnlyNote:
            'Applied for today only — standing recurring group remains unchanged.',
        drivers: effectiveDrivers,
        density: getDensity(),
        exclusions: diag.exclusions,
        suggestions: diag.suggestions,
      );
    }

    if (event == 'driver_late') {
      final target = _resolveDriver(driverId ?? selectedDriverId);
      _driverDelays[target.id] = (_driverDelays[target.id] ?? 0) + 15;
      final totalDelay = _driverDelays[target.id]!;

      final affectedStanding = _standingRiders
          .where((r) => r.todayDriverId == target.id)
          .toList();
      final userAffected =
          selectedDriverId != null && selectedDriverId == target.id;
      final affectedTotal =
          affectedStanding.length + (userAffected ? 1 : 0);

      steps.add(
        'Watcher: ${target.name} is running +$totalDelay min late, '
        '$affectedTotal rider${affectedTotal == 1 ? '' : 's'} impacted.',
      );

      final sim = _simulateAlternatives(
        affectedStanding: affectedStanding,
        userRequest: userRequest,
        excludeDriverId: null, // delayed driver is still an option if within flex
        originalCorridor: target.corridorIndex,
        originalType: target.type,
      );
      steps.add(sim.simulatorLine);

      for (final item in sim.standingReplacements.entries) {
        item.key.todayDriverId = item.value.driver.id;
      }
      steps.add(sim.plannerLine);

      final diag = userRequest == null
          ? (
              matches: <MatchResult>[],
              exclusions: <DepartureExclusion>[],
              suggestions: <AlternativeSlotSuggestion>[],
            )
          : _matchWithFallbackDiagnostics(userRequest);
      final updatedMatches = diag.matches;
      final ret = userRequest == null
          ? (returnMatch: null, sameReturnDriver: false, returnStatus: null)
          : findReturnMatch(
              effectiveDrivers,
              userRequest,
              morningBest:
                  updatedMatches.isNotEmpty ? updatedMatches.first : null,
            );

      return DisruptionResult(
        event: event,
        steps: steps,
        affectedCount: affectedTotal,
        updatedMatches: updatedMatches,
        returnMatch: ret.returnMatch,
        sameReturnDriver: ret.sameReturnDriver,
        returnStatus: ret.returnStatus,
        todayOnlyNote:
            'Applied for today only — standing recurring schedule unchanged.',
        drivers: effectiveDrivers,
        density: getDensity(),
        exclusions: diag.exclusions,
        suggestions: diag.suggestions,
      );
    }

    if (event == 'corridor_slows') {
      final targetCorridor = _resolveCorridor(
        corridorIndex,
        selectedDriverId ?? driverId,
      );
      _corridorDelays[targetCorridor] =
          (_corridorDelays[targetCorridor] ?? 0) + 20;
      final delay = _corridorDelays[targetCorridor]!;
      final corridorStops = kCorridors[targetCorridor - 1];
      final corridorLabel = '${corridorStops.first}–${corridorStops.last}';

      final corridorDriverIds = _baseDrivers
          .where((d) => d.corridorIndex == targetCorridor)
          .map((d) => d.id)
          .toSet();
      final affectedStanding = _standingRiders
          .where((r) => corridorDriverIds.contains(r.todayDriverId))
          .toList();
      final userDriver = selectedDriverId == null
          ? null
          : _baseDrivers
              .where((d) => d.id == selectedDriverId)
              .firstOrNull;
      final userAffected =
          userDriver != null && userDriver.corridorIndex == targetCorridor;
      final affectedTotal =
          affectedStanding.length + (userAffected ? 1 : 0);

      steps.add(
        'Watcher: Corridor $targetCorridor ($corridorLabel) slowed +$delay min, '
        '$affectedTotal rider${affectedTotal == 1 ? '' : 's'} affected.',
      );

      final sim = _simulateAlternatives(
        affectedStanding: affectedStanding,
        userRequest: userRequest,
        excludeDriverId: null,
        originalCorridor: targetCorridor,
        originalType: userDriver?.type ?? 'any',
      );
      steps.add(sim.simulatorLine);

      for (final item in sim.standingReplacements.entries) {
        item.key.todayDriverId = item.value.driver.id;
      }
      steps.add(sim.plannerLine);

      final diag = userRequest == null
          ? (
              matches: <MatchResult>[],
              exclusions: <DepartureExclusion>[],
              suggestions: <AlternativeSlotSuggestion>[],
            )
          : _matchWithFallbackDiagnostics(userRequest);
      final updatedMatches = diag.matches;
      final ret = userRequest == null
          ? (returnMatch: null, sameReturnDriver: false, returnStatus: null)
          : findReturnMatch(
              effectiveDrivers,
              userRequest,
              morningBest:
                  updatedMatches.isNotEmpty ? updatedMatches.first : null,
            );

      return DisruptionResult(
        event: event,
        steps: steps,
        affectedCount: affectedTotal,
        updatedMatches: updatedMatches,
        returnMatch: ret.returnMatch,
        sameReturnDriver: ret.sameReturnDriver,
        returnStatus: ret.returnStatus,
        todayOnlyNote:
            'Today-only corridor reroute applied — standing group unchanged.',
        drivers: effectiveDrivers,
        density: getDensity(),
        exclusions: diag.exclusions,
        suggestions: diag.suggestions,
      );
    }

    throw ArgumentError('Unknown disruption event: $event');
  }

  Driver _resolveDriver(String? driverId) {
    if (driverId != null) {
      final exact = _baseDrivers.where((d) => d.id == driverId).firstOrNull;
      if (exact != null) return exact;
    }
    final active =
        _baseDrivers.where((d) => !_cancelledDriverIds.contains(d.id)).toList();
    return active.isNotEmpty ? active.first : _baseDrivers.first;
  }

  int _resolveCorridor(int? corridorIndex, String? driverId) {
    if (corridorIndex != null &&
        corridorIndex >= 1 &&
        corridorIndex <= kCorridors.length) {
      return corridorIndex;
    }
    if (driverId != null) {
      final d = _baseDrivers.where((x) => x.id == driverId).firstOrNull;
      if (d != null) return d.corridorIndex;
    }
    return 1;
  }

  ({
    List<MatchResult> matches,
    List<DepartureExclusion> exclusions,
    List<AlternativeSlotSuggestion> suggestions,
  }) _matchWithFallbackDiagnostics(RideRequest request) {
    final direct = matchWithDiagnostics(request, limit: 3);
    if (direct.matches.isNotEmpty) return direct;

    // Fallback 1: offer the other ride type ('any') if user restricted car/bike
    if (request.type != 'any') {
      final anyType = RideRequest(
        pickup: request.pickup,
        drop: request.drop,
        timeMinutes: request.timeMinutes,
        flexMinutes: request.flexMinutes,
        maxWaitMinutes: request.maxWaitMinutes,
        type: 'any',
        days: request.days,
        returnTimeMinutes: request.returnTimeMinutes,
        womenOnly: request.womenOnly,
        verifiedOnly: request.verifiedOnly,
        weights: request.weights,
        corridorKm: request.corridorKm,
      );
      final altTypeMatches = matchWithDiagnostics(anyType, limit: 3);
      if (altTypeMatches.matches.isNotEmpty) return altTypeMatches;
    }

    // Fallback 2: widen corridor, flex, and max wait for emergency disruption recovery
    final widened = RideRequest(
      pickup: request.pickup,
      drop: request.drop,
      timeMinutes: request.timeMinutes,
      flexMinutes: max(request.flexMinutes + 15, 35),
      maxWaitMinutes: max(request.maxWaitMinutes + 15, 30),
      type: 'any',
      days: request.days,
      returnTimeMinutes: request.returnTimeMinutes,
      womenOnly: request.womenOnly,
      verifiedOnly: request.verifiedOnly,
      weights: request.weights,
      corridorKm: max(request.corridorKm, 2.5),
    );
    return matchWithDiagnostics(widened, limit: 3);
  }

  List<MatchResult> _matchWithFallback(RideRequest request) {
    return _matchWithFallbackDiagnostics(request).matches;
  }

  ({
    String simulatorLine,
    String plannerLine,
    Map<StandingRider, MatchResult> standingReplacements,
  }) _simulateAlternatives({
    required List<StandingRider> affectedStanding,
    required RideRequest? userRequest,
    required String? excludeDriverId,
    required int originalCorridor,
    required String originalType,
  }) {
    final currentDrivers = effectiveDrivers;
    final activeCandidates = currentDrivers
        .where((d) => d.active && d.id != excludeDriverId && d.seats > 0)
        .toList();

    var triedAlternatives = 0;
    MatchResult? headlineBest;
    final standingReplacements = <StandingRider, MatchResult>{};

    if (userRequest != null) {
      triedAlternatives = activeCandidates.length;
      final userCandidates = _matchWithFallback(userRequest);
      if (userCandidates.isNotEmpty) {
        headlineBest = userCandidates.first;
      }
    }

    for (final rider in affectedStanding) {
      final matches = findTopMatches(activeCandidates, rider.request, limit: 3);
      triedAlternatives = max(triedAlternatives, activeCandidates.length);
      if (matches.isNotEmpty) {
        standingReplacements[rider] = matches.first;
        headlineBest ??= matches.first;
      }
    }

    if (headlineBest == null) {
      return (
        simulatorLine:
            'Simulator: tried $triedAlternatives active drivers, no immediate match within corridor/flex.',
        plannerLine:
            'Planner: widened search suggested; standing recurring group kept intact.',
        standingReplacements: standingReplacements,
      );
    }

    final bestDriver = headlineBest.driver;
    final signedDelta = userRequest != null
        ? headlineBest.etaMinutes - userRequest.timeMinutes
        : headlineBest.timeGapMinutes;
    final deltaStr =
        signedDelta >= 0 ? '+$signedDelta min' : '$signedDelta min';

    final strategy = bestDriver.corridorIndex != originalCorridor
        ? 'switched to Corridor ${bestDriver.corridorIndex}'
        : (bestDriver.type != originalType && originalType != 'any'
            ? 'offered ${bestDriver.type} alternative'
            : 'promoted backup');

    final simulatorLine =
        'Simulator: tried $triedAlternatives alternatives, best is '
        '${bestDriver.name} (${headlineBest.score.round()}%, $deltaStr).';

    final totalReassigned =
        standingReplacements.length + (userRequest != null ? 1 : 0);
    final plannerLine =
        'Planner: $strategy and reassigned $totalReassigned '
        'rider${totalReassigned == 1 ? '' : 's'} for today only; '
        'new backups lined up.';

    return (
      simulatorLine: simulatorLine,
      plannerLine: plannerLine,
      standingReplacements: standingReplacements,
    );
  }
}
