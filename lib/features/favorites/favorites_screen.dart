/// The Favorites tab: saved companies grouped by application status. Each
/// section collapses; a card changes its status, edits its note and is
/// removed by swiping (with undo).
library;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/router.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/features/favorites/favorites_repository.dart';
import 'package:jobstellen/features/results/company_card.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

String applicationStatusLabel(AppLocalizations l, ApplicationStatus s) =>
    switch (s) {
      ApplicationStatus.interested => l.statusInterested,
      ApplicationStatus.applied => l.statusApplied,
      ApplicationStatus.interview => l.statusInterview,
      ApplicationStatus.accepted => l.statusAccepted,
      ApplicationStatus.rejected => l.statusRejected,
    };

/// Accent of a status: its dot and the tint of its pill.
Color applicationStatusColor(BuildContext context, ApplicationStatus s) {
  final p = context.palette;
  final c = context.colors;
  return switch (s) {
    ApplicationStatus.interested => c.onSurfaceVariant,
    ApplicationStatus.applied => c.primary,
    ApplicationStatus.interview => p.amber,
    ApplicationStatus.accepted => p.positive,
    ApplicationStatus.rejected => p.negative,
  };
}

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  final _collapsed = <ApplicationStatus>{};
  bool _wasVisible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The tab stays alive while hidden; its tickers are off then. Refresh
    // stale entries once each time the tab becomes visible.
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && !_wasVisible) {
      Future.microtask(() {
        if (mounted) ref.read(favoritesProvider.notifier).refreshStale();
      });
    }
    _wasVisible = visible;
  }

  void _remove(Favorite f) {
    final l = context.l10n;
    final notifier = ref.read(favoritesProvider.notifier);
    notifier.remove(f.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.favoriteRemoved(f.company.name)),
          action: SnackBarAction(
            label: l.actionUndo,
            onPressed: () => notifier.restore(f),
          ),
        ),
      );
  }

  Future<void> _editNote(Favorite f) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(initial: f.note, name: f.company.name),
    );
    if (note == null || !mounted) return;
    await ref.read(favoritesProvider.notifier).setNote(f.id, note);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final favorites = ref.watch(favoritesProvider);
    final refreshing = ref.watch(favoritesRefreshingProvider);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l.favoritesTitle),
        bottom: refreshing
            ? PreferredSize(
                preferredSize: const Size.fromHeight(24),
                child: _RefreshingHint(text: l.favoritesRefreshing),
              )
            : null,
      ),
      body: favorites.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(l.noData)),
        data: (list) => list.isEmpty ? const _EmptyState() : _buildList(list),
      ),
    );
  }

  Widget _buildList(List<Favorite> list) {
    final entries = <Widget>[];
    for (final status in ApplicationStatus.values) {
      final items = [
        for (final f in list)
          if (f.status == status) f,
      ]..sort((a, b) => b.statusChangedAt.compareTo(a.statusChangedAt));
      if (items.isEmpty) continue;
      final collapsed = _collapsed.contains(status);
      entries.add(
        _SectionHeader(
          key: ValueKey('favorites.header.${status.name}'),
          status: status,
          count: items.length,
          collapsed: collapsed,
          onToggle: () => setState(() {
            if (!_collapsed.remove(status)) _collapsed.add(status);
          }),
        ),
      );
      if (!collapsed) {
        for (final f in items) {
          entries.add(
            _FavoriteTile(
              key: ValueKey('favorites.item.${f.id}'),
              favorite: f,
              onRemove: () => _remove(f),
              onEditNote: () => _editNote(f),
            ),
          );
        }
      }
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceSm,
            AppTokens.spaceLg,
            AppTokens.space2xl,
          ),
          children: entries,
        ),
      ),
    );
  }
}

class _RefreshingHint extends StatelessWidget {
  const _RefreshingHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const LinearProgressIndicator(minHeight: 2),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
          child: Text(text, style: context.textStyles.labelSmall),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    return Center(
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
                  Icons.favorite_border_rounded,
                  size: 32,
                  color: c.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: AppTokens.spaceLg),
            Text(
              l.favoritesEmptyTitle,
              textAlign: TextAlign.center,
              style: context.textStyles.titleMedium,
            ),
            const SizedBox(height: AppTokens.spaceSm),
            Text(
              l.favoritesEmptyBody,
              textAlign: TextAlign.center,
              style: context.textStyles.bodyMedium!.copyWith(
                color: c.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    super.key,
    required this.status,
    required this.count,
    required this.collapsed,
    required this.onToggle,
  });

