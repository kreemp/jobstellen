/// Saved searches under the search form (up to 10): summary line and the
/// last run; tap runs it, swipe or ✕ removes it. Also the small "новое"
/// badge of a new vacancy.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/features/saved/saved_search_repository.dart';
import 'package:jobstellen/features/saved/saved_searches.dart';
import 'package:jobstellen/features/search/search_filters.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

class SavedSearchesList extends ConsumerWidget {
  const SavedSearchesList({super.key, required this.onRun});

  final ValueChanged<SavedSearch> onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = context.textStyles;
    final list = ref.watch(savedSearchesProvider).value ?? const [];
    return AnimatedSize(
      duration: motion(context, AppTokens.durMedium),
      curve: AppTokens.curveStandard,
      alignment: Alignment.topCenter,
      child: list.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              key: const Key('saved.list'),
              padding: const EdgeInsets.only(top: AppTokens.spaceXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: 20,
                        color: context.palette.star,
                      ),
                      const SizedBox(width: AppTokens.spaceSm),
                      Text(l.savedListTitle, style: t.titleSmall),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  for (final s in list)
                    Dismissible(
                      key: ValueKey('saved.dismiss.${s.id}'),
                      onDismissed: (_) =>
                          ref.read(savedSearchesProvider.notifier).remove(s.id),
                      child: _SavedTile(
                        saved: s,
                        onTap: () => onRun(s),
                        onRemove: () => ref
                            .read(savedSearchesProvider.notifier)
                            .remove(s.id),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _SavedTile extends StatelessWidget {
  const _SavedTile({
    required this.saved,
    required this.onTap,
    required this.onRemove,
  });

  final SavedSearch saved;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final lastRun = saved.lastRunAt;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
      child: Material(
        color: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: AppTokens.brMd,
          side: dark ? BorderSide(color: p.hairline) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('saved.tile.${saved.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceMd,
              AppTokens.spaceSm,
              AppTokens.spaceXs,
              AppTokens.spaceSm,
            ),
            child: Row(
              children: [
                Icon(Icons.history_rounded, size: 20, color: c.primary),
                const SizedBox(width: AppTokens.spaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        searchSummary(l, saved.query),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppTokens.space2xs),
                      Text(
                        lastRun == null
                            ? l.savedNeverRun
                            : l.savedLastRun(
                                DateFormat.yMMMd(l.localeName).format(lastRun),
                              ),
                        style: t.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: Key('saved.remove.${saved.id}'),
                  tooltip: l.savedRemove,
                  onPressed: onRemove,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: c.onSurfaceVariant,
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

/// Small "новое" badge for a vacancy not seen in the earlier runs of the
/// saved search (see `isNewVacancy`).
class NewBadge extends StatelessWidget {
  const NewBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.amber,
        borderRadius: const BorderRadius.all(
          Radius.circular(AppTokens.radiusPill),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceSm,
          vertical: 1,
        ),
        child: Text(
          context.l10n.savedNewBadge,
          style: context.textStyles.labelSmall!.copyWith(
            color: p.onAmber,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
