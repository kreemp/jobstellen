/// One vacancy on the company page: type, title, dates, flags; the full
/// (German) description unfolds on tap. The link opens the original ad.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/features/company/share.dart';
import 'package:jobstellen/features/profession/profession_name.dart';
import 'package:jobstellen/features/profession/profession_sheet.dart';
import 'package:jobstellen/features/saved/saved_searches.dart';
import 'package:jobstellen/features/saved/saved_searches_list.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

class VacancyTile extends ConsumerStatefulWidget {
  const VacancyTile({super.key, required this.vacancy});

  final Vacancy vacancy;

  @override
  ConsumerState<VacancyTile> createState() => _VacancyTileState();
}

class _VacancyTileState extends ConsumerState<VacancyTile> {
  bool _open = false;

  void _toggle() => setState(() => _open = !_open);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final p = context.palette;
    final v = widget.vacancy;
    final description = v.description?.trim() ?? '';
    final hasDescription = description.isNotEmpty;
    final dates = DateFormat.yMMMd(l.localeName);
    final link = webUri(v.url);
    final profession = v.profession?.trim();
    final professionName = professionNameOf(v);
    final also = <(SourceKind, Uri)>[
      for (final k in v.links)
        if (k.url != v.url)
          if (webUri(k.url) case final u?) (k.source, u),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: AppTokens.brLg,
        boxShadow: p.cardShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppTokens.brLg,
          onTap: hasDescription ? _toggle : null,
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _TypeTag(type: v.type),
                    if (isNewVacancy(ref, v)) ...[
                      const SizedBox(width: AppTokens.spaceXs + 2),
                      const NewBadge(),
                    ],
                    const SizedBox(width: AppTokens.spaceSm),
                    Expanded(
                      child: Text(
                        sourceLabel(l, v.source),
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelSmall!.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceSm + 2),
                Text(v.title, style: t.titleSmall),
                if (profession != null &&
                    profession.isNotEmpty &&
                    profession != v.title) ...[
                  const SizedBox(height: AppTokens.space2xs),
                  Text(
                    profession,
                    style: t.bodySmall!.copyWith(color: c.onSurfaceVariant),
                  ),
                ],
                if (v.publishedAt != null || v.startDate != null) ...[
                  const SizedBox(height: AppTokens.spaceSm),
                  Wrap(
                    spacing: AppTokens.spaceMd,
                    runSpacing: AppTokens.spaceXs,
                    children: [
                      if (v.publishedAt != null)
                        _Meta(
                          icon: Icons.schedule_rounded,
                          text: l.vacancyPublished(
                            dates.format(v.publishedAt!),
                          ),
                        ),
                      if (v.startDate != null)
                        _Meta(
                          icon: Icons.flag_outlined,
                          text: l.vacancyStart(dates.format(v.startDate!)),
                        ),
                    ],
                  ),
                ],
                if (v.isTemp || v.isPrivateAgency) ...[
                  const SizedBox(height: AppTokens.spaceSm),
                  Wrap(
                    spacing: AppTokens.spaceXs + 2,
                    runSpacing: AppTokens.spaceXs,
                    children: [
                      if (v.isTemp) _Flag(text: insightLabel(l, 'temp_agency')),
                      if (v.isPrivateAgency)
                        _Flag(text: insightLabel(l, 'private_agency')),
                    ],
                  ),
                ],
                AnimatedSize(
                  duration: motion(context, AppTokens.durMedium),
                  curve: AppTokens.curveStandard,
                  alignment: Alignment.topCenter,
                  child: _open && hasDescription
                      ? _Description(text: description)
                      : const SizedBox(width: double.infinity),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                Wrap(
                  spacing: AppTokens.spaceSm,
                  runSpacing: AppTokens.spaceXs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (hasDescription)
                      TextButton.icon(
                        onPressed: _toggle,
                        icon: AnimatedRotation(
                          turns: _open ? 0.5 : 0,
                          duration: motion(context, AppTokens.durMedium),
                          child: const Icon(Icons.expand_more_rounded),
                        ),
                        label: Text(
                          _open
                              ? l.vacancyHideDescription
                              : l.vacancyShowDescription,
                        ),
                      ),
                    if (professionName != null)
                      TextButton.icon(
                        key: const Key('company.vacancy.profession'),
                        onPressed: () =>
                            showProfessionInfo(context, professionName),
                        icon: const Icon(Icons.info_outline_rounded, size: 18),
                        label: Text(l.profAbout),
                      ),
                    IconButton(
                      key: const Key('company.vacancy.share'),
                      tooltip: l.shareAction,
                      onPressed: () => shareText(
                        context,
                        vacancyShareText(l, v),
                        subject: v.title,
                      ),
                      icon: const Icon(Icons.share_outlined, size: 20),
                    ),
                    if (link != null)
                      OutlinedButton.icon(
                        key: const Key('company.vacancy.open'),
                        onPressed: () => openExternal(context, ref, link),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.north_east_rounded, size: 18),
                        label: Text(_openLabel(l, v.source)),
                      ),
                  ],
                ),
                if (also.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.spaceXs),
                  Wrap(
                    spacing: AppTokens.spaceSm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l.vacancyAlsoOn,
                        style: t.bodySmall!.copyWith(color: c.onSurfaceVariant),
                      ),
                      for (final (src, uri) in also)
                        TextButton(
                          key: Key('company.vacancy.also.${src.name}'),
                          onPressed: () => openExternal(context, ref, uri),
                          child: Text(sourceLabel(l, src)),
                        ),
                    ],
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

String _openLabel(AppLocalizations l, SourceKind s) => switch (s) {
  SourceKind.ba => l.openVacancyBa,
  SourceKind.ihk => l.openVacancyIhk,
  SourceKind.ausbildungde => l.openVacancyAusbildungde,
  SourceKind.azubi => l.openVacancyAzubi,
  SourceKind.azubiyo => l.openVacancyAzubiyo,
  SourceKind.careers => l.openVacancyCareers,
  SourceKind.arbeitnow => l.openVacancyArbeitnow,
  SourceKind.osm => l.openVacancy,
};

class _Description extends StatelessWidget {
  const _Description({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.textStyles;
    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(height: 1, color: context.palette.hairline),
          const SizedBox(height: AppTokens.spaceMd),
          SelectableText(text, style: t.bodyMedium!.copyWith(height: 1.5)),
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            context.l10n.vacancyOriginalText,
            style: t.bodySmall!.copyWith(
              color: c.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

/// "● Ausbildung" / "● Praktikum" / "● Duales Studium": blue dot for
/// Ausbildung, amber for Praktikum, green for Duales Studium.
class _TypeTag extends StatelessWidget {
  const _TypeTag({required this.type});

  final VacancyType type;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dot = switch (type) {
      VacancyType.ausbildung => c.primary,
      VacancyType.praktikum => context.palette.amber,
      VacancyType.dualesStudium => context.palette.positive,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainer,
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
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppTokens.spaceXs + 2),
            Text(
              vacancyTypeLabel(context.l10n, type),
              style: context.textStyles.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c.onSurfaceVariant),
        const SizedBox(width: AppTokens.spaceXs),
        Flexible(
          child: Text(
            text,
            style: context.textStyles.bodySmall!.copyWith(
              color: c.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _Flag extends StatelessWidget {
  const _Flag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.negativeContainer,
        borderRadius: const BorderRadius.all(
          Radius.circular(AppTokens.radiusXs),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceSm,
          vertical: AppTokens.space2xs + 1,
        ),
        child: Text(
          text,
          style: context.textStyles.labelSmall!.copyWith(color: p.negative),
        ),
      ),
    );
  }
}
