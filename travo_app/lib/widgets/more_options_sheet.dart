import 'package:material_ui/material_ui.dart';

import '../state/travo_controller.dart';
import '../utils/formatters.dart';

const List<String> _kDayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

Future<void> showMoreOptionsSheet(
  BuildContext context,
  TravoController controller, {
  bool triggerSearchOnDone = false,
}) {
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
        builder: (ctx, _) => _MoreOptionsContent(
          controller: controller,
          onDone: () {
            Navigator.of(sheetCtx).pop();
            if (triggerSearchOnDone) {
              controller.findMatches();
            }
          },
        ),
      );
    },
  );
}

class _MoreOptionsContent extends StatelessWidget {
  final TravoController controller;
  final VoidCallback onDone;

  const _MoreOptionsContent({
    required this.controller,
    required this.onDone,
  });

  Future<void> _pickReturnTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime:
          controller.returnTime ?? const TimeOfDay(hour: 18, minute: 10),
    );
    if (picked != null) {
      controller.setReturnTime(picked);
      controller.scheduleLiveRerank();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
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
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'More options',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: onDone,
                  child: const Text('Done'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Time shift & Happy to wait
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 460;
                final shiftField = DropdownButtonFormField<int>(
                  key: ValueKey('mo_flex_${c.flexMinutes}'),
                  initialValue: c.flexMinutes,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Time can shift by',
                  ),
                  items: const [5, 10, 15, 20, 25, 30, 45, 60]
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text('± $m min'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      c.setFlexMinutes(v);
                      c.scheduleLiveRerank();
                    }
                  },
                );
                final waitField = DropdownButtonFormField<int>(
                  key: ValueKey('mo_wait_${c.maxWaitMinutes}'),
                  initialValue: c.maxWaitMinutes,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Happy to wait',
                  ),
                  items: const [5, 10, 15, 20, 30]
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text('≤ $m min'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) c.setMaxWaitMinutes(v);
                  },
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: shiftField),
                      const SizedBox(width: 12),
                      Expanded(child: waitField),
                    ],
                  );
                }
                return Column(
                  children: [
                    shiftField,
                    const SizedBox(height: 12),
                    waitField,
                  ],
                );
              },
            ),
            const SizedBox(height: 14),

            // Return trip time
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickReturnTime(context),
                    icon: const Icon(Icons.swap_horiz),
                    label: Text(
                      c.returnTime == null
                          ? 'Add return trip time'
                          : 'Return trip: ${formatTimeMinutes(c.returnTime!.hour * 60 + c.returnTime!.minute)}',
                    ),
                  ),
                ),
                if (c.returnTime != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Remove return trip',
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: () {
                      c.setReturnTime(null);
                      c.scheduleLiveRerank();
                    },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),

            // Vehicle
            Text('Vehicle', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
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
                    selected: c.rideType == option.$1,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) {
                      c.setRideType(option.$1);
                      c.scheduleLiveRerank();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Repeat days
            Text('Repeat days', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _kDayLabels.length; i++)
                  FilterChip(
                    label: Text(_kDayLabels[i]),
                    selected: c.selectedDays.contains(i),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) {
                      c.toggleDay(i);
                      c.scheduleLiveRerank();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Verified only'),
              subtitle: const Text('Office or college email verified drivers'),
              value: c.verifiedOnly,
              onChanged: c.setVerifiedOnly,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Women drivers only'),
              subtitle: const Text('Applies to morning and return rides'),
              value: c.womenOnly,
              onChanged: c.setWomenOnly,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onDone,
              child: const Text('Apply options'),
            ),
          ],
        ),
      ),
    );
  }
}
