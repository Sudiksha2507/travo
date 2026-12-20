import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:travo_app/main.dart';
import 'package:travo_app/models/ride_models.dart';
import 'package:travo_app/screens/pages/create_pool_page.dart';
import 'package:travo_app/screens/pages/home_page.dart';
import 'package:travo_app/screens/pages/my_trips_page.dart';
import 'package:travo_app/screens/pages/profile_page.dart';
import 'package:travo_app/screens/trip_share_screen.dart';
import 'package:travo_app/services/travo_api.dart';
import 'package:travo_app/state/travo_controller.dart';
import 'package:travo_app/widgets/corridor_map.dart';
import 'package:travo_app/widgets/density_heatmap.dart';
import 'package:travo_app/widgets/departure_insights_panel.dart';
import 'package:travo_app/widgets/disruption_panel.dart';
import 'package:travo_app/widgets/match_card.dart';
import 'package:travo_app/widgets/weights_panel.dart';

class _FakeTravoApi extends TravoApi {
  static const List<Place> _places = [
    Place(name: 'Miyapur', lat: 17.497, lng: 78.358),
    Place(name: 'Kondapur', lat: 17.460, lng: 78.364),
    Place(name: 'Gachibowli', lat: 17.4401, lng: 78.3489),
    Place(name: 'Financial District', lat: 17.415, lng: 78.340),
  ];

  static final List<DriverInfo> _drivers = [
    const DriverInfo(
      id: 'drv_01',
      name: 'Ravi Kumar',
      type: 'car',
      corridorIndex: 1,
      route: _places,
      departureMinutes: 490,
      days: [0, 1, 2, 3, 4],
      reliability: 94,
      trips: 210,
      seats: 3,
      verified: true,
      isWoman: false,
    ),
    const DriverInfo(
      id: 'drv_02',
      name: 'Sneha Reddy',
      type: 'car',
      corridorIndex: 1,
      route: _places,
      departureMinutes: 525,
      days: [0, 1, 2, 3, 4],
      reliability: 96,
      trips: 240,
      seats: 2,
      verified: true,
      isWoman: true,
    ),
  ];

  @override
  Future<List<Place>> fetchPlaces() async => _places;

  @override
  Future<List<DriverInfo>> fetchDrivers() async => _drivers;

  @override
  Future<List<CorridorDensity>> fetchDensity() async => const [
        CorridorDensity(
          corridorIndex: 1,
          name: 'Miyapur – Financial District',
          stops: ['Miyapur', 'Kondapur', 'Gachibowli', 'Financial District'],
          activeDrivers: 2,
          totalDrivers: 2,
          riders: 1,
          delayMinutes: 0,
          seatsLeft: 5,
        ),
      ];

