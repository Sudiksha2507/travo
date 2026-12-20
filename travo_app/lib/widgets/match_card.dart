import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/ride_models.dart';
import '../theme/travo_theme.dart';
import '../utils/formatters.dart';

class MatchCard extends StatefulWidget {
  final MatchResult match;
  final int rankIndex;
  final bool isSelected;
  final VoidCallback onTap;
  final String? rankLabelOverride;
  final VoidCallback? onShareTrip;
  final VoidCallback? onBookTrip;
  final bool compact;

  const MatchCard({
    super.key,
    required this.match,
    required this.rankIndex,
    required this.isSelected,
    required this.onTap,
    this.rankLabelOverride,
    this.onShareTrip,
    this.onBookTrip,
    this.compact = false,
  });

  @override
  State<MatchCard> createState() => _MatchCardState();
}

class _MatchCardState extends State<MatchCard> {
  bool _expanded = false;

  String _friendlySummary(MatchResult m) {
    final driver = m.driver;
    final eta = formatTimeMinutes(m.etaMinutes);
    final overlapPct = (m.overlapRatio * 100).round();
    return '${driver.name} arrives at $eta, ${m.timeGapMinutes} min from your time, '
        'covers $overlapPct% of your trip. ${driver.reliability}% reliable.';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final m = widget.match;
    final driver = m.driver;
    final isBest = widget.rankIndex == 0 && !widget.compact;
    final scorePct = m.score.round().clamp(0, 100);

    final (defaultRankLabel, rankBg, rankFg) = switch (widget.rankIndex) {
      0 => ('Best match', colorScheme.primary, Colors.white),
      1 => ('Backup', colorScheme.secondaryContainer, colorScheme.onSecondaryContainer),
      _ => ('Backup 2', colorScheme.surfaceContainerHigh, colorScheme.onSurface),
    };
    final rankLabel = widget.rankLabelOverride ?? defaultRankLabel;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: isBest ? 3 : (widget.isSelected ? 2 : 1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: widget.isSelected || isBest
              ? colorScheme.primary.withValues(alpha: widget.isSelected ? 0.9 : 0.45)
              : colorScheme.outlineVariant,
          width: widget.isSelected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: EdgeInsets.all(isBest ? 20 : 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: isBest ? 24 : 20,
                    backgroundColor: colorScheme.primaryContainer,
                    foregroundColor: colorScheme.primary,
                    child: Icon(
                      driver.type == 'car'
                          ? Icons.directions_car_rounded
                          : Icons.two_wheeler_rounded,
                      size: isBest ? 24 : 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              driver.name,
                              style: isBest
                                  ? Theme.of(context).textTheme.titleLarge
                                  : Theme.of(context).textTheme.titleSmall,
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: rankBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                rankLabel,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: rankFg,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${driver.type.toUpperCase()} • ${driver.seats} seat(s) • '
                          '${driver.trips} trips',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _ScoreRing(
                    percent: scorePct,
                    size: isBest ? 66 : 50,
                    color: isBest ? colorScheme.primary : colorScheme.secondary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _friendlySummary(m),
                style: isBest
                    ? Theme.of(context).textTheme.bodyLarge
                    : Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (driver.verified)
                    const _BadgeChip(
                      icon: Icons.verified_rounded,
                      label: 'Verified',
                      color: TravoColors.success,
                    ),
                  if (driver.isWoman)
                    const _BadgeChip(
                      icon: Icons.woman_rounded,
                      label: 'Woman driver',
                      color: TravoColors.accentCoral,
                    ),
                  _BadgeChip(
                    icon: Icons.directions_walk_rounded,
                    label:
                        'Meet at ${m.nearestPickupWaypoint} (${m.nearestPickupWalkKm.toStringAsFixed(1)} km)',
                    color: colorScheme.primary,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Primary actions + "Why this match?" expander
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (widget.onBookTrip != null && isBest)
                    FilledButton.icon(
                      onPressed: widget.onBookTrip,
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Confirm ride'),
                    )
                  else if (widget.onBookTrip != null)
                    FilledButton.tonalIcon(
                      onPressed: widget.onBookTrip,
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Confirm ride'),
                    ),
                  if (widget.onShareTrip != null)
                    OutlinedButton.icon(
                      onPressed: widget.onShareTrip,
                      icon: const Icon(Icons.share_location_rounded, size: 18),
                      label: const Text('Share trip'),
                    ),
                  TextButton.icon(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    icon: Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                    ),
                    label: const Text('Why this match?'),
                  ),
                ],
              ),

              if (_expanded) ...[
                const SizedBox(height: 12),
                const Divider(height: 12),
                _FactorBarsGrid(factors: m.factors),
                const SizedBox(height: 10),
                _WaitingBreakdownBox(breakdown: m.waitingBreakdown),
                const SizedBox(height: 8),
                Text(
                  'Route: ${driver.route.map((w) => w.name).join(' → ')}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  final int percent;
  final double size;
  final Color color;

  const _ScoreRing({
    required this.percent,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(
          progress: (percent / 100.0).clamp(0.0, 1.0),
          color: color,
          trackColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
        child: Center(
          child: Text(
            '$percent%',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                  fontSize: size >= 60 ? 16 : 13,
                ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;

  const _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.11;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - stroke) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

class _BadgeChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _BadgeChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
          ),
        ],
      ),
    );
  }
}

class _FactorBarsGrid extends StatelessWidget {
  final FactorScores factors;

  const _FactorBarsGrid({required this.factors});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final items = [
      ('Route overlap', factors.overlap, colorScheme.primary),
      ('Time fit', factors.timeFit, colorScheme.secondary),
      ('Happy-to-wait fit', factors.waitingTime, colorScheme.primary),
      ('Reliability', factors.reliability, colorScheme.primary),
      ('Low detour', factors.lowDetour, colorScheme.tertiary),
      ('Vehicle match', factors.rideType, colorScheme.secondary),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCols = constraints.maxWidth >= 460;
        final barWidgets = items
            .map(
              (item) => _FactorBar(
                label: item.$1,
                ratio: item.$2,
                color: item.$3,
              ),
            )
            .toList();

        if (!twoCols) {
          return Column(
            children: barWidgets
                .map(
                  (w) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: w,
                  ),
                )
                .toList(),
          );
        }

        return Wrap(
          spacing: 16,
          runSpacing: 8,
          children: barWidgets
              .map(
                (w) => SizedBox(
                  width: (constraints.maxWidth - 16) / 2,
                  child: w,
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _FactorBar extends StatelessWidget {
  final String label;
  final double ratio;
  final Color color;

  const _FactorBar({
    required this.label,
    required this.ratio,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = ratio.clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
            ),
            Text(
              '${(clamped * 100).round()}%',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: 6,
            color: color,
            backgroundColor:
                Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

class _WaitingBreakdownBox extends StatelessWidget {
  final WaitingBreakdown breakdown;

  const _WaitingBreakdownBox({required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final withinLimit =
        breakdown.groupMaxWaitMinutes <= breakdown.maxWaitLimitMinutes;
    final badgeColor = withinLimit ? colorScheme.primary : colorScheme.error;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.hourglass_bottom_rounded, size: 16, color: badgeColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Waiting Time Breakdown',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: badgeColor,
                      ),
                ),
              ),
              Text(
                'Max ${breakdown.groupMaxWaitMinutes}/${breakdown.maxWaitLimitMinutes} min',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final p in breakdown.passengers)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${p.passengerName} (${p.pickupName}): '
                      'req ${formatTimeMinutes(p.requestedDepartureMinutes)} → '
                      'pickup ${formatTimeMinutes(p.estimatedPickupMinutes)}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            fontWeight: p.isCurrentUser
                                ? FontWeight.w700
                                : FontWeight.normal,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${p.waitingMinutes} min wait',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: badgeColor,
                        ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
