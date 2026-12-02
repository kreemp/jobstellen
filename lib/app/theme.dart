/// Jobstellen visual language: deep "Behördenblau" for structure and trust,
/// warm amber for the things that matter (stars, the main call to action).
/// Material 3 underneath, but every surface, shape and type style is set
/// here; screens use [AppTokens], [AppPalette] and the text theme instead of
/// literal values.
library;

import 'package:material_ui/material_ui.dart';

/// Spacing, radii, durations and shadows shared by all screens.
abstract final class AppTokens {
  // Spacing scale (4 pt grid).
  static const double space2xs = 2;
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;
  static const double space2xl = 32;
  static const double space3xl = 48;

  /// Horizontal page padding: phone / wide layout.
  static const double gutter = 20;
  static const double gutterWide = 32;

  /// Readable content width on wide windows.
  static const double maxContentWidth = 760;

  /// Width from which the shell switches to a NavigationRail.
  static const double railBreakpoint = 900;

  // Radii: hierarchy, not one radius for everything.
  static const double radiusXs = 8; // badges, tiny tags
  static const double radiusSm = 12; // chips, menus, snackbars
  static const double radiusMd = 16; // inputs, list tiles
  static const double radiusLg = 20; // cards (the app's signature radius)
  static const double radiusXl = 28; // sheets, dialogs
  static const double radiusPill = 999; // buttons, segmented controls

  static const BorderRadius brSm = BorderRadius.all(Radius.circular(radiusSm));
  static const BorderRadius brMd = BorderRadius.all(Radius.circular(radiusMd));
  static const BorderRadius brLg = BorderRadius.all(Radius.circular(radiusLg));
  static const BorderRadius brXl = BorderRadius.all(Radius.circular(radiusXl));

  // Durations. Pass them through `motion()` / `fade()` from motion.dart.
  static const Duration durInstant = Duration(milliseconds: 90);
  static const Duration durFast = Duration(milliseconds: 150);
  static const Duration durMedium = Duration(milliseconds: 250);
  static const Duration durSlow = Duration(milliseconds: 400);
  static const Duration durStagger = Duration(milliseconds: 40);

  // Curves.
  static const Curve curveStandard = Cubic(0.2, 0, 0, 1);
  static const Curve curveEnter = Cubic(0.05, 0.7, 0.1, 1);
  static const Curve curveExit = Cubic(0.3, 0, 0.8, 0.15);

  /// Slight overshoot for "springy" presses and pops.
  static const Curve curveSpring = Cubic(0.34, 1.45, 0.64, 1);
}

