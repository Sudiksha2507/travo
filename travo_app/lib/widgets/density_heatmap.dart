import 'package:material_ui/material_ui.dart';

import '../models/ride_models.dart';

class DensityHeatmap extends StatelessWidget {
  final List<CorridorDensity> corridors;

  const DensityHeatmap({super.key, required this.corridors});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.grid_view_rounded, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Route Demand Overview',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final c in corridors)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _CorridorHeatRow(corridor: c),
              ),
          ],
        ),
      ),
    );
  }
}

class _CorridorHeatRow extends StatelessWidget {
  final CorridorDensity corridor;

  const _CorridorHeatRow({required this.corridor});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasDelay = corridor.delayMinutes > 0;
    final ratio = corridor.totalDrivers == 0
        ? 0.0
        : (corridor.activeDrivers / corridor.totalDrivers).clamp(0.0, 1.0);
    final heatColor = hasDelay
        ? colorScheme.secondary
        : (corridor.activeDrivers >= 3
            ? colorScheme.primary
            : colorScheme.error);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: heatColor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: heatColor.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: heatColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'R${corridor.corridorIndex}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  corridor.name,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (hasDelay)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: colorScheme.secondary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '+${corridor.delayMinutes}m slow',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    color: heatColor,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${corridor.activeDrivers}/${corridor.totalDrivers} drivers • '
                '${corridor.riders} riders • ${corridor.seatsLeft} seats',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
