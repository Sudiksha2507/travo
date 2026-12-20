import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/ride_models.dart';
import '../services/travo_api.dart';
import '../utils/formatters.dart';
import '../widgets/corridor_map.dart';
import '../widgets/density_heatmap.dart';
import '../widgets/departure_insights_panel.dart';
import '../widgets/disruption_panel.dart';
import '../widgets/match_card.dart';
import '../widgets/weights_panel.dart';
import 'trip_share_screen.dart';

const List<String> _kDayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

class HomeScreen extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  const HomeScreen({
    super.key,
    required this.themeMode,
    required this.onToggleTheme,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TravoApi _api = TravoApi();
  final TextEditingController _nlController = TextEditingController();

  List<Place> _places = [];
  List<DriverInfo> _drivers = [];
  List<CorridorDensity> _density = [];
  bool _loadingPlaces = true;
  String? _placesError;

  String? _understoodLine;
  bool _parsingNl = false;

  Place? _pickup;
  Place? _drop;
  TimeOfDay _time = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay? _returnTime;
  int _flexMinutes = 25;
  int _maxWaitMinutes = 10;
  String _rideType = 'any';
  final Set<int> _selectedDays = {0, 1, 2, 3, 4};
  bool _womenOnly = false;
  bool _verifiedOnly = false;

  ScoreWeights _weights = const ScoreWeights();
  double _corridorKm = 1.5;
  bool _weightsExpanded = false;

  bool _searching = false;
  bool _reranking = false;
  bool _hasSearched = false;
  String? _searchError;
  List<MatchResult> _matches = [];
  List<DepartureExclusion> _exclusions = [];
  List<AlternativeSlotSuggestion> _suggestions = [];
  MatchResult? _returnMatch;
  bool _sameReturnDriver = false;
  String? _returnStatus;
  String? _selectedDriverId;

  bool _sandboxExpanded = false;
  bool _sandboxLoading = false;
  ClusteringResponse? _sandboxResult;

  String? _disruptDriverId;
  int _disruptCorridor = 1;
  bool _disrupting = false;
  List<String> _visibleReasoningSteps = [];
  String? _todayOnlyNote;

  Timer? _debounceTimer;
  Timer? _reasoningTimer;
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    _loadPlaces();
  }

  @override
  void dispose() {
    _nlController.dispose();
    _debounceTimer?.cancel();
    _reasoningTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadPlaces() async {
    setState(() {
      _loadingPlaces = true;
      _placesError = null;
    });
    try {
      final results = await Future.wait([
        _api.fetchPlaces(),
        _api.fetchDrivers(),
        _api.fetchDensity(),
      ]);
      final places = results[0] as List<Place>;
      final drivers = results[1] as List<DriverInfo>;
      final density = results[2] as List<CorridorDensity>;
      if (!mounted) return;
      setState(() {
        _places = places;
        _drivers = drivers;
        _density = density;
        _pickup = places.firstWhere(
          (p) => p.name == 'Kondapur',
          orElse: () => places.first,
        );
        _drop = places.firstWhere(
          (p) => p.name == 'Gachibowli',
          orElse: () => places.last,
        );
        _disruptDriverId = drivers.isNotEmpty ? drivers.first.id : null;
        _loadingPlaces = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _placesError =
            'Could not reach Travo server. Start travo_server on port 8080 and retry.\n($e)';
        _loadingPlaces = false;
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
    );
    if (picked != null && mounted) {
      setState(() => _time = picked);
    }
  }

  Future<void> _pickReturnTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _returnTime ?? const TimeOfDay(hour: 18, minute: 0),
    );
    if (picked != null && mounted) {
      setState(() => _returnTime = picked);
    }
  }

  Future<void> _parseNlAndSearch() async {
    final text = _nlController.text.trim();
    if (text.isEmpty) return;

    setState(() => _parsingNl = true);
    try {
      final parsed = await _api.parseNaturalRequest(text);
      if (!mounted) return;
      setState(() {
        _understoodLine = parsed.understood;
        _pickup = _places.firstWhere(
          (p) => p.name == parsed.pickup.name,
          orElse: () => parsed.pickup,
        );
        _drop = _places.firstWhere(
          (p) => p.name == parsed.drop.name,
          orElse: () => parsed.drop,
        );
        _time = TimeOfDay(
          hour: parsed.timeMinutes ~/ 60,
          minute: parsed.timeMinutes % 60,
        );
        _returnTime = parsed.returnTimeMinutes == null
            ? null
            : TimeOfDay(
                hour: parsed.returnTimeMinutes! ~/ 60,
                minute: parsed.returnTimeMinutes! % 60,
              );
        _flexMinutes = const [5, 10, 15, 20, 25, 30, 45, 60].reduce(
          (a, b) =>
              (a - parsed.flexMinutes).abs() <= (b - parsed.flexMinutes).abs()
                  ? a
                  : b,
        );
        _maxWaitMinutes = const [5, 10, 15, 20, 30].reduce(
          (a, b) =>
              (a - parsed.maxWaitMinutes).abs() <=
                      (b - parsed.maxWaitMinutes).abs()
                  ? a
                  : b,
        );
        _rideType = parsed.type;
        _selectedDays
          ..clear()
          ..addAll(parsed.days);
        _womenOnly = parsed.womenOnly;
        _verifiedOnly = parsed.verifiedOnly;
        _parsingNl = false;
      });
      await _findMatches();
    } catch (e) {
      if (!mounted) return;
      setState(() => _parsingNl = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not parse request: $e')),
      );
    }
  }

  void _triggerSos() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.sos, color: Colors.red.shade700, size: 36),
        title: const Text('SOS Alert Triggered'),
        content: const Text(
          'Location sent to 2 saved contacts (Ananya, Karthik) along with your current Hyderabad route and driver details.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: FilledButton.styleFrom(
              minimumSize: const Size(88, 44),
            ),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Location sent to 2 saved contacts'),
      ),
    );
  }

  void _openTripShare(MatchResult match) {
    if (_pickup == null || _drop == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveTripShareScreen(
          match: match,
          pickup: _pickup!,
          drop: _drop!,
          onTriggerSos: _triggerSos,
        ),
      ),
    );
  }

  void _scheduleLiveRerank() {
    if (!_hasSearched) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 120), () {
      _findMatches(isLiveRerank: true);
    });
  }

  Future<void> _findMatches({bool isLiveRerank = false}) async {
    if (_pickup == null || _drop == null) return;
    if (_pickup!.name == _drop!.name) {
      if (!isLiveRerank) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pickup and drop locations should be different.'),
          ),
        );
      }
      return;
    }

    final seq = ++_requestSeq;
    setState(() {
      if (isLiveRerank) {
        _reranking = true;
      } else {
        _searching = true;
      }
      _searchError = null;
      _hasSearched = true;
    });

    try {
      final timeMinutes = _time.hour * 60 + _time.minute;
      final returnMinutes = _returnTime == null
          ? null
          : _returnTime!.hour * 60 + _returnTime!.minute;
      final days = _selectedDays.toList()..sort();
      final response = await _api.matchRides(
        pickup: _pickup!,
        drop: _drop!,
        timeMinutes: timeMinutes,
        flexMinutes: _flexMinutes,
        maxWaitMinutes: _maxWaitMinutes,
        type: _rideType,
        days: days,
        returnTimeMinutes: returnMinutes,
        womenOnly: _womenOnly,
        verifiedOnly: _verifiedOnly,
        weights: _weights,
        corridorKm: _corridorKm,
      );
      if (!mounted || seq != _requestSeq) return;

      final newMatches = response.matches;
      String? nextSelected = _selectedDriverId;
      if (newMatches.isEmpty) {
        nextSelected = null;
      } else if (nextSelected == null ||
          !newMatches.any((m) => m.driver.id == nextSelected)) {
        nextSelected = newMatches.first.driver.id;
      }

      setState(() {
        _matches = newMatches;
        _exclusions = response.exclusions;
        _suggestions = response.suggestions;
        _returnMatch = response.returnMatch;
        _sameReturnDriver = response.sameReturnDriver;
        _returnStatus = response.returnStatus;
        _selectedDriverId = nextSelected;
        if (nextSelected != null) {
          _disruptDriverId = nextSelected;
          final matchedDriver = newMatches
              .firstWhere((m) => m.driver.id == nextSelected)
              .driver;
          _disruptCorridor = matchedDriver.corridorIndex;
        }
        _searching = false;
        _reranking = false;
      });
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _searchError = 'Match request failed: $e';
        _searching = false;
        _reranking = false;
      });
    }
  }

  Future<void> _triggerDisruption(String event) async {
    _reasoningTimer?.cancel();
    setState(() {
      _disrupting = true;
      _visibleReasoningSteps = [];
      _todayOnlyNote = null;
    });

    try {
      final timeMinutes = _time.hour * 60 + _time.minute;
      final returnMinutes = _returnTime == null
          ? null
          : _returnTime!.hour * 60 + _returnTime!.minute;
      final days = _selectedDays.toList()..sort();

      final resp = await _api.triggerDisruption(
        event: event,
        driverId: _disruptDriverId,
        corridorIndex: _disruptCorridor,
        selectedDriverId: _selectedDriverId,
        pickup: _hasSearched ? _pickup : null,
        drop: _hasSearched ? _drop : null,
        timeMinutes: _hasSearched ? timeMinutes : null,
        flexMinutes: _hasSearched ? _flexMinutes : null,
        maxWaitMinutes: _maxWaitMinutes,
        type: _hasSearched ? _rideType : null,
        days: _hasSearched ? days : null,
        returnTimeMinutes: returnMinutes,
        womenOnly: _womenOnly,
        verifiedOnly: _verifiedOnly,
        weights: _weights,
        corridorKm: _corridorKm,
      );
      if (!mounted) return;

      final activeDrivers = resp.drivers.where((d) => d.active).toList();
      final nextMatches = _hasSearched ? resp.matches : _matches;
      String? nextSelected = _selectedDriverId;
      if (_hasSearched) {
        nextSelected = nextMatches.isNotEmpty ? nextMatches.first.driver.id : null;
      }

      setState(() {
        _drivers = resp.drivers;
        _density = resp.density;
        _matches = nextMatches;
        if (_hasSearched) {
          _exclusions = resp.exclusions;
          _suggestions = resp.suggestions;
          _returnMatch = resp.returnMatch;
          _sameReturnDriver = resp.sameReturnDriver;
          _returnStatus = resp.returnStatus;
        }
        _selectedDriverId = nextSelected;
        if (nextSelected != null) {
          _disruptDriverId = nextSelected;
        } else if (activeDrivers.isNotEmpty &&
            !activeDrivers.any((d) => d.id == _disruptDriverId)) {
          _disruptDriverId = activeDrivers.first.id;
        }
        _todayOnlyNote = resp.todayOnlyNote;
        _disrupting = false;
      });

      _revealReasoningSteps(resp.steps);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _disrupting = false;
        _visibleReasoningSteps = ['Disruption simulation failed: $e'];
      });
    }
  }

  void _revealReasoningSteps(List<String> steps) {
    _reasoningTimer?.cancel();
    if (steps.isEmpty) return;
    setState(() {
      _visibleReasoningSteps = [steps.first];
    });
    var nextIdx = 1;
    _reasoningTimer =
        Timer.periodic(const Duration(milliseconds: 420), (timer) {
      if (!mounted || nextIdx >= steps.length) {
        timer.cancel();
        return;
      }
      setState(() {
        _visibleReasoningSteps = [
          ..._visibleReasoningSteps,
          steps[nextIdx],
        ];
      });
      nextIdx++;
      if (nextIdx >= steps.length) {
        timer.cancel();
      }
    });
  }

  Future<void> _runFourPassengerDemo() async {
    final pickup = _pickup ?? _places.first;
    final drop = _drop ?? _places.last;
    if (pickup.name == drop.name) return;

    setState(() => _sandboxLoading = true);
    try {
      const names = ['Aarav', 'Bhavna', 'Charan', 'Diya'];
      final passengers = [
        for (var i = 0; i < 4; i++)
          {
            'id': 'sim_${i + 1}',
            'name': names[i],
            'pickup': pickup.toJson(),
            'drop': drop.toJson(),
            'requestedDepartureMinutes': 480 + i * 15, // 8:00, 8:15, 8:30, 8:45
            'days': _selectedDays.toList()..sort(),
            'corridorKm': _corridorKm,
          },
      ];
      final res = await _api.clusterPassengers(
        corridorIndex: _disruptCorridor,
        maxWaitMinutes: _maxWaitMinutes,
        passengers: passengers,
        maxSeats: 4,
        corridorKm: _corridorKm,
      );
      if (!mounted) return;
      setState(() {
        _sandboxResult = res;
        _sandboxLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _sandboxLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Clustering simulation failed: $e')),
      );
    }
  }

  void _applySuggestedDeparture(int minutes) {
    setState(() {
      _time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    });
    _findMatches();
  }

  Future<void> _resetDrivers() async {
    _reasoningTimer?.cancel();
    setState(() => _disrupting = true);
    try {
      final restored = await _api.resetTwin();
      if (!mounted) return;
      setState(() {
        _drivers = restored.drivers;
        _density = restored.density;
        _visibleReasoningSteps = [];
        _todayOnlyNote = null;
        _disrupting = false;
      });
      if (_hasSearched) {
        await _findMatches(isLiveRerank: true);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All 24 drivers and standing groups restored.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _disrupting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reset failed: $e')),
      );
    }
  }

  DriverInfo? get _selectedDriver {
    if (_selectedDriverId == null) return null;
    for (final m in _matches) {
      if (m.driver.id == _selectedDriverId) return m.driver;
    }
    if (_returnMatch != null && _returnMatch!.driver.id == _selectedDriverId) {
      return _returnMatch!.driver;
    }
    for (final d in _drivers) {
      if (d.id == _selectedDriverId) return d;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mapWidget = CorridorMapWidget(
      places: _places,
      drivers: _drivers,
      selectedDriver: _selectedDriver,
      pickup: _pickup,
      drop: _drop,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.commute_rounded),
            SizedBox(width: 8),
            Text(
              'Travo',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: FilledButton.icon(
              onPressed: _triggerSos,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
                minimumSize: const Size(74, 44),
              ),
              icon: const Icon(Icons.sos, size: 18),
              label: const Text('SOS'),
            ),
          ),
          IconButton(
            tooltip: widget.themeMode == ThemeMode.dark
                ? 'Switch to light theme'
                : 'Switch to dark theme',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              widget.themeMode == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      body: _loadingPlaces
          ? const Center(child: CircularProgressIndicator())
          : _placesError != null
              ? _ErrorBanner(
                  message: _placesError!,
                  onRetry: _loadPlaces,
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 980;
                    final weightsWidget = WeightsPanel(
                      weights: _weights,
                      corridorKm: _corridorKm,
                      expanded: _weightsExpanded,
                      onToggleExpanded: () => setState(
                        () => _weightsExpanded = !_weightsExpanded,
                      ),
                      onWeightsChanged: (w) {
                        setState(() => _weights = w);
                        _scheduleLiveRerank();
                      },
                      onCorridorChanged: (km) {
                        setState(() => _corridorKm = km);
                        _scheduleLiveRerank();
                      },
                      onReset: () {
                        setState(() {
                          _weights = const ScoreWeights();
                          _corridorKm = 1.5;
                        });
                        _scheduleLiveRerank();
                      },
                    );

                    final disruptionWidget = DisruptionPanel(
                      drivers: _drivers,
                      density: _density,
                      targetDriverId: _disruptDriverId,
                      targetCorridor: _disruptCorridor,
                      loading: _disrupting,
                      visibleSteps: _visibleReasoningSteps,
                      todayOnlyNote: _todayOnlyNote,
                      onTargetDriverChanged: (id) =>
                          setState(() => _disruptDriverId = id),
                      onTargetCorridorChanged: (c) =>
                          setState(() => _disruptCorridor = c),
                      onTriggerDisruption: _triggerDisruption,
                      onResetDrivers: _resetDrivers,
                    );
                    final heatmapWidget = DensityHeatmap(corridors: _density);

                    if (isWide) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1240),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: ListView(
                                    children: [
                                      _buildRequestCard(colorScheme),
                                      const SizedBox(height: 12),
                                      weightsWidget,
                                      const SizedBox(height: 12),
                                      disruptionWidget,
                                      const SizedBox(height: 16),
                                      _buildResultsSection(colorScheme),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 5,
                                  child: ListView(
                                    children: [
                                      mapWidget,
                                      const SizedBox(height: 12),
                                      heatmapWidget,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 780),
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            _buildRequestCard(colorScheme),
                            const SizedBox(height: 12),
                            weightsWidget,
                            const SizedBox(height: 12),
                            disruptionWidget,
                            const SizedBox(height: 12),
                            mapWidget,
                            const SizedBox(height: 12),
                            heatmapWidget,
                            const SizedBox(height: 16),
                            _buildResultsSection(colorScheme),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Widget _buildRequestCard(ColorScheme colorScheme) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Plan your Hyderabad commute',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nlController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _parseNlAndSearch(),
                    decoration: const InputDecoration(
                      labelText: 'Quick request (natural language)',
                      hintText:
                          'e.g. Need a ride from Medchal to Gachibowli at 9 AM daily',
                      prefixIcon: Icon(Icons.auto_awesome),
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _parsingNl ? null : _parseNlAndSearch,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(86, 48),
                  ),
                  child: _parsingNl
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Parse'),
                ),
              ],
            ),
            if (_understoodLine != null) ...[
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _understoodLine!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final sample in const [
                  'Need a ride from Medchal to Gachibowli at 9 AM daily',
                  'Verified women car from Miyapur to Madhapur at 8:30 AM return 6 PM',
                ])
                  ActionChip(
                    avatar: const Icon(Icons.bolt, size: 15),
                    label: Text(
                      sample,
                      overflow: TextOverflow.ellipsis,
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onPressed: _parsingNl
                        ? null
                        : () {
                            _nlController.text = sample;
                            _parseNlAndSearch();
                          },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 520;
                final pickupField = DropdownButtonFormField<String>(
                  key: ValueKey(_pickup?.name),
                  initialValue: _pickup?.name,
                  decoration: const InputDecoration(
                    labelText: 'Pickup',
                    prefixIcon: Icon(Icons.trip_origin),
                    border: OutlineInputBorder(),
                  ),
                  items: _places
                      .map((p) => DropdownMenuItem(
                            value: p.name,
                            child: Text(p.name),
                          ))
                      .toList(),
                  onChanged: (name) {
                    if (name == null) return;
                    setState(() {
                      _pickup = _places.firstWhere((p) => p.name == name);
                    });
                  },
                );
                final swapButton = IconButton(
                  tooltip: 'Swap pickup and drop',
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: const Icon(Icons.swap_horiz),
                  onPressed: () {
                    setState(() {
                      final oldPickup = _pickup;
                      _pickup = _drop;
                      _drop = oldPickup;
                    });
                  },
                );
                final dropField = DropdownButtonFormField<String>(
                  key: ValueKey(_drop?.name),
                  initialValue: _drop?.name,
                  decoration: const InputDecoration(
                    labelText: 'Drop',
                    prefixIcon: Icon(Icons.place),
                    border: OutlineInputBorder(),
                  ),
                  items: _places
                      .map((p) => DropdownMenuItem(
                            value: p.name,
                            child: Text(p.name),
                          ))
                      .toList(),
                  onChanged: (name) {
                    if (name == null) return;
                    setState(() {
                      _drop = _places.firstWhere((p) => p.name == name);
                    });
                  },
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: pickupField),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: swapButton,
                      ),
                      Expanded(child: dropField),
                    ],
                  );
                }
                return Column(
                  children: [
                    pickupField,
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            final oldPickup = _pickup;
                            _pickup = _drop;
                            _drop = oldPickup;
                          });
                        },
                        style: TextButton.styleFrom(
                          minimumSize: const Size(120, 44),
                        ),
                        icon: const Icon(Icons.swap_vert, size: 18),
                        label: const Text('Swap stops'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    dropField,
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _pickTime,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(140, 46),
                  ),
                  icon: const Icon(Icons.schedule),
                  label: Text(
                    'Time: ${formatTimeMinutes(_time.hour * 60 + _time.minute)}',
                  ),
                ),
                SizedBox(
                  width: 165,
                  child: DropdownButtonFormField<int>(
                    key: ValueKey(_flexMinutes),
                    initialValue: _flexMinutes,
                    decoration: const InputDecoration(
                      labelText: 'Flexibility',
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: const [5, 10, 15, 20, 25, 30, 45, 60]
                        .map((m) => DropdownMenuItem(
                              value: m,
                              child: Text('± $m min'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _flexMinutes = v);
                    },
                  ),
                ),
                SizedBox(
                  width: 165,
                  child: DropdownButtonFormField<int>(
                    key: ValueKey(_maxWaitMinutes),
                    initialValue: _maxWaitMinutes,
                    decoration: const InputDecoration(
                      labelText: 'Max wait',
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: const [5, 10, 15, 20, 30]
                        .map((m) => DropdownMenuItem(
                              value: m,
                              child: Text('≤ $m min wait'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _maxWaitMinutes = v);
                        _scheduleLiveRerank();
                      }
                    },
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickReturnTime,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(150, 46),
                      ),
                      icon: const Icon(Icons.swap_horiz),
                      label: Text(
                        _returnTime == null
                            ? 'Return time'
                            : 'Return: ${formatTimeMinutes(_returnTime!.hour * 60 + _returnTime!.minute)}',
                      ),
                    ),
                    if (_returnTime != null)
                      IconButton(
                        tooltip: 'Clear return time',
                        constraints:
                            const BoxConstraints(minWidth: 44, minHeight: 44),
                        onPressed: () => setState(() => _returnTime = null),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Ride type',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in const [
                  ('any', 'Any'),
                  ('car', 'Car'),
                  ('bike', 'Bike'),
                ])
                  ChoiceChip(
                    label: Text(option.$2),
                    selected: _rideType == option.$1,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => setState(() => _rideType = option.$1),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Commute days',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < _kDayLabels.length; i++)
                  FilterChip(
                    label: Text(_kDayLabels[i]),
                    selected: _selectedDays.contains(i),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedDays.add(i);
                        } else if (_selectedDays.length > 1) {
                          _selectedDays.remove(i);
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Safety & trust filters',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  avatar: const Icon(Icons.verified_user_outlined, size: 18),
                  label: const Text('Verified only'),
                  selected: _verifiedOnly,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (v) {
                    setState(() => _verifiedOnly = v);
                    _scheduleLiveRerank();
                  },
                ),
                FilterChip(
                  avatar: const Icon(Icons.woman_outlined, size: 18),
                  label: const Text('Women drivers only'),
                  selected: _womenOnly,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (v) {
                    setState(() => _womenOnly = v);
                    _scheduleLiveRerank();
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _searching ? null : () => _findMatches(),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: _searching
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.search),
              label: Text(
                _searching ? 'Finding Ride Partners...' : 'Find Ride Partners',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsSection(ColorScheme colorScheme) {
    if (_searching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Column(
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Matching corridors & schedules...'),
            ],
          ),
        ),
      );
    }

    if (_searchError != null) {
      return _ErrorBanner(
        message: _searchError!,
        onRetry: () => _findMatches(),
      );
    }

    final insightsPanel = DepartureInsightsPanel(
      maxWaitMinutes: _maxWaitMinutes,
      exclusions: _exclusions,
      suggestions: _suggestions,
      onApplySuggestedTime: _applySuggestedDeparture,
      sandboxExpanded: _sandboxExpanded,
      onToggleSandbox: () =>
          setState(() => _sandboxExpanded = !_sandboxExpanded),
      sandboxLoading: _sandboxLoading,
      sandboxResult: _sandboxResult,
      onRunFourPassengerDemo: _runFourPassengerDemo,
    );

    if (!_hasSearched) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: colorScheme.primary),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Pick your pickup, drop, and commute window above, then tap "Find Ride Partners". Adjust sliders anytime to re-rank live.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          insightsPanel,
        ],
      );
    }

    if (_matches.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    Icons.directions_car_outlined,
                    size: 40,
                    color: colorScheme.secondary,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'No partner yet. Try a wider time window, a wider corridor, higher max wait, or more days',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          insightsPanel,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_reranking)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: LinearProgressIndicator(minHeight: 3),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Top ${_matches.length} Matches (tap card to select)',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < _matches.length; i++)
          MatchCard(
            match: _matches[i],
            rankIndex: i,
            isSelected: _matches[i].driver.id == _selectedDriverId,
            onTap: () {
              setState(() {
                _selectedDriverId = _matches[i].driver.id;
              });
            },
            onShareTrip: () => _openTripShare(_matches[i]),
          ),
        insightsPanel,
        if (_returnStatus != null || _returnMatch != null) ...[
          const SizedBox(height: 16),
          Text(
            'Return Trip',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          if (_returnStatus != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (_sameReturnDriver
                        ? colorScheme.primary
                        : colorScheme.secondary)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (_sameReturnDriver
                          ? colorScheme.primary
                          : colorScheme.secondary)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _sameReturnDriver
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    color: _sameReturnDriver
                        ? colorScheme.primary
                        : colorScheme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _returnStatus!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          if (_returnMatch != null)
            MatchCard(
              match: _returnMatch!,
              rankIndex: _sameReturnDriver ? 0 : 1,
              rankLabelOverride:
                  _sameReturnDriver ? 'Same partner' : 'Return partner',
              isSelected: _returnMatch!.driver.id == _selectedDriverId,
              onTap: () {
                setState(() {
                  _selectedDriverId = _returnMatch!.driver.id;
                });
              },
              onShareTrip: () => _openTripShare(_returnMatch!),
            ),
        ],
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              message,
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: onRetry,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(110, 44),
                ),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
