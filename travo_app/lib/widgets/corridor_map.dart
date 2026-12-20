import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../models/ride_models.dart';
import '../theme/travo_theme.dart';

class CorridorMapWidget extends StatefulWidget {
  final List<Place> places;
  final List<DriverInfo> drivers;
  final DriverInfo? selectedDriver;
  final Place? pickup;
  final Place? drop;
  final Map<String, LiveDriverState> livePositions;
  final List<CorridorDensity> corridors;
  final bool initialShowDemand;
  final double height;
  final bool expand;
  final bool showHeader;
  final TileProvider? tileProvider;

  const CorridorMapWidget({
    super.key,
    required this.places,
    required this.drivers,
    required this.selectedDriver,
    required this.pickup,
    required this.drop,
    this.livePositions = const {},
    this.corridors = const [],
    this.initialShowDemand = false,
    this.height = 300,
    this.expand = false,
    this.showHeader = true,
    this.tileProvider,
  });

  @override
  State<CorridorMapWidget> createState() => _CorridorMapWidgetState();
}

class _CorridorMapWidgetState extends State<CorridorMapWidget> {
  static const LatLng _hyderabadCenter = LatLng(17.43, 78.43);
  bool _showAllDrivers = false;
  late bool _showDemand = widget.initialShowDemand;

  List<LatLng> _driverPoints(DriverInfo d) {
    if (d.roadPath.length >= 2) {
      return d.roadPath.map((pt) => LatLng(pt[0], pt[1])).toList();
    }
    return d.route.map((w) => LatLng(w.lat, w.lng)).toList();
  }

  List<LatLng> _sharedSegment(List<LatLng> road, Place? pickup, Place? drop) {
    if (road.length < 2 || pickup == null || drop == null) return const [];
    final pTarget = LatLng(pickup.lat, pickup.lng);
    final dTarget = LatLng(drop.lat, drop.lng);

    int nearestIdx(LatLng target) {
      var bestIdx = 0;
      var bestDist = double.infinity;
      for (var i = 0; i < road.length; i++) {
        final dLat = road[i].latitude - target.latitude;
        final dLng = road[i].longitude - target.longitude;
        final dist = math.sqrt(dLat * dLat + dLng * dLng);
        if (dist < bestDist) {
          bestDist = dist;
          bestIdx = i;
        }
      }
      return bestIdx;
    }

    final startIdx = nearestIdx(pTarget);
    final endIdx = nearestIdx(dTarget);
    if (startIdx >= endIdx) return const [];
    return road.sublist(startIdx, endIdx + 1);
  }

