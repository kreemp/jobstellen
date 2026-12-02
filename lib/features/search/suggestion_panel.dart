/// The floating suggestions list shared by the profession and city fields.
library;

import 'package:flutter/scheduler.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Options view for a [RawAutocomplete]: a raised card under the field that
/// fades in, follows the keyboard highlight and scrolls when long.
class SuggestionPanel<T extends Object> extends StatelessWidget {
  const SuggestionPanel({
    super.key,
    required this.options,
    required this.onSelected,
    required this.itemBuilder,
    this.maxHeight = 340,
  });

  final Iterable<T> options;
  final AutocompleteOnSelected<T> onSelected;
  final Widget Function(BuildContext context, T option) itemBuilder;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.palette;
    final highlighted = AutocompleteHighlightedOption.of(context);
    final list = options.toList(growable: false);
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: Padding(
        padding: const EdgeInsets.only(top: AppTokens.spaceXs),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: fade(context, AppTokens.durFast),
          curve: AppTokens.curveEnter,
          builder: (context, t, child) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, motionEnabled(context) ? (1 - t) * -6 : 0),
              child: child,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? c.surfaceContainerHigh
                  : c.surfaceContainerLowest,
              borderRadius: AppTokens.brMd,
              border: Border.all(color: p.hairline),
              boxShadow: p.raisedShadow,
            ),
            child: ClipRRect(
              borderRadius: AppTokens.brMd,
              child: Material(
                type: MaterialType.transparency,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(AppTokens.spaceXs + 2),
                    itemCount: list.length,
                    itemBuilder: (context, i) => _Row(
                      highlighted: i == highlighted,
                      onTap: () => onSelected(list[i]),
                      child: itemBuilder(context, list[i]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.highlighted,
    required this.onTap,
    required this.child,
  });

  final bool highlighted;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (highlighted) {
      // Keep the keyboard-highlighted row in view.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Scrollable.ensureVisible(context, alignment: 0.5);
        }
      });
    }
    final c = context.colors;
    return AnimatedContainer(
      duration: fade(context, AppTokens.durInstant),
      decoration: BoxDecoration(
        color: highlighted ? c.primaryContainer.withValues(alpha: 0.55) : null,
        borderRadius: AppTokens.brSm,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppTokens.brSm,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd,
            vertical: AppTokens.spaceSm + 2,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// One suggestion: a tinted icon tile, a title and an optional muted
/// second line.
class SuggestionTile extends StatelessWidget {
  const SuggestionTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.accent = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Recent entries get the warm accent tile.
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.textStyles;
    return Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: accent ? c.secondaryContainer : c.surfaceContainer,
            borderRadius: const BorderRadius.all(
              Radius.circular(AppTokens.radiusXs + 2),
            ),
          ),
          child: SizedBox.square(
            dimension: 36,
            child: Icon(
              icon,
              size: 20,
              color: accent ? c.onSecondaryContainer : c.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: AppTokens.spaceMd),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.titleSmall,
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall,
                ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppTokens.spaceSm),
          trailing!,
        ],
      ],
    );
  }
}
