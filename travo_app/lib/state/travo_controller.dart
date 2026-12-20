import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/api_config.dart';
import '../models/ride_models.dart';
import '../services/travo_api.dart';

enum AppTab {
  home,
  rides,
  trips,
  profile,
}

class TravoController extends ChangeNotifier {
  final TravoApi _api;
  final bool autoConnectWs;

  TravoController({
    TravoApi? api,
    bool autoLoad = true,
    this.autoConnectWs = true,
  }) : _api = api ?? TravoApi() {
    if (autoLoad) {
      loadInitialData();
      if (autoConnectWs) {
        connectLiveStream();
      }
    }
  }

  AppTab currentTab = AppTab.home;
  ThemeMode themeMode = ThemeMode.light;

  List<Place> places = [];
  List<DriverInfo> drivers = [];
  List<CorridorDensity> density = [];
  bool loadingInitial = true;
  String? loadError;

  // User profile & default preferences
  String userName = 'Sudiksha Rao';
  String userEmail = 'sudiksha.rao@hyderabadtech.in';
  bool emailVerified = true;
  String emergencyContacts = 'Ananya (Sister), Karthik (Colleague)';

  // Commute search state
  Place? pickup;
  Place? drop;
  TimeOfDay departureTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay? returnTime = const TimeOfDay(hour: 18, minute: 10);
  int flexMinutes = 25;
  int maxWaitMinutes = 10;
  String rideType = 'any';
  final Set<int> selectedDays = {0, 1, 2, 3, 4};
  bool womenOnly = false;
  bool verifiedOnly = false;
  ScoreWeights weights = const ScoreWeights();
  double corridorKm = 1.5;

  String? understoodLine;
  bool parsingNl = false;

  // Find Rides state
  bool searching = false;
  bool reranking = false;
  bool hasSearched = false;
  String? searchError;
  List<MatchResult> matches = [];
  List<DepartureExclusion> exclusions = [];
  List<AlternativeSlotSuggestion> suggestions = [];
  MatchResult? returnMatch;
  bool sameReturnDriver = false;
  String? returnStatus;
  String? selectedDriverId;

  // Create Ride Pool state (4-passenger default matching Part 2 example)
  List<PoolPassengerDraft> poolPassengers = [];
  int? poolCorridorFilter; // null = Auto-detect compatible corridors
  int poolMaxSeats = 4;
  bool poolLoading = false;
  String? poolError;
  ClusteringResponse? poolResult;

  // Disruption & Live Simulation state
  String? disruptDriverId;
  int disruptCorridor = 1;
  bool disrupting = false;
  List<String> visibleReasoningSteps = [];
  String? todayOnlyNote;
  String? reassignedNotice;

  int simClockMinutes = 495; // 8:15 AM
  String simClockLabel = '8:15 AM';
  int simSpeed = 1;
  bool wsConnected = false;
  bool showDemand = false;
  Map<String, LiveDriverState> livePositions = {};

  // My Trips state
  final List<SavedTrip> trips = [];

  Timer? _debounceTimer;
  Timer? _reasoningTimer;
  Timer? _wsReconnectTimer;
  WebSocketChannel? _wsChannel;
  StreamSubscription<dynamic>? _wsSub;
  bool _disposed = false;
  int _requestSeq = 0;