  List<CircleMarker> _buildDemandCircles(Color indigo, Color coral) {
    if (!_showDemand || widget.corridors.isEmpty || widget.places.isEmpty) {
      return const [];
    }
    final placeMap = {for (final p in widget.places) p.name: p};
    final circles = <CircleMarker>[];

    for (final c in widget.corridors) {
      final stopCoords = c.stops
          .map((name) => placeMap[name])
          .whereType<Place>()
          .toList();
      if (stopCoords.isEmpty) continue;
      final avgLat =
          stopCoords.map((p) => p.lat).reduce((a, b) => a + b) / stopCoords.length;
      final avgLng =
          stopCoords.map((p) => p.lng).reduce((a, b) => a + b) / stopCoords.length;
      final load = c.activeDrivers + c.riders;
      final radius = (18.0 + load * 5.0).clamp(18.0, 56.0);
      final circleColor = c.delayMinutes > 0
          ? TravoColors.warning
          : (c.riders >= 2 ? coral : indigo);

      circles.add(
        CircleMarker(
          point: LatLng(avgLat, avgLng),
          radius: radius,
          color: circleColor.withValues(alpha: 0.24),
          borderColor: circleColor.withValues(alpha: 0.65),
          borderStrokeWidth: 2,
        ),
      );
    }
    return circles;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final indigo =
        isDark ? TravoColors.primaryIndigoLight : TravoColors.primaryIndigo;
    const coral = TravoColors.accentCoral;

    const tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

    final polylines = <Polyline>[];

    // 1. Other active drivers faintly in grey (behind "Show all drivers" toggle)
    if (_showAllDrivers) {
      for (final d in widget.drivers) {
        if (!d.active || d.id == widget.selectedDriver?.id) continue;
        final pts = _driverPoints(d);
        if (pts.length < 2) continue;
        polylines.add(
          Polyline(
            points: pts,
            color: (isDark ? Colors.grey.shade400 : Colors.grey.shade600)
                .withValues(alpha: 0.35),
            strokeWidth: 2.2,
          ),
        );
      }
    }

    // 2. Selected driver's real road route in indigo
    if (widget.selectedDriver != null) {
      final pts = _driverPoints(widget.selectedDriver!);
      if (pts.length >= 2) {
        polylines.add(
          Polyline(
            points: pts,
            color: indigo.withValues(alpha: 0.72),
            strokeWidth: 4.0,
          ),
        );

        // 3. Shared segment between pickup and drop as a thicker indigo line
        final shared = _sharedSegment(pts, widget.pickup, widget.drop);
        if (shared.length >= 2) {
          polylines.add(
            Polyline(
              points: shared,
              color: indigo,
              strokeWidth: 7.5,
            ),
          );
        }
      }
    }

    // 4. Rider's trip as a dashed coral line
    if (widget.pickup != null && widget.drop != null) {
      polylines.add(
        Polyline(
          points: [
            LatLng(widget.pickup!.lat, widget.pickup!.lng),
            LatLng(widget.drop!.lat, widget.drop!.lng),
          ],
          color: coral,
          strokeWidth: 3.4,
          pattern: StrokePattern.dashed(segments: const [10, 8]),
        ),
      );
    }

    // 5. Pickup & Drop pins + Animated Live Driver Markers
    final markers = <Marker>[
      if (widget.pickup != null)
        Marker(
          point: LatLng(widget.pickup!.lat, widget.pickup!.lng),
          width: 110,
          height: 52,
          alignment: Alignment.topCenter,
          child: _PinBadge(
            icon: Icons.trip_origin_rounded,
            label: widget.pickup!.name,
            color: coral,
            isDark: isDark,
          ),
        ),
      if (widget.drop != null)
        Marker(
          point: LatLng(widget.drop!.lat, widget.drop!.lng),
          width: 110,
          height: 52,
          alignment: Alignment.topCenter,
          child: _PinBadge(
            icon: Icons.location_on_rounded,
            label: widget.drop!.name,
            color: indigo,
            isDark: isDark,
          ),
        ),
    ];

    // Add live moving driver markers (selected driver always shown if live, others if Show all drivers)
    for (final pos in widget.livePositions.values) {
      final isSelected = pos.id == widget.selectedDriver?.id;
      if (!isSelected && !_showAllDrivers) continue;

      final Color markerColor;
      if (pos.status == 'cancelled') {
        markerColor = Colors.grey;
      } else if (pos.status == 'late') {
        markerColor = TravoColors.warning;
      } else if (isSelected) {
        markerColor = indigo;
      } else {
        markerColor = Colors.blueGrey;
      }

      markers.add(
        Marker(
          key: ValueKey('live_drv_${pos.id}'),
          point: LatLng(pos.lat, pos.lng),
          width: 44,
          height: 44,
          child: _AnimatedDriverMarker(
            type: pos.type,
            headingDeg: pos.heading,
            color: markerColor,
            isSelected: isSelected,
            tooltip: '${pos.name} (${pos.status})',
          ),
        ),
      );
    }

    final demandCircles = _buildDemandCircles(indigo, coral);

    final mapStack = Stack(
      children: [
        FlutterMap(
          options: const MapOptions(
            initialCenter: _hyderabadCenter,
            initialZoom: 11.0,
          ),
          children: [
            TileLayer(
              urlTemplate: tileUrl,
              userAgentPackageName: 'com.travo.travo_app',
              tileProvider: widget.tileProvider,
              evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
              errorTileCallback: (tile, error, stackTrace) {
                debugPrint('Map tile load failed: $error');
              },
            ),
            if (demandCircles.isNotEmpty) CircleLayer(circles: demandCircles),
            PolylineLayer(polylines: polylines),
            MarkerLayer(markers: markers),
          ],
        ),
        Positioned(
          bottom: 8,
          left: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: colorScheme.surface.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '© OpenStreetMap contributors',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                  ),
            ),
          ),
        ),
        Positioned(
          top: 10,
          right: 10,
          child: Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('Show demand'),
                selected: _showDemand,
                backgroundColor: colorScheme.surface.withValues(alpha: 0.92),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (v) => setState(() => _showDemand = v),
              ),
              FilterChip(
                label: const Text('Show all drivers'),
                selected: _showAllDrivers,
                backgroundColor: colorScheme.surface.withValues(alpha: 0.92),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (v) => setState(() => _showAllDrivers = v),
              ),
            ],
          ),
        ),
      ],
    );

    if (widget.expand) {
      return mapStack;
    }

    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showHeader)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Icon(Icons.map_rounded, color: indigo, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.selectedDriver == null
                          ? 'Hyderabad Route Map'
                          : 'Route with ${widget.selectedDriver!.name}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  if (widget.pickup != null && widget.drop != null)
                    Text(
                      '${widget.pickup!.name} → ${widget.drop!.name}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          SizedBox(
            height: widget.height,
            child: mapStack,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _LegendDot(
                  color: indigo,
                  label: 'Driver road route & shared segment',
                ),
                const _LegendDot(color: coral, label: 'Your trip (dashed)'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedDriverMarker extends StatelessWidget {
  final String type;
  final double headingDeg;
  final Color color;
  final bool isSelected;
  final String tooltip;

  const _AnimatedDriverMarker({
    required this.type,
    required this.headingDeg,
    required this.color,
    required this.isSelected,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: headingDeg),
        duration: const Duration(milliseconds: 650),
        builder: (context, angleDeg, child) {
          return Transform.rotate(
            angle: angleDeg * math.pi / 180.0,
            child: child,
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white,
              width: isSelected ? 2.5 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 6,
              ),
            ],
          ),
          child: Icon(
            type == 'car'
                ? Icons.directions_car_rounded
                : Icons.two_wheeler_rounded,
            color: Colors.white,
            size: isSelected ? 20 : 16,
          ),
        ),
      ),
    );
  }
}

class _PinBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isDark;

  const _PinBadge({
    required this.icon,
    required this.label,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: isDark ? TravoColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 4,
              ),
            ],
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : TravoColors.deepInk,
            ),
          ),
        ),
        Icon(icon, color: color, size: 24),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 4,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}
