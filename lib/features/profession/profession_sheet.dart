/// "О профессии": the BERUFENET profile of a profession in a bottom sheet —
/// duration, what the job is about, requirements, usual school background
/// and the training pay for the Bundesland of the current search. Texts stay
/// German; headings follow the UI language.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/motion.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/data/sources/berufenet_client.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/features/results/skeleton.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// The BERUFENET profile of the profession named [name] (null: none).
/// Loaded only when the sheet opens.
final professionInfoProvider = FutureProvider.autoDispose
    .family<ProfessionInfo?, String>((ref, name) async {
      final client = await ref.watch(berufenetClientProvider.future);
      return client.lookup(name);
    }, retry: (_, _) => null);

/// Opens the "О профессии" sheet for [name].
Future<void> showProfessionInfo(BuildContext context, String name) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: AppTokens.maxContentWidth),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.4,
      maxChildSize: 1,
      builder: (context, controller) =>
          ProfessionInfoView(name: name, controller: controller),
    ),
  );
}

class ProfessionInfoView extends ConsumerWidget {
  const ProfessionInfoView({super.key, required this.name, this.controller});

  final String name;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = context.textStyles;
    final async = ref.watch(professionInfoProvider(name));
    final state = ref.watch(lastQueryProvider.select((q) => q?.city.state));

    final Widget body = switch (async) {
      AsyncData(value: final info?) => _Profile(
        key: const ValueKey('profile'),
        info: info,
        state: state,
      ),
      AsyncData() => _Message(
        key: const Key('profession.none'),
        icon: Icons.search_off_rounded,
        text: l.profNoInfo(name),
      ),
      AsyncError() => _Message(
        key: const Key('profession.error'),
        icon: Icons.cloud_off_rounded,
        text: l.profFailed,
        action: TextButton(
          onPressed: () => ref.invalidate(professionInfoProvider(name)),
          child: Text(l.actionRetry),
        ),
      ),
      _ => const _Loading(key: Key('profession.loading')),
    };

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(
        AppTokens.gutter,
        0,
        AppTokens.gutter,
        AppTokens.space2xl,
      ),
      children: [
        Text(
          l.profAbout,
          style: t.labelLarge!.copyWith(color: context.colors.primary),
        ),
        const SizedBox(height: AppTokens.spaceXs),
        Semantics(
          header: true,
          child: Text(
            async.value?.title ?? name,
            style: t.titleLarge!.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: AppTokens.spaceLg),
        AnimatedSwitcher(
          duration: fade(context, AppTokens.durMedium),
          child: body,
        ),
      ],
    );
  }
}

class _Profile extends ConsumerWidget {
  const _Profile({super.key, required this.info, required this.state});

  final ProfessionInfo info;
  final String? state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = context.textStyles;
    final c = context.colors;
    final pay = info.payFor(state);
    final kind = info.facts['Ausbildungsart'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppTokens.spaceSm,
          runSpacing: AppTokens.spaceSm,
          children: [
            if (info.duration case final d?)
              _Fact(
                key: const Key('profession.duration'),
                icon: Icons.schedule_rounded,
                label: l.profDuration,
                value: d,
              ),
            if (kind != null)
              _Fact(
                icon: Icons.school_outlined,
                label: l.profKind,
                value: kind,
              ),
          ],
        ),
        if (info.whatYouDo case final s?) _Section(title: l.profWhat, text: s),
        if (info.requirements case final s?)
          _Section(title: l.profRequirements, text: s),
        if (info.schoolBackground case final s?)
          _Section(title: l.profSchool, text: s),
        if (pay != null)
          _Section(
            key: const Key('profession.pay'),
            title: pay.state == null ? l.profPay : l.profPayState(pay.state!),
            text: pay.text,
          ),
        const SizedBox(height: AppTokens.spaceLg),
        Text(
          l.profGermanTexts,
          style: t.bodySmall!.copyWith(color: c.onSurfaceVariant),
        ),
        const SizedBox(height: AppTokens.spaceSm),
        OutlinedButton.icon(
          key: const Key('profession.berufenet'),
          onPressed: () => openExternal(context, ref, info.url),
          iconAlignment: IconAlignment.end,
          icon: const Icon(Icons.north_east_rounded, size: 18),
          label: Text(l.profOpenBerufenet),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.textStyles;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: AppTokens.brMd,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceMd,
          vertical: AppTokens.spaceSm,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: c.primary),
            const SizedBox(width: AppTokens.spaceSm),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: t.labelSmall!.copyWith(color: c.onSurfaceVariant),
                  ),
                  Text(value, style: t.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({super.key, required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.textStyles;
    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.spaceXl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: t.titleSmall!.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          SelectableText(text, style: t.bodyMedium!.copyWith(height: 1.5)),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    super.key,
    required this.icon,
    required this.text,
    this.action,
  });

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Icon(icon, color: c.onSurfaceVariant),
        const SizedBox(width: AppTokens.spaceMd),
        Expanded(child: Text(text, style: context.textStyles.bodyMedium)),
        ?action,
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.profLoading,
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Bone(width: 160, height: 44, radius: AppTokens.radiusMd),
          SizedBox(height: AppTokens.spaceXl),
          Bone(width: 200, height: 16),
          SizedBox(height: AppTokens.spaceSm),
          Bone(height: 12),
          SizedBox(height: AppTokens.spaceSm),
          Bone(height: 12),
          SizedBox(height: AppTokens.spaceSm),
          FractionallySizedBox(widthFactor: 0.6, child: Bone(height: 12)),
        ],
      ),
    );
  }
}
