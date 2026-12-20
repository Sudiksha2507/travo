import 'package:material_ui/material_ui.dart';

import '../models/ride_models.dart';

class DisruptionPanel extends StatelessWidget {
  final List<DriverInfo> drivers;
  final List<CorridorDensity> density;
  final String? targetDriverId;
  final int targetCorridor;
  final bool loading;
  final List<String> visibleSteps;
  final String? todayOnlyNote;
  final ValueChanged<String?> onTargetDriverChanged;
  final ValueChanged<int> onTargetCorridorChanged;
  final ValueChanged<String> onTriggerDisruption;
  final VoidCallback onResetDrivers;

  const DisruptionPanel({
    super.key,
    required this.drivers,
    required this.density,
    required this.targetDriverId,
    required this.targetCorridor,
    required this.loading,
    required this.visibleSteps,
    required this.todayOnlyNote,
    required this.onTargetDriverChanged,
    required this.onTargetCorridorChanged,
    required this.onTriggerDisruption,
    required this.onResetDrivers,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final activeDrivers = drivers.where((d) => d.active).toList();
    final effectiveDriverId = activeDrivers.any((d) => d.id == targetDriverId)
        ? targetDriverId
        : (activeDrivers.isNotEmpty ? activeDrivers.first.id : null);

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bolt_rounded, color: colorScheme.secondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Live Disruption Simulator',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: loading ? null : onResetDrivers,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(120, 44),
                  ),
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('Restore all drivers'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 520;
                final driverField = DropdownButtonFormField<String>(
                  key: ValueKey(effectiveDriverId),
                  initialValue: effectiveDriverId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Driver for cancel / late event',
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: activeDrivers
                      .map(
                        (d) => DropdownMenuItem(
                          value: d.id,
                          child: Text(
                            '${d.name} (Route ${d.corridorIndex}${d.delayMinutes > 0 ? ', +${d.delayMinutes}m' : ''})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: loading ? null : onTargetDriverChanged,
                );

                final corridorField = DropdownButtonFormField<int>(
                  key: ValueKey(targetCorridor),
                  initialValue: targetCorridor,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Route for slow event',
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: density
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.corridorIndex,
                          child: Text(
                            'Route ${c.corridorIndex}: ${c.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null && !loading) onTargetCorridorChanged(v);
                  },
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: driverField),
                      const SizedBox(width: 12),
                      Expanded(child: corridorField),
                    ],
                  );
                }
                return Column(
                  children: [
                    driverField,
                    const SizedBox(height: 10),
                    corridorField,
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: loading || effectiveDriverId == null
                      ? null
                      : () => onTriggerDisruption('driver_cancels'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(140, 44),
                  ),
                  icon: const Icon(Icons.person_off_outlined, size: 18),
                  label: const Text('Driver cancels'),
                ),
                FilledButton.tonalIcon(
                  onPressed: loading || effectiveDriverId == null
                      ? null
                      : () => onTriggerDisruption('driver_late'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(150, 44),
                  ),
                  icon: const Icon(Icons.schedule_send, size: 18),
                  label: const Text('Driver +15 min late'),
                ),
                FilledButton.tonalIcon(
                  onPressed: loading
                      ? null
                      : () => onTriggerDisruption('corridor_slows'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(160, 44),
                  ),
                  icon: const Icon(Icons.traffic, size: 18),
                  label: const Text('Route +20 min slow'),
                ),
              ],
            ),
            if (loading) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(minHeight: 3),
            ],
            if (visibleSteps.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Agent Reasoning Log',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < visibleSteps.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ReasoningStepRow(stepText: visibleSteps[i]),
                      ),
                    if (todayOnlyNote != null && visibleSteps.length >= 3)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.event_available,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                todayOnlyNote!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReasoningStepRow extends StatelessWidget {
  final String stepText;

  const _ReasoningStepRow({required this.stepText});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final (IconData icon, Color color) = stepText.startsWith('Watcher:')
        ? (Icons.visibility_outlined, colorScheme.secondary)
        : stepText.startsWith('Simulator:')
            ? (Icons.science_outlined, colorScheme.tertiary)
            : (Icons.check_circle_outline, colorScheme.primary);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            stepText,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
