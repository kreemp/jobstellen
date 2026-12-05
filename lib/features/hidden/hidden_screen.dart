/// Settings → "Hidden companies": the list with a "show again" button per
/// company, plus the hide-with-undo action shared by the result list and
/// the company page.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/hidden/hidden_companies.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// Hides [company] and shows a snackbar with "Undo".
Future<void> hideCompanyWithUndo(
  BuildContext context,
  WidgetRef ref,
  Company company,
) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final notifier = ref.read(hiddenCompaniesProvider.notifier);
  final h = await notifier.hide(company);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l.hiddenDone(company.name)),
        action: SnackBarAction(
          label: l.actionUndo,
          onPressed: () => notifier.unhide(h.id),
        ),
      ),
    );
}

class HiddenCompaniesScreen extends ConsumerWidget {
  const HiddenCompaniesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = context.colors;
    final t = context.textStyles;
    final hidden = ref.watch(hiddenListProvider);
    final wide = MediaQuery.sizeOf(context).width >= AppTokens.railBreakpoint;
    final side = wide ? AppTokens.gutterWide : AppTokens.gutter;
    final date = DateFormat.yMd(l.localeName);

    return Scaffold(
      appBar: AppBar(title: Text(l.hiddenTitle)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppTokens.maxContentWidth,
          ),
          child: hidden.isEmpty
              ? Center(
                  child: Padding(
                    padding: EdgeInsets.all(side),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.visibility_outlined,
                          size: 48,
                          color: c.onSurfaceVariant,
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        Text(
                          l.hiddenEmpty,
                          textAlign: TextAlign.center,
                          style: t.bodyMedium!.copyWith(
                            color: c.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(
                    side,
                    AppTokens.spaceSm,
                    side,
                    AppTokens.space3xl,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
                      child: Text(
                        l.hiddenHint,
                        style: t.bodyMedium!.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ),
                    for (final h in hidden)
                      ListTile(
                        key: ValueKey('hidden.${h.id}'),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.visibility_off_outlined),
                        title: Text(h.name),
                        subtitle: Text(l.hiddenSince(date.format(h.hiddenAt))),
                        trailing: TextButton(
                          onPressed: () => _unhide(context, ref, h),
                          child: Text(l.hiddenShowAgain),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  void _unhide(BuildContext context, WidgetRef ref, HiddenCompany h) {
    final l = context.l10n;
    final notifier = ref.read(hiddenCompaniesProvider.notifier);
    notifier.unhide(h.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.hiddenRestored(h.name)),
          action: SnackBarAction(
            label: l.actionUndo,
            onPressed: () => notifier.restore(h),
          ),
        ),
      );
  }
}
