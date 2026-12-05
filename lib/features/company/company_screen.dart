/// The company page: header (hero avatar and name, stars, category,
/// distance, website), "О компании", vacancies, pros and cons, the rating
/// breakdown, contacts, and a bottom bar with the favorite toggle and the
/// application status.
///
/// The company from the results (or favorites) is shown at once, so the
/// hero flight has its target; `companyProvider` refines it meanwhile and
/// the refined sections fade in over their skeletons.
library;

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/commute.dart';
import 'package:jobstellen/features/company/contacts_section.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/features/company/score_breakdown.dart';
import 'package:jobstellen/features/company/share.dart';
import 'package:jobstellen/features/company/vacancy_tile.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:jobstellen/features/favorites/favorites_screen.dart';
import 'package:jobstellen/features/hidden/hidden_screen.dart';
import 'package:jobstellen/features/letter/letter_screen.dart';
import 'package:jobstellen/features/results/company_card.dart';
import 'package:jobstellen/features/results/skeleton.dart';
import 'package:jobstellen/features/results/star_rating.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// Vacancies shown before "Показать больше".
const _initialVacancies = 5;

/// Size of the header avatar (the card's is 48).
const _avatarSize = 72.0;

TextStyle _nameStyle(BuildContext context) =>
    context.textStyles.headlineSmall!.copyWith(fontWeight: FontWeight.w800);

/// The company with [id] in the current results, else in the favorites.
Company? _listedCompany(WidgetRef ref, String id) {
  final outcome = ref.watch(searchControllerProvider).value;
  for (final c in [...?outcome?.withVacancies, ...?outcome?.initiative]) {
    if (c.id == id) return c;
  }
  for (final f in ref.watch(favoritesProvider).value ?? const <Favorite>[]) {
    if (f.id == id) return f.company;
  }
  return null;
}

void _back(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router == null) {
    Navigator.maybePop(context);
  } else if (router.canPop()) {
    router.pop();
  } else {
    router.go(AppRoutes.search);
  }
}

class CompanyScreen extends ConsumerStatefulWidget {
  const CompanyScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<CompanyScreen> createState() => _CompanyScreenState();
}