  final ApplicationStatus status;
  final int count;
  final bool collapsed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final label = applicationStatusLabel(l, status);
    return Semantics(
      button: true,
      expanded: !collapsed,
      label: '$label, $count',
      excludeSemantics: true,
      onTap: onToggle,
      child: InkWell(
        borderRadius: AppTokens.brMd,
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppTokens.spaceMd,
            horizontal: AppTokens.spaceXs,
          ),
          child: Row(
            children: [
              _StatusDot(status: status),
              const SizedBox(width: AppTokens.spaceSm),
              Text(label, style: context.textStyles.titleSmall),
              const SizedBox(width: AppTokens.spaceSm),
              Text(
                '$count',
                style: context.textStyles.labelLarge!.copyWith(
                  color: context.colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              AnimatedRotation(
                turns: collapsed ? -0.25 : 0,
                duration: motion(context, AppTokens.durMedium),
                child: Icon(
                  Icons.expand_more_rounded,
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});

  final ApplicationStatus status;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: applicationStatusColor(context, status),
      shape: BoxShape.circle,
    ),
  );
}

class _FavoriteTile extends ConsumerWidget {
  const _FavoriteTile({
    super.key,
    required this.favorite,
    required this.onRemove,
    required this.onEditNote,
  });

  final Favorite favorite;
  final VoidCallback onRemove;
  final VoidCallback onEditNote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = context.colors;
    final f = favorite;
    final date = DateFormat.yMMMd(l.localeName).format(f.statusChangedAt);
    return Dismissible(
      key: ValueKey('favorites.dismiss.${f.id}'),
      onDismissed: (_) => onRemove(),
      background: _SwipeBackground(alignment: Alignment.centerLeft),
      secondaryBackground: _SwipeBackground(alignment: Alignment.centerRight),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: AppTokens.brLg,
            boxShadow: context.palette.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CompanyCard(
                f.company,
                compact: true,
                hero: false,
                onTap: () =>
                    context.push(AppRoutes.favoriteCompany(f.company.id)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.spaceMd,
                  0,
                  AppTokens.spaceMd,
                  AppTokens.spaceMd,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _StatusMenu(
                          status: f.status,
                          onSelected: (s) => ref
                              .read(favoritesProvider.notifier)
                              .setStatus(f.id, s),
                        ),
                        const SizedBox(width: AppTokens.spaceSm),
                        Expanded(
                          child: Text(
                            l.statusChangedOn(date),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textStyles.bodySmall!.copyWith(
                              color: c.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceXs),
                    _NoteLine(note: f.note, onTap: onEditNote),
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

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({required this.alignment});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.errorContainer,
          borderRadius: AppTokens.brLg,
        ),
        child: Align(
          alignment: alignment,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceXl),
            child: Icon(
              Icons.delete_outline_rounded,
              color: c.onErrorContainer,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusMenu extends StatelessWidget {
  const _StatusMenu({required this.status, required this.onSelected});

  final ApplicationStatus status;
  final ValueChanged<ApplicationStatus> onSelected;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final color = applicationStatusColor(context, status);
    return PopupMenuButton<ApplicationStatus>(
      key: const Key('favorites.statusMenu'),
      tooltip: l.statusLabel,
      initialValue: status,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final s in ApplicationStatus.values)
          PopupMenuItem(
            value: s,
            child: Row(
              children: [
                _StatusDot(status: s),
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
            AppTokens.spaceXs + 2,
            AppTokens.spaceSm,
            AppTokens.spaceXs + 2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                applicationStatusLabel(l, status),
                style: context.textStyles.labelMedium!.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Icon(Icons.arrow_drop_down_rounded, size: 18, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoteLine extends StatelessWidget {
  const _NoteLine({required this.note, required this.onTap});

  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    final empty = note.isEmpty;
    return InkWell(
      key: const Key('favorites.note'),
      borderRadius: AppTokens.brMd,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              empty ? Icons.note_add_outlined : Icons.sticky_note_2_outlined,
              size: 16,
              color: c.primary,
            ),
            const SizedBox(width: AppTokens.spaceSm),
            Expanded(
              child: Text(
                empty ? l.favoriteNote : note,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: context.textStyles.bodySmall!.copyWith(
                  color: empty ? c.primary : c.onSurface,
                  fontWeight: empty ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.initial, required this.name});

  final String initial;
  final String name;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(widget.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      content: SizedBox(
        width: 420,
        child: TextField(
          key: const Key('favorites.noteField'),
          controller: _controller,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: maxNoteLength,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l.favoriteNote,
            hintText: l.favoriteNoteHint,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.actionCancel),
        ),
        FilledButton(
          key: const Key('favorites.noteSave'),
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l.actionSave),
        ),
      ],
    );
  }
}
