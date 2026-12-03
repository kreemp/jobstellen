/// The collapsible "Фильтры" block of the search form: start year and the
/// searcher's certificate.
library;

import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/search/search_filters.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

class SearchFiltersPanel extends StatefulWidget {
  const SearchFiltersPanel({
    super.key,
    required this.value,
    required this.onChanged,
    this.now,
  });

  final SearchFilters value;
  final ValueChanged<SearchFilters> onChanged;

  /// Clock for the offered years (tests).
  final DateTime? now;

  @override
  State<SearchFiltersPanel> createState() => _SearchFiltersPanelState();
}

class _SearchFiltersPanelState extends State<SearchFiltersPanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final v = widget.value;
    final summary = v.summary;
    final header = Semantics(
      button: true,
      expanded: _open,
      child: InkWell(
        key: const Key('search.filters'),
        borderRadius: AppTokens.brMd,
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
          child: Row(
            children: [
              Icon(Icons.tune_rounded, size: 20, color: c.primary),
              const SizedBox(width: AppTokens.spaceSm),
              Text(l.filterTitle, style: t.titleSmall),
              const SizedBox(width: AppTokens.spaceSm),
              Expanded(
                child: Text(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall!.copyWith(
                    color: c.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AnimatedRotation(
                turns: _open ? 0.5 : 0,
                duration: motion(context, AppTokens.durMedium),
                curve: AppTokens.curveStandard,
                child: Icon(
                  Icons.expand_more_rounded,
                  color: _open ? c.primary : c.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        AnimatedSize(
          duration: motion(context, AppTokens.durMedium),
          curve: AppTokens.curveStandard,
          alignment: Alignment.topCenter,
          child: _open
              ? _Controls(
                  value: v,
                  onChanged: widget.onChanged,
                  now: widget.now,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.value, required this.onChanged, this.now});

  final SearchFilters value;
  final ValueChanged<SearchFilters> onChanged;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final years = startYearOptions(now);
    final chosenYear = value.startYear;
    if (chosenYear != null && !years.contains(chosenYear)) {
      years.add(chosenYear);
    }
    Widget chip(Key key, String label, bool selected, VoidCallback onTap) =>
        ChoiceChip(
          key: key,
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) => onTap(),
        );
    Widget wrap(List<Widget> children) => Wrap(
      spacing: AppTokens.spaceSm,
      runSpacing: AppTokens.spaceSm,
      children: children,
    );
    return Padding(
      padding: const EdgeInsets.only(
        top: AppTokens.spaceSm,
        bottom: AppTokens.spaceSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.filterStartLabel, style: t.labelLarge),
          const SizedBox(height: AppTokens.spaceSm),
          wrap([
            chip(
              const Key('search.filterYear.any'),
              l.filterStartAny,
              chosenYear == null,
              () => onChanged(SearchFilters(mySchool: value.mySchool)),
            ),
            for (final y in years)
              chip(
                Key('search.filterYear.$y'),
                '$y',
                chosenYear == y,
                () => onChanged(
                  SearchFilters(startYear: y, mySchool: value.mySchool),
                ),
              ),
          ]),
          const SizedBox(height: AppTokens.spaceLg),
          Text(l.filterSchoolLabel, style: t.labelLarge),
          const SizedBox(height: AppTokens.spaceSm),
          wrap([
            chip(
              const Key('search.filterSchool.any'),
              l.filterSchoolAny,
              value.mySchool == null,
              () => onChanged(SearchFilters(startYear: chosenYear)),
            ),
            for (final s in SchoolLevel.values)
              chip(
                Key('search.filterSchool.${s.name}'),
                schoolLevelLabel(s),
                value.mySchool == s,
                () => onChanged(
                  SearchFilters(startYear: chosenYear, mySchool: s),
                ),
              ),
          ]),
          const SizedBox(height: AppTokens.spaceMd),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: c.onSurfaceVariant,
              ),
              const SizedBox(width: AppTokens.spaceXs + 2),
              Expanded(child: Text(l.filterHint, style: t.bodySmall)),
            ],
          ),
        ],
      ),
    );
  }
}
