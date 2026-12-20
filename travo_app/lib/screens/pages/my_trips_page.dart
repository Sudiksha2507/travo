import 'package:material_ui/material_ui.dart';

import '../../models/ride_models.dart';
import '../../state/travo_controller.dart';
import '../../theme/travo_theme.dart';
import '../../utils/formatters.dart';

class MyTripsPage extends StatelessWidget {
  final TravoController controller;
  final void Function(SavedTrip trip) onOpenSharedTrip;
  final VoidCallback? onOpenLiveMap;

  const MyTripsPage({
    super.key,
    required this.controller,
    required this.onOpenSharedTrip,
    this.onOpenLiveMap,
  });

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final upcoming =
        c.trips.where((t) => t.status == TripStatus.upcoming).toList();
    final past = c.trips
        .where(
          (t) =>
              t.status == TripStatus.previous ||
              t.status == TripStatus.cancelled,
        )
        .toList();
    final shared = c.trips.where((t) => t.shared).toList();

    return DefaultTabController(
      length: 3,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Trips',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    if (onOpenLiveMap != null)
                      FilledButton.tonalIcon(
                        onPressed: onOpenLiveMap,
                        icon: const Icon(Icons.map_outlined, size: 18),
                        label: const Text('Live Map'),
                      ),
                  ],
                ),
              ),
              TabBar(
                tabs: [
                  Tab(text: 'Upcoming (${upcoming.length})'),
                  Tab(text: 'Past (${past.length})'),
                  Tab(text: 'Shared (${shared.length})'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _TripList(
                      trips: upcoming,
                      emptyMessage:
                          'No upcoming rides yet. Confirm a match in Rides!',
                      actionBuilder: (trip) => (
                        label: 'View live trip',
                        icon: Icons.navigation_rounded,
                        onPressed: () {
                          c.markTripShared(trip.id);
                          onOpenSharedTrip(trip);
                        },
                      ),
                    ),
                    _TripList(
                      trips: past,
                      emptyMessage: 'No past rides yet.',
                      actionBuilder: (trip) => (
                        label: 'Repeat ride',
                        icon: Icons.replay_rounded,
                        onPressed: () {
                          c.setPickup(trip.pickup);
                          c.setDrop(trip.drop);
                          c.findMatches(navigateToResults: true);
                        },
                      ),
                    ),
                    _TripList(
                      trips: shared,
                      emptyMessage:
                          'No shared trips yet. Tap Share trip on any ride.',
                      actionBuilder: (trip) => (
                        label: 'Open shared link',
                        icon: Icons.share_location_rounded,
                        onPressed: () => onOpenSharedTrip(trip),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripList extends StatelessWidget {
  final List<SavedTrip> trips;
  final String emptyMessage;
  final ({String label, IconData icon, VoidCallback onPressed}) Function(
    SavedTrip trip,
  ) actionBuilder;

  const _TripList({
    required this.trips,
    required this.emptyMessage,
    required this.actionBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (trips.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.luggage_outlined,
                size: 42,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 10),
              Text(emptyMessage, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: trips.length,
      itemBuilder: (context, index) {
        final trip = trips[index];
        final action = actionBuilder(trip);
        final (statusLabel, statusColor) = switch (trip.status) {
          TripStatus.upcoming => ('Upcoming', TravoColors.success),
          TripStatus.previous => ('Completed', colorScheme.primary),
          TripStatus.cancelled => ('Cancelled', colorScheme.error),
        };

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${trip.pickup.name} → ${trip.drop.name}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        statusLabel,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${trip.match.driver.name} • '
                  '${formatTimeMinutes(trip.match.etaMinutes)} • '
                  '${trip.dateLabel}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: action.onPressed,
                  icon: Icon(action.icon, size: 18),
                  label: Text(action.label),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
