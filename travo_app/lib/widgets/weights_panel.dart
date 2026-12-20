import 'package:material_ui/material_ui.dart';

import '../models/ride_models.dart';

class WeightsPanel extends StatelessWidget {
  final ScoreWeights weights;
  final double corridorKm;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final ValueChanged<ScoreWeights> onWeightsChanged;
  final ValueChanged<double> onCorridorChanged;
  final VoidCallback onReset;

  const WeightsPanel({
    super.key,
    required this.weights,
    required this.corridorKm,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onWeightsChanged,
    required this.onCorridorChanged,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final totalWeight = weights.overlap +
        weights.timeFit +
        weights.reliability +
        weights.lowDetour +
        weights.rideType +
        weights.waitingTime;

    return Card(
      elevation: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggleExpanded,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.tune, color: colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ranking Weights & Route Width',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Route width: ${corridorKm.toStringAsFixed(1)} km • '
                            'Overlap ${weights.overlap.round()}, '
                            'Time ${weights.timeFit.round()}, '
                            'Wait ${weights.waitingTime.round()}, '
                            'Rel ${weights.reliability.round()}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: onReset,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 44),
                      ),
                      child: const Text('Reset'),
                    ),
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(height: 12),
                  _SliderRow(
                    label: 'Route match width',
                    valueLabel: '${corridorKm.toStringAsFixed(1)} km',
                    value: corridorKm,
                    min: 0.5,
                    max: 4.0,
                    divisions: 7,
                    color: colorScheme.secondary,
                    onChanged: onCorridorChanged,
                  ),
                  const SizedBox(height: 4),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final twoCols = constraints.maxWidth >= 520;
                      final items = [
                        _SliderRow(
                          label: 'Route overlap',
                          valueLabel: _weightText(weights.overlap, totalWeight),
                          value: weights.overlap,
                          min: 0,
                          max: 60,
                          divisions: 12,
                          color: colorScheme.primary,
                          onChanged: (v) =>
                              onWeightsChanged(weights.copyWith(overlap: v)),
                        ),
                        _SliderRow(
                          label: 'Time fit',
                          valueLabel: _weightText(weights.timeFit, totalWeight),
                          value: weights.timeFit,
                          min: 0,
                          max: 60,
                          divisions: 12,
                          color: colorScheme.primary,
                          onChanged: (v) =>
                              onWeightsChanged(weights.copyWith(timeFit: v)),
                        ),
                        _SliderRow(
                          label: 'Reliability',
                          valueLabel:
                              _weightText(weights.reliability, totalWeight),
                          value: weights.reliability,
                          min: 0,
                          max: 60,
                          divisions: 12,
                          color: colorScheme.primary,
                          onChanged: (v) => onWeightsChanged(
                            weights.copyWith(reliability: v),
                          ),
                        ),
                        _SliderRow(
                          label: 'Low detour',
                          valueLabel:
                              _weightText(weights.lowDetour, totalWeight),
                          value: weights.lowDetour,
                          min: 0,
                          max: 60,
                          divisions: 12,
                          color: colorScheme.primary,
                          onChanged: (v) =>
                              onWeightsChanged(weights.copyWith(lowDetour: v)),
                        ),
                        _SliderRow(
                          label: 'Ride type fit',
                          valueLabel:
                              _weightText(weights.rideType, totalWeight),
                          value: weights.rideType,
                          min: 0,
                          max: 60,
                          divisions: 12,
                          color: colorScheme.primary,
                          onChanged: (v) =>
                              onWeightsChanged(weights.copyWith(rideType: v)),
                        ),
                        _SliderRow(
                          label: 'Waiting time',
                          valueLabel:
                              _weightText(weights.waitingTime, totalWeight),
                          value: weights.waitingTime,
                          min: 0,
                          max: 60,
                          divisions: 12,
                          color: colorScheme.secondary,
                          onChanged: (v) => onWeightsChanged(
                            weights.copyWith(waitingTime: v),
                          ),
                        ),
                      ];

                      if (!twoCols) {
                        return Column(children: items);
                      }

                      return Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: items
                            .map((item) => SizedBox(
                                  width: (constraints.maxWidth - 16) / 2,
                                  child: item,
                                ))
                            .toList(),
                      );
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _weightText(double value, double total) {
    if (total <= 0) return '0 (0%)';
    final pct = ((value / total) * 100).round();
    return '${value.round()} ($pct%)';
  }
}

class _SliderRow extends StatelessWidget {
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final Color color;
  final ValueChanged<double> onChanged;

  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            Text(
              valueLabel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: color,
            thumbColor: color,
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
