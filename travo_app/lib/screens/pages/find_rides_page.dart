import 'package:material_ui/material_ui.dart';

import '../../models/ride_models.dart';
import '../../state/travo_controller.dart';
import '../../theme/travo_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/corridor_map.dart';
import '../../widgets/match_card.dart';
import '../../widgets/more_options_sheet.dart';

class FindRidesPage extends StatelessWidget {
  final TravoController controller;
  final ValueChanged<MatchResult> onShareTrip;
  final VoidCallback? onOpenCreatePool;
  final VoidCallback? onOpenLiveMap;

  const FindRidesPage({
    super.key,
    required this.controller,
    required this.onShareTrip,
    this.onOpenCreatePool,
    this.onOpenLiveMap,
  });

  String _returnLineText(TravoController c) {
    if (c.returnTime == null) {
      return 'Add a return trip match';
    }
    final timeStr = formatTimeMinutes(
      c.returnTime!.hour * 60 + c.returnTime!.minute,
    );
    if (c.returnMatch != null) {
      final tag = c.sameReturnDriver ? 'Same partner' : 'Backup partner';
      return 'Return at $timeStr • ${c.returnMatch!.driver.name} ($tag)';
    }
    if (c.returnStatus != null) {
      return 'Return at $timeStr • ${c.returnStatus!}';
    }
    return 'Return trip at $timeStr';
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colorScheme = Theme.of(context).colorScheme;
    final timeStr = formatTimeMinutes(
      c.departureTime.hour * 60 + c.departureTime.minute,
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Clean route header with More options & Search
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${c.pickup?.name ?? 'Pickup'} → ${c.drop?.name ?? 'Drop'}',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$timeStr • ${c.optionsSummary}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (onOpenLiveMap != null)
                          IconButton(
                            tooltip: 'Open Live Map',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: onOpenLiveMap,
                            icon: const Icon(Icons.map_outlined),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: c.searching ? null : () => c.findMatches(),
                          icon: const Icon(Icons.search_rounded, size: 18),
                          label: Text(c.searching ? 'Searching...' : 'Refresh'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => showMoreOptionsSheet(
                            context,
                            c,
                            triggerSearchOnDone: true,
                          ),
                          icon: const Icon(Icons.tune_rounded, size: 18),
                          label: const Text('More options'),
                        ),
                        if (onOpenCreatePool != null)
                          FilledButton.tonalIcon(
                            onPressed: onOpenCreatePool,
                            icon: const Icon(Icons.groups_rounded, size: 18),
                            label: const Text('Travelling with others?'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Single-line return-trip toggle
            Card(
              elevation: 1,
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                secondary: Icon(
                  Icons.swap_horiz_rounded,
                  color: colorScheme.primary,
                ),
                title: const Text(
                  'Return trip',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(_returnLineText(c)),
                value: c.returnTime != null,
                onChanged: c.toggleReturnTrip,
              ),
            ),
            const SizedBox(height: 16),

            _buildResultsSection(context, c, colorScheme),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsSection(
    BuildContext context,
    TravoController c,
    ColorScheme colorScheme,
  ) {
    if (c.searching) {
      return const _ResultsSkeleton();
    }

    if (c.searchError != null) {
      return Card(
        color: colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(Icons.cloud_off_rounded, color: colorScheme.error),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  c.searchError!,
                  style: TextStyle(color: colorScheme.onErrorContainer),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: () => c.findMatches(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (!c.hasSearched) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(Icons.directions_car_rounded,
                  size: 44, color: colorScheme.primary),
              const SizedBox(height: 10),
              Text(
                'Ready to find your best commute partner',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Tap Find my ride below to see your top match and backups.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => c.findMatches(),
                icon: const Icon(Icons.search_rounded),
                label: const Text('Find my ride'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.reranking)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: LinearProgressIndicator(minHeight: 3),
          ),
        if (c.matches.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    Icons.sentiment_neutral_rounded,
                    size: 42,
                    color: colorScheme.secondary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No ride match right now',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Try widening "Time can shift by" or "Happy to wait" in More options.',
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => showMoreOptionsSheet(
                      context,
                      c,
                      triggerSearchOnDone: true,
                    ),
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('Adjust options'),
                  ),
                ],
              ),
            ),
          )
        else ...[
          // Hero live map showing selected driver's real road route & shared segment
          CorridorMapWidget(
            places: c.places,
            drivers: c.drivers,
            selectedDriver: c.selectedDriver ?? c.matches.first.driver,
            pickup: c.pickup,
            drop: c.drop,
            livePositions: c.livePositions,
            corridors: c.density,
            height: 270,
          ),
          const SizedBox(height: 16),

          // ONE large Best match card
          MatchCard(
            match: c.matches.first,
            rankIndex: 0,
            isSelected: c.matches.first.driver.id == c.selectedDriverId,
            onTap: () => c.selectDriver(c.matches.first.driver.id),
            onShareTrip: () => onShareTrip(c.matches.first),
            onBookTrip: () => _confirmRide(context, c, c.matches.first),
          ),

          if (c.matches.length > 1) ...[
            const SizedBox(height: 8),
            Text(
              'Backup options',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            for (var i = 1; i < c.matches.length; i++)
              MatchCard(
                match: c.matches[i],
                rankIndex: i,
                compact: true,
                isSelected: c.matches[i].driver.id == c.selectedDriverId,
                onTap: () => c.selectDriver(c.matches[i].driver.id),
                onShareTrip: () => onShareTrip(c.matches[i]),
                onBookTrip: () => _confirmRide(context, c, c.matches[i]),
              ),
          ],
        ],

        if (c.exclusions.isNotEmpty || c.suggestions.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: TravoColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Other times that didn’t fit (Happy to wait ≤ ${c.maxWaitMinutes} min)',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                  if (c.exclusions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (final ex in c.exclusions.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '• ${ex.reason}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                  if (c.suggestions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in c.suggestions)
                          ActionChip(
                            avatar: Icon(
                              Icons.update_rounded,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                            label: Text(s.reason),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onPressed: () =>
                                c.applySuggestedDeparture(s.departureMinutes),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _confirmRide(
    BuildContext context,
    TravoController c,
    MatchResult match,
  ) {
    c.bookMatch(match);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ride confirmed with ${match.driver.name}.'),
        action: SnackBarAction(
          label: 'View Trips',
          onPressed: () => c.setTab(AppTab.trips),
        ),
      ),
    );
  }
}

class _ResultsSkeleton extends StatelessWidget {
  const _ResultsSkeleton();

  @override
  Widget build(BuildContext context) {
    final fill = Theme.of(context).colorScheme.surfaceContainerHigh;
    return Column(
      children: [
        for (var i = 0; i < 2; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: fill,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 16,
                              width: 160,
                              decoration: BoxDecoration(
                                color: fill,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              height: 12,
                              width: 110,
                              decoration: BoxDecoration(
                                color: fill,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 14,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 14,
                    width: 220,
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