  @override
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
    return RideMatchResponse(
      matches: [
        MatchResult(
          driver: _drivers.first,
          score: 91.5,
          etaMinutes: 492,
          timeGapMinutes: 2,
          overlapRatio: 0.96,
          detourKm: 0.2,
          pickupDistanceKm: 0.1,
          dropDistanceKm: 0.1,
          nearestPickupWaypoint: pickup.name,
          nearestPickupWalkKm: 0.1,
          factors: const FactorScores(
            overlap: 0.96,
            timeFit: 0.92,
            reliability: 0.94,
            lowDetour: 0.93,
            rideType: 1.0,
            waitingTime: 0.85,
          ),
          reason: 'Passes your pickup at 8:12 AM, 2 min from your time.',
          sharedDays: const [0, 1, 2, 3, 4],
          waitingBreakdown: WaitingBreakdown(
            maxWaitLimitMinutes: maxWaitMinutes,
            userWaitingMinutes: 2,
            groupMaxWaitMinutes: 2,
            groupAvgWaitMinutes: 2.0,
            proposedDriverDepartureMinutes: 490,
            passengers: [
              PassengerWaitDetail(
                passengerId: 'you',
                passengerName: 'You',
                pickupName: pickup.name,
                dropName: drop.name,
                requestedDepartureMinutes: timeMinutes,
                estimatedPickupMinutes: 492,
                waitingMinutes: 2,
                maxWaitLimitMinutes: maxWaitMinutes,
                signedDeltaMinutes: 2,
                isCurrentUser: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Future<ClusteringResponse> clusterPassengers({
    int? corridorIndex,
    required int maxWaitMinutes,
    required List<Map<String, dynamic>> passengers,
    int maxSeats = 4,
    double corridorKm = 1.5,
  }) async {
    return const ClusteringResponse(
      clusters: [
        DepartureCluster(
          clusterId: 'cluster_1',
          groupNumber: 1,
          corridorIndex: 1,
          corridorName: 'Miyapur – Financial District',
          proposedDepartureMinutes: 490,
          totalWaitingMinutes: 15,
          maxWaitingMinutes: 10,
          avgWaitingMinutes: 5.0,
          reason:
              'Grouped 3 compatible passengers along Miyapur – Financial District with route start at 8:10 AM — total wait 15 min.',
          passengers: [
            PassengerWaitDetail(
              passengerId: 'pax_1',
              passengerName: 'Passenger 1 (Aarav)',
              pickupName: 'Miyapur',
              dropName: 'Financial District',
              requestedDepartureMinutes: 480,
              estimatedPickupMinutes: 490,
              waitingMinutes: 10,
              maxWaitLimitMinutes: 10,
              signedDeltaMinutes: 10,
            ),
            PassengerWaitDetail(
              passengerId: 'pax_2',
              passengerName: 'Passenger 2 (Bhavna)',
              pickupName: 'Miyapur',
              dropName: 'Financial District',
              requestedDepartureMinutes: 490,
              estimatedPickupMinutes: 490,
              waitingMinutes: 0,
              maxWaitLimitMinutes: 10,
              signedDeltaMinutes: 0,
            ),
            PassengerWaitDetail(
              passengerId: 'pax_3',
              passengerName: 'Passenger 3 (Charan)',
              pickupName: 'Kondapur',
              dropName: 'Financial District',
              requestedDepartureMinutes: 495,
              estimatedPickupMinutes: 500,
              waitingMinutes: 5,
              maxWaitLimitMinutes: 10,
              signedDeltaMinutes: 5,
            ),
          ],
        ),
      ],
      unmatchedPassengers: [
        UnmatchedPassenger(
          passengerId: 'pax_4',
          passengerName: 'Passenger 4 (Diya)',
          pickupName: 'Gachibowli',
          dropName: 'Financial District',
          requestedDepartureMinutes: 525,
          maxWaitLimitMinutes: 10,
          reason:
              'Passenger 4 (Diya) could not join Group 1: merging causes wait > 10 min limit.',
          suggestions: [
            AlternativeSlotSuggestion(
              departureMinutes: 520,
              label: '8:40 AM',
              driverId: 'cluster_1',
              driverName: 'Group 1',
              estimatedWaitMinutes: 10,
              reason: 'Shift Passenger 4 (Diya) to 8:40 AM to join Group 1',
            ),
          ],
        ),
      ],
      exclusions: [
        DepartureExclusion(
          targetId: 'pax_4',
          targetName: 'Passenger 4 (Diya)',
          kind: 'passenger_cluster',
          requestedMinutes: 525,
          estimatedPickupMinutes: 507,
          waitingMinutes: 18,
          maxWaitLimitMinutes: 10,
          reason: 'Passenger 4 excluded from Group 1 (> 10 min limit).',
        ),
      ],
      suggestions: [],
    );
  }
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('Travo splash transitions to 4-tab Home dashboard and floating SOS works', (
    WidgetTester tester,
  ) async {
    final controller =
        TravoController(api: _FakeTravoApi(), autoConnectWs: false);
    await tester.pumpWidget(TravoApp(controller: controller));
    expect(find.text('Travo'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    // 4 navigation destinations: Home, Rides, Trips, Profile + Demo controls
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Rides'), findsWidgets);
    expect(find.text('Trips'), findsWidgets);
    expect(find.text('Profile'), findsWidgets);
    expect(find.text('Demo controls'), findsOneWidget);

    // Open Demo controls bottom sheet and verify speed + disruption buttons
    await tester.tap(find.text('Demo controls'));
    await tester.pumpAndSettle();
    expect(find.text('Simulation clock'), findsOneWidget);
    expect(find.text('Jump to 8:30 AM'), findsOneWidget);
    expect(find.text('Driver cancels'), findsOneWidget);
    expect(find.text('Driver +15 min late'), findsOneWidget);
    expect(find.text('Route +20 min slow'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Floating SOS shield button confirms and emits snackbar
    await tester.tap(find.byIcon(Icons.shield_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Send SOS alert?'), findsOneWidget);
    await tester.tap(find.text('Send SOS'));
    await tester.pumpAndSettle();
    expect(find.text('Location sent to 2 saved contacts'), findsOneWidget);
    // Let floating SnackBar dismiss so it doesn't intercept taps below
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('Where to?'), findsOneWidget);
    expect(find.text('Hyderabad Route Map'), findsNothing);
    expect(find.text('Route Demand Overview'), findsNothing);

    // Tapping summary opens More options bottom sheet
    await tester.tap(find.textContaining('Mon to Fri'));
    await tester.pumpAndSettle();
    expect(find.text('More options'), findsWidgets);
    expect(find.text('Time can shift by'), findsOneWidget);
    expect(find.text('Happy to wait'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Navigate to Rides via "Find my ride" button
    final findRideBtn = find.widgetWithText(FilledButton, 'Find my ride');
    await tester.ensureVisible(findRideBtn);
    await tester.pumpAndSettle();
    await tester.tap(findRideBtn);
    await tester.pumpAndSettle();
    expect(find.text('Travelling with others?'), findsOneWidget);
    expect(find.text('Return trip'), findsOneWidget);
    expect(find.text('Best match'), findsOneWidget);
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('Confirm ride'), findsOneWidget);
    final whyBtn = find.text('Why this match?');
    await tester.ensureVisible(whyBtn);
    await tester.pumpAndSettle();
    await tester.tap(whyBtn);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Waiting Time Breakdown'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Waiting Time Breakdown'), findsOneWidget);
  });

  testWidgets('HomePage displays Where to, upcoming trip, and two shortcuts', (
    WidgetTester tester,
  ) async {
    final controller =
        TravoController(api: _FakeTravoApi(), autoConnectWs: false);
    await controller.loadInitialData();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomePage(controller: controller),
        ),
      ),
    );

    expect(find.text('Where to?'), findsOneWidget);
    expect(find.text('Find my ride'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Shortcuts'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Next upcoming trip'), findsOneWidget);
    expect(find.text("Repeat yesterday's ride"), findsOneWidget);
    expect(find.text('Travelling with others'), findsOneWidget);
  });

  testWidgets('CreatePoolPage 3-step wizard adds people, reviews, and renders Group 1 + Unmatched', (
    WidgetTester tester,
  ) async {
    final controller =
        TravoController(api: _FakeTravoApi(), autoConnectWs: false);
    await controller.loadInitialData();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => CreatePoolPage(controller: controller),
          ),
        ),
      ),
    );

    expect(find.text('Add people'), findsOneWidget);
    expect(find.text('Who is travelling? (4)'), findsOneWidget);

    await tester.tap(find.text('Add person'));
    await tester.pumpAndSettle();
    expect(find.text('Who is travelling? (5)'), findsOneWidget);

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(find.text('Review group & pool settings'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Find Optimal Groups'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Find Optimal Groups'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Optimal Groups (1)'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Optimal Groups (1)'), findsOneWidget);
    expect(find.text('Group 1'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Could not fit (1)'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Could not fit (1)'), findsOneWidget);
  });

  testWidgets('MyTripsPage shows 3 tabs (Upcoming, Past, Shared)', (
    WidgetTester tester,
  ) async {
    final controller =
        TravoController(api: _FakeTravoApi(), autoConnectWs: false);
    await controller.loadInitialData();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MyTripsPage(
            controller: controller,
            onOpenSharedTrip: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Trips'), findsOneWidget);
    expect(find.text('Upcoming (1)'), findsOneWidget);
    expect(find.text('Past (2)'), findsOneWidget);
    expect(find.text('Shared (2)'), findsOneWidget);

    await tester.tap(find.text('Past (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Repeat ride'), findsWidgets);
  });

  testWidgets('ProfilePage updates theme mode and safety filters', (
    WidgetTester tester,
  ) async {
    final controller =
        TravoController(api: _FakeTravoApi(), autoConnectWs: false);
    await controller.loadInitialData();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => ProfilePage(controller: controller),
          ),
        ),
      ),
    );

    expect(find.text('Profile'), findsOneWidget);
    expect(controller.themeMode, equals(ThemeMode.light));

    await tester.scrollUntilVisible(
      find.text('Dark Theme'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Dark Theme'));
    await tester.pumpAndSettle();
    expect(find.text('Dark Theme'), findsOneWidget);
    await tester.tap(find.text('Dark Theme'));
    await tester.pumpAndSettle();
    expect(controller.themeMode, equals(ThemeMode.dark));

    await tester.scrollUntilVisible(
      find.text('Advanced (demo)').last,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Advanced (demo)').last);
    await tester.pumpAndSettle();
    expect(find.text('Advanced (demo)'), findsWidgets);
  });

  testWidgets('MatchCard renders rank badge, percentage ring, and expands Why this match?', (
    WidgetTester tester,
  ) async {
    var tapped = false;
    final match = MatchResult(
      driver: const DriverInfo(
        id: 'drv_01',
        name: 'Vikram Joshi',
        type: 'car',
        corridorIndex: 1,
        route: [
          Place(name: 'Miyapur', lat: 17.497, lng: 78.358),
          Place(name: 'Gachibowli', lat: 17.4401, lng: 78.3489),
        ],
        departureMinutes: 528,
        days: [0, 1, 2, 3, 4],
        reliability: 94,
        trips: 210,
        seats: 2,
        verified: true,
        isWoman: false,
      ),
      score: 88.4,
      etaMinutes: 532,
      timeGapMinutes: 8,
      overlapRatio: 0.87,
      detourKm: 0.6,
      pickupDistanceKm: 0.3,
      dropDistanceKm: 0.3,
      nearestPickupWaypoint: 'Miyapur',
      nearestPickupWalkKm: 0.3,
      factors: const FactorScores(
        overlap: 0.87,
        timeFit: 0.72,
        reliability: 0.94,
        lowDetour: 0.80,
        rideType: 1.0,
        waitingTime: 0.82,
      ),
      reason: 'Passes your pickup at 8:52 AM, 8 min from your time.',
      sharedDays: const [0, 1, 2],
      waitingBreakdown: const WaitingBreakdown(
        maxWaitLimitMinutes: 10,
        userWaitingMinutes: 8,
        groupMaxWaitMinutes: 8,
        groupAvgWaitMinutes: 5.5,
        proposedDriverDepartureMinutes: 520,
        passengers: [
          PassengerWaitDetail(
            passengerId: 'you',
            passengerName: 'You',
            pickupName: 'Miyapur',
            requestedDepartureMinutes: 540,
            estimatedPickupMinutes: 532,
            waitingMinutes: 8,
            signedDeltaMinutes: -8,
            isCurrentUser: true,
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MatchCard(
              match: match,
              rankIndex: 1,
              isSelected: true,
              onTap: () => tapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Backup'), findsOneWidget);
    expect(find.text('88%'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('Why this match?'), findsOneWidget);

    await tester.tap(find.text('Why this match?'));
    await tester.pumpAndSettle();
    expect(find.text('Waiting Time Breakdown'), findsOneWidget);
    expect(find.text('8 min wait'), findsOneWidget);

    await tester.tap(find.text('Vikram Joshi'));
    expect(tapped, isTrue);
  });

  testWidgets('LiveTripShareScreen shows link, midpoint, and SOS button', (
    WidgetTester tester,
  ) async {
    var sosTapped = false;
    final match = MatchResult(
      driver: const DriverInfo(
        id: 'drv_02',
        name: 'Sneha Reddy',
        type: 'car',
        corridorIndex: 2,
        route: [
          Place(name: 'Miyapur', lat: 17.497, lng: 78.358),
          Place(name: 'Madhapur', lat: 17.4483, lng: 78.3915),
        ],
        departureMinutes: 510,
        days: [0, 1, 2, 3, 4],
        reliability: 95,
        trips: 220,
        seats: 2,
        verified: true,
        isWoman: true,
      ),
      score: 92.0,
      etaMinutes: 515,
      timeGapMinutes: 5,
      overlapRatio: 0.95,
      detourKm: 0.4,
      pickupDistanceKm: 0.2,
      dropDistanceKm: 0.2,
      nearestPickupWaypoint: 'Miyapur',
      nearestPickupWalkKm: 0.2,
      factors: const FactorScores(
        overlap: 0.95,
        timeFit: 0.9,
        reliability: 0.95,
        lowDetour: 0.85,
        rideType: 1.0,
      ),
      reason: 'Passes your pickup at 8:35 AM.',
      sharedDays: const [0, 1, 2, 3, 4],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LiveTripShareScreen(
          match: match,
          pickup: const Place(name: 'Miyapur', lat: 17.497, lng: 78.358),
          drop: const Place(name: 'Madhapur', lat: 17.4483, lng: 78.3915),
          onTriggerSos: () => sosTapped = true,
        ),
      ),
    );

    expect(find.text('Travo — Live Trip'), findsOneWidget);
    expect(find.text('Sneha arrives in 6 min'), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Share live trip'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Share live trip'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('https://travo.hyd.local/trip/drv_02-live'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('https://travo.hyd.local/trip/drv_02-live'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.shield_rounded));
    expect(sosTapped, isTrue);
  });

  testWidgets('WeightsPanel, CorridorMapWidget, DisruptionPanel, DensityHeatmap, and DepartureInsightsPanel render properly', (
    WidgetTester tester,
  ) async {
    const places = [
      Place(name: 'Kondapur', lat: 17.460, lng: 78.364),
      Place(name: 'Gachibowli', lat: 17.4401, lng: 78.3489),
    ];
    const driver = DriverInfo(
      id: 'drv_19',
      name: 'Manoj Tiwari',
      type: 'car',
      corridorIndex: 1,
      route: places,
      departureMinutes: 546,
      days: [0, 1, 2, 3, 4],
      reliability: 70,
      trips: 113,
      seats: 2,
      verified: true,
      isWoman: false,
    );
    const density = [
      CorridorDensity(
        corridorIndex: 1,
        name: 'Miyapur – Financial District',
        stops: ['Miyapur', 'Kondapur', 'Gachibowli', 'Financial District'],
        activeDrivers: 3,
        totalDrivers: 4,
        riders: 2,
        delayMinutes: 20,
        seatsLeft: 5,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                WeightsPanel(
                  weights: const ScoreWeights(),
                  corridorKm: 1.5,
                  expanded: true,
                  onToggleExpanded: () {},
                  onWeightsChanged: (_) {},
                  onCorridorChanged: (_) {},
                  onReset: () {},
                ),
                const CorridorMapWidget(
                  places: places,
                  drivers: [driver],
                  selectedDriver: driver,
                  pickup: Place(name: 'Kondapur', lat: 17.460, lng: 78.364),
                  drop: Place(name: 'Gachibowli', lat: 17.4401, lng: 78.3489),
                ),
                DisruptionPanel(
                  drivers: const [driver],
                  density: density,
                  targetDriverId: 'drv_19',
                  targetCorridor: 1,
                  loading: false,
                  visibleSteps: const ['Watcher: Manoj Tiwari cancelled.'],
                  todayOnlyNote: 'Today only.',
                  onTargetDriverChanged: (_) {},
                  onTargetCorridorChanged: (_) {},
                  onTriggerDisruption: (_) {},
                  onResetDrivers: () {},
                ),
                const DensityHeatmap(corridors: density),
                DepartureInsightsPanel(
                  maxWaitMinutes: 10,
                  exclusions: const [],
                  suggestions: const [],
                  onApplySuggestedTime: (_) {},
                  sandboxExpanded: false,
                  onToggleSandbox: () {},
                  sandboxLoading: false,
                  sandboxResult: null,
                  onRunFourPassengerDemo: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Ranking Weights & Route Width'), findsOneWidget);
    expect(find.text('Route with Manoj Tiwari'), findsOneWidget);
    expect(find.text('Show demand'), findsOneWidget);
    expect(find.text('Show all drivers'), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(find.text('Live Disruption Simulator'), findsOneWidget);
    expect(find.text('Route Demand Overview'), findsOneWidget);
    expect(find.text('Smart Departure Clustering Simulator'), findsOneWidget);
  });
}
