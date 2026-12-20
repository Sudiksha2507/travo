import 'package:material_ui/material_ui.dart';

import '../state/travo_controller.dart';
import '../theme/travo_theme.dart';

Future<void> showDemoControlsSheet(
  BuildContext context,
  TravoController controller,
) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      return ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final notice = controller.consumeReassignedNotice();
          if (notice != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              messenger.showSnackBar(
                SnackBar(content: Text(notice)),
              );
            });
          }
          return _DemoControlsContent(controller: controller);
        },
      );
    },
  );
}

class _DemoControlsContent extends StatelessWidget {
  final TravoController controller;

  const _DemoControlsContent({required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colorScheme = Theme.of(context).colorScheme;
    final activeDrivers = c.drivers.where((d) => d.active).toList();
    final effectiveDriverId = activeDrivers.any((d) => d.id == c.disruptDriverId)
        ? c.disruptDriverId
        : (activeDrivers.isNotEmpty ? activeDrivers.first.id : null);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            Row(
              children: [
                Icon(Icons.bolt_rounded, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Demo controls',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (c.wsConnected
                            ? TravoColors.success
                            : TravoColors.warning)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${c.simClockLabel} • ${c.simSpeed}x',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: c.wsConnected
                              ? TravoColors.success
                              : TravoColors.warning,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Simulation clock speed + jump to 8:30 AM
            Text(
              'Simulation clock',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final speed in const [1, 5, 10])
                  ChoiceChip(
                    label: Text('${speed}x'),
                    selected: c.simSpeed == speed,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => c.setSimSpeed(speed),
                  ),
                OutlinedButton.icon(
                  onPressed: () => c.jumpSimTo(510), // 8:30 AM
                  icon: const Icon(Icons.fast_forward_rounded, size: 18),
                  label: const Text('Jump to 8:30 AM'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Target driver & route
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 500;
                final driverField = DropdownButtonFormField<String>(
                  key: ValueKey('dc_drv_$effectiveDriverId'),
                  initialValue: effectiveDriverId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Driver',
                  ),
                  items: activeDrivers
                      .map(
                        (d) => DropdownMenuItem(
                          value: d.id,
                          child: Text(
                            '${d.name} (Route ${d.corridorIndex})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: c.disrupting ? null : c.setDisruptDriver,
                );
                final routeField = DropdownButtonFormField<int>(
                  key: ValueKey('dc_route_${c.disruptCorridor}'),
                  initialValue: c.disruptCorridor,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Route',
                  ),
                  items: c.density
                      .map(
                        (d) => DropdownMenuItem(
                          value: d.corridorIndex,
                          child: Text(
                            'Route ${d.corridorIndex}: ${d.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null && !c.disrupting) c.setDisruptCorridor(v);
                  },
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: driverField),
                      const SizedBox(width: 12),
                      Expanded(child: routeField),
                    ],
                  );
                }
                return Column(
                  children: [
                    driverField,
                    const SizedBox(height: 10),
                    routeField,
                  ],
                );
              },
            ),
            const SizedBox(height: 14),

            // Disruption buttons
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: c.disrupting || effectiveDriverId == null
                      ? null
                      : () => c.triggerDisruption('driver_cancels'),
                  icon: const Icon(Icons.person_off_outlined, size: 18),
                  label: const Text('Driver cancels'),
                ),
                FilledButton.tonalIcon(
                  onPressed: c.disrupting || effectiveDriverId == null
                      ? null
                      : () => c.triggerDisruption('driver_late'),
                  icon: const Icon(Icons.schedule_send_rounded, size: 18),
                  label: const Text('Driver +15 min late'),
                ),
                FilledButton.tonalIcon(
                  onPressed: c.disrupting
                      ? null
                      : () => c.triggerDisruption('corridor_slows'),
                  icon: const Icon(Icons.traffic_rounded, size: 18),
                  label: const Text('Route +20 min slow'),
                ),
                OutlinedButton.icon(
                  onPressed: c.disrupting ? null : c.resetDrivers,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text('Restore all drivers'),
                ),
              ],
            ),

            if (c.disrupting) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(minHeight: 3),
            ],

            if (c.visibleReasoningSteps.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Agent Reasoning Timeline',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < c.visibleReasoningSteps.length; i++)
                      _TimelineStep(
                        text: c.visibleReasoningSteps[i],
                        isLast: i == c.visibleReasoningSteps.length - 1,
                      ),
                    if (c.todayOnlyNote != null &&
                        c.visibleReasoningSteps.length >= 3) ...[
                      const SizedBox(height: 4),
                      Text(
                        c.todayOnlyNote!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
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

class _TimelineStep extends StatelessWidget {
  final String text;
  final bool isLast;

  const _TimelineStep({required this.text, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color dotColor = text.startsWith('Watcher:')
        ? TravoColors.accentCoral
        : (text.startsWith('Simulator:')
            ? TravoColors.warning
            : TravoColors.success);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.only(top: 5),
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: colorScheme.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