/// Semantic colours that the Material [ColorScheme] has no slot for.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.amber,
    required this.onAmber,
    required this.star,
    required this.starTrack,
    required this.positive,
    required this.positiveContainer,
    required this.negative,
    required this.negativeContainer,
    required this.initiative,
    required this.initiativeContainer,
    required this.ratingHigh,
    required this.ratingMid,
    required this.ratingLow,
    required this.shimmerBase,
    required this.shimmerHighlight,
    required this.hairline,
    required this.cardShadow,
    required this.raisedShadow,
  });

  /// Brand accent, used as a fill (CTA, stars), never as text on light.
  final Color amber;
  final Color onAmber;
  final Color star;
  final Color starTrack;

  /// Pros chips: text/icon colour and background.
  final Color positive;
  final Color positiveContainer;

  /// Cons chips: text/icon colour and background.
  final Color negative;
  final Color negativeContainer;

  /// Companies without vacancies (badge text, grey map marker).
  final Color initiative;
  final Color initiativeContainer;

  /// Map markers: ≥ 4 stars, ≥ 2.5 stars, below.
  final Color ratingHigh;
  final Color ratingMid;
  final Color ratingLow;

  final Color shimmerBase;
  final Color shimmerHighlight;

  /// 1 px separators and card outlines.
  final Color hairline;

  /// Resting cards.
  final List<BoxShadow> cardShadow;

  /// Pressed/hovered or floating elements (mini card on the map, sheets).
  final List<BoxShadow> raisedShadow;

  static const light = AppPalette(
    amber: _Brand.amber,
    onAmber: _Brand.ink,
    star: _Brand.amber,
    starTrack: Color(0xFFDCE2EC),
    positive: Color(0xFF166534),
    positiveContainer: Color(0xFFDDF6E6),
    negative: Color(0xFF9F1239),
    negativeContainer: Color(0xFFFDE5EA),
    initiative: Color(0xFF475569),
    initiativeContainer: Color(0xFFE6EAF1),
    ratingHigh: Color(0xFF15803D),
    ratingMid: _Brand.amber,
    ratingLow: Color(0xFFDC2626),
    shimmerBase: Color(0xFFE7EBF2),
    shimmerHighlight: Color(0xFFF6F8FB),
    hairline: Color(0xFFE1E6EF),
    cardShadow: [
      BoxShadow(color: Color(0x0F0F172A), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(
        color: Color(0x141E3A8A),
        blurRadius: 24,
        spreadRadius: -6,
        offset: Offset(0, 10),
      ),
    ],
    raisedShadow: [
      BoxShadow(color: Color(0x140F172A), blurRadius: 4, offset: Offset(0, 2)),
      BoxShadow(
        color: Color(0x261E3A8A),
        blurRadius: 40,
        spreadRadius: -8,
        offset: Offset(0, 18),
      ),
    ],
  );

  static const dark = AppPalette(
    amber: _Brand.amber,
    onAmber: _Brand.ink,
    star: Color(0xFFFBBF24),
    starTrack: Color(0xFF334155),
    positive: Color(0xFF86EFAC),
    positiveContainer: Color(0xFF123222),
    negative: Color(0xFFFDA4AF),
    negativeContainer: Color(0xFF3A1422),
    initiative: Color(0xFFAAB6C8),
    initiativeContainer: Color(0xFF243049),
    ratingHigh: Color(0xFF4ADE80),
    ratingMid: Color(0xFFFBBF24),
    ratingLow: Color(0xFFF87171),
    shimmerBase: Color(0xFF1B2741),
    shimmerHighlight: Color(0xFF26344F),
    hairline: Color(0xFF223050),
    // On a dark surface shadows barely read; a deep, tight shadow keeps the
    // edge crisp while the hairline does the separating.
    cardShadow: [
      BoxShadow(color: Color(0x66020617), blurRadius: 12, offset: Offset(0, 4)),
    ],
    raisedShadow: [
      BoxShadow(
        color: Color(0x99020617),
        blurRadius: 32,
        spreadRadius: -4,
        offset: Offset(0, 16),
      ),
    ],
  );

  @override
  AppPalette copyWith({
    Color? amber,
    Color? onAmber,
    Color? star,
    Color? starTrack,
    Color? positive,
    Color? positiveContainer,
    Color? negative,
    Color? negativeContainer,
    Color? initiative,
    Color? initiativeContainer,
    Color? ratingHigh,
    Color? ratingMid,
    Color? ratingLow,
    Color? shimmerBase,
    Color? shimmerHighlight,
    Color? hairline,
    List<BoxShadow>? cardShadow,
    List<BoxShadow>? raisedShadow,
  }) => AppPalette(
    amber: amber ?? this.amber,
    onAmber: onAmber ?? this.onAmber,
    star: star ?? this.star,
    starTrack: starTrack ?? this.starTrack,
    positive: positive ?? this.positive,
    positiveContainer: positiveContainer ?? this.positiveContainer,
    negative: negative ?? this.negative,
    negativeContainer: negativeContainer ?? this.negativeContainer,
    initiative: initiative ?? this.initiative,
    initiativeContainer: initiativeContainer ?? this.initiativeContainer,
    ratingHigh: ratingHigh ?? this.ratingHigh,
    ratingMid: ratingMid ?? this.ratingMid,
    ratingLow: ratingLow ?? this.ratingLow,
    shimmerBase: shimmerBase ?? this.shimmerBase,
    shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
    hairline: hairline ?? this.hairline,
    cardShadow: cardShadow ?? this.cardShadow,
    raisedShadow: raisedShadow ?? this.raisedShadow,
  );

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      amber: c(amber, other.amber),
      onAmber: c(onAmber, other.onAmber),
      star: c(star, other.star),
      starTrack: c(starTrack, other.starTrack),
      positive: c(positive, other.positive),
      positiveContainer: c(positiveContainer, other.positiveContainer),
      negative: c(negative, other.negative),
      negativeContainer: c(negativeContainer, other.negativeContainer),
      initiative: c(initiative, other.initiative),
      initiativeContainer: c(initiativeContainer, other.initiativeContainer),
      ratingHigh: c(ratingHigh, other.ratingHigh),
      ratingMid: c(ratingMid, other.ratingMid),
      ratingLow: c(ratingLow, other.ratingLow),
      shimmerBase: c(shimmerBase, other.shimmerBase),
      shimmerHighlight: c(shimmerHighlight, other.shimmerHighlight),
      hairline: c(hairline, other.hairline),
      cardShadow: BoxShadow.lerpList(cardShadow, other.cardShadow, t)!,
      raisedShadow: BoxShadow.lerpList(raisedShadow, other.raisedShadow, t)!,
    );
  }
}

