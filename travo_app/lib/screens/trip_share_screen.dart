import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/ride_models.dart';
import '../state/travo_controller.dart';
import '../theme/travo_theme.dart';
import '../utils/formatters.dart';
import '../widgets/corridor_map.dart';

class LiveTripShareScreen extends StatelessWidget {
  final MatchResult match;
  final Place pickup;
  final Place drop;
  final VoidCallback onTriggerSos;
  final List<DriverInfo> allDrivers;
  final TravoController? controller;

  const LiveTripShareScreen({
    super.key,
    required this.match,
    required this.pickup,
    required this.drop,
    required this.onTriggerSos,
    this.allDrivers = const [],
    this.controller,
  });

  String get _shareUrl => 'https://travo.hyd.local/trip/${match.driver.id}-live';

  @override
  Widget build(BuildContext context) {
    if (controller == null) {
      return _buildScaffold(context, null);
    }
    return ListenableBuilder(
      listenable: controller!,
      builder: (ctx, _) => _buildScaffold(ctx, controller),
    );
  }

  Widget _buildScaffold(BuildContext context, TravoController? c) {
    final colorScheme = Theme.of(context).colorScheme;
    final driver = match.driver;
    final livePos = c?.livePositions[driver.id];
    final status = livePos?.status ?? (driver.active ? 'en route' : 'cancelled');
    final clockMin = c?.simClockMinutes ?? (match.etaMinutes - 6);
    final minsRemaining = match.etaMinutes - clockMin;
    final firstName = driver.name.split(' ').first;

    final String countdownText;
    final Color statusColor;
    if (status == 'cancelled') {
      countdownText = '${driver.name} cancelled';
      statusColor = colorScheme.error;
    } else if (status == 'arrived') {
      countdownText = '$firstName has arrived';
      statusColor = TravoColors.success;
    } else if (minsRemaining <= 0) {
      countdownText = '$firstName is arriving now';
      statusColor = TravoColors.success;
    } else {
      countdownText = '$firstName arrives in $minsRemaining min';
      statusColor =
          status == 'late' ? TravoColors.warning : TravoColors.success;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Travo — Live Trip'),
      ),
      floatingActionButton: SizedBox(
        width: 48,
        height: 48,
        child: FloatingActionButton.small(
          heroTag: 'trip_share_sos_fab',
          tooltip: 'SOS safety alert',
          backgroundColor: TravoColors.accentCoral,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onPressed: onTriggerSos,
          child: const Icon(Icons.shield_rounded, size: 22),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: CorridorMapWidget(
              places: [pickup, drop],
              drivers: c != null
                  ? c.drivers
                  : (allDrivers.isNotEmpty ? allDrivers : [driver]),
              selectedDriver: driver,
              pickup: pickup,
              drop: drop,
              livePositions: c?.livePositions ?? const {},
              corridors: c?.density ?? const [],
              expand: true,
              showHeader: false,
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.42,
            minChildSize: 0.25,
            maxChildSize: 0.78,
            builder: (context, scrollController) {
              return Container(
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: colorScheme.shadow,
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.circle, size: 10, color: statusColor),
                              const SizedBox(width: 6),
                              Text(
                                status.toUpperCase(),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: statusColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          countdownText,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${pickup.name} → ${drop.name}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Driver: ${driver.name} (${driver.type.toUpperCase()}) • '
                      'Pickup at ${formatTimeMinutes(match.etaMinutes)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Midpoint pickup: ${match.nearestPickupWaypoint} '
                      '(${match.nearestPickupWalkKm.toStringAsFixed(1)} km walk)',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (driver.verified)
                          const Chip(
                            avatar: Icon(
                              Icons.verified,
                              size: 16,
                              color: TravoColors.success,
                            ),
                            label: Text('Verified email'),
                          ),
                        if (driver.isWoman)
                          const Chip(
                            avatar: Icon(
                              Icons.woman,
                              size: 16,
                              color: TravoColors.accentCoral,
                            ),
                            label: Text('Woman driver'),
                          ),
                        Chip(
                          avatar: const Icon(Icons.shield_outlined, size: 16),
                          label: Text(
                            '${driver.reliability}% reliable (${driver.trips} trips)',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Shareable Live Link',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SelectableText(
                        _shareUrl,
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: _shareUrl),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Live trip link copied to clipboard.'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Share live trip'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
