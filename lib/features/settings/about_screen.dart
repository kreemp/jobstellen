/// "Data sources and how the rating is computed": static text, no network.
library;

import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/l10n/app_localizations.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// Weights of the rating components (spec §7); they add up to 100.
const ratingWeights = <(String, int)>[
  ('hiring', 30),
  ('perspective', 20),
  ('transparency', 25),
  ('freshness', 15),
  ('known', 10),
];

String _componentName(AppLocalizations l, String key) => switch (key) {
  'hiring' => l.score_hiring,
  'perspective' => l.score_perspective,
  'transparency' => l.score_transparency,
  'freshness' => l.score_freshness,
  _ => l.score_known,
};

String _componentRule(AppLocalizations l, String key) => switch (key) {
  'hiring' => l.aboutRule_hiring,
  'perspective' => l.aboutRule_perspective,
  'transparency' => l.aboutRule_transparency,
  'freshness' => l.aboutRule_freshness,
  _ => l.aboutRule_known,
};

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    final t = context.textStyles;
    final wide = MediaQuery.sizeOf(context).width >= AppTokens.railBreakpoint;
    final side = wide ? AppTokens.gutterWide : AppTokens.gutter;
    final muted = t.bodyMedium!.copyWith(color: c.onSurfaceVariant);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(
        top: AppTokens.spaceXl,
        bottom: AppTokens.spaceMd,
      ),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: t.titleMedium!.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );

    final sources = [
      l.aboutSrcBa,
      l.aboutSrcArbeitnow,
      l.aboutSrcIhk,
      l.aboutSrcAusbildungde,
      l.aboutSrcAzubi,
      l.aboutSrcAzubiyo,
      l.aboutSrcCareers,
      l.aboutSrcOsm,
      l.aboutSrcPhoton,
      l.aboutSrcWikidata,
      l.aboutSrcWebsite,
      l.aboutSrcTransit,
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l.settingsAbout)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppTokens.maxContentWidth,
          ),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              side,
              AppTokens.spaceSm,
              side,
              AppTokens.space3xl,
            ),
            children: [
              heading(l.aboutRatingTitle),
              Text(l.aboutRatingIntro, style: t.bodyMedium),
              const SizedBox(height: AppTokens.spaceMd),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: AppTokens.brLg,
                  boxShadow: context.palette.cardShadow,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.spaceLg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(child: SizedBox.shrink()),
                          Text(
                            l.aboutWeight,
                            style: t.labelMedium!.copyWith(
                              color: c.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      for (final (key, weight) in ratingWeights) ...[
                        const SizedBox(height: AppTokens.spaceMd),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _componentName(l, key),
                                    style: t.titleSmall!.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: AppTokens.space2xs),
                                  Text(_componentRule(l, key), style: muted),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppTokens.spaceMd),
                            Text(
                              '$weight',
                              key: ValueKey('weight-$key'),
                              style: t.titleMedium!.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              Text(l.aboutRatingNoVacancies, style: muted),
              const SizedBox(height: AppTokens.spaceSm),
              Text(l.aboutRatingPreliminary, style: muted),
              heading(l.aboutSourcesTitle),
              Text(l.aboutSourcesIntro, style: t.bodyMedium),
              const SizedBox(height: AppTokens.spaceMd),
              for (final s in sources)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(
                          top: 3,
                          right: AppTokens.spaceSm,
                        ),
                        child: Icon(Icons.circle, size: 6),
                      ),
                      Expanded(child: Text(s, style: t.bodyMedium)),
                    ],
                  ),
                ),
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                l.aboutNoAi,
                style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
