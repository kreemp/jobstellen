/// "Контакты": every contact with its source and the matching actions
/// (call, write, open website, copy), the address, or — with nothing found —
/// the website and the vacancy as the way to reach the company.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

class ContactsSection extends ConsumerWidget {
  const ContactsSection({
    super.key,
    required this.contacts,
    this.address,
    this.website,
    this.vacancyUrl,
  });

  final List<Contact> contacts;
  final String? address;

  /// Fallbacks when no contact was found.
  final Uri? website;
  final Uri? vacancyUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final p = context.palette;
    final address = this.address?.trim() ?? '';
    final rows = <Widget>[
      for (final (i, contact) in contacts.indexed)
        _ContactRow(key: Key('company.contact.$i'), contact: contact),
      if (address.isNotEmpty)
        _Row(
          icon: Icons.place_outlined,
          caption: l.contactAddress,
          value: address,
          actions: [_CopyButton(text: address)],
        ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: AppTokens.brLg,
        boxShadow: p.cardShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceLg,
          vertical: AppTokens.spaceSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (contacts.isEmpty)
              _NoContacts(website: website, vacancyUrl: vacancyUrl),
            for (final (i, row) in rows.indexed) ...[
              if (i > 0 || contacts.isEmpty)
                Divider(height: 1, color: p.hairline),
              row,
            ],
          ],
        ),
      ),
    );
  }
}

IconData _icon(ContactKind kind) => switch (kind) {
  ContactKind.email => Icons.mail_outline_rounded,
  ContactKind.phone => Icons.call_outlined,
  ContactKind.person => Icons.person_outline_rounded,
  ContactKind.website => Icons.language_rounded,
};

class _ContactRow extends ConsumerWidget {
  const _ContactRow({super.key, required this.contact});

  final Contact contact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = contact;
    final uri = contactUri(c);
    final (actionLabel, actionIcon) = switch (c.kind) {
      ContactKind.phone => (l.contactCall, Icons.call_rounded),
      ContactKind.email => (l.contactWrite, Icons.send_rounded),
      ContactKind.website => (l.actionOpenWebsite, Icons.north_east_rounded),
      ContactKind.person => (null, null),
    };
    final label = c.label?.trim();
    return _Row(
      icon: _icon(c.kind),
      caption: label == null || label.isEmpty ? null : label,
      value: c.value.trim(),
      source: contactSourceLabel(l, c.source),
      actions: [
        if (uri != null && actionLabel != null)
          FilledButton.tonalIcon(
            key: Key('company.contact.action.${c.kind.name}'),
            onPressed: () => openExternal(context, ref, uri),
            style: _compact,
            icon: Icon(actionIcon, size: 16),
            label: Text(actionLabel),
          ),
        _CopyButton(text: c.value.trim()),
      ],
    );
  }
}

final _compact = ButtonStyle(
  visualDensity: VisualDensity.compact,
  padding: const WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: AppTokens.spaceMd),
  ),
  minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
  tapTargetSize: MaterialTapTargetSize.padded,
);

class _CopyButton extends StatelessWidget {
  const _CopyButton({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => copyToClipboard(context, text),
    style: _compact,
    icon: const Icon(Icons.content_copy_rounded, size: 16),
    label: Text(context.l10n.actionCopy),
  );
}

/// Icon in a tinted circle, the selectable value with its caption and
/// source, and the actions underneath.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.value,
    this.caption,
    this.source,
    this.actions = const [],
  });

  final IconData icon;
  final String value;
  final String? caption;
  final String? source;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = context.textStyles;
    final c = context.colors;
    final muted = t.bodySmall!.copyWith(color: c.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceMd),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: c.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: c.onPrimaryContainer),
          ),
          const SizedBox(width: AppTokens.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (caption != null) Text(caption!, style: muted),
                SelectableText(
                  value,
                  style: t.bodyLarge!.copyWith(fontWeight: FontWeight.w600),
                ),
                if (source != null)
                  Text(
                    source!,
                    style: t.labelSmall!.copyWith(
                      color: c.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.spaceSm),
                  Wrap(
                    spacing: AppTokens.spaceSm,
                    runSpacing: AppTokens.spaceXs,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoContacts extends ConsumerWidget {
  const _NoContacts({required this.website, required this.vacancyUrl});

  final Uri? website;
  final Uri? vacancyUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final c = context.colors;
    final site = website;
    final job = vacancyUrl;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.contact_support_outlined,
                size: 20,
                color: c.onSurfaceVariant,
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Expanded(
                child: Text(
                  l.contactsNone,
                  style: context.textStyles.bodyMedium!.copyWith(
                    color: c.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          if (site != null || job != null) ...[
            const SizedBox(height: AppTokens.spaceMd),
            Wrap(
              spacing: AppTokens.spaceSm,
              runSpacing: AppTokens.spaceXs,
              children: [
                if (site != null)
                  FilledButton.tonalIcon(
                    key: const Key('company.fallback.website'),
                    onPressed: () => openExternal(context, ref, site),
                    style: _compact,
                    icon: const Icon(Icons.language_rounded, size: 16),
                    label: Text(l.contactWebsite),
                  ),
                if (job != null)
                  FilledButton.tonalIcon(
                    key: const Key('company.fallback.vacancy'),
                    onPressed: () => openExternal(context, ref, job),
                    style: _compact,
                    icon: const Icon(Icons.work_outline_rounded, size: 16),
                    label: Text(l.contactVacancy),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
