/// Loading placeholders shaped like company cards, with a shimmer sweep.
/// With reduced motion they stay still.
library;

import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// One sweep of the shimmer highlight across a card.
const _shimmerPeriod = Duration(milliseconds: 1500);

/// A column of [count] skeleton cards sharing one shimmer controller; each
/// card's sweep starts a little later, so the highlight rolls down the list.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.count = 6, this.spacing = 12});

  final int count;
  final double spacing;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: _shimmerPeriod,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionEnabled(context)) {
      if (!_shimmer.isAnimating) _shimmer.repeat();
    } else {
      _shimmer.stop();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moving = motionEnabled(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < widget.count; i++)
          Padding(
            padding: EdgeInsets.only(bottom: widget.spacing),
            child: SkeletonCard(
              shimmer: moving ? _shimmer : null,
              index: i,
              // Later rows fade towards the bottom: the list "trails off".
              opacity: (1 - i * 0.12).clamp(0.35, 1.0),
            ),
          ),
      ],
    );
  }
}

/// A card-shaped placeholder. [shimmer] (0→1, repeating) drives the
/// highlight; null draws static bones.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({
    super.key,
    this.shimmer,
    this.index = 0,
    this.opacity = 1,
    this.compact = false,
  });

  final Animation<double>? shimmer;
  final int index;
  final double opacity;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Vary the bone widths a little so the rows do not look stamped.
    final wobble = (index * 37 % 5) / 10;
    final bones = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Bone.circle(size: compact ? 40 : 48),
        const SizedBox(width: AppTokens.spaceMd + 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: 0.62 + wobble * 0.5,
                      child: const Bone(height: 18),
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceLg),
                  const Bone(width: 56, height: 22, radius: 11),
                ],
              ),
              const SizedBox(height: AppTokens.spaceSm + 2),
              const Bone(width: 112, height: 14),
              const SizedBox(height: AppTokens.spaceSm + 2),
              FractionallySizedBox(
                widthFactor: 0.5 + wobble * 0.4,
                child: const Bone(height: 12),
              ),
              if (!compact) ...[
                const SizedBox(height: AppTokens.spaceMd + 2),
                const Row(
                  children: [
                    Bone(width: 92, height: 24, radius: AppTokens.radiusXs),
                    SizedBox(width: AppTokens.spaceXs + 2),
                    Bone(width: 72, height: 24, radius: AppTokens.radiusXs),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
    final anim = shimmer;
    return Opacity(
      opacity: opacity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: AppTokens.brLg,
          border: dark ? Border.all(color: p.hairline) : null,
          boxShadow: p.cardShadow,
        ),
        child: Padding(
          padding: EdgeInsets.all(
            compact ? AppTokens.spaceMd : AppTokens.spaceLg,
          ),
          child: anim == null
              ? bones
              : RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: anim,
                    child: bones,
                    builder: (context, child) => ShaderMask(
                      blendMode: BlendMode.srcATop,
                      shaderCallback: (rect) => _shimmerGradient(
                        p,
                        anim.value - index * 0.08,
                      ).createShader(rect),
                      child: child,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// A diagonal highlight band; [t] 0→1 moves it from left of the card to
/// beyond its right edge.
LinearGradient _shimmerGradient(AppPalette p, double t) {
  final x = (t % 1.0) * 3 - 1.5; // −1.5 … 1.5 in alignment units
  return LinearGradient(
    begin: Alignment(x - 1, -0.4),
    end: Alignment(x + 1, 0.4),
    colors: [p.shimmerBase, p.shimmerHighlight, p.shimmerBase],
    stops: const [0.3, 0.5, 0.7],
  );
}

/// A rounded placeholder block in the shimmer base colour.
class Bone extends StatelessWidget {
  const Bone({super.key, this.width, required this.height, this.radius = 6})
    : circle = false;

  const Bone.circle({super.key, required double size})
    : width = size,
      height = size,
      radius = 0,
      circle = true;

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final color = context.palette.shimmerBase;
    return Container(
      width: width ?? double.infinity,
      height: height,
      decoration: circle
          ? BoxDecoration(color: color, shape: BoxShape.circle)
          : BoxDecoration(
              color: color,
              borderRadius: BorderRadius.all(Radius.circular(radius)),
            ),
    );
  }
}
