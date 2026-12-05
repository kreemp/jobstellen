/// The company card of the results list (and, compact, of the map), with
/// its avatar and insight chips.
library;

import 'package:intl/intl.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/results/star_rating.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// Hero tag of the company avatar; the company page uses the same tag.
String companyAvatarHeroTag(String id) => 'company-$id';

/// Hero tag of the company name; the company page uses the same tag.
String companyNameHeroTag(String id) => 'company-name-$id';

/// At most this many insight chips on a card.
const maxCardInsights = 3;

/// "2,1 км" (one decimal below 10 km, whole kilometres above).
String formatDistance(AppLocalizations l, double km) =>
    l.distanceKm(NumberFormat(km < 10 ? '0.0' : '0', l.localeName).format(km));

/// "3 Ausbildung · 2 Praktikum"; empty when the company has no vacancies.
String vacancyCountsLabel(AppLocalizations l, Company c) {
  var ausbildung = 0, praktikum = 0, dual = 0;
  for (final v in c.vacancies) {
    switch (v.type) {
      case VacancyType.ausbildung:
        ausbildung++;
      case VacancyType.praktikum:
        praktikum++;
      case VacancyType.dualesStudium:
        dual++;
    }
  }
  return [
    if (ausbildung > 0) l.vacancyCountAusbildung(ausbildung),
    if (dual > 0) l.vacancyCountDual(dual),
    if (praktikum > 0) l.vacancyCountPraktikum(praktikum),
  ].join(' · ');
}

/// Up to [max] insights, positives first (stable within each group).
List<Insight> cardInsights(List<Insight> all, {int max = maxCardInsights}) => [
  ...all.where((i) => i.positive),
  ...all.where((i) => !i.positive),
].take(max).toList();

class CompanyCard extends StatefulWidget {
  const CompanyCard(
    this.company, {
    super.key,
    this.compact = false,
    this.onTap,
    this.onLongPress,
    this.animateStars = false,
    this.starDelay = Duration.zero,
    this.hero = true,
    this.newCount = 0,
  });

  final Company company;

  /// Vacancies not seen in the earlier runs of the saved search: an
  /// "N новых" chip next to the vacancy counts.
  final int newCount;

  /// Wrap avatar and name in [Hero]s. Off for a card shown next to the list
  /// (the map's mini card), where the same tags would collide.
  final bool hero;

  /// Smaller paddings and avatar, one-line name, no insight chips.
  final bool compact;
  final VoidCallback? onTap;

  /// Long press (the result list: hide the company).
  final VoidCallback? onLongPress;

  /// Fill the stars with an animation (when motion is enabled).
  final bool animateStars;
  final Duration starDelay;

  @override
  State<CompanyCard> createState() => _CompanyCardState();
}

