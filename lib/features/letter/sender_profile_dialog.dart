/// Editing "Мои данные для писем" (name, address, phone, e-mail) in a
/// dialog; used by the settings and the Anschreiben screen.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the dialog; resolves to true when the user saved.
Future<bool> showSenderProfileDialog(BuildContext context) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => const _SenderDialog(),
  );
  return saved ?? false;
}

/// One line summary for the settings: name and place, or "not filled in".
String senderSummary(BuildContext context, SenderProfile p) {
  if (p.isEmpty) return context.l10n.letterSenderEmpty;
  return [
    p.name,
    p.plzCity,
    p.email,
  ].where((s) => s.trim().isNotEmpty).join(' · ');
}

class _SenderDialog extends ConsumerStatefulWidget {
  const _SenderDialog();

  @override
  ConsumerState<_SenderDialog> createState() => _SenderDialogState();
}

class _SenderDialogState extends ConsumerState<_SenderDialog> {
  late final SenderProfile _initial = ref.read(settingsProvider).sender;
  late final _name = TextEditingController(text: _initial.name);
  late final _street = TextEditingController(text: _initial.street);
  late final _plzCity = TextEditingController(text: _initial.plzCity);
  late final _phone = TextEditingController(text: _initial.phone);
  late final _email = TextEditingController(text: _initial.email);

  @override
  void dispose() {
    for (final c in [_name, _street, _plzCity, _phone, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    ref
        .read(settingsProvider.notifier)
        .setSender(
          SenderProfile(
            name: _name.text,
            street: _street.text,
            plzCity: _plzCity.text,
            phone: _phone.text,
            email: _email.text,
          ),
        );
    Navigator.of(context).pop(true);
  }

  Widget _field(
    String key,
    TextEditingController c,
    String label, {
    TextInputType? type,
    Iterable<String>? autofill,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
    child: TextField(
      key: Key('sender.$key'),
      controller: c,
      keyboardType: type,
      autofillHints: autofill,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.letterSenderTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: AutofillGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.letterSenderHint,
                  style: context.textStyles.bodySmall!.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppTokens.spaceMd),
                _field(
                  'name',
                  _name,
                  l.letterSenderName,
                  type: TextInputType.name,
                  autofill: const [AutofillHints.name],
                ),
                _field(
                  'street',
                  _street,
                  l.letterSenderStreet,
                  type: TextInputType.streetAddress,
                  autofill: const [AutofillHints.streetAddressLine1],
                ),
                _field(
                  'plzCity',
                  _plzCity,
                  l.letterSenderPlzCity,
                  autofill: const [AutofillHints.postalAddress],
                ),
                _field(
                  'phone',
                  _phone,
                  l.letterSenderPhone,
                  type: TextInputType.phone,
                  autofill: const [AutofillHints.telephoneNumber],
                ),
                _field(
                  'email',
                  _email,
                  l.letterSenderEmail,
                  type: TextInputType.emailAddress,
                  autofill: const [AutofillHints.email],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.actionCancel),
        ),
        FilledButton(
          key: const Key('sender.save'),
          onPressed: _save,
          child: Text(l.actionSave),
        ),
      ],
    );
  }
}
