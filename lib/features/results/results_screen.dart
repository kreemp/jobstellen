/// Results: the query summary, sort and list/map switch on top; companies
/// with vacancies first, then the collapsible "Инициативная заявка" block.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/search_service.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/hidden/hidden_companies.dart';
import 'package:jobstellen/features/hidden/hidden_screen.dart';
import 'package:jobstellen/features/results/company_card.dart';
import 'package:jobstellen/features/results/results_map.dart';
import 'package:jobstellen/features/results/skeleton.dart';
import 'package:jobstellen/features/saved/saved_searches.dart';
import 'package:jobstellen/features/search/search_filters.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// At most this many cards cascade in; the rest appear at once.
const _maxStaggered = 10;

/// A card first built later than this after its result set arrived (for
/// example scrolled into view) appears at once: the cascade is an entrance,
/// not a scroll effect.
const _staggerWindow = Duration(milliseconds: 600);

/// Entrance of one card: fade plus a 12 px rise.
const _entranceDuration = Duration(milliseconds: 360);
const _entranceRise = 12.0;

enum ResultsView { list, map }

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key});

  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  ResultsView _view = ResultsView.list;

  /// Null: follow the result set (collapsed when `initiativeUnmatched`).
  bool? _initiativeExpanded;
  bool _loadingMore = false;
  bool _scrolled = false;
  final _scroll = ScrollController();

  /// Cascade bookkeeping: which cards take part (id → position), when the
  /// cascade started, and which cards already made their entrance.
  Map<String, int>? _cascade;
  final _cascadeClock = Stopwatch();
  final _entered = <String>{};

  @override
  void initState() {
    super.initState();
    _cascadeClock.start();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onResults(
    AsyncValue<SearchOutcome?>? prev,
    AsyncValue<SearchOutcome?> next,
  ) {
    final value = next.value;
    if (next.isLoading || next.hasError || value == null) return;
    final newSearch = prev == null || prev.isLoading || prev.hasError;
    final resorted = !newSearch && prev.value?.sort != value.sort;
    if (newSearch) _initiativeExpanded = null;
    if (newSearch || resorted) {
      _restartCascade(null);
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } else if ((prev.value?.initiativePending ?? false) &&
        !value.initiativePending &&
        (_initiativeExpanded ?? !value.initiativeUnmatched)) {
      // The late initiative cascades in under its header.
      _restartCascade(value.initiative.map((c) => c.id));
    }
  }

  /// [ids] take part in the next cascade; null: the first cards of the list
  /// as it is next built.
  void _restartCascade(Iterable<String>? ids) {
    _entered.removeAll(ids ?? _entered.toList());
    _cascade = ids == null
        ? null
        : {for (final (i, id) in ids.take(_maxStaggered).indexed) id: i};
    _cascadeClock
      ..reset()
      ..start();
  }

  /// Position of [id] in the running cascade, or null to show it at once.
  int? _cascadeIndex(String id) {
    if (!motionEnabled(context) || _entered.contains(id)) return null;
    if (_cascadeClock.elapsed > _staggerWindow) return null;
    return _cascade?[id];
  }

  void _toggleInitiative(SearchOutcome outcome, bool expanded) {
    setState(() {
      _initiativeExpanded = !expanded;
      if (!expanded) {
        _restartCascade(outcome.initiative.map((c) => c.id));
      }
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      await ref.read(searchControllerProvider.notifier).loadMore();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(context.l10n.loadMoreFailed)));
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _retry() {
    final q = ref.read(lastQueryProvider);
    if (q == null) return;
    unawaited(ref.read(searchControllerProvider.notifier).search(q));
  }

  void _editSearch() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.search);
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    final scrolled = n.metrics.pixels > 2;
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(searchControllerProvider, _onResults);
    // Keeps the "new" markers of saved searches running.
    ref.listen(newVacancyKeysProvider, (_, _) {});
    final async = ref.watch(searchControllerProvider);
    final query = ref.watch(lastQueryProvider);
    final l = context.l10n;
    final raw = async.isLoading || async.hasError ? null : async.value;
    final outcome = raw == null
        ? null
        : withoutHidden(raw, ref.watch(hiddenListProvider));
    final hiddenHere = raw == null || outcome == null
        ? 0
        : raw.withVacancies.length +
              raw.initiative.length -
              outcome.withVacancies.length -
              outcome.initiative.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = constraints.maxWidth >= 600
            ? AppTokens.gutterWide
            : AppTokens.gutter;
        final inset = math.max(
          gutter,
          (constraints.maxWidth - AppTokens.maxContentWidth) / 2,
        );

        final String kind;
        final Widget body;
        if (async.isLoading) {
          kind = 'loading';
          body = _Loading(inset: inset);
        } else if (async.hasError) {
          kind = 'error';
          body = _MessageState(
            icon: Icons.cloud_off_rounded,
            title: l.searchFailedTitle,
            body: async.error is SearchFailed
                ? l.searchFailedBody
                : l.errorGeneric,
            action: query == null
                ? null
                : FilledButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(l.actionRetry),
                  ),
          );
        } else if (outcome == null) {
          kind = 'none';
          body = _MessageState(
            icon: Icons.travel_explore_rounded,
            title: l.resultsTitle,
            body: l.resultsNoSearch,
          );
        } else if (outcome.withVacancies.isEmpty &&
            outcome.initiative.isEmpty &&
            !outcome.initiativePending) {
          kind = 'empty';
          body = _MessageState(
            illustration: const _EmptyIllustration(),
            title: l.emptyResultsTitle,
            body: hiddenHere > 0
                ? '${l.emptyResultsBody}\n${l.hiddenInResults(hiddenHere)}'
                : l.emptyResultsBody,
            banners: _failedSources(outcome),
            action: OutlinedButton.icon(
              onPressed: _editSearch,
              icon: const Icon(Icons.tune_rounded),
              label: Text(l.emptyResultsAction),
            ),
          );
        } else if (_view == ResultsView.map) {
          kind = 'map';
          body = ResultsMap(
            companies: [...outcome.withVacancies, ...outcome.initiative],
          );
        } else {
          kind = 'list';
          body = NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: _buildList(outcome, inset, hiddenHere),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(l.resultsTitle),
            titleSpacing: Navigator.of(context).canPop() ? 0 : AppTokens.gutter,
            actions: [
              _ViewToggle(
                value: _view,
                onChanged: (v) => setState(() {
                  _view = v;
                  _scrolled = false;
                }),
              ),
              SizedBox(width: gutter - AppTokens.spaceXs),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SummaryBar(
                inset: inset,
                query: query,
                outcome: outcome,
                loading: async.isLoading,
                elevated: _scrolled && kind == 'list',
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: fade(context, AppTokens.durMedium),
                  switchInCurve: AppTokens.curveStandard,
                  switchOutCurve: AppTokens.curveStandard,
                  transitionBuilder: (child, animation) {
                    final faded = FadeTransition(
                      opacity: animation,
                      child: child,
                    );
                    if (!motionEnabled(context)) return faded;
                    return ScaleTransition(
                      scale: animation.drive(Tween(begin: 0.985, end: 1)),
                      child: faded,
                    );
                  },
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  child: KeyedSubtree(key: ValueKey(kind), child: body),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<SourceKind> _failedSources(SearchOutcome o) => [
    for (final s in SourceKind.values)
      if (o.status[s] == SourceStatus.failed) s,
  ];

  Widget _buildList(SearchOutcome outcome, double inset, int hiddenHere) {
    final newKeys = ref.watch(newVacancyKeysProvider);
    final vacancies = outcome.withVacancies;
    final initiative = outcome.initiative;
    final expanded = _initiativeExpanded ?? !outcome.initiativeUnmatched;
    _cascade ??= {
      for (final (i, c) in [
        ...vacancies.take(_maxStaggered),
        if (expanded) ...initiative.take(_maxStaggered),
      ].take(_maxStaggered).indexed)
        c.id: i,
    };
    final failed = _failedSources(outcome);
    final mq = MediaQuery.of(context);

    Widget card(Company c) => Padding(
      key: ValueKey(c.id),
      padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
      child: _CascadeCard(
        company: c,
        index: _cascadeIndex(c.id),
        newCount: newVacancyCount(c, newKeys),
        onEntered: _entered.add,
        onTap: () => context.push(AppRoutes.company(c.id)),
        onLongPress: () => hideCompanyWithUndo(context, ref, c),
      ),
    );

    EdgeInsets pad({double top = 0, double bottom = 0}) =>
        EdgeInsets.fromLTRB(inset, top, inset, bottom);

    return CustomScrollView(
      key: const PageStorageKey('results.list'),
      controller: _scroll,
      slivers: [
        if (failed.isNotEmpty)
          SliverPadding(
            padding: pad(top: AppTokens.spaceSm),
            sliver: SliverList.list(
              children: [for (final s in failed) _SourceBanner(source: s)],
            ),
          ),
        SliverPadding(
          padding: pad(top: AppTokens.spaceMd),
          sliver: SliverList.builder(
            itemCount: vacancies.length,
            itemBuilder: (context, i) => card(vacancies[i]),
          ),
        ),
        if (initiative.isNotEmpty || outcome.initiativePending)
          SliverPadding(
            padding: pad(
              top: vacancies.isEmpty ? 0 : AppTokens.spaceMd,
              bottom: AppTokens.spaceMd,
            ),
            sliver: SliverToBoxAdapter(
              child: AnimatedSwitcher(
                duration: fade(context, AppTokens.durMedium),
                switchInCurve: AppTokens.curveStandard,
                switchOutCurve: AppTokens.curveStandard,
                child: outcome.initiativePending
                    ? const _InitiativePendingHeader()
                    : _InitiativeHeader(
                        count: initiative.length,
                        unmatched: outcome.initiativeUnmatched,
                        expanded: expanded,
                        onTap: () => _toggleInitiative(outcome, expanded),
                      ),
              ),
            ),
          ),
        if (initiative.isNotEmpty && expanded)
          SliverPadding(
            padding: pad(),
            sliver: SliverList.builder(
              itemCount: initiative.length,
              itemBuilder: (context, i) => card(initiative[i]),
            ),
          ),
        if (outcome.canLoadMore)
          SliverPadding(
            padding: pad(top: AppTokens.spaceSm),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: _LoadMoreButton(
                  loading: _loadingMore,
                  onPressed: _loadMore,
                ),
              ),
            ),
          ),
        if (hiddenHere > 0)
          SliverPadding(
            padding: pad(top: AppTokens.spaceSm),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: TextButton.icon(
                  key: const Key('results.hidden'),
                  onPressed: () => context.push(AppRoutes.hidden),
                  icon: const Icon(Icons.visibility_off_outlined, size: 18),
                  label: Text(context.l10n.hiddenInResults(hiddenHere)),
                ),
              ),
            ),
          ),
        SliverPadding(
          padding: EdgeInsets.only(
            bottom: AppTokens.space2xl + mq.padding.bottom,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

/// "Koch · Hamburg · 25 км · Оба", the company count and the sort menu.
class _SummaryBar extends ConsumerWidget {
  const _SummaryBar({
    required this.inset,
    required this.query,
    required this.outcome,
    required this.loading,
    required this.elevated,
  });

  final double inset;
  final SearchQuery? query;
  final SearchOutcome? outcome;
  final bool loading;
  final bool elevated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final q = query;
    final o = outcome;
    final profession = (q?.keyword?.trim().isNotEmpty ?? false)
        ? q!.keyword!.trim()
        : l.resultsAnyProfession;
    final filters = q == null ? '' : filtersSummary(q.startYear, q.mySchool);
    final String? status = loading
        ? l.resultsLoading
        : o == null
        ? null
        : l.resultsCount(o.withVacancies.length + o.initiative.length);

    return AnimatedContainer(
      duration: fade(context, AppTokens.durFast),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(
          bottom: BorderSide(
            color: elevated ? context.palette.hairline : Colors.transparent,
          ),
        ),
      ),
      padding: EdgeInsets.fromLTRB(inset, 0, inset, AppTokens.spaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (q != null)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: profession,
                    style: TextStyle(color: c.onSurface),
                  ),
                  TextSpan(
                    text:
                        ' · ${q.city.name} · ${l.radiusKm(q.radiusKm)}'
                        ' · ${typeFilterLabel(l, q.types)}'
                        '${filters.isEmpty ? '' : ' · $filters'}',
                    style: TextStyle(
                      color: c.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.titleMedium,
            ),
          LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: fade(context, AppTokens.durFast),
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, ?current],
                    ),
                    child: Text(
                      status ?? '',
                      key: ValueKey(status),
                      style: t.bodySmall,
                    ),
                  ),
                ),
                if (q != null) ...[
                  _SaveSearchButton(
                    query: q,
                    withLabel:
                        constraints.maxWidth >=
                        _SaveSearchButton.labelFromWidth,
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                ],
                _SortMenu(
                  value: o?.sort ?? SortMode.rating,
                  enabled: o != null,
                  onSelected: (m) =>
                      ref.read(searchControllerProvider.notifier).setSort(m),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "☆ Сохранить поиск", or "★ Сохранено" (tap removes it) when the query
/// is a saved search. Icon only on narrow windows.
class _SaveSearchButton extends ConsumerWidget {
  const _SaveSearchButton({required this.query, required this.withLabel});

  final SearchQuery query;
  final bool withLabel;

  /// Row width from which the button shows its text next to the star.
  static const labelFromWidth = 440.0;

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(savedSearchesProvider.notifier);
    final saved = ref.read(activeSavedSearchProvider);
    if (saved != null) {
      await notifier.remove(saved.id);
    } else {
      await notifier.save(query);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved != null ? l.savedRemovedSnack : l.savedSavedSnack,
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = context.colors;
    final t = context.textStyles;
    final saved = ref.watch(activeSavedSearchProvider);
    final available = ref.watch(savedSearchesProvider).hasValue;
    final isSaved = saved != null;
    final label = isSaved ? l.savedSaved : l.savedSave;
    return Tooltip(
      message: isSaved ? l.savedRemoveTooltip : l.savedSave,
      child: Semantics(
        button: true,
        toggled: isSaved,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          key: const Key('results.save'),
          customBorder: const StadiumBorder(),
          onTap: available ? () => _toggle(context, ref) : null,
          child: AnimatedContainer(
            duration: fade(context, AppTokens.durFast),
            padding: EdgeInsets.symmetric(
              horizontal: withLabel ? AppTokens.spaceMd : AppTokens.spaceSm,
              vertical: AppTokens.spaceSm - 1,
            ),
            decoration: BoxDecoration(
              color: isSaved ? c.primaryContainer : c.surfaceContainerHigh,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppTokens.radiusPill),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isSaved ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 18,
                  color: isSaved ? context.palette.star : c.primary,
                ),
                if (withLabel) ...[
                  const SizedBox(width: AppTokens.spaceXs + 2),
                  Text(
                    label,
                    style: t.labelMedium!.copyWith(
                      color: isSaved ? c.onPrimaryContainer : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({
    required this.value,
    required this.enabled,
    required this.onSelected,
  });

  final SortMode value;
  final bool enabled;
  final ValueChanged<SortMode> onSelected;

  static IconData _icon(SortMode m) => switch (m) {
    SortMode.rating => Icons.star_rounded,
    SortMode.distance => Icons.near_me_rounded,
    SortMode.date => Icons.schedule_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    final t = context.textStyles;
    return PopupMenuButton<SortMode>(
      key: const Key('results.sort'),
      enabled: enabled,
      initialValue: value,
      tooltip: l.sortLabel,
      position: PopupMenuPosition.under,
      popUpAnimationStyle: motionEnabled(context)
          ? null
          : const AnimationStyle(duration: reducedFadeLimit),
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final m in SortMode.values)
          PopupMenuItem(
            value: m,
            child: Row(
              children: [
                Icon(
                  _icon(m),
                  size: 20,
                  color: m == SortMode.rating
                      ? context.palette.star
                      : c.primary,
                ),
                const SizedBox(width: AppTokens.spaceMd),
                Expanded(child: Text(sortModeLabel(l, m))),
                if (m == value) ...[
                  const SizedBox(width: AppTokens.spaceMd),
                  Icon(Icons.check_rounded, size: 18, color: c.primary),
                ],
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.5,
          duration: fade(context, AppTokens.durFast),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.surfaceContainerHigh,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppTokens.radiusPill),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceMd,
                AppTokens.spaceSm - 1,
                AppTokens.spaceSm,
                AppTokens.spaceSm - 1,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert_rounded, size: 18, color: c.primary),
                  const SizedBox(width: AppTokens.spaceXs + 2),
                  Text(sortModeLabel(l, value), style: t.labelMedium),
                  const SizedBox(width: AppTokens.space2xs),
                  Icon(
                    Icons.arrow_drop_down_rounded,
                    size: 20,
                    color: c.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A two-way pill switch; the selected thumb slides between the icons.
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.value, required this.onChanged});

  final ResultsView value;
  final ValueChanged<ResultsView> onChanged;

  static const _slot = 44.0;
  static const _height = 36.0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    final isMap = value == ResultsView.map;
    Widget slot(ResultsView v, IconData icon, String label) {
      final selected = v == value;
      return Tooltip(
        message: label,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkWell(
            key: Key(
              v == ResultsView.list ? 'results.viewList' : 'results.viewMap',
            ),
            customBorder: const StadiumBorder(),
            onTap: selected ? null : () => onChanged(v),
            child: SizedBox(
              width: _slot,
              height: _height,
              child: Center(
                child: TweenAnimationBuilder<Color?>(
                  tween: ColorTween(
                    end: selected ? c.onPrimary : c.onSurfaceVariant,
                  ),
                  duration: fade(context, AppTokens.durFast),
                  builder: (context, color, _) =>
                      Icon(icon, size: 20, color: color),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surfaceContainerHigh,
          borderRadius: const BorderRadius.all(
            Radius.circular(AppTokens.radiusPill),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Stack(
            children: [
              AnimatedAlign(
                alignment: isMap ? Alignment.centerRight : Alignment.centerLeft,
                duration: motion(context, AppTokens.durMedium),
                curve: AppTokens.curveSpring,
                child: Container(
                  width: _slot,
                  height: _height,
                  decoration: BoxDecoration(
                    color: c.primary,
                    borderRadius: const BorderRadius.all(
                      Radius.circular(AppTokens.radiusPill),
                    ),
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    slot(
                      ResultsView.list,
                      Icons.view_agenda_rounded,
                      l.viewList,
                    ),
                    slot(ResultsView.map, Icons.map_rounded, l.viewMap),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// List parts
// ---------------------------------------------------------------------------

/// A card that cascades in when [index] is set (40 ms × index delay, fade
/// and a 12 px rise) and reports when its entrance has started.
class _CascadeCard extends StatefulWidget {
  const _CascadeCard({
    required this.company,
    required this.index,
    required this.newCount,
    required this.onEntered,
    required this.onTap,
    this.onLongPress,
  });

  final Company company;
  final int? index;
  final int newCount;
  final ValueChanged<String> onEntered;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  State<_CascadeCard> createState() => _CascadeCardState();
}

class _CascadeCardState extends State<_CascadeCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double> _t = kAlwaysCompleteAnimation;
  Duration _delay = Duration.zero;

  @override
  void initState() {
    super.initState();
    final index = widget.index;
    if (index == null) return;
    _delay = AppTokens.durStagger * index;
    final total = _delay + _entranceDuration;
    final controller = AnimationController(vsync: this, duration: total);
    _controller = controller;
    _t = CurvedAnimation(
      parent: controller,
      curve: Interval(
        _delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: AppTokens.curveEnter,
      ),
    );
    controller.forward();
    widget.onEntered(widget.company.id);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = CompanyCard(
      widget.company,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      newCount: widget.newCount,
      animateStars: _controller != null,
      starDelay: _delay + AppTokens.durFast,
    );
    if (_controller == null) return card;
    return AnimatedBuilder(
      animation: _t,
      child: card,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _t.value) * _entranceRise),
          child: child,
        ),
      ),
    );
  }
}

class _SourceBanner extends StatelessWidget {
  const _SourceBanner({required this.source});

  final SourceKind source;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.secondaryContainer,
          borderRadius: AppTokens.brMd,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd + 2,
            vertical: AppTokens.spaceMd - 2,
          ),
          child: Row(
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 20,
                color: c.onSecondaryContainer,
              ),
              const SizedBox(width: AppTokens.spaceMd),
              Expanded(
                child: Text(
                  sourceFailedLabel(context.l10n, source),
                  style: context.textStyles.bodySmall!.copyWith(
                    color: c.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InitiativeHeader extends StatelessWidget {
  const _InitiativeHeader({
    required this.count,
    required this.unmatched,
    required this.expanded,
    required this.onTap,
  });

  final int count;
  final bool unmatched;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final p = context.palette;
    final c = context.colors;
    return Semantics(
      expanded: expanded,
      child: Material(
        key: const Key('results.initiativeHeader'),
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppTokens.brLg,
          side: BorderSide(color: p.hairline, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.spaceMd + 2),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.initiativeContainer,
                    borderRadius: AppTokens.brSm,
                  ),
                  child: Icon(
                    Icons.storefront_outlined,
                    size: 22,
                    color: p.initiative,
                  ),
                ),
                const SizedBox(width: AppTokens.spaceMd + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.initiativeHeader(count), style: t.titleMedium),
                      const SizedBox(height: AppTokens.space2xs),
                      Text(
                        unmatched ? l.initiativeUnmatched : l.initiativeExplain,
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppTokens.spaceSm),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: motion(context, AppTokens.durMedium),
                  curve: AppTokens.curveStandard,
                  child: Icon(
                    Icons.expand_more_rounded,
                    color: expanded ? c.primary : c.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown while the companies without vacancies are still being searched.
class _InitiativePendingHeader extends StatelessWidget {
  const _InitiativePendingHeader();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final p = context.palette;
    final c = context.colors;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        key: const Key('results.initiativePending'),
        decoration: BoxDecoration(
          borderRadius: AppTokens.brLg,
          border: Border.all(color: p.hairline, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceMd + 2),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.initiativeContainer,
                  borderRadius: AppTokens.brSm,
                ),
                child: Icon(
                  Icons.storefront_outlined,
                  size: 22,
                  color: p.initiative,
                ),
              ),
              const SizedBox(width: AppTokens.spaceMd + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.initiativeTitle, style: t.titleMedium),
                    const SizedBox(height: AppTokens.space2xs),
                    Text(l.initiativeSearching, style: t.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              SizedBox.square(
                dimension: 20,
                // A spinning indicator is motion; reduced motion gets a
                // static hourglass instead.
                child: motionEnabled(context)
                    ? const CircularProgressIndicator(strokeWidth: 2.2)
                    : Icon(
                        Icons.hourglass_empty_rounded,
                        size: 20,
                        color: c.onSurfaceVariant,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadMoreButton extends StatelessWidget {
  const _LoadMoreButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: const Key('results.loadMore'),
      onPressed: loading ? null : onPressed,
      icon: AnimatedSwitcher(
        duration: fade(context, AppTokens.durFast),
        child: loading
            ? const SizedBox.square(
                key: ValueKey('busy'),
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            : const Icon(Icons.expand_more_rounded, key: ValueKey('idle')),
      ),
      label: Text(context.l10n.loadMore),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading, empty and error states
// ---------------------------------------------------------------------------

class _Loading extends StatelessWidget {
  const _Loading({required this.inset});

  final double inset;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.resultsLoading,
      liveRegion: true,
      child: ExcludeSemantics(
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(inset, AppTokens.spaceMd, inset, 0),
          child: const SkeletonList(),
        ),
      ),
    );
  }
}

/// Centered icon (or [illustration]), title, text and an optional action.
class _MessageState extends StatelessWidget {
  const _MessageState({
    this.icon,
    this.illustration,
    required this.title,
    required this.body,
    this.action,
    this.banners = const [],
  });

  final IconData? icon;
  final Widget? illustration;
  final String title;
  final String body;
  final Widget? action;
  final List<SourceKind> banners;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.textStyles;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(AppTokens.spaceXl),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - AppTokens.space3xl),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final s in banners) _SourceBanner(source: s),
                  if (banners.isNotEmpty)
                    const SizedBox(height: AppTokens.spaceLg),
                  illustration ??
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: c.primaryContainer,
                          borderRadius: AppTokens.brLg,
                        ),
                        child: Icon(
                          icon,
                          size: 34,
                          color: c.onPrimaryContainer,
                        ),
                      ),
                  const SizedBox(height: AppTokens.spaceXl),
                  Text(title, textAlign: TextAlign.center, style: t.titleLarge),
                  const SizedBox(height: AppTokens.spaceSm),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: t.bodyMedium!.copyWith(color: c.onSurfaceVariant),
                  ),
                  if (action != null) ...[
                    const SizedBox(height: AppTokens.spaceXl),
                    action!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Nothing here": a magnifier over a soft disc with a map pin satellite and
/// an amber spark, in the app palette.
class _EmptyIllustration extends StatelessWidget {
  const _EmptyIllustration();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.palette;
    return ExcludeSemantics(
      child: SizedBox(
        width: 148,
        height: 120,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Faint outer ring: the search radius.
            Positioned(
              left: 14,
              top: 0,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: p.hairline, width: 2),
                ),
              ),
            ),
            Positioned(
              left: 34,
              top: 20,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.search_off_rounded,
                  size: 38,
                  color: c.onPrimaryContainer,
                ),
              ),
            ),
            Positioned(
              right: 4,
              bottom: 10,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  shape: BoxShape.circle,
                  boxShadow: p.cardShadow,
                ),
                child: Icon(
                  Icons.location_on_rounded,
                  size: 20,
                  color: c.primary,
                ),
              ),
            ),
            Positioned(
              left: 18,
              top: 16,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: p.amber,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              left: 6,
              bottom: 22,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: p.amber.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