class _CompanyCardState extends State<CompanyCard> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.company;
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pad = widget.compact ? AppTokens.spaceMd : AppTokens.spaceLg;
    final moving = motionEnabled(context);
    // Springy press: a quick dip to 0.97, then an overshooting release.
    return AnimatedScale(
      scale: _pressed && moving ? 0.97 : 1,
      duration: motion(
        context,
        _pressed ? AppTokens.durInstant : AppTokens.durSlow,
      ),
      curve: _pressed ? AppTokens.curveStandard : AppTokens.curveSpring,
      child: AnimatedContainer(
        duration: fade(context, AppTokens.durMedium),
        curve: AppTokens.curveStandard,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: AppTokens.brLg,
          border: dark || _hovered
              ? Border.all(
                  color: _hovered
                      ? context.colors.primary.withValues(alpha: 0.28)
                      : p.hairline,
                )
              : Border.all(color: Colors.transparent),
          boxShadow: _hovered ? p.raisedShadow : p.cardShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: AppTokens.brLg,
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            onHighlightChanged: (v) => setState(() => _pressed = v),
            onHover: (v) => setState(() => _hovered = v),
            child: Padding(
              padding: EdgeInsets.all(pad),
              child: _CardBody(
                company: c,
                compact: widget.compact,
                animateStars: widget.animateStars,
                starDelay: widget.starDelay,
                hero: widget.hero,
                newCount: widget.newCount,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardBody extends StatelessWidget {
  const _CardBody({
    required this.company,
    required this.compact,
    required this.animateStars,
    required this.starDelay,
    required this.hero,
    required this.newCount,
  });

  final Company company;
  final bool hero;
  final int newCount;
  final bool compact;
  final bool animateStars;
  final Duration starDelay;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = company;
    final score = c.score;
    final distance = c.distanceKm;
    Widget maybeHero(String tag, Widget child) =>
        hero ? Hero(tag: tag, child: child) : child;
    final insights = compact ? const <Insight>[] : cardInsights(c.insights);
    final counts = vacancyCountsLabel(l, c);
    final category = c.categoryKey == null
        ? null
        : osmCategoryLabel(l, c.categoryKey!);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        maybeHero(
          companyAvatarHeroTag(c.id),
          CompanyAvatar(name: c.name, size: compact ? 40 : 48),
        ),
        SizedBox(width: compact ? AppTokens.spaceMd : AppTokens.spaceMd + 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppTokens.space2xs),
                      child: maybeHero(
                        companyNameHeroTag(c.id),
                        Material(
                          type: MaterialType.transparency,
                          child: Text(
                            c.name,
                            maxLines: compact ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleMedium,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (distance != null) ...[
                    const SizedBox(width: AppTokens.spaceSm),
                    _DistancePill(text: formatDistance(l, distance)),
                  ],
                ],
              ),
              if (score != null) ...[
                const SizedBox(height: AppTokens.spaceXs + 2),
                _RatingLine(
                  stars: score.stars,
                  animate: animateStars,
                  delay: starDelay,
                ),
              ],
              const SizedBox(height: AppTokens.spaceXs + 2),
              if (c.hasVacancies)
                Row(
                  children: [
                    Expanded(
                      child: _MetaLine(
                        icon: Icons.school_outlined,
                        text: counts,
                      ),
                    ),
                    if (newCount > 0) ...[
                      const SizedBox(width: AppTokens.spaceSm),
                      NewCountChip(count: newCount),
                    ],
                  ],
                )
              else
                Wrap(
                  spacing: AppTokens.spaceSm,
                  runSpacing: AppTokens.spaceXs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const InitiativeBadge(),
                    if (category != null)
                      Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall,
                      ),
                  ],
                ),
              if (insights.isNotEmpty) ...[
                const SizedBox(height: AppTokens.spaceMd - 2),
                Wrap(
                  spacing: AppTokens.spaceXs + 2,
                  runSpacing: AppTokens.spaceXs + 2,
                  children: [for (final i in insights) InsightChip(i)],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _RatingLine extends StatelessWidget {
  const _RatingLine({
    required this.stars,
    required this.animate,
    required this.delay,
  });

  final double stars;
  final bool animate;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Row(
      children: [
        StarRating(stars: stars, size: 17, animate: animate, delay: delay),
        const SizedBox(width: AppTokens.spaceXs + 2),
        ExcludeSemantics(
          child: Text(
            NumberFormat('0.0', l.localeName).format(stars),
            style: context.textStyles.labelLarge!.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.textStyles;
    return Row(
      children: [
        Icon(icon, size: 16, color: context.colors.primary),
        const SizedBox(width: AppTokens.spaceXs + 2),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.bodySmall!.copyWith(
              color: context.colors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _DistancePill extends StatelessWidget {
  const _DistancePill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: const BorderRadius.all(
          Radius.circular(AppTokens.radiusPill),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.spaceSm - 2,
          AppTokens.space2xs + 1,
          AppTokens.spaceSm + 2,
          AppTokens.space2xs + 1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.near_me_rounded, size: 13, color: c.primary),
            const SizedBox(width: AppTokens.spaceXs),
            Text(
              text,
              style: context.textStyles.labelMedium!.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "2 новых": vacancies new since the last run of the saved search.
class NewCountChip extends StatelessWidget {
  const NewCountChip({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      key: const Key('card.new'),
      decoration: BoxDecoration(
        color: p.amber,
        borderRadius: const BorderRadius.all(
          Radius.circular(AppTokens.radiusPill),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceSm,
          vertical: AppTokens.space2xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.fiber_new_rounded, size: 14, color: p.onAmber),
            const SizedBox(width: AppTokens.spaceXs),
            Text(
              context.l10n.savedNewCount(count),
              style: context.textStyles.labelSmall!.copyWith(
                color: p.onAmber,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Инициативная заявка" tag for companies without vacancies.
class InitiativeBadge extends StatelessWidget {
  const InitiativeBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.initiativeContainer,
        borderRadius: const BorderRadius.all(
          Radius.circular(AppTokens.radiusXs),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceSm,
          vertical: AppTokens.space2xs + 1,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.storefront_outlined, size: 13, color: p.initiative),
            const SizedBox(width: AppTokens.spaceXs),
            Text(
              context.l10n.initiativeTitle,
              style: context.textStyles.labelSmall!.copyWith(
                color: p.initiative,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A pro (green, ✓) or con (rose, !) with its label; "2/5" is added when
/// the insight is about some of several vacancies.
class InsightChip extends StatelessWidget {
  const InsightChip(this.insight, {super.key});

  final Insight insight;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final i = insight;
    final fg = i.positive ? p.positive : p.negative;
    final bg = i.positive ? p.positiveContainer : p.negativeContainer;
    final style = context.textStyles.labelMedium!.copyWith(color: fg);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.all(
          Radius.circular(AppTokens.radiusXs),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.spaceXs + 2,
          AppTokens.spaceXs,
          AppTokens.spaceSm,
          AppTokens.spaceXs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              i.positive ? Icons.check_rounded : Icons.priority_high_rounded,
              size: 14,
              color: fg,
            ),
            const SizedBox(width: AppTokens.spaceXs),
            Flexible(
              child: Text(
                insightLabel(l, i.key),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            if (i.total > 1) ...[
              const SizedBox(width: AppTokens.spaceXs),
              Text(
                '${i.count}/${i.total}',
                semanticsLabel: l.insightCount(i.count, i.total),
                style: style.copyWith(
                  color: fg.withValues(alpha: 0.7),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Initials on a tinted circle; the tint is derived from the name, so a
/// company always gets the same colour.
class CompanyAvatar extends StatelessWidget {
  const CompanyAvatar({super.key, required this.name, this.size = 48});

  final String name;
  final double size;

  /// Hues that sit well next to the blue/amber palette.
  static const _hues = [
    222.0, // blue
    248.0, // indigo
    274.0, // violet
    322.0, // magenta
    350.0, // rose
    16.0, // coral
    34.0, // amber
    152.0, // green
    172.0, // teal
    196.0, // cyan
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hue = _hues[_stableHash(name) % _hues.length];
    final bg = dark
        ? HSLColor.fromAHSL(1, hue, 0.36, 0.25).toColor()
        : HSLColor.fromAHSL(1, hue, 0.70, 0.91).toColor();
    final fg = dark
        ? HSLColor.fromAHSL(1, hue, 0.75, 0.82).toColor()
        : HSLColor.fromAHSL(1, hue, 0.60, 0.30).toColor();
    final initials = companyInitials(name);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: fg.withValues(alpha: 0.12)),
        ),
        child: Text(
          initials,
          maxLines: 1,
          style: context.textStyles.labelLarge!.copyWith(
            color: fg,
            fontSize: size * (initials.length > 1 ? 0.36 : 0.42),
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// Legal-form words that never give an initial.
const _legalForms = {
  'gmbh', 'mbh', 'ag', 'kg', 'co', 'ohg', 'gbr', 'ug', 'se', 'ev', 'e.v', //
  'kgaa', 'ltd', 'inc', 'und', 'and',
};

final _wordSplit = RegExp(r'[\s\-–/&+.,()"„“]+');
final _letter = RegExp(r'\p{L}|\p{N}', unicode: true);

/// Up to two initials: the first letters of the first two meaningful words
/// ("Otto Group" → "OG", "Bäckerei Schmidt GmbH" → "BS", "IKEA" → "I").
String companyInitials(String name) {
  final words = [
    for (final w in name.split(_wordSplit))
      if (w.isNotEmpty &&
          _letter.hasMatch(w.characters.first) &&
          !_legalForms.contains(w.toLowerCase()))
        w,
  ];
  if (words.isEmpty) {
    final first = name.trim().characters.firstOrNull;
    return first == null ? '?' : first.toUpperCase();
  }
  return words.take(2).map((w) => w.characters.first.toUpperCase()).join();
}

/// FNV-1a over the UTF-16 code units: stable across runs and platforms.
int _stableHash(String s) {
  var h = 0x811c9dc5;
  for (final unit in s.codeUnits) {
    h ^= unit;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h;
}
