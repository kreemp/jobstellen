/// "Почему такая оценка": a collapsible card with one bar per scoring
/// component that applies to the company.
library;

import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// Maximum points of each component (v1.2: pay is no longer rated).
const scoreComponentMax = {
  ScoreComponent.hiring: 30,
  ScoreComponent.perspective: 20,
  ScoreComponent.transparency: 25,
  ScoreComponent.freshness: 15,
  ScoreComponent.known: 10,
};

/// "Оценка по открытым данным" plus "· предварительная" before refinement.
String ratingCaptionFor(BuildContext context, ScoreResult score) {
  final l = context.l10n;
  return score.refined
      ? l.ratingCaption
      : '${l.ratingCaption} · ${l.ratingPreliminary}';
}

class ScoreBreakdown extends StatefulWidget {
  const ScoreBreakdown({super.key, required this.score});

  final ScoreResult score;

  @override
  State<ScoreBreakdown> createState() => _ScoreBreakdownState();
}

class _ScoreBreakdownState extends State<ScoreBreakdown> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final p = context.palette;
    final score = widget.score;
    final components = [
      for (final k in ScoreComponent.values)
        // Scores saved by v1.0/1.1 may still list pay: not shown any more.
        if (score.applicable.contains(k) && scoreComponentMax.containsKey(k)) k,
    ];
    // The note names transparency and recognition, so it only fits that
    // exact set (companies without vacancies).
    final fewerData =
        score.applicable.length == 2 &&
        score.applicable.contains(ScoreComponent.transparency) &&
        score.applicable.contains(ScoreComponent.known);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: AppTokens.brLg,
        boxShadow: p.cardShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                key: const Key('company.breakdown.toggle'),
                borderRadius: AppTokens.brLg,
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.spaceLg),
                  child: Row(
                    children: [
                      _ScoreDial(total: score.total),
                      const SizedBox(width: AppTokens.spaceMd + 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.ratingWhy, style: t.titleSmall),
                            const SizedBox(height: AppTokens.space2xs),
                            Text(
                              ratingCaptionFor(context, score),
                              style: t.bodySmall!.copyWith(
                                color: c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: motion(context, AppTokens.durMedium),
                        curve: AppTokens.curveStandard,
                        child: Icon(
                          Icons.expand_more_rounded,
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: motion(context, AppTokens.durMedium),
              curve: AppTokens.curveStandard,
              alignment: Alignment.topCenter,
              child: !_open
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppTokens.spaceLg,
                        0,
                        AppTokens.spaceLg,
                        AppTokens.spaceLg,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Divider(height: 1, color: p.hairline),
                          const SizedBox(height: AppTokens.spaceMd),
                          for (final (i, k) in components.indexed)
                            _ComponentBar(
                              key: Key('company.breakdown.${k.name}'),
                              label: scoreComponentLabel(l, k),
                              value: score.parts[k] ?? 0,
                              max: scoreComponentMax[k]!,
                              delay: AppTokens.durStagger * i,
                            ),
                          if (fewerData) ...[
                            const SizedBox(height: AppTokens.spaceXs),
                            _Note(text: l.ratingFewerData),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The total (0–100) in a small ring coloured by how good it is.
class _ScoreDial extends StatelessWidget {
  const _ScoreDial({required this.total});

  final int total;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = _ratioColor(p, total / 100);
    return SizedBox.square(
      dimension: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CircularProgressIndicator(
              value: (total / 100).clamp(0.0, 1.0),
              strokeWidth: 4,
              color: color,
              backgroundColor: p.starTrack,
              strokeCap: StrokeCap.round,
            ),
          ),
          Text(
            '$total',
            style: context.textStyles.labelLarge!.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

Color _ratioColor(AppPalette p, double ratio) => ratio >= 0.67
    ? p.ratingHigh
    : ratio >= 0.34
    ? p.ratingMid
    : p.ratingLow;

class _ComponentBar extends StatelessWidget {
  const _ComponentBar({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    required this.delay,
  });

  final String label;
  final int value;
  final int max;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final p = context.palette;
    final ratio = max == 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    final points = l.ratingPoints(value, max);
    final duration = motion(context, AppTokens.durSlow + delay);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
      child: Semantics(
        label: '$label: $points',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: t.bodyMedium)),
                Text(
                  points,
                  style: t.labelMedium!.copyWith(
                    color: context.colors.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.spaceXs + 2),
            ClipRRect(
              borderRadius: const BorderRadius.all(
                Radius.circular(AppTokens.radiusPill),
              ),
              child: SizedBox(
                height: 8,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: p.starTrack),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: ratio),
                      duration: duration,
                      curve: Interval(
                        duration == Duration.zero
                            ? 0
                            : delay.inMicroseconds / duration.inMicroseconds,
                        1,
                        curve: AppTokens.curveStandard,
                      ),
                      builder: (context, v, _) => FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: v,
                        child: ColoredBox(color: _ratioColor(p, ratio)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, size: 16, color: c.onSurfaceVariant),
        const SizedBox(width: AppTokens.spaceSm),
        Expanded(
          child: Text(
            text,
            style: context.textStyles.bodySmall!.copyWith(
              color: c.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
