import 'package:material_ui/material_ui.dart';

import '../../state/travo_controller.dart';
import '../../theme/travo_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/more_options_sheet.dart';

class HomePage extends StatefulWidget {
  final TravoController controller;
  final VoidCallback? onOpenCreatePool;
  final VoidCallback? onOpenLiveMap;

  const HomePage({
    super.key,
    required this.controller,
    this.onOpenCreatePool,
    this.onOpenLiveMap,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _nlController = TextEditingController();

  @override
  void dispose() {
    _nlController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: widget.controller.departureTime,
    );
    if (picked != null && mounted) {
      widget.controller.setDepartureTime(picked);
    }
  }

  Future<void> _submitNl() async {
    final ok = await widget.controller.parseNaturalLanguage(_nlController.text);
    if (ok && mounted) {
      widget.controller.setTab(AppTab.rides);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final colorScheme = Theme.of(context).colorScheme;
    final firstName = c.userName.split(' ').first;
    final upcoming = c.nextUpcomingTrip;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Hi $firstName,',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              'Ready for your daily ride?',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 18),

            // One big "Where to?" card
            Card(
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Where to?',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => showMoreOptionsSheet(context, c),
                          icon: const Icon(Icons.tune_rounded, size: 18),
                          label: const Text('More options'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 520;
                        final fromField = DropdownButtonFormField<String>(
                          key: ValueKey('home_from_${c.pickup?.name}'),
                          initialValue: c.pickup?.name,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'From',
                            prefixIcon: Icon(Icons.trip_origin),
                          ),
                          items: c.places
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.name,
                                  child: Text(
                                    p.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (name) {
                            if (name == null) return;
                            c.setPickup(
                              c.places.firstWhere((p) => p.name == name),
                            );
                          },
                        );
                        final toField = DropdownButtonFormField<String>(
                          key: ValueKey('home_to_${c.drop?.name}'),
                          initialValue: c.drop?.name,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'To',
                            prefixIcon: Icon(Icons.place_rounded),
                          ),
                          items: c.places
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.name,
                                  child: Text(
                                    p.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (name) {
                            if (name == null) return;
                            c.setDrop(
                              c.places.firstWhere((p) => p.name == name),
                            );
                          },
                        );

                        if (wide) {
                          return Row(
                            children: [
                              Expanded(child: fromField),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: IconButton(
                                  tooltip: 'Swap From and To',
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  icon: const Icon(Icons.swap_horiz_rounded),
                                  onPressed: c.swapPickupDrop,
                                ),
                              ),
                              Expanded(child: toField),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            fromField,
                            const SizedBox(height: 12),
                            toField,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ActionChip(
                        avatar: Icon(
                          Icons.schedule_rounded,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        label: Text(
                          'Leave at ${formatTimeMinutes(c.departureTime.hour * 60 + c.departureTime.minute)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        onPressed: _pickTime,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: c.searching
                          ? null
                          : () {
                              if (c.pickup?.name == c.drop?.name) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'From and To places should be different.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              c.findMatches(navigateToResults: true);
                            },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      icon: const Icon(Icons.search_rounded),
                      label: const Text('Find my ride'),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: InkWell(
                        onTap: () => showMoreOptionsSheet(context, c),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  c.optionsSummary,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        decoration: TextDecoration.underline,
                                        decorationStyle:
                                            TextDecorationStyle.dotted,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.edit_outlined,
                                size: 15,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Single-line natural language bar
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nlController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _submitNl(),
                    decoration: const InputDecoration(
                      hintText:
                          "Or just type: 'Medchal to Gachibowli at 9 AM daily'",
                      prefixIcon: Icon(Icons.auto_awesome_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: c.parsingNl ? null : _submitNl,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(76, 52),
                  ),
                  child: c.parsingNl
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Go'),
                ),
              ],
            ),
            if (c.understoodLine != null) ...[
              const SizedBox(height: 8),
              Text(
                c.understoodLine!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
            const SizedBox(height: 22),

            // Next upcoming trip card
            if (upcoming != null) ...[
              Text(
                'Next upcoming trip',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 1,
                child: InkWell(
                  onTap: () => c.setTab(AppTab.trips),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            upcoming.match.driver.type == 'car'
                                ? Icons.directions_car_rounded
                                : Icons.two_wheeler_rounded,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${upcoming.pickup.name} → ${upcoming.drop.name}',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${upcoming.match.driver.name} • '
                                '${formatTimeMinutes(upcoming.match.etaMinutes)} • '
                                '${upcoming.dateLabel}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: TravoColors.success.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Confirmed',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: TravoColors.success,
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Two shortcuts
            Text(
              'Shortcuts',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 500;
                final repeatCard = _ShortcutTile(
                  icon: Icons.replay_rounded,
                  color: colorScheme.primary,
                  title: "Repeat yesterday's ride",
                  subtitle: c.yesterdaysTrip == null
                      ? 'Search your usual commute'
                      : '${c.yesterdaysTrip!.pickup.name} → ${c.yesterdaysTrip!.drop.name}',
                  onTap: () => c.repeatYesterdaysRide(),
                );
                final poolCard = _ShortcutTile(
                  icon: Icons.groups_rounded,
                  color: colorScheme.secondary,
                  title: 'Travelling with others',
                  subtitle: 'Group friends with happy-to-wait limits',
                  onTap: () {
                    if (widget.onOpenCreatePool != null) {
                      widget.onOpenCreatePool!();
                    } else {
                      c.setTab(AppTab.rides);
                    }
                  },
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: repeatCard),
                      const SizedBox(width: 12),
                      Expanded(child: poolCard),
                    ],
                  );
                }
                return Column(
                  children: [
                    repeatCard,
                    const SizedBox(height: 10),
                    poolCard,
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

class _ShortcutTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ShortcutTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
