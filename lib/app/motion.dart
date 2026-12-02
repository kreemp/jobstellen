/// Motion helpers. The app root folds the "Меньше анимаций" setting into
/// `MediaQuery.disableAnimations` (see `JobstellenApp`), so these helpers
/// respect both the system setting and the app setting. Most built-in
/// Material widgets do not read that flag: every animation we write must take
/// its duration from [motion] or [fade].
library;

import 'package:flutter/widgets.dart';

/// Longest fade allowed while motion is reduced.
const reducedFadeLimit = Duration(milliseconds: 150);

/// False when the system asks for reduced motion or the user turned on
/// "Меньше анимаций".
bool motionEnabled(BuildContext ctx) => !MediaQuery.disableAnimationsOf(ctx);

/// [d] when motion is enabled, otherwise [Duration.zero]. For movement:
/// slides, scales, staggered entrances, hero-like transitions.
Duration motion(BuildContext ctx, Duration d) =>
    motionEnabled(ctx) ? d : Duration.zero;

/// Duration for opacity-only transitions: [d] when motion is enabled,
/// otherwise at most 150 ms (short fades are all that remain).
Duration fade(BuildContext ctx, Duration d) =>
    motionEnabled(ctx) || d <= reducedFadeLimit ? d : reducedFadeLimit;
