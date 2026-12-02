/// Five amber stars with half steps; the fill sweeps in from the left.
library;

import 'package:intl/intl.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// Time the fill takes to reach its value.
const starFillDuration = AppTokens.durSlow;

/// A 0–5 star rating ([stars] in steps of 0.5, other values are drawn
/// proportionally). With [animate] and motion enabled the stars fill from
/// empty over 400 ms, after [delay]; later value changes animate from the
/// current fill. Otherwise the final value is drawn at once.
class StarRating extends StatefulWidget {
  const StarRating({
    super.key,
    required this.stars,
    this.size = 18,
    this.animate = true,
    this.delay = Duration.zero,
  });

  final double stars;
  final double size;
  final bool animate;
  final Duration delay;

  @override
  State<StarRating> createState() => _StarRatingState();
}

class _StarRatingState extends State<StarRating>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  CurvedAnimation? _curve;
  Animation<double>? _fill;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.animate && motionEnabled(context)) {
      _run(from: 0, delay: widget.delay);
    }
  }

  @override
  void didUpdateWidget(StarRating old) {
    super.didUpdateWidget(old);
    if (old.stars == widget.stars) return;
    if (widget.animate && motionEnabled(context)) {
      _run(from: _fill?.value ?? old.stars, delay: Duration.zero);
    } else {
      _stop();
    }
  }

  void _run({required double from, required Duration delay}) {
    final total = delay + starFillDuration;
    _curve?.dispose();
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: AppTokens.curveStandard,
      ),
    );
    _fill = Tween(begin: from, end: widget.stars).animate(_curve!);
    _controller
      ..duration = total
      ..forward(from: 0);
  }

  void _stop() {
    _controller.stop();
    _curve?.dispose();
    _curve = null;
    _fill = null;
  }

  @override
  void dispose() {
    _curve?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final value = NumberFormat('0.#', l.localeName).format(widget.stars);
    final fill = _fill;
    return Semantics(
      label: l.ratingValue(value),
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: fill == null
              ? StarRow(value: widget.stars, size: widget.size)
              : AnimatedBuilder(
                  animation: fill,
                  builder: (context, _) =>
                      StarRow(value: fill.value, size: widget.size),
                ),
        ),
      ),
    );
  }
}

/// The five stars filled up to [value] (0–5), no animation.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.value, required this.size});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          _Star(
            fill: (value - i).clamp(0.0, 1.0),
            size: size,
            color: p.star,
            track: p.starTrack,
          ),
      ],
    );
  }
}

class _Star extends StatelessWidget {
  const _Star({
    required this.fill,
    required this.size,
    required this.color,
    required this.track,
  });

  final double fill;
  final double size;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) {
    final icon = Icons.star_rounded;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Icon(icon, size: size, color: track),
          if (fill > 0)
            ClipRect(
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: fill,
                child: Icon(icon, size: size, color: color),
              ),
            ),
        ],
      ),
    );
  }
}
