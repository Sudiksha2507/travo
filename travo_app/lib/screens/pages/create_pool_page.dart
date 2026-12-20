import 'package:material_ui/material_ui.dart';

import '../../models/ride_models.dart';
import '../../state/travo_controller.dart';
import '../../utils/formatters.dart';
import '../../widgets/corridor_map.dart';

class CreatePoolPage extends StatefulWidget {
  final TravoController controller;

  const CreatePoolPage({super.key, required this.controller});

  @override
  State<CreatePoolPage> createState() => _CreatePoolPageState();
}

class _CreatePoolPageState extends State<CreatePoolPage> {
  int _step = 0; // 0: Add people, 1: Review, 2: Result

  Future<void> _pickPassengerTime(PoolPassengerDraft passenger) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: passenger.requestedMinutes ~/ 60,
        minute: passenger.requestedMinutes % 60,
      ),
    );
    if (picked != null && mounted) {
      widget.controller.updatePoolPassenger(
        passenger.id,
        requestedMinutes: picked.hour * 60 + picked.minute,
      );
    }
  }

  Future<void> _runClustering() async {
    await widget.controller.findOptimalPoolGroups();
    if (mounted) {
      setState(() => _step = 2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 3-step progress header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  _StepPill(
                    number: 1,
                    label: 'Add people',
                    active: _step == 0,
                    done: _step > 0,
                    onTap: () => setState(() => _step = 0),
                  ),
                  const Expanded(child: Divider(indent: 8, endIndent: 8)),
                  _StepPill(
                    number: 2,
                    label: 'Review',
                    active: _step == 1,
                    done: _step > 1,
                    onTap: () => setState(() => _step = 1),
                  ),
                  const Expanded(child: Divider(indent: 8, endIndent: 8)),
                  _StepPill(
                    number: 3,
                    label: 'Result',
                    active: _step == 2,
                    done: false,
                    onTap: c.poolResult == null
                        ? null
                        : () => setState(() => _step = 2),
                  ),
                ],
              ),
            ),
            Expanded(
              child: switch (_step) {
                0 => _buildAddPeopleStep(context, c),
                1 => _buildReviewStep(context, c, colorScheme),
                _ => _buildResultStep(context, c, colorScheme),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddPeopleStep(BuildContext context, TravoController c) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Who is travelling? (${c.poolPassengers.length})',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: c.resetPoolToFourPassengerExample,
                  icon: const Icon(Icons.auto_fix_high, size: 18),
                  label: const Text('Load example'),
                ),
                FilledButton.tonalIcon(
                  onPressed: c.addPoolPassenger,
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: const Text('Add person'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < c.poolPassengers.length; i++)
          _PassengerCard(
            index: i,
            passenger: c.poolPassengers[i],
            places: c.places,
            canRemove: c.poolPassengers.length > 1,
            onNameChanged: (name) =>
                c.updatePoolPassenger(c.poolPassengers[i].id, name: name),
            onPickupChanged: (p) =>
                c.updatePoolPassenger(c.poolPassengers[i].id, pickupPlace: p),
            onDropChanged: (d) =>
                c.updatePoolPassenger(c.poolPassengers[i].id, dropPlace: d),
            onPickTime: () => _pickPassengerTime(c.poolPassengers[i]),
            onMaxWaitChanged: (w) =>
                c.updatePoolPassenger(c.poolPassengers[i].id, maxWait: w),
            onRemove: () => c.removePoolPassenger(c.poolPassengers[i].id),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => setState(() => _step = 1),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: const Text('Next: Review'),
        ),
      ],
    );
  }

  Widget _buildReviewStep(
    BuildContext context,
    TravoController c,
    ColorScheme colorScheme,
  ) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Review group & pool settings',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Card(
          elevation: 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<int?>(
                    key: ValueKey('pool_corr_${c.poolCorridorFilter}'),
                    initialValue: c.poolCorridorFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Route mode'),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Auto-detect compatible routes'),
                      ),
                      for (final d in c.density)
                        DropdownMenuItem<int?>(
                          value: d.corridorIndex,
                          child: Text(
                            'Route ${d.corridorIndex}: ${d.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: c.setPoolCorridorFilter,
                  ),
                ),
                SizedBox(
                  width: 170,
                  child: DropdownButtonFormField<int>(
                    key: ValueKey('pool_seats_${c.poolMaxSeats}'),
                    initialValue: c.poolMaxSeats,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Seats / group'),
                    items: const [2, 3, 4, 5, 6]
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text('$s people'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) c.setPoolMaxSeats(v);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final p in c.poolPassengers)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: colorScheme.primaryContainer,
                child: Text(p.name.isNotEmpty ? p.name[0] : 'P'),
              ),
              title: Text(p.name),
              subtitle: Text(
                '${p.pickup.name} → ${p.drop.name} • '
                '${formatTimeMinutes(p.requestedMinutes)} • '
                'Happy to wait ≤ ${p.maxWaitMinutes} min',
              ),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _step = 0),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Back'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: c.poolLoading ? null : _runClustering,
                icon: c.poolLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.groups_rounded),
                label: Text(
                  c.poolLoading ? 'Grouping...' : 'Find Optimal Groups',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResultStep(
    BuildContext context,
    TravoController c,
    ColorScheme colorScheme,
  ) {
    final res = c.poolResult;
    if (res == null) {
      return Center(
        child: FilledButton(
          onPressed: () => setState(() => _step = 1),
          child: const Text('Go to Review'),
        ),
      );
    }

    final firstGroup = res.clusters.isNotEmpty ? res.clusters.first : null;
    Place? firstPickup;
    Place? firstDrop;
    if (firstGroup != null && firstGroup.passengers.isNotEmpty) {
      final pName = firstGroup.passengers.first.pickupName;
      final dName = firstGroup.passengers.last.dropName;
      firstPickup = c.places.where((p) => p.name == pName).firstOrNull;
      firstDrop = c.places.where((p) => p.name == dName).firstOrNull;
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (firstPickup != null && firstDrop != null) ...[
          CorridorMapWidget(
            places: c.places,
            drivers: c.drivers,
            selectedDriver: null,
            pickup: firstPickup,
            drop: firstDrop,
            height: 230,
          ),
          const SizedBox(height: 14),
        ],
        Text(
          'Optimal Groups (${res.clusters.length})',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        for (final group in res.clusters)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Chip(
                        backgroundColor: colorScheme.primary,
                        label: Text(
                          'Group ${group.groupNumber}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        'Starts ${formatTimeMinutes(group.proposedDepartureMinutes)} • '
                        'Total wait ${group.totalWaitingMinutes} min',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                  if (group.reason.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(group.reason,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                  const SizedBox(height: 10),
                  for (var idx = 0; idx < group.passengers.length; idx++)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 14,
                        child: Text('${idx + 1}'),
                      ),
                      title: Text(
                        '${group.passengers[idx].passengerName} (${group.passengers[idx].pickupName})',
                      ),
                      subtitle: Text(
                        'Pickup ${formatTimeMinutes(group.passengers[idx].estimatedPickupMinutes)}',
                      ),
                      trailing: Text(
                        '${group.passengers[idx].waitingMinutes} min wait',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (res.unmatchedPassengers.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Could not fit (${res.unmatchedPassengers.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final u in res.unmatchedPassengers)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: colorScheme.errorContainer.withValues(alpha: 0.4),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${u.passengerName} • ${formatTimeMinutes(u.requestedDepartureMinutes)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(u.reason, style: Theme.of(context).textTheme.bodySmall),
                    if (u.suggestions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in u.suggestions)
                            ActionChip(
                              label: Text(s.reason),
                              onPressed: () {
                                c.updatePoolPassenger(
                                  u.passengerId,
                                  requestedMinutes: s.departureMinutes,
                                );
                                _runClustering();
                              },
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => setState(() => _step = 0),
          icon: const Icon(Icons.edit_rounded),
          label: const Text('Edit people'),
        ),
      ],
    );
  }
}

class _StepPill extends StatelessWidget {
  final int number;
  final String label;
  final bool active;
  final bool done;
  final VoidCallback? onTap;

  const _StepPill({
    required this.number,
    required this.label,
    required this.active,
    required this.done,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bg = active
        ? colorScheme.primary
        : (done ? colorScheme.primaryContainer : colorScheme.surfaceContainerHigh);
    final fg = active
        ? Colors.white
        : (done ? colorScheme.primary : colorScheme.onSurfaceVariant);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: bg,
              foregroundColor: fg,
              child: Text(
                '$number',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active ? colorScheme.primary : null,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PassengerCard extends StatelessWidget {
  final int index;
  final PoolPassengerDraft passenger;
  final List<Place> places;
  final bool canRemove;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<Place> onPickupChanged;
  final ValueChanged<Place> onDropChanged;
  final VoidCallback onPickTime;
  final ValueChanged<int> onMaxWaitChanged;
  final VoidCallback onRemove;

  const _PassengerCard({
    required this.index,
    required this.passenger,
    required this.places,
    required this.canRemove,
    required this.onNameChanged,
    required this.onPickupChanged,
    required this.onDropChanged,
    required this.onPickTime,
    required this.onMaxWaitChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: colorScheme.primaryContainer,
                  child: Text('${index + 1}'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    key: ValueKey('pax_name_${passenger.id}'),
                    initialValue: passenger.name,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      isDense: true,
                    ),
                    onChanged: onNameChanged,
                  ),
                ),
                IconButton(
                  tooltip: 'Remove person',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: canRemove ? onRemove : null,
                  icon: Icon(
                    Icons.delete_outline,
                    color: canRemove ? colorScheme.error : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 560;
                final pField = DropdownButtonFormField<String>(
                  key: ValueKey('pax_p_${passenger.id}_${passenger.pickup.name}'),
                  initialValue: passenger.pickup.name,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'From', isDense: true),
                  items: places
                      .map((p) => DropdownMenuItem(value: p.name, child: Text(p.name)))
                      .toList(),
                  onChanged: (n) {
                    if (n != null) {
                      onPickupChanged(places.firstWhere((p) => p.name == n));
                    }
                  },
                );
                final dField = DropdownButtonFormField<String>(
                  key: ValueKey('pax_d_${passenger.id}_${passenger.drop.name}'),
                  initialValue: passenger.drop.name,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'To', isDense: true),
                  items: places
                      .map((p) => DropdownMenuItem(value: p.name, child: Text(p.name)))
                      .toList(),
                  onChanged: (n) {
                    if (n != null) {
                      onDropChanged(places.firstWhere((p) => p.name == n));
                    }
                  },
                );
                final tBtn = OutlinedButton.icon(
                  onPressed: onPickTime,
                  icon: const Icon(Icons.schedule, size: 18),
                  label: Text(formatTimeMinutes(passenger.requestedMinutes)),
                );
                final wField = DropdownButtonFormField<int>(
                  key: ValueKey('pax_w_${passenger.id}_${passenger.maxWaitMinutes}'),
                  initialValue: passenger.maxWaitMinutes,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Happy to wait',
                    isDense: true,
                  ),
                  items: const [4, 5, 10, 15, 20, 30]
                      .map((m) => DropdownMenuItem(value: m, child: Text('≤ $m min')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) onMaxWaitChanged(v);
                  },
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(flex: 3, child: pField),
                      const SizedBox(width: 8),
                      Expanded(flex: 3, child: dField),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: tBtn),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: wField),
                    ],
                  );
                }
                return Column(
                  children: [
                    Row(children: [
                      Expanded(child: pField),
                      const SizedBox(width: 8),
                      Expanded(child: dField),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: tBtn),
                      const SizedBox(width: 8),
                      Expanded(child: wField),
                    ]),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
