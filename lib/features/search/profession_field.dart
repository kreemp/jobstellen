/// "Wunschberuf" field: offline ru/de suggestions from the profession
/// dictionary, recent queries on top.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/professions.dart';
import 'package:jobstellen/features/search/suggestion_panel.dart';
import 'package:jobstellen/features/profession/profession_sheet.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

class ProfessionField extends ConsumerStatefulWidget {
  const ProfessionField({
    super.key,
    required this.controller,
    required this.onSelectionChanged,
    this.onSubmitted,
    this.selection,
  });

  final TextEditingController controller;

  /// The chosen suggestion, or null once the text no longer matches it.
  final ValueChanged<Suggestion?> onSelectionChanged;

  /// Enter pressed while no suggestion is highlighted.
  final VoidCallback? onSubmitted;

  /// A selection set from outside (e.g. a saved search being re-run); applied
  /// whenever it changes. Its label must equal the field text.
  final Suggestion? selection;

  @override
  ConsumerState<ProfessionField> createState() => _ProfessionFieldState();
}

class _ProfessionFieldState extends ConsumerState<ProfessionField> {
  final _focus = FocusNode(debugLabel: 'profession');
  Suggestion? _selected;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
    _selected = widget.selection;
  }

  @override
  void didUpdateWidget(ProfessionField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
    }
    if (!identical(old.selection, widget.selection) &&
        !identical(widget.selection, _selected)) {
      _selected = widget.selection;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    _focus.dispose();
    super.dispose();
  }

  void _onText() {
    final s = _selected;
    if (s != null && widget.controller.text != s.label) _select(null);
  }

  void _select(Suggestion? s) {
    if (identical(s, _selected)) return;
    setState(() => _selected = s);
    widget.onSelectionChanged(s);
  }

  List<Suggestion> _options(TextEditingValue value) {
    final index = ref.read(professionIndexProvider).value;
    final recent = ref.read(settingsProvider).recentQueries;
    final lang = Localizations.localeOf(context).languageCode;
    if (index == null) {
      final q = value.text.trim().toLowerCase();
      return [
        for (final r in recent)
          if (r.toLowerCase().startsWith(q))
            Suggestion(label: r, queryValue: r, recent: true),
      ];
    }
    return [
      for (final s in index.suggest(value.text, recent: recent, uiLang: lang))
        s.recent ? _resolveRecent(index, s, lang) : s,
    ];
  }

  /// Recent queries are stored as German search terms. When one is a
  /// dictionary profession, show it like a dictionary hit (label in the UI
  /// language, profession id kept) but still marked as recent.
  Suggestion _resolveRecent(ProfessionIndex index, Suggestion s, String lang) {
    final hit = index
        .suggest(s.queryValue, uiLang: lang)
        .where((x) => x.professionId != null && x.queryValue == s.queryValue)
        .firstOrNull;
    if (hit == null) return s;
    return Suggestion(
      label: hit.label,
      secondary: hit.secondary,
      queryValue: hit.queryValue,
      professionId: hit.professionId,
      recent: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Start loading the dictionary as soon as the screen shows.
    ref.watch(professionIndexProvider);
    final l = context.l10n;
    final selected = _selected;
    final showsQuery =
        selected != null && selected.queryValue != selected.label;
    return RawAutocomplete<Suggestion>(
      textEditingController: widget.controller,
      focusNode: _focus,
      displayStringForOption: (s) => s.label,
      optionsBuilder: _options,
      onSelected: _select,
      optionsViewBuilder: (context, onSelected, options) =>
          SuggestionPanel<Suggestion>(
            key: const Key('search.professionSuggestions'),
            options: options,
            onSelected: onSelected,
            itemBuilder: (context, s) => SuggestionTile(
              icon: s.recent
                  ? Icons.history_rounded
                  : s.professionId != null
                  ? Icons.work_outline_rounded
                  : Icons.search_rounded,
              accent: s.recent,
              title: s.label,
              subtitle: s.secondary ?? (s.recent ? l.searchRecentQuery : null),
            ),
          ),
      fieldViewBuilder: (context, controller, focus, onFieldSubmitted) =>
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => TextField(
              key: const Key('search.profession'),
              controller: controller,
              focusNode: focus,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) {
                onFieldSubmitted();
                widget.onSubmitted?.call();
              },
              decoration: InputDecoration(
                labelText: l.searchProfessionLabel,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                hintText: l.searchProfessionHint,
                helperText: showsQuery
                    ? l.searchProfessionQueryAs(selected.queryValue)
                    : l.searchProfessionHelper,
                helperMaxLines: 2,
                prefixIcon: const Icon(Icons.work_outline_rounded),
                suffixIcon: controller.text.isEmpty
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (selected?.professionId != null)
                            IconButton(
                              key: const Key('search.professionInfo'),
                              tooltip: l.profAbout,
                              icon: const Icon(Icons.info_outline_rounded),
                              onPressed: () => showProfessionInfo(
                                context,
                                selected!.queryValue,
                              ),
                            ),
                          IconButton(
                            tooltip: l.actionClear,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: controller.clear,
                          ),
                        ],
                      ),
              ),
            ),
          ),
    );
  }
}