abstract final class _Brand {
  static const blue = Color(0xFF1E3A8A);
  static const amber = Color(0xFFF59E0B);
  static const ink = Color(0xFF0F172A);
}

const _fontFamily = 'Manrope';

/// Type scale (Manrope). Headings are heavy and tightly tracked; body text
/// stays at regular weight with generous leading.
TextTheme _textTheme(Color ink, Color muted) {
  TextStyle t(
    double size,
    double lineHeight,
    FontWeight weight, {
    double tracking = 0,
    Color? color,
  }) => TextStyle(
    fontFamily: _fontFamily,
    fontSize: size,
    height: lineHeight / size,
    fontWeight: weight,
    letterSpacing: tracking,
    color: color ?? ink,
    leadingDistribution: TextLeadingDistribution.even,
  );

  return TextTheme(
    displayLarge: t(48, 54, FontWeight.w800, tracking: -1.6),
    displayMedium: t(40, 46, FontWeight.w800, tracking: -1.2),
    displaySmall: t(34, 40, FontWeight.w800, tracking: -0.9),
    headlineLarge: t(30, 36, FontWeight.w800, tracking: -0.7),
    headlineMedium: t(26, 32, FontWeight.w800, tracking: -0.5),
    headlineSmall: t(22, 28, FontWeight.w700, tracking: -0.3),
    titleLarge: t(20, 26, FontWeight.w700, tracking: -0.2),
    titleMedium: t(16, 22, FontWeight.w700, tracking: -0.1),
    titleSmall: t(14, 20, FontWeight.w600),
    bodyLarge: t(16, 24, FontWeight.w400),
    bodyMedium: t(15, 22, FontWeight.w400),
    bodySmall: t(13, 18, FontWeight.w500, tracking: 0.1, color: muted),
    labelLarge: t(15, 20, FontWeight.w700, tracking: 0.1),
    labelMedium: t(13, 16, FontWeight.w600, tracking: 0.1),
    labelSmall: t(11, 14, FontWeight.w600, tracking: 0.2),
  );
}

