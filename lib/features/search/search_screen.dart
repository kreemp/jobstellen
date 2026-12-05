/// The first screen: what (profession), where (city + radius), which kind
/// of place, and the search button.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/domain/professions.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';
import 'package:jobstellen/features/saved/saved_searches.dart';
import 'package:jobstellen/features/saved/saved_searches_list.dart';
import 'package:jobstellen/features/search/city_field.dart';
import 'package:jobstellen/features/search/profession_field.dart';
import 'package:jobstellen/features/search/search_filters.dart';
import 'package:jobstellen/features/search/search_filters_panel.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// Content column width on wide windows.
const _maxFormWidth = 640.0;

/// From this width the page uses the wide gutter and roomier cards.
const _roomyWidth = 600.0;

const _defaultRadiusKm = 25;
const _minRadiusKm = 5;
const _maxRadiusKm = 100;
const _radiusStepKm = 5;

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen>
    with SingleTickerProviderStateMixin {
  final _professionText = TextEditingController();
  Suggestion? _suggestion;
  CityPoint? _city;
  int _radiusKm = _defaultRadiusKm;
  Set<VacancyType> _types = kAllVacancyTypes;
  bool _includeInitiative = true;
  SearchFilters _filters = const SearchFilters();

  /// Bumped when a saved search fills the form: the city field restarts
  /// with the new city.
  int _cityFieldGeneration = 0;

  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  );
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    _city = ref.read(settingsProvider).recentCities.firstOrNull;
    _filters = SearchFilters.load(ref.read(sharedPreferencesProvider));
  }

  void _setFilters(SearchFilters f) {
    setState(() => _filters = f);
    unawaited(f.save(ref.read(sharedPreferencesProvider)));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) return;
    _entranceStarted = true;
    if (motionEnabled(context)) {
      _entrance.forward();
    } else {
      _entrance.value = 1;
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    _professionText.dispose();
    super.dispose();
  }

  void _submit() {
    final city = _city;
    if (city == null) return;
    FocusScope.of(context).unfocus();
    final text = _professionText.text.trim();
    final keyword = _suggestion?.queryValue ?? (text.isEmpty ? null : text);
    _run(
      SearchQuery(
        keyword: keyword,
        professionId: _suggestion?.professionId,
        city: city,
        radiusKm: _radiusKm,
        types: _types,
        includeInitiative: _includeInitiative,
        startYear: _filters.startYear,
        mySchool: _filters.mySchool,
      ),
    );
  }

  void _run(SearchQuery query) {
    // Starts the "new" markers before the results arrive.
    ref.read(newVacancyKeysProvider);
    // Not awaited: the results screen shows the loading state.
    unawaited(ref.read(searchControllerProvider.notifier).search(query));
    final settings = ref.read(settingsProvider.notifier);
    final keyword = query.keyword;
    if (keyword != null) settings.addRecentQuery(keyword);
    settings.addRecentCity(query.city);
    context.push(AppRoutes.results);
  }

  /// Fills the form with [saved] and runs it.
  void _runSaved(SavedSearch saved) {
    FocusScope.of(context).unfocus();
    final q = saved.query;
    // Keep the dictionary profession, so the search stays the same search
    // (OSM categories, "saved" state, "new" markers, profession info).
    final p = q.professionId == null
        ? null
        : ref.read(professionIndexProvider).value?.byId(q.professionId!);
    final lang = Localizations.localeOf(context).languageCode;
    final suggestion = p?.suggestionIn(lang);
    setState(() {
      _professionText.text = suggestion?.label ?? q.keyword ?? '';
      _suggestion = suggestion;
      _city = q.city;
      _cityFieldGeneration++;
      _radiusKm = q.radiusKm.clamp(_minRadiusKm, _maxRadiusKm);
      _types = q.types;
      _includeInitiative = q.includeInitiative;
    });
    // A start year that has passed would hide everything: drop it.
    final year = q.startYear != null && q.startYear! < DateTime.now().year
        ? null
        : q.startYear;
    _setFilters(SearchFilters(startYear: year, mySchool: q.mySchool));
    _run(q.copyWith(startYear: year));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return LayoutBuilder(
      builder: (context, constraints) {
        final roomy = constraints.maxWidth >= _roomyWidth;
        final gutter = roomy ? AppTokens.gutterWide : AppTokens.gutter;
        final cardPadding = roomy ? AppTokens.spaceXl : AppTokens.spaceLg;
        Widget section(int i, Widget child) =>
            _Stagger(animation: _entrance, index: i, child: child);
        final form = SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            gutter,
            AppTokens.spaceXs,
            gutter,
            AppTokens.spaceXl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxFormWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  section(0, _Header(roomy: roomy)),
                  const SizedBox(height: AppTokens.spaceXl),
                  section(
                    1,
                    _Panel(
                      padding: cardPadding,
                      children: [
                        ProfessionField(
                          controller: _professionText,
                          selection: _suggestion,
                          onSelectionChanged: (s) => _suggestion = s,
                          onSubmitted: () => FocusScope.of(context).nextFocus(),
                        ),
                        const SizedBox(height: AppTokens.spaceLg),
                        CityField(
                          key: ValueKey(_cityFieldGeneration),
                          initial: _city,
                          onChanged: (c) => setState(() => _city = c),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceLg),
                  section(
                    2,
                    _Panel(
                      padding: cardPadding,
                      children: [
                        _RadiusControl(
                          km: _radiusKm,
                          onChanged: (km) => setState(() => _radiusKm = km),
                        ),
                        const SizedBox(height: AppTokens.spaceLg),
                        _TypeControl(
                          value: _types,
                          onChanged: (t) => setState(() => _types = t),
                        ),
                        const SizedBox(height: AppTokens.spaceLg),
                        Divider(color: context.palette.hairline),
                        const SizedBox(height: AppTokens.spaceSm),
                        _InitiativeToggle(
                          value: _includeInitiative,
                          onChanged: (v) =>
                              setState(() => _includeInitiative = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.spaceLg),
                  section(
                    2,
                    _Panel(
                      padding: cardPadding,
                      vertical: AppTokens.spaceSm,
                      children: [
                        SearchFiltersPanel(
                          value: _filters,
                          onChanged: _setFilters,
                        ),
                      ],
                    ),
                  ),
                  section(3, SavedSearchesList(onRun: _runSaved)),
                ],
              ),
            ),
          ),
        );
        // The title lines up with the content column.
        final inset = math.max(
          gutter,
          (constraints.maxWidth - _maxFormWidth) / 2,
        );
        return Scaffold(
          appBar: AppBar(title: Text(l.navSearch), titleSpacing: inset),
          // The button stays pinned under the form, so it is always in
          // reach on a phone, whatever is scrolled.
          body: Column(
            children: [
              Expanded(child: form),
              section(
                4,
                _BottomBar(
                  gutter: gutter,
                  child: _SubmitArea(
                    enabled: _city != null,
                    onPressed: _submit,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Fades a form section in while it rises a few pixels; sections start one
/// after another. With reduced motion the controller starts completed.
class _Stagger extends StatelessWidget {
  const _Stagger({
    required this.animation,
    required this.index,
    required this.child,
  });

  final Animation<double> animation;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final start = index * 0.1;
    final t = animation.drive(
      CurveTween(
        curve: Interval(start, start + 0.58, curve: AppTokens.curveEnter),
      ),
    );
    return AnimatedBuilder(
      animation: t,
      builder: (context, child) => Opacity(
        opacity: t.value,
        child: Transform.translate(
          offset: Offset(0, (1 - t.value) * 18),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.roomy});

  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Amber tick: the one warm accent above the blue-ink heading.
        Container(
          width: 36,
          height: 5,
          decoration: BoxDecoration(
            color: context.palette.amber,
            borderRadius: const BorderRadius.all(
              Radius.circular(AppTokens.radiusPill),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        Text(l.searchTitle, style: roomy ? t.headlineMedium : t.headlineSmall),
        const SizedBox(height: AppTokens.spaceSm),
        Text(
          l.searchSubtitle,
          style: t.bodyMedium!.copyWith(color: c.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// A form card: white on light, one step up with a hairline on dark.
class _Panel extends StatelessWidget {
  const _Panel({required this.children, required this.padding, this.vertical});

  final List<Widget> children;
  final double padding;

  /// Vertical padding when it differs from [padding].
  final double? vertical;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: AppTokens.brLg,
        border: dark ? Border.all(color: p.hairline) : null,
        boxShadow: p.cardShadow,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: padding,
          vertical: vertical ?? padding,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _ControlLabel extends StatelessWidget {
  const _ControlLabel({required this.icon, required this.text, this.trailing});

  final IconData icon;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Icon(icon, size: 20, color: c.primary),
        const SizedBox(width: AppTokens.spaceSm),
        Expanded(child: Text(text, style: context.textStyles.titleSmall)),
        ?trailing,
      ],
    );
  }
}

class _RadiusControl extends StatelessWidget {
  const _RadiusControl({required this.km, required this.onChanged});

  final int km;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    final label = l.radiusKm(km);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ControlLabel(
          icon: Icons.radar_rounded,
          text: l.searchRadiusLabel,
          trailing: DecoratedBox(
            decoration: BoxDecoration(
              color: c.primaryContainer,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppTokens.radiusPill),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.spaceMd,
                vertical: AppTokens.spaceXs,
              ),
              child: AnimatedSwitcher(
                duration: fade(context, AppTokens.durInstant),
                child: Text(
                  label,
                  key: ValueKey(km),
                  style: context.textStyles.labelLarge!.copyWith(
                    color: c.onPrimaryContainer,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.spaceXs),
        Slider(
          value: km.toDouble(),
          min: _minRadiusKm.toDouble(),
          max: _maxRadiusKm.toDouble(),
          divisions: (_maxRadiusKm - _minRadiusKm) ~/ _radiusStepKm,
          label: label,
          semanticFormatterCallback: (v) => l.radiusKm(v.round()),
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceMd),
          onChanged: (v) => onChanged(v.round()),
        ),
        Row(
          children: [
            for (final (i, edge) in [_minRadiusKm, _maxRadiusKm].indexed) ...[
              if (i == 1) const Spacer(),
              Text(l.radiusKm(edge), style: context.textStyles.bodySmall),
            ],
          ],
        ),
      ],
    );
  }
}

class _TypeControl extends StatelessWidget {
  const _TypeControl({required this.value, required this.onChanged});

  final Set<VacancyType> value;
  final ValueChanged<Set<VacancyType>> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    ButtonSegment<VacancyType> segment(VacancyType t, String text) =>
        ButtonSegment(
          value: t,
          label: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, maxLines: 1),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ControlLabel(icon: Icons.school_outlined, text: l.searchTypeLabel),
        const SizedBox(height: AppTokens.spaceMd),
        SegmentedButton<VacancyType>(
          key: const Key('search.types'),
          segments: [
            segment(VacancyType.ausbildung, l.typeAusbildung),
            segment(VacancyType.praktikum, l.typePraktikum),
            segment(VacancyType.dualesStudium, l.typeDualesStudium),
          ],
          selected: value,
          multiSelectionEnabled: true,
          showSelectedIcon: false,
          expandedInsets: EdgeInsets.zero,
          style: const ButtonStyle(
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: AppTokens.spaceSm),
            ),
          ),
          // At least one type stays selected (emptySelectionAllowed is off).
          onSelectionChanged: onChanged,
        ),
        const SizedBox(height: AppTokens.spaceXs),
        Text(
          l.searchTypeHint,
          style: context.textStyles.bodySmall!.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _InitiativeToggle extends StatelessWidget {
  const _InitiativeToggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    return MergeSemantics(
      child: InkWell(
        borderRadius: AppTokens.brMd,
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
          child: Row(
            children: [
              Icon(
                Icons.storefront_outlined,
                size: 20,
                color: context.colors.primary,
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.searchIncludeInitiative, style: t.titleSmall),
                    const SizedBox(height: AppTokens.space2xs),
                    Text(l.searchIncludeInitiativeHint, style: t.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pinned strip under the form, separated by a hairline.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.gutter, required this.child});

  final double gutter;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(top: BorderSide(color: context.palette.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            gutter,
            AppTokens.spaceMd,
            gutter,
            AppTokens.spaceMd,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxFormWidth),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _SubmitArea extends StatelessWidget {
  const _SubmitArea({required this.enabled, required this.onPressed});

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          key: const Key('search.submit'),
          height: 56,
          child: FilledButton.icon(
            onPressed: enabled ? onPressed : null,
            icon: const Icon(Icons.search_rounded),
            label: Text(l.searchSubmit),
          ),
        ),
        AnimatedSize(
          duration: motion(context, AppTokens.durMedium),
          curve: AppTokens.curveStandard,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: fade(context, AppTokens.durFast),
            child: enabled
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: AppTokens.spaceMd),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: c.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppTokens.spaceXs + 2),
                        Flexible(
                          child: Text(
                            l.searchNeedCity,
                            style: context.textStyles.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