  @override
  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    _reasoningTimer?.cancel();
    _wsReconnectTimer?.cancel();
    _wsSub?.cancel();
    _wsChannel?.sink.close();
    super.dispose();
  }

  void setTab(AppTab tab) {
    if (currentTab == tab) return;
    currentTab = tab;
    notifyListeners();
  }

  void toggleTheme() {
    themeMode = themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (themeMode == mode) return;
    themeMode = mode;
    notifyListeners();
  }

  void updateProfile({
    required String name,
    required String email,
    required String contacts,
  }) {
    userName = name.trim().isEmpty ? userName : name.trim();
    userEmail = email.trim().isEmpty ? userEmail : email.trim();
    emergencyContacts =
        contacts.trim().isEmpty ? emergencyContacts : contacts.trim();
    notifyListeners();
  }

  DriverInfo? get selectedDriver {
    if (selectedDriverId == null) return null;
    for (final m in matches) {
      if (m.driver.id == selectedDriverId) return m.driver;
    }
    if (returnMatch != null && returnMatch!.driver.id == selectedDriverId) {
      return returnMatch!.driver;
    }
    for (final d in drivers) {
      if (d.id == selectedDriverId) return d;
    }
    return null;
  }

  Future<void> loadInitialData() async {
    loadingInitial = true;
    loadError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _api.fetchPlaces(),
        _api.fetchDrivers(),
        _api.fetchDensity(),
      ]);
      places = results[0] as List<Place>;
      drivers = results[1] as List<DriverInfo>;
      density = results[2] as List<CorridorDensity>;

      pickup ??= places.firstWhere(
        (p) => p.name == 'Kondapur',
        orElse: () => places.first,
      );
      drop ??= places.firstWhere(
        (p) => p.name == 'Gachibowli',
        orElse: () => places.last,
      );
      disruptDriverId ??= drivers.isNotEmpty ? drivers.first.id : null;

      if (poolPassengers.isEmpty) {
        _initDefaultPoolPassengers();
      }
      if (trips.isEmpty) {
        _seedInitialTrips();
      }

      loadingInitial = false;
      notifyListeners();
    } catch (e) {
      loadError = "Can't reach the server. Is it running on localhost:8080?";
      loadingInitial = false;
      notifyListeners();
    }
  }

  void _initDefaultPoolPassengers() {
    Place byName(String name) => places.firstWhere(
          (p) => p.name == name,
          orElse: () => places.first,
        );
    final miyapur = byName('Miyapur');
    final kondapur = byName('Kondapur');
    final gachibowli = byName('Gachibowli');
    final finDist = byName('Financial District');

    poolPassengers = [
      PoolPassengerDraft(
        id: 'pax_1',
        name: 'Passenger 1 (Aarav)',
        pickup: miyapur,
        drop: finDist,
        requestedMinutes: 480, // 8:00 AM
        maxWaitMinutes: 10,
      ),
      PoolPassengerDraft(
        id: 'pax_2',
        name: 'Passenger 2 (Bhavna)',
        pickup: miyapur,
        drop: finDist,
        requestedMinutes: 490, // 8:10 AM
        maxWaitMinutes: 10,
      ),
      PoolPassengerDraft(
        id: 'pax_3',
        name: 'Passenger 3 (Charan)',
        pickup: kondapur,
        drop: finDist,
        requestedMinutes: 495, // 8:15 AM
        maxWaitMinutes: 10,
      ),
      PoolPassengerDraft(
        id: 'pax_4',
        name: 'Passenger 4 (Diya)',
        pickup: gachibowli,
        drop: finDist,
        requestedMinutes: 525, // 8:45 AM
        maxWaitMinutes: 10,
      ),
    ];
  }

  void resetPoolToFourPassengerExample() {
    if (places.isEmpty) return;
    _initDefaultPoolPassengers();
    poolCorridorFilter = null;
    poolResult = null;
    poolError = null;
    notifyListeners();
  }

  void _seedInitialTrips() {
    if (drivers.isEmpty || places.isEmpty) return;
    Place byName(String name) => places.firstWhere(
          (p) => p.name == name,
          orElse: () => places.first,
        );

    final d1 = drivers.first;
    final d2 = drivers.length > 1 ? drivers[1] : drivers.first;
    final d3 = drivers.length > 2 ? drivers[2] : drivers.first;

    MatchResult makeQuickMatch(DriverInfo d, int eta, int waitMin, String reason) {
      return MatchResult(
        driver: d,
        score: 91.0,
        etaMinutes: eta,
        timeGapMinutes: waitMin,
        overlapRatio: 0.94,
        detourKm: 0.4,
        pickupDistanceKm: 0.2,
        dropDistanceKm: 0.2,
        nearestPickupWaypoint: d.route.first.name,
        nearestPickupWalkKm: 0.2,
        factors: const FactorScores(
          overlap: 0.94,
          timeFit: 0.88,
          reliability: 0.92,
          lowDetour: 0.90,
          rideType: 1.0,
          waitingTime: 0.85,
        ),
        reason: reason,
        sharedDays: d.days,
        waitingBreakdown: WaitingBreakdown(
          maxWaitLimitMinutes: 10,
          userWaitingMinutes: waitMin,
          groupMaxWaitMinutes: waitMin,
          groupAvgWaitMinutes: waitMin.toDouble(),
          proposedDriverDepartureMinutes: d.departureMinutes,
          passengers: [
            PassengerWaitDetail(
              passengerId: 'you',
              passengerName: 'You',
              pickupName: d.route.first.name,
              dropName: d.route.last.name,
              requestedDepartureMinutes: eta - waitMin,
              estimatedPickupMinutes: eta,
              waitingMinutes: waitMin,
              maxWaitLimitMinutes: 10,
              signedDeltaMinutes: waitMin,
              isCurrentUser: true,
            ),
          ],
        ),
      );
    }

    final upcomingMatch = makeQuickMatch(
      d1,
      d1.departureMinutes,
      2,
      'Confirmed daily morning commute along Corridor ${d1.corridorIndex}.',
    );
    final returnDemo = makeQuickMatch(
      d1,
      d1.departureMinutes + 540,
      4,
      'Evening return pool along reversed Corridor ${d1.corridorIndex}.',
    );
    final prevMatch = makeQuickMatch(
      d2,
      d2.departureMinutes,
      3,
      'Completed recurring office commute.',
    );
    final cancelledMatch = makeQuickMatch(
      d3,
      d3.departureMinutes,
      6,
      'Previously scheduled ride.',
    );

    trips.addAll([
      SavedTrip(
        id: 'trip_seed_1',
        match: upcomingMatch,
        pickup: d1.route.first,
        drop: d1.route.last,
        status: TripStatus.upcoming,
        dateLabel: 'Tomorrow • Morning Commute',
        returnMatch: returnDemo,
        returnStatus: 'Same partner (${d1.name}) confirmed for return.',
        shared: true,
      ),
      SavedTrip(
        id: 'trip_seed_2',
        match: prevMatch,
        pickup: d2.route.first,
        drop: d2.route.last,
        status: TripStatus.previous,
        dateLabel: 'Yesterday • Completed',
        shared: true,
      ),
      SavedTrip(
        id: 'trip_seed_3',
        match: cancelledMatch,
        pickup: byName(d3.route.first.name),
        drop: byName(d3.route.last.name),
        status: TripStatus.cancelled,
        dateLabel: 'Mon • Cancelled',
        cancelReason: 'Driver cancelled due to sudden schedule change.',
      ),
    ]);
  }

  SavedTrip? get nextUpcomingTrip {
    for (final t in trips) {
      if (t.status == TripStatus.upcoming) return t;
    }
    return null;
  }

  SavedTrip? get yesterdaysTrip {
    for (final t in trips) {
      if (t.status == TripStatus.previous) return t;
    }
    return trips.isNotEmpty ? trips.first : null;
  }

  String get optionsSummary {
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final sorted = selectedDays.toList()..sort();
    final String dayPart;
    if (sorted.length == 6) {
      dayPart = 'Mon to Sat';
    } else if (sorted.length == 5 &&
        sorted[0] == 0 &&
        sorted[4] == 4) {
      dayPart = 'Mon to Fri';
    } else if (sorted.isEmpty) {
      dayPart = 'No days';
    } else {
      dayPart = sorted.map((d) => dayNames[d]).join(', ');
    }

    final vehiclePart = switch (rideType) {
      'car' => 'car only',
      'bike' => 'bike only',
      _ => 'any vehicle',
    };

    final parts = <String>[dayPart, vehiclePart];
    if (returnTime != null) {
      final rm = returnTime!.hour * 60 + returnTime!.minute;
      final h24 = rm ~/ 60;
      final m = rm % 60;
      final suf = h24 >= 12 ? 'PM' : 'AM';
      final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
      parts.add('return $h12:${m.toString().padLeft(2, '0')} $suf');
    } else {
      parts.add('no return');
    }
    if (verifiedOnly) parts.add('verified only');
    if (womenOnly) parts.add('women only');
    return parts.join(', ');
  }

  Future<void> repeatYesterdaysRide() async {
    final prev = yesterdaysTrip;
    if (prev != null) {
      pickup = places.firstWhere(
        (p) => p.name == prev.pickup.name,
        orElse: () => prev.pickup,
      );
      drop = places.firstWhere(
        (p) => p.name == prev.drop.name,
        orElse: () => prev.drop,
      );
      final dep = prev.match.etaMinutes;
      departureTime = TimeOfDay(hour: (dep ~/ 60) % 24, minute: dep % 60);
    }
    await findMatches(navigateToResults: true);
  }

  void toggleReturnTrip(bool enabled) {
    if (enabled) {
      returnTime ??= TimeOfDay(
        hour: (departureTime.hour + 9) % 24,
        minute: departureTime.minute,
      );
    } else {
      returnTime = null;
    }
    notifyListeners();
    scheduleLiveRerank();
  }

  void setPickup(Place p) {
    pickup = p;
    notifyListeners();
  }

  void setDrop(Place p) {
    drop = p;
    notifyListeners();
  }

  void swapPickupDrop() {
    final old = pickup;
    pickup = drop;
    drop = old;
    notifyListeners();
  }

  void setDepartureTime(TimeOfDay t) {
    departureTime = t;
    notifyListeners();
  }

  void setReturnTime(TimeOfDay? t) {
    returnTime = t;
    notifyListeners();
  }

  void setFlexMinutes(int minutes) {
    flexMinutes = minutes;
    notifyListeners();
  }

  void setMaxWaitMinutes(int minutes) {
    maxWaitMinutes = minutes;
    notifyListeners();
    scheduleLiveRerank();
  }

  void setRideType(String type) {
    rideType = type;
    notifyListeners();
  }

  void toggleDay(int day) {
    if (selectedDays.contains(day)) {
      if (selectedDays.length > 1) {
        selectedDays.remove(day);
      }
    } else {
      selectedDays.add(day);
    }
    notifyListeners();
  }

  void setVerifiedOnly(bool v) {
    verifiedOnly = v;
    notifyListeners();
    scheduleLiveRerank();
  }

  void setWomenOnly(bool v) {
    womenOnly = v;
    notifyListeners();
    scheduleLiveRerank();
  }

  void setWeights(ScoreWeights w) {
    weights = w;
    notifyListeners();
    scheduleLiveRerank();
  }

  void setCorridorKm(double km) {
    corridorKm = km;
    notifyListeners();
    scheduleLiveRerank();
  }

  void resetWeights() {
    weights = const ScoreWeights();
    corridorKm = 1.5;
    notifyListeners();
    scheduleLiveRerank();
  }

  void selectDriver(String driverId) {
    selectedDriverId = driverId;
    notifyListeners();
  }

  void scheduleLiveRerank() {
    if (!hasSearched) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 140), () {
      findMatches(isLiveRerank: true);
    });
  }

  Future<bool> parseNaturalLanguage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    parsingNl = true;
    notifyListeners();

    try {
      final parsed = await _api.parseNaturalRequest(trimmed);
      understoodLine = parsed.understood;
      pickup = places.firstWhere(
        (p) => p.name == parsed.pickup.name,
        orElse: () => parsed.pickup,
      );
      drop = places.firstWhere(
        (p) => p.name == parsed.drop.name,
        orElse: () => parsed.drop,
      );
      departureTime = TimeOfDay(
        hour: parsed.timeMinutes ~/ 60,
        minute: parsed.timeMinutes % 60,
      );
      returnTime = parsed.returnTimeMinutes == null
          ? null
          : TimeOfDay(
              hour: parsed.returnTimeMinutes! ~/ 60,
              minute: parsed.returnTimeMinutes! % 60,
            );
      flexMinutes = const [5, 10, 15, 20, 25, 30, 45, 60].reduce(
        (a, b) =>
            (a - parsed.flexMinutes).abs() <= (b - parsed.flexMinutes).abs()
                ? a
                : b,
      );
      maxWaitMinutes = const [5, 10, 15, 20, 30].reduce(
        (a, b) => (a - parsed.maxWaitMinutes).abs() <=
                (b - parsed.maxWaitMinutes).abs()
            ? a
            : b,
      );
      rideType = parsed.type;
      selectedDays
        ..clear()
        ..addAll(parsed.days);
      womenOnly = parsed.womenOnly;
      verifiedOnly = parsed.verifiedOnly;
      parsingNl = false;
      notifyListeners();
      await findMatches();
      return true;
    } catch (e) {
      parsingNl = false;
      searchError = 'Could not parse request: $e';
      notifyListeners();
      return false;
    }
  }

  Future<void> findMatches({
    bool isLiveRerank = false,
    bool navigateToResults = false,
  }) async {
    if (pickup == null || drop == null) return;
    if (pickup!.name == drop!.name) {
      searchError = 'Pickup and drop locations must be different.';
      notifyListeners();
      return;
    }

    if (navigateToResults) {
      currentTab = AppTab.rides;
    }

    final seq = ++_requestSeq;
    if (isLiveRerank) {
      reranking = true;
    } else {
      searching = true;
    }
    searchError = null;
    hasSearched = true;
    notifyListeners();

    try {
      final timeMinutes = departureTime.hour * 60 + departureTime.minute;
      final returnMinutes = returnTime == null
          ? null
          : returnTime!.hour * 60 + returnTime!.minute;
      final days = selectedDays.toList()..sort();

      final response = await _api.matchRides(
        pickup: pickup!,
        drop: drop!,
        timeMinutes: timeMinutes,
        flexMinutes: flexMinutes,
        maxWaitMinutes: maxWaitMinutes,
        type: rideType,
        days: days,
        returnTimeMinutes: returnMinutes,
        womenOnly: womenOnly,
        verifiedOnly: verifiedOnly,
        weights: weights,
        corridorKm: corridorKm,
      );
      if (seq != _requestSeq) return;

      matches = response.matches;
      exclusions = response.exclusions;
      suggestions = response.suggestions;
      returnMatch = response.returnMatch;
      sameReturnDriver = response.sameReturnDriver;
      returnStatus = response.returnStatus;

      if (matches.isEmpty) {
        selectedDriverId = null;
      } else if (selectedDriverId == null ||
          !matches.any((m) => m.driver.id == selectedDriverId)) {
        selectedDriverId = matches.first.driver.id;
      }

      if (selectedDriverId != null && matches.isNotEmpty) {
        final selected = matches
            .where((m) => m.driver.id == selectedDriverId)
            .firstOrNull;
        if (selected != null) {
          disruptDriverId = selected.driver.id;
          disruptCorridor = selected.driver.corridorIndex;
        }
      }

      searching = false;
      reranking = false;
      notifyListeners();
    } catch (e) {
      if (seq != _requestSeq) return;
      searchError = "Can't reach the server. Is it running on localhost:8080?";
      searching = false;
      reranking = false;
      notifyListeners();
    }
  }

  void applySuggestedDeparture(int minutes) {
    departureTime = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    notifyListeners();
    findMatches();
  }

  // Create Ride Pool actions
  void addPoolPassenger() {
    if (places.isEmpty) return;
    final idx = poolPassengers.length + 1;
    final p = pickup ?? places.first;
    final d = drop ?? places.last;
    poolPassengers = [
      ...poolPassengers,
      PoolPassengerDraft(
        id: 'pax_${DateTime.now().millisecondsSinceEpoch}_$idx',
        name: 'Passenger $idx',
        pickup: p.name == d.name ? places.first : p,
        drop: p.name == d.name ? places.last : d,
        requestedMinutes: 480 + ((idx - 1) * 10) % 60,
        maxWaitMinutes: 10,
      ),
    ];
    notifyListeners();
  }

  void removePoolPassenger(String id) {
    if (poolPassengers.length <= 1) return;
    poolPassengers = poolPassengers.where((p) => p.id != id).toList();
    notifyListeners();
  }

  void updatePoolPassenger(
    String id, {
    String? name,
    Place? pickupPlace,
    Place? dropPlace,
    int? requestedMinutes,
    int? maxWait,
  }) {
    for (final p in poolPassengers) {
      if (p.id == id) {
        if (name != null) p.name = name;
        if (pickupPlace != null) p.pickup = pickupPlace;
        if (dropPlace != null) p.drop = dropPlace;
        if (requestedMinutes != null) p.requestedMinutes = requestedMinutes;
        if (maxWait != null) p.maxWaitMinutes = maxWait;
        break;
      }
    }
    notifyListeners();
  }

  void setPoolCorridorFilter(int? corridor) {
    poolCorridorFilter = corridor;
    notifyListeners();
  }

  void setPoolMaxSeats(int seats) {
    poolMaxSeats = seats;
    notifyListeners();
  }

  Future<void> findOptimalPoolGroups() async {
    if (poolPassengers.isEmpty) return;
    poolLoading = true;
    poolError = null;
    notifyListeners();

    try {
      final days = selectedDays.toList()..sort();
      final res = await _api.clusterPassengers(
        corridorIndex: poolCorridorFilter,
        maxWaitMinutes: maxWaitMinutes,
        maxSeats: poolMaxSeats,
        corridorKm: corridorKm,
        passengers: poolPassengers.map((p) => p.toJson(days, corridorKm)).toList(),
      );
      poolResult = res;
      poolLoading = false;
      notifyListeners();
    } catch (e) {
      poolError = 'Clustering failed: $e';
      poolLoading = false;
      notifyListeners();
    }
  }

  // My Trips actions
  void bookMatch(MatchResult match) {
    final p = pickup ?? match.driver.route.first;
    final d = drop ?? match.driver.route.last;
    final newTrip = SavedTrip(
      id: 'trip_${DateTime.now().millisecondsSinceEpoch}',
      match: match,
      pickup: p,
      drop: d,
      status: TripStatus.upcoming,
      dateLabel: 'Today • Scheduled Pool',
      returnMatch: returnMatch,
      returnStatus: returnStatus,
    );
    trips.insert(0, newTrip);
    notifyListeners();
  }

  void cancelSavedTrip(String tripId, {String? reason}) {
    final idx = trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) return;
    trips[idx] = trips[idx].copyWith(
      status: TripStatus.cancelled,
      cancelReason: reason ?? 'Cancelled by commuter.',
    );
    notifyListeners();
  }

  void markTripShared(String tripId) {
    final idx = trips.indexWhere((t) => t.id == tripId);
    if (idx == -1) return;
    trips[idx] = trips[idx].copyWith(shared: true);
    notifyListeners();
  }

  // Live Map, WebSocket & Disruption actions
  void connectLiveStream() {
    if (_disposed || !autoConnectWs) return;
    _wsReconnectTimer?.cancel();
    _wsSub?.cancel();
    _wsChannel?.sink.close();

    try {
      final channel = WebSocketChannel.connect(Uri.parse(ApiConfig.liveWsUrl));
      _wsChannel = channel;
      _wsSub = channel.stream.listen(
        (raw) {
          wsConnected = true;
          try {
            final data = jsonDecode(raw as String) as Map<String, dynamic>;
            if (data['clockMinutes'] is num) {
              simClockMinutes = (data['clockMinutes'] as num).toInt();
            }
            if (data['clockLabel'] is String) {
              simClockLabel = data['clockLabel'] as String;
            }
            if (data['speed'] is num) {
              simSpeed = (data['speed'] as num).toInt();
            }
            final rawDrivers = data['drivers'] as List<dynamic>?;
            if (rawDrivers != null) {
              final next = <String, LiveDriverState>{};
              for (final item in rawDrivers) {
                final pos = LiveDriverState.fromJson(
                  item as Map<String, dynamic>,
                );
                next[pos.id] = pos;
              }
              livePositions = next;
            }
            notifyListeners();
          } catch (_) {
            // Ignore malformed tick
          }
        },
        onError: (_) => _scheduleWsReconnect(),
        onDone: () => _scheduleWsReconnect(),
        cancelOnError: true,
      );
    } catch (_) {
      _scheduleWsReconnect();
    }
  }

  void _scheduleWsReconnect() {
    if (_disposed || !autoConnectWs) return;
    wsConnected = false;
    notifyListeners();
    _wsReconnectTimer?.cancel();
    _wsReconnectTimer = Timer(const Duration(seconds: 2), connectLiveStream);
  }

  void toggleShowDemand(bool value) {
    showDemand = value;
    notifyListeners();
  }

  Future<void> setSimSpeed(int speed) async {
    simSpeed = speed;
    notifyListeners();
    try {
      await _api.updateSimControl(speed: speed);
    } catch (_) {}
  }

  Future<void> jumpSimTo(int minutes) async {
    simClockMinutes = minutes;
    notifyListeners();
    try {
      await _api.updateSimControl(jumpToMinutes: minutes);
    } catch (_) {}
  }

  String? consumeReassignedNotice() {
    final msg = reassignedNotice;
    reassignedNotice = null;
    return msg;
  }

  void setDisruptDriver(String? driverId) {
    disruptDriverId = driverId;
    notifyListeners();
  }

  void setDisruptCorridor(int corridor) {
    disruptCorridor = corridor;
    notifyListeners();
  }

  Future<void> triggerDisruption(String event) async {
    _reasoningTimer?.cancel();
    disrupting = true;
    visibleReasoningSteps = [];
    todayOnlyNote = null;
    reassignedNotice = null;
    notifyListeners();

    final prevSelected = selectedDriverId;

    try {
      final timeMinutes = departureTime.hour * 60 + departureTime.minute;
      final returnMinutes = returnTime == null
          ? null
          : returnTime!.hour * 60 + returnTime!.minute;
      final days = selectedDays.toList()..sort();

      final resp = await _api.triggerDisruption(
        event: event,
        driverId: disruptDriverId,
        corridorIndex: disruptCorridor,
        selectedDriverId: selectedDriverId,
        pickup: hasSearched ? pickup : null,
        drop: hasSearched ? drop : null,
        timeMinutes: hasSearched ? timeMinutes : null,
        flexMinutes: hasSearched ? flexMinutes : null,
        maxWaitMinutes: maxWaitMinutes,
        type: hasSearched ? rideType : null,
        days: hasSearched ? days : null,
        returnTimeMinutes: returnMinutes,
        womenOnly: womenOnly,
        verifiedOnly: verifiedOnly,
        weights: weights,
        corridorKm: corridorKm,
      );

      drivers = resp.drivers;
      density = resp.density;
      if (hasSearched) {
        matches = resp.matches;
        exclusions = resp.exclusions;
        suggestions = resp.suggestions;
        returnMatch = resp.returnMatch;
        sameReturnDriver = resp.sameReturnDriver;
        returnStatus = resp.returnStatus;
        selectedDriverId = matches.isNotEmpty ? matches.first.driver.id : null;
        if (selectedDriverId != null && selectedDriverId != prevSelected) {
          reassignedNotice = 'We found you a new driver';
        }
      }

      final activeDrivers = drivers.where((d) => d.active).toList();
      if (selectedDriverId != null) {
        disruptDriverId = selectedDriverId;
      } else if (activeDrivers.isNotEmpty &&
          !activeDrivers.any((d) => d.id == disruptDriverId)) {
        disruptDriverId = activeDrivers.first.id;
      }

      // Reflect cancelled driver in Upcoming trips if any match was affected
      if (event == 'driver_cancels') {
        final cancelledIds =
            drivers.where((d) => !d.active).map((d) => d.id).toSet();
        for (var i = 0; i < trips.length; i++) {
          if (trips[i].status == TripStatus.upcoming &&
              cancelledIds.contains(trips[i].match.driver.id)) {
            trips[i] = trips[i].copyWith(
              status: TripStatus.cancelled,
              cancelReason:
                  'Driver ${trips[i].match.driver.name} cancelled during live disruption.',
            );
          }
        }
      }

      todayOnlyNote = resp.todayOnlyNote;
      disrupting = false;
      notifyListeners();

      _revealReasoningSteps(resp.steps);
    } catch (e) {
      disrupting = false;
      visibleReasoningSteps = ['Disruption simulation failed: $e'];
      notifyListeners();
    }
  }

  void _revealReasoningSteps(List<String> steps) {
    _reasoningTimer?.cancel();
    if (steps.isEmpty) return;
    visibleReasoningSteps = [steps.first];
    notifyListeners();

    var nextIdx = 1;
    _reasoningTimer =
        Timer.periodic(const Duration(milliseconds: 400), (timer) {
      if (nextIdx >= steps.length) {
        timer.cancel();
        return;
      }
      visibleReasoningSteps = [...visibleReasoningSteps, steps[nextIdx]];
      nextIdx++;
      notifyListeners();
      if (nextIdx >= steps.length) {
        timer.cancel();
      }
    });
  }

  Future<bool> resetDrivers() async {
    _reasoningTimer?.cancel();
    disrupting = true;
    notifyListeners();
    try {
      final restored = await _api.resetTwin();
      drivers = restored.drivers;
      density = restored.density;
      visibleReasoningSteps = [];
      todayOnlyNote = null;
      disrupting = false;
      notifyListeners();

      if (hasSearched) {
        await findMatches(isLiveRerank: true);
      }
      return true;
    } catch (e) {
      disrupting = false;
      notifyListeners();
      return false;
    }
  }
}