abstract final class AppTheme {
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: _Brand.blue,
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFDDE5FF),
    onPrimaryContainer: Color(0xFF0E1F5B),
    primaryFixed: Color(0xFFDDE5FF),
    primaryFixedDim: Color(0xFFB7C7FF),
    onPrimaryFixed: Color(0xFF0E1F5B),
    onPrimaryFixedVariant: _Brand.blue,
    secondary: Color(0xFF9A4A06),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFFEEBC4),
    onSecondaryContainer: Color(0xFF4A2504),
    tertiary: Color(0xFF0F766E),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFCCF3EC),
    onTertiaryContainer: Color(0xFF053B36),
    error: Color(0xFFB42318),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFEE4E2),
    onErrorContainer: Color(0xFF7A1B12),
    surface: Color(0xFFF4F6FA),
    onSurface: _Brand.ink,
    onSurfaceVariant: Color(0xFF475569),
    surfaceDim: Color(0xFFDCE1EA),
    surfaceBright: Color(0xFFFFFFFF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF9FAFC),
    surfaceContainer: Color(0xFFEEF1F6),
    surfaceContainerHigh: Color(0xFFE8ECF3),
    surfaceContainerHighest: Color(0xFFE0E5EE),
    outline: Color(0xFF7A879C),
    outlineVariant: Color(0xFFD5DCE7),
    shadow: Color(0xFF0F172A),
    scrim: Color(0xFF0F172A),
    inverseSurface: Color(0xFF1B2538),
    onInverseSurface: Color(0xFFEFF2F8),
    inversePrimary: Color(0xFFB7C7FF),
    surfaceTint: Color(0x00000000),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFAFC2FF),
    onPrimary: Color(0xFF0B1B4D),
    primaryContainer: _Brand.blue,
    onPrimaryContainer: Color(0xFFDDE5FF),
    primaryFixed: Color(0xFFDDE5FF),
    primaryFixedDim: Color(0xFFB7C7FF),
    onPrimaryFixed: Color(0xFF0E1F5B),
    onPrimaryFixedVariant: _Brand.blue,
    secondary: Color(0xFFFBBF24),
    onSecondary: Color(0xFF2A1700),
    secondaryContainer: Color(0xFF4A3106),
    onSecondaryContainer: Color(0xFFFDE7B0),
    tertiary: Color(0xFF5EEAD4),
    onTertiary: Color(0xFF032F2B),
    tertiaryContainer: Color(0xFF0B4A44),
    onTertiaryContainer: Color(0xFFCCF3EC),
    error: Color(0xFFFF8A80),
    onError: Color(0xFF3A0A06),
    errorContainer: Color(0xFF5C1610),
    onErrorContainer: Color(0xFFFEE4E2),
    surface: _Brand.ink,
    onSurface: Color(0xFFE7ECF5),
    onSurfaceVariant: Color(0xFFA9B6CA),
    surfaceDim: Color(0xFF0B1222),
    surfaceBright: Color(0xFF2A3854),
    surfaceContainerLowest: Color(0xFF0B1222),
    surfaceContainerLow: Color(0xFF131D33),
    surfaceContainer: Color(0xFF17223A),
    surfaceContainerHigh: Color(0xFF1E2A45),
    surfaceContainerHighest: Color(0xFF26344F),
    outline: Color(0xFF6B7B96),
    outlineVariant: Color(0xFF2A3854),
    shadow: Color(0xFF020617),
    scrim: Color(0xFF020617),
    inverseSurface: Color(0xFFE7ECF5),
    onInverseSurface: Color(0xFF16203A),
    inversePrimary: _Brand.blue,
    surfaceTint: Color(0x00000000),
  );

  static ThemeData light() => _build(_lightScheme, AppPalette.light);

  static ThemeData dark() => _build(_darkScheme, AppPalette.dark);

  static ThemeData _build(ColorScheme s, AppPalette p) {
    final isDark = s.brightness == Brightness.dark;
    final text = _textTheme(s.onSurface, s.onSurfaceVariant);
    // Cards sit on the page: white on light, one step up on dark.
    final cardColor = isDark ? s.surfaceContainer : s.surfaceContainerLowest;
    final fieldFill = isDark
        ? s.surfaceContainerHigh
        : s.surfaceContainerLowest;

    return ThemeData(
      useMaterial3: true,
      colorScheme: s,
      brightness: s.brightness,
      fontFamily: _fontFamily,
      textTheme: text,
      primaryTextTheme: _textTheme(s.onPrimary, s.onPrimary),
      scaffoldBackgroundColor: s.surface,
      canvasColor: s.surface,
      cardColor: cardColor,
      dividerColor: p.hairline,
      shadowColor: s.shadow,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      extensions: [p],
      iconTheme: IconThemeData(color: s.onSurfaceVariant, size: 22),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: s.surface,
        foregroundColor: s.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: AppTokens.gutter,
        titleTextStyle: text.headlineSmall,
        toolbarHeight: 64,
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        surfaceTintColor: Colors.transparent,
        shadowColor: isDark ? s.shadow : _Brand.blue.withValues(alpha: 0.22),
        elevation: isDark ? 0 : 2,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppTokens.brLg,
          side: isDark ? BorderSide(color: p.hairline) : BorderSide.none,
        ),
      ),
      // The main call to action is amber with ink text: the one loud colour.
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppTokens.spaceXl),
          ),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStateProperty.resolveWith(
            (st) => st.contains(WidgetState.disabled)
                ? s.onSurface.withValues(alpha: 0.10)
                : p.amber,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (st) => st.contains(WidgetState.disabled)
                ? s.onSurface.withValues(alpha: 0.38)
                : p.onAmber,
          ),
          overlayColor: WidgetStateProperty.resolveWith(
            (st) => st.contains(WidgetState.pressed)
                ? p.onAmber.withValues(alpha: 0.12)
                : st.contains(WidgetState.hovered) ||
                      st.contains(WidgetState.focused)
                ? p.onAmber.withValues(alpha: 0.08)
                : null,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: const StadiumBorder(),
          textStyle: text.labelLarge,
          backgroundColor: s.primary,
          foregroundColor: s.onPrimary,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg),
          shape: const StadiumBorder(),
          textStyle: text.labelLarge,
          foregroundColor: s.primary,
          side: BorderSide(color: s.outlineVariant, width: 1.5),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceMd),
          shape: const RoundedRectangleBorder(borderRadius: AppTokens.brSm),
          textStyle: text.labelLarge,
          foregroundColor: s.primary,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: s.onSurfaceVariant),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: WidgetStatePropertyAll(text.labelMedium),
          side: WidgetStatePropertyAll(
            BorderSide(color: s.outlineVariant, width: 1.5),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (st) => st.contains(WidgetState.selected) ? s.primary : null,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (st) =>
                st.contains(WidgetState.selected) ? s.onPrimary : s.onSurface,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: s.surfaceContainerHigh,
        selectedColor: s.primaryContainer,
        disabledColor: s.surfaceContainer,
        side: BorderSide.none,
        shape: const RoundedRectangleBorder(borderRadius: AppTokens.brSm),
        labelStyle: text.labelMedium,
        secondaryLabelStyle: text.labelMedium,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceSm,
          vertical: AppTokens.spaceXs,
        ),
        showCheckmark: false,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: fieldFill,
        isDense: false,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceLg,
          vertical: 18,
        ),
        hintStyle: text.bodyLarge!.copyWith(color: s.onSurfaceVariant),
        labelStyle: text.bodyLarge!.copyWith(color: s.onSurfaceVariant),
        floatingLabelStyle: text.labelMedium!.copyWith(color: s.primary),
        helperStyle: text.bodySmall,
        prefixIconColor: s.onSurfaceVariant,
        suffixIconColor: s.onSurfaceVariant,
        border: OutlineInputBorder(
          borderRadius: AppTokens.brMd,
          borderSide: BorderSide(color: s.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppTokens.brMd,
          borderSide: BorderSide(color: s.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppTokens.brMd,
          borderSide: BorderSide(color: s.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppTokens.brMd,
          borderSide: BorderSide(color: s.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppTokens.brMd,
          borderSide: BorderSide(color: s.error, width: 2),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 6,
        activeTrackColor: s.primary,
        inactiveTrackColor: s.surfaceContainerHighest,
        thumbColor: p.amber,
        overlayColor: p.amber.withValues(alpha: 0.18),
        valueIndicatorColor: s.inverseSurface,
        valueIndicatorTextStyle: text.labelMedium!.copyWith(
          color: s.onInverseSurface,
        ),
        showValueIndicator: ShowValueIndicator.onDrag,
        tickMarkShape: SliderTickMarkShape.noTickMark,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? s.onPrimary : s.outline,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected)
              ? s.primary
              : s.surfaceContainerHighest,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected)
              ? Colors.transparent
              : s.outline,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(6)),
        ),
        side: BorderSide(color: s.outline, width: 1.5),
      ),
      listTileTheme: ListTileThemeData(
        shape: const RoundedRectangleBorder(borderRadius: AppTokens.brMd),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceLg,
        ),
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodySmall,
        iconColor: s.onSurfaceVariant,
        minVerticalPadding: AppTokens.spaceMd,
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: const RoundedRectangleBorder(borderRadius: AppTokens.brLg),
        collapsedShape: const RoundedRectangleBorder(
          borderRadius: AppTokens.brLg,
        ),
        iconColor: s.primary,
        collapsedIconColor: s.onSurfaceVariant,
        tilePadding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg),
      ),
      dividerTheme: DividerThemeData(color: p.hairline, thickness: 1, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: isDark
            ? s.surfaceContainerLow
            : s.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        indicatorColor: s.primaryContainer,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (st) => text.labelMedium!.copyWith(
            color: st.contains(WidgetState.selected)
                ? s.onSurface
                : s.onSurfaceVariant,
            fontWeight: st.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (st) => IconThemeData(
            size: 24,
            color: st.contains(WidgetState.selected)
                ? s.onPrimaryContainer
                : s.onSurfaceVariant,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: isDark
            ? s.surfaceContainerLow
            : s.surfaceContainerLowest,
        elevation: 0,
        minWidth: 96,
        groupAlignment: -1,
        labelType: NavigationRailLabelType.all,
        useIndicator: true,
        indicatorColor: s.primaryContainer,
        indicatorShape: const StadiumBorder(),
        selectedIconTheme: IconThemeData(color: s.onPrimaryContainer, size: 24),
        unselectedIconTheme: IconThemeData(color: s.onSurfaceVariant, size: 24),
        selectedLabelTextStyle: text.labelMedium!.copyWith(
          color: s.onSurface,
          fontWeight: FontWeight.w800,
        ),
        unselectedLabelTextStyle: text.labelMedium!.copyWith(
          color: s.onSurfaceVariant,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: s.inverseSurface,
        contentTextStyle: text.bodyMedium!.copyWith(color: s.onInverseSurface),
        actionTextColor: isDark ? _Brand.blue : p.amber,
        shape: const RoundedRectangleBorder(borderRadius: AppTokens.brSm),
        elevation: 0,
        insetPadding: const EdgeInsets.all(AppTokens.spaceLg),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark
            ? s.surfaceContainerHigh
            : s.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppTokens.brXl),
        titleTextStyle: text.headlineSmall,
        contentTextStyle: text.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark
            ? s.surfaceContainerHigh
            : s.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: s.outlineVariant,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppTokens.radiusXl),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? s.surfaceContainerHigh : s.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: s.shadow.withValues(alpha: 0.25),
        shape: const RoundedRectangleBorder(borderRadius: AppTokens.brMd),
        textStyle: text.bodyMedium,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: s.inverseSurface,
          borderRadius: const BorderRadius.all(
            Radius.circular(AppTokens.radiusXs),
          ),
        ),
        textStyle: text.labelMedium!.copyWith(color: s.onInverseSurface),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: s.primary,
        linearTrackColor: s.surfaceContainerHighest,
        circularTrackColor: Colors.transparent,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: s.primary,
        selectionColor: s.primary.withValues(alpha: 0.24),
        selectionHandleColor: s.primary,
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(AppTokens.radiusPill),
        thickness: const WidgetStatePropertyAll(6),
        thumbColor: WidgetStatePropertyAll(
          s.onSurfaceVariant.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

extension AppThemeContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get textStyles => Theme.of(this).textTheme;
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}