class _CompanyScreenState extends ConsumerState<CompanyScreen> {
  /// The header has scrolled away: the app bar shows the name.
  bool _titleVisible = false;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    final visible = n.metrics.pixels > 96;
    if (visible != _titleVisible) setState(() => _titleVisible = visible);
    return false;
  }

  @override
  void initState() {
    super.initState();
    // A saved company keeps the refined copy, so Favorites does not show the
    // preliminary one for another day. No-op when it is not saved. The page
    // may show it narrowed by the search filters: Favorites gets the cached
    // copy with every vacancy.
    ref.listenManual(companyProvider(widget.id), (_, next) async {
      final refined = next.value;
      if (refined == null) return;
      final favorites = ref.read(favoritesProvider.notifier);
      // The service exists whenever a refine ran; never start it from here.
      final service = ref.read(searchServiceProvider.exists)
          ? ref.read(searchServiceProvider).value
          : null;
      Company? full;
      try {
        full = await service?.cachedCompany(refined.id);
      } catch (_) {
        full = null;
      }
      await favorites.updateCompany(full ?? refined);
    }, fireImmediately: true);
  }

  @override
  Widget build(BuildContext context) {
    final details = ref.watch(companyProvider(widget.id));
    final listed = _listedCompany(ref, widget.id);
    final company = details.value ?? listed;
    // A reload after a new search keeps showing the previous refined copy.
    final refining = details.isLoading && !details.hasValue;

    if (company == null) {
      final pending = refining || ref.watch(favoritesProvider).isLoading;
      return pending ? const _LoadingPage() : const _NotFoundPage();
    }

    return Scaffold(
      body: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final gutter = w >= 600 ? AppTokens.gutterWide : AppTokens.gutter;
            final side = math.max(gutter, (w - AppTokens.maxContentWidth) / 2);
            return CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  title: AnimatedOpacity(
                    opacity: _titleVisible ? 1 : 0,
                    duration: fade(context, AppTokens.durFast),
                    child: Text(
                      company.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    side,
                    AppTokens.spaceSm,
                    side,
                    AppTokens.space3xl,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _Header(company: company),
                      _Actions(company: company),
                      if (details.hasError && !refining)
                        _DetailsFailed(
                          onRetry: () =>
                              ref.invalidate(companyProvider(widget.id)),
                        ),
                      ..._sections(company, refining),
                    ]),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: _FavoriteBar(company: company),
    );
  }

  List<Widget> _sections(Company company, bool refining) {
    final l = context.l10n;
    final score = company.score;
    final website = websiteUri(company.website ?? company.info?.website);
    final vacancyUrl = company.vacancies
        .map((v) => webUri(v.url))
        .nonNulls
        .firstOrNull;
    final hasInsights = company.insights.isNotEmpty;
    return [
      _SectionTitle(l.companyAbout),
      _Swap(
        loading: refining,
        skeleton: const _SectionSkeleton(
          key: Key('company.skeleton.about'),
          lines: 4,
        ),
        child: _AboutCard(company: company),
      ),
      _SectionTitle(l.companyVacancies(company.vacancies.length)),
      _VacanciesSection(vacancies: company.vacancies),
      if (refining || hasInsights) ...[
        const SizedBox(height: AppTokens.spaceXl),
        _Swap(
          loading: refining,
          skeleton: const _SectionSkeleton(
            key: Key('company.skeleton.insights'),
            lines: 3,
          ),
          child: _InsightsSection(insights: company.insights),
        ),
      ],
      if (score != null) ...[
        const SizedBox(height: AppTokens.spaceXl),
        ScoreBreakdown(score: score),
      ],
      _SectionTitle(l.companyContacts),
      _Swap(
        loading: refining,
        skeleton: const _SectionSkeleton(
          key: Key('company.skeleton.contacts'),
          lines: 2,
        ),
        child: ContactsSection(
          contacts: company.contacts,
          address: company.address,
          website: website,
          vacancyUrl: vacancyUrl,
        ),
      ),
      if (company.lat case final lat?)
        if (company.lon case final lon?) ...[
          _SectionTitle(l.commuteTitle),
          CommuteCard(lat: lat, lon: lon),
        ],
    ];
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

class _Header extends ConsumerWidget {
  const _Header({required this.company});

  final Company company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final co = company;
    final score = co.score;
    final category = co.info?.industry?.trim().isNotEmpty == true
        ? co.info!.industry!
        : co.categoryKey == null
        ? null
        : osmCategoryLabel(l, co.categoryKey!);
    final website = websiteUri(co.website ?? co.info?.website);
    final distance = co.distanceKm;

    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.spaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Hero(
                tag: companyAvatarHeroTag(co.id),
                flightShuttleBuilder: (_, _, _, _, _) => FittedBox(
                  child: CompanyAvatar(name: co.name, size: _avatarSize),
                ),
                child: CompanyAvatar(name: co.name, size: _avatarSize),
              ),
              const SizedBox(width: AppTokens.spaceLg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: companyNameHeroTag(co.id),
                      flightShuttleBuilder:
                          (flightContext, animation, _, _, _) => _NameShuttle(
                            name: co.name,
                            animation: animation,
                            from: flightContext.textStyles.titleMedium!,
                            to: _nameStyle(flightContext),
                          ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Text(co.name, style: _nameStyle(context)),
                      ),
                    ),
                    if (score != null) ...[
                      const SizedBox(height: AppTokens.spaceXs + 2),
                      Row(
                        children: [
                          StarRating(
                            stars: score.stars,
                            size: 20,
                            delay: AppTokens.durMedium,
                          ),
                          const SizedBox(width: AppTokens.spaceSm),
                          ExcludeSemantics(
                            child: Text(
                              NumberFormat(
                                '0.0',
                                l.localeName,
                              ).format(score.stars),
                              style: t.titleSmall!.copyWith(
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.space2xs),
                      Text(
                        ratingCaptionFor(context, score),
                        style: t.bodySmall!.copyWith(color: c.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!co.hasVacancies) const InitiativeBadge(),
              if (category != null)
                _HeaderChip(icon: Icons.category_outlined, text: category),
              if (distance != null)
                _HeaderChip(
                  icon: Icons.near_me_rounded,
                  text: formatDistance(l, distance),
                ),
              if (website != null)
                _HeaderChip(
                  key: const Key('company.website'),
                  icon: Icons.language_rounded,
                  text: websiteHost(website),
                  trailing: Icons.north_east_rounded,
                  tooltip: l.actionOpenWebsite,
                  onTap: () => openExternal(context, ref, website),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Anschreiben", "Поделиться" and "Скрыть" under the header.
class _Actions extends ConsumerWidget {
  const _Actions({required this.company});

  final Company company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.spaceLg),
      child: Wrap(
        spacing: AppTokens.spaceSm,
        runSpacing: AppTokens.spaceSm,
        children: [
          FilledButton.tonalIcon(
            key: const Key('company.letter'),
            onPressed: () => openLetter(context, company),
            icon: const Icon(Icons.edit_note_rounded),
            label: Text(l.letterTitle),
          ),
          OutlinedButton.icon(
            key: const Key('company.share'),
            onPressed: () => shareText(
              context,
              companyShareText(l, company),
              subject: company.name,
            ),
            icon: const Icon(Icons.share_outlined, size: 18),
            label: Text(l.shareAction),
          ),
          TextButton.icon(
            key: const Key('company.hide'),
            onPressed: () async {
              await hideCompanyWithUndo(context, ref, company);
              if (context.mounted && context.canPop()) context.pop();
            },
            icon: const Icon(Icons.visibility_off_outlined, size: 18),
            label: Text(l.hideAction),
          ),
        ],
      ),
    );
  }
}

/// The name in flight: its style moves between the card's and the page's.
/// Route animations run 0 → 1 on push and 1 → 0 on pop, so 0 is always the
/// card and 1 the page.
class _NameShuttle extends StatelessWidget {
  const _NameShuttle({
    required this.name,
    required this.animation,
    required this.from,
    required this.to,
  });

  final String name;
  final Animation<double> animation;
  final TextStyle from;
  final TextStyle to;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          maxHeight: double.infinity,
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) => Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle.lerp(from, to, animation.value),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({
    super.key,
    required this.icon,
    required this.text,
    this.trailing,
    this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String text;
  final IconData? trailing;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final link = onTap != null;
    final fg = link ? c.primary : c.onSurface;
    const shape = BorderRadius.all(Radius.circular(AppTokens.radiusPill));
    Widget chip = Material(
      color: link
          ? c.primaryContainer.withValues(alpha: 0.6)
          : c.surfaceContainer,
      borderRadius: shape,
      child: InkWell(
        borderRadius: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceSm + 2,
            AppTokens.spaceXs + 1,
            AppTokens.spaceMd,
            AppTokens.spaceXs + 1,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: link ? c.primary : c.onSurfaceVariant,
              ),
              const SizedBox(width: AppTokens.spaceXs + 2),
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.labelMedium!.copyWith(
                    color: fg,
                    fontWeight: link ? FontWeight.w700 : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppTokens.space2xs),
                Icon(trailing, size: 14, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
    if (tooltip != null) chip = Tooltip(message: tooltip, child: chip);
    return chip;
  }
}

// ---------------------------------------------------------------------------
// Sections
// ---------------------------------------------------------------------------

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: AppTokens.spaceXl + 4,
      bottom: AppTokens.spaceMd - 2,
      left: AppTokens.spaceXs,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: context.textStyles.titleMedium!.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

/// A card container in the page's style.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: AppTokens.brLg,
      boxShadow: context.palette.cardShadow,
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: child,
    ),
  );
}

/// Shows [skeleton] while [loading], then fades to [child]; the height
/// follows smoothly.
class _Swap extends StatelessWidget {
  const _Swap({
    required this.loading,
    required this.skeleton,
    required this.child,
  });

  final bool loading;
  final Widget skeleton;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: motion(context, AppTokens.durMedium),
      curve: AppTokens.curveStandard,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: fade(context, AppTokens.durMedium),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: loading
            ? skeleton
            : KeyedSubtree(key: const ValueKey('ready'), child: child),
      ),
    );
  }
}

/// A card of placeholder lines that gently pulses (still with reduced
/// motion).
class _SectionSkeleton extends StatefulWidget {
  const _SectionSkeleton({super.key, required this.lines});

  final int lines;

  @override
  State<_SectionSkeleton> createState() => _SectionSkeletonState();
}

class _SectionSkeletonState extends State<_SectionSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.55,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (motionEnabled(context)) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.companyLoadingDetails,
      child: _Card(
        child: FadeTransition(
          opacity: _pulse,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < widget.lines; i++) ...[
                if (i > 0) const SizedBox(height: AppTokens.spaceSm + 2),
                FractionallySizedBox(
                  widthFactor: i == widget.lines - 1 ? 0.55 : 1 - i * 0.08,
                  child: Bone(height: i == 0 ? 16 : 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailsFailed extends StatelessWidget {
  const _DetailsFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.spaceLg),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surfaceContainer,
          borderRadius: AppTokens.brMd,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            AppTokens.spaceXs,
            AppTokens.spaceXs,
            AppTokens.spaceXs,
          ),
          child: Row(
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: c.onSurfaceVariant,
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Expanded(
                child: Text(
                  l.companyDetailsFailed,
                  style: context.textStyles.bodySmall!.copyWith(
                    color: c.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton(onPressed: onRetry, child: Text(l.actionRetry)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AboutCard extends ConsumerWidget {
  const _AboutCard({required this.company});

  final Company company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final info = company.info;
    final summary = info?.summary?.trim();
    final description = info?.description?.trim();
    final industry = info?.industry?.trim();
    final employees = info?.employees;
    final body = summary?.isNotEmpty == true ? summary! : description;
    final lead = summary?.isNotEmpty == true ? description : null;
    final hasAny =
        (body?.isNotEmpty ?? false) ||
        (industry?.isNotEmpty ?? false) ||
        employees != null;

    if (info == null || !hasAny) {
      return _Card(
        child: Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: c.onSurfaceVariant,
            ),
            const SizedBox(width: AppTokens.spaceSm),
            Text(
              l.noData,
              style: t.bodyMedium!.copyWith(color: c.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    final wikidata = info.wikidataId.isEmpty
        ? null
        : Uri.https('www.wikidata.org', '/wiki/${info.wikidataId}');
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lead != null && lead.isNotEmpty) ...[
            Text(
              lead,
              style: t.titleSmall!.copyWith(color: c.onSurfaceVariant),
            ),
            const SizedBox(height: AppTokens.spaceSm),
          ],
          if (body != null && body.isNotEmpty)
            SelectableText(body, style: t.bodyMedium!.copyWith(height: 1.55)),
          if ((industry?.isNotEmpty ?? false) || employees != null) ...[
            const SizedBox(height: AppTokens.spaceMd),
            Wrap(
              spacing: AppTokens.spaceSm,
              runSpacing: AppTokens.spaceSm,
              children: [
                if (industry != null && industry.isNotEmpty)
                  _HeaderChip(
                    icon: Icons.factory_outlined,
                    text: '${l.companyIndustry}: $industry',
                  ),
                if (employees != null)
                  _HeaderChip(
                    icon: Icons.groups_outlined,
                    text: l.companyEmployees(employees),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppTokens.spaceMd),
          _Attribution(
            text: summary?.isNotEmpty == true
                ? l.companyAttributionWikipedia
                : l.companyAttributionWikidata,
            onTap: wikidata == null
                ? null
                : () => openExternal(context, ref, wikidata),
          ),
        ],
      ),
    );
  }
}

/// Licence note under Wikipedia/Wikidata content; links to the item.
class _Attribution extends StatelessWidget {
  const _Attribution({required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.textStyles.labelSmall!.copyWith(
      color: c.onSurfaceVariant,
      fontWeight: FontWeight.w500,
    );
    return InkWell(
      borderRadius: AppTokens.brSm,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.public_rounded, size: 13, color: c.onSurfaceVariant),
            const SizedBox(width: AppTokens.spaceXs),
            Flexible(child: Text(text, style: style)),
            if (onTap != null) ...[
              const SizedBox(width: AppTokens.space2xs),
              Icon(
                Icons.north_east_rounded,
                size: 12,
                color: c.onSurfaceVariant,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VacanciesSection extends StatefulWidget {
  const _VacanciesSection({required this.vacancies});

  final List<Vacancy> vacancies;

  @override
  State<_VacanciesSection> createState() => _VacanciesSectionState();
}

class _VacanciesSectionState extends State<_VacanciesSection> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final vacancies = widget.vacancies;
    if (vacancies.isEmpty) {
      return _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const InitiativeBadge(),
            const SizedBox(height: AppTokens.spaceSm),
            Text(l.initiativeExplain, style: context.textStyles.bodyMedium),
          ],
        ),
      );
    }
    final shown = _all ? vacancies : vacancies.take(_initialVacancies);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, v) in shown.indexed) ...[
          if (i > 0) const SizedBox(height: AppTokens.spaceMd),
          VacancyTile(key: ValueKey('vacancy.${v.refId}'), vacancy: v),
        ],
        if (vacancies.length > _initialVacancies)
          Padding(
            padding: const EdgeInsets.only(top: AppTokens.spaceSm),
            child: Center(
              child: TextButton(
                onPressed: () => setState(() => _all = !_all),
                child: Text(_all ? l.actionShowLess : l.actionShowMore),
              ),
            ),
          ),
      ],
    );
  }
}

class _InsightsSection extends StatelessWidget {
  const _InsightsSection({required this.insights});

  final List<Insight> insights;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final pros = [...insights.where((i) => i.positive)];
    final cons = [...insights.where((i) => !i.positive)];
    final cards = [
      if (pros.isNotEmpty)
        _InsightCard(title: l.companyPros, positive: true, items: pros),
      if (cons.isNotEmpty)
        _InsightCard(title: l.companyCons, positive: false, items: cons),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 560 && cards.length == 2) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: AppTokens.spaceMd),
                Expanded(child: cards[1]),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, card) in cards.indexed) ...[
              if (i > 0) const SizedBox(height: AppTokens.spaceMd),
              card,
            ],
          ],
        );
      },
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.title,
    required this.positive,
    required this.items,
  });

  final String title;
  final bool positive;
  final List<Insight> items;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final t = context.textStyles;
    final fg = positive ? p.positive : p.negative;
    final bg = positive ? p.positiveContainer : p.negativeContainer;
    final icon = positive ? Icons.check_rounded : Icons.priority_high_rounded;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: t.titleSmall!.copyWith(color: fg)),
          const SizedBox(height: AppTokens.spaceSm),
          for (final i in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: bg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 14, color: fg),
                  ),
                  const SizedBox(width: AppTokens.spaceSm + 2),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(insightLabel(l, i.key), style: t.bodyMedium),
                    ),
                  ),
                  if (i.total > 1) ...[
                    const SizedBox(width: AppTokens.spaceSm),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        l.insightCount(i.count, i.total),
                        style: t.labelSmall!.copyWith(
                          color: context.colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom bar
// ---------------------------------------------------------------------------

class _FavoriteBar extends ConsumerWidget {
  const _FavoriteBar({required this.company});

  final Company company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = context.colors;
    final p = context.palette;
    Favorite? favorite;
    for (final f in ref.watch(favoritesProvider).value ?? const <Favorite>[]) {
      if (f.id == company.id) favorite = f;
    }
    final notifier = ref.read(favoritesProvider.notifier);
    void toggle() => notifier.toggle(company);

    final Widget content = favorite == null
        ? SizedBox(
            key: const ValueKey('unsaved'),
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('company.favorite'),
              onPressed: toggle,
              icon: const Icon(Icons.favorite_border_rounded),
              label: Text(l.favoriteAdd),
            ),
          )
        : Row(
            key: const ValueKey('saved'),
            children: [
              IconButton.filledTonal(
                key: const Key('company.favorite'),
                tooltip: l.favoriteRemove,
                onPressed: toggle,
                style: IconButton.styleFrom(
                  backgroundColor: p.negativeContainer,
                ),
                icon: Icon(Icons.favorite_rounded, color: p.negative),
              ),
              const SizedBox(width: AppTokens.spaceMd),
              Text(
                l.statusLabel,
                style: context.textStyles.labelLarge!.copyWith(
                  color: c.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Flexible(
                child: _StatusPill(
                  status: favorite.status,
                  onSelected: (s) => notifier.setStatus(company.id, s),
                ),
              ),
            ],
          );

    final moving = motionEnabled(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: p.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            // Aligned with the page's content column.
            constraints: const BoxConstraints(
              maxWidth: AppTokens.maxContentWidth + 2 * AppTokens.gutter,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.gutter,
                vertical: AppTokens.spaceMd,
              ),
              child: AnimatedSwitcher(
                duration: fade(context, AppTokens.durMedium),
                switchInCurve: AppTokens.curveSpring,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: moving
                      ? ScaleTransition(
                          scale: Tween(
                            begin: 0.92,
                            end: 1.0,
                          ).animate(animation),
                          child: child,
                        )
                      : child,
                ),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previous, ?current],
                ),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.onSelected});

  final ApplicationStatus status;
  final ValueChanged<ApplicationStatus> onSelected;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final color = applicationStatusColor(context, status);
    Widget dot(ApplicationStatus s) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: applicationStatusColor(context, s),
        shape: BoxShape.circle,
      ),
    );
    return PopupMenuButton<ApplicationStatus>(
      key: const Key('company.status'),
      tooltip: l.statusLabel,
      initialValue: status,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final s in ApplicationStatus.values)
          PopupMenuItem(
            value: s,
            child: Row(
              children: [
                dot(s),
                const SizedBox(width: AppTokens.spaceSm),
                Text(applicationStatusLabel(l, s)),
              ],
            ),
          ),
      ],
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: const BorderRadius.all(
            Radius.circular(AppTokens.radiusPill),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            AppTokens.spaceSm,
            AppTokens.spaceSm,
            AppTokens.spaceSm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              dot(status),
              const SizedBox(width: AppTokens.spaceSm),
              Flexible(
                child: Text(
                  applicationStatusLabel(l, status),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.labelLarge!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(Icons.arrow_drop_down_rounded, size: 20, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading and not found
// ---------------------------------------------------------------------------

class _LoadingPage extends StatelessWidget {
  const _LoadingPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppTokens.maxContentWidth),
        child: const Padding(
          padding: EdgeInsets.all(AppTokens.gutter),
          child: Column(
            children: [
              _SectionSkeleton(key: Key('company.skeleton.page'), lines: 3),
              SizedBox(height: AppTokens.spaceLg),
              _SectionSkeleton(lines: 5),
            ],
          ),
        ),
      ),
    ),
  );
}

class _NotFoundPage extends StatelessWidget {
  const _NotFoundPage();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: AppTokens.brLg,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.spaceLg),
                  child: Icon(
                    Icons.domain_disabled_outlined,
                    size: 32,
                    color: c.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.spaceLg),
              Text(
                l.companyNotFound,
                textAlign: TextAlign.center,
                style: context.textStyles.titleMedium,
              ),
              const SizedBox(height: AppTokens.spaceLg),
              FilledButton.tonalIcon(
                key: const Key('company.notFound.back'),
                onPressed: () => _back(context),
                icon: const Icon(Icons.arrow_back_rounded),
                label: Text(l.actionBack),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
