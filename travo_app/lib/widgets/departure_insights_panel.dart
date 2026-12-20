import 'package:material_ui/material_ui.dart';

import '../models/ride_models.dart';
import '../utils/formatters.dart';

class DepartureInsightsPanel extends StatelessWidget {
  final int maxWaitMinutes;
  final List<DepartureExclusion> exclusions;
  final List<AlternativeSlotSuggestion> suggestions;
  final ValueChanged<int> onApplySuggestedTime;
  final bool sandboxExpanded;
  final VoidCallback onToggleSandbox;
  final bool sandboxLoading;
  final ClusteringResponse? sandboxResult;
  final VoidCallback onRunFourPassengerDemo;

  const DepartureInsightsPanel({
    super.key,
    required this.maxWaitMinutes,
    required this.exclusions,
    required this.suggestions,
    required this.onApplySuggestedTime,
    required this.sandboxExpanded,
    required this.onToggleSandbox,
    required this.sandboxLoading,
    required this.sandboxResult,
    required this.onRunFourPassengerDemo,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (exclusions.isNotEmpty || suggestions.isNotEmpty)
          Card(
            elevation: 1,
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_outlined,
                        color: colorScheme.secondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Departure-Time Compatibility (Happy to wait ≤ $maxWaitMinutes min)',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  if (exclusions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (final ex in exclusions.take(4))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.block,
                              size: 16,
                              color: colorScheme.error,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                ex.reason,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (suggestions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Suggested alternative departure slots (tap to apply):',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in suggestions)
                          ActionChip(
                            avatar: Icon(
                              Icons.update,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                            label: Text(s.reason),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onPressed: () =>
                                onApplySuggestedTime(s.departureMinutes),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        Card(
          elevation: 1,
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: onToggleSandbox,
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.groups_outlined, color: colorScheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Smart Departure Clustering Simulator',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Test 4 passengers at 15-min intervals with $maxWaitMinutes min happy-to-wait limit',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          sandboxExpanded
                              ? Icons.expand_less
                              : Icons.expand_more,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (sandboxExpanded)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Divider(height: 12),
                      FilledButton.tonalIcon(
                        onPressed:
                            sandboxLoading ? null : onRunFourPassengerDemo,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                        ),
                        icon: sandboxLoading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.play_arrow_rounded),
                        label: const Text(
                          'Cluster 4 Passengers (8:00, 8:15, 8:30, 8:45 AM)',
                        ),
                      ),
                      if (sandboxResult != null) ...[
                        const SizedBox(height: 12),
                        for (final c in sandboxResult!.clusters)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colorScheme.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color:
                                    colorScheme.primary.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${c.clusterId.toUpperCase()} • Departs ${formatTimeMinutes(c.proposedDepartureMinutes)} '
                                  '• Max wait ${c.maxWaitingMinutes} min (avg ${c.avgWaitingMinutes.toStringAsFixed(1)} min)',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.primary,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                for (final p in c.passengers)
                                  Text(
                                    '• ${p.passengerName} (${p.pickupName}): req ${formatTimeMinutes(p.requestedDepartureMinutes)} → pickup ${formatTimeMinutes(p.estimatedPickupMinutes)} (${p.waitingMinutes} min wait)',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                        for (final ex in sandboxResult!.exclusions)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Excluded: ${ex.reason}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colorScheme.error),
                            ),
                          ),
                        for (final s in sandboxResult!.suggestions)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Alternative: ${s.reason}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colorScheme.secondary),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
