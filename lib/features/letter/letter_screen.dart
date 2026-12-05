/// The Anschreiben editor for one company: template kind, vacancy, the
/// editable German text, copy and share. The last text is kept per company.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jobstellen/app/settings.dart';
import 'package:jobstellen/app/theme.dart';
import 'package:jobstellen/core/cache_store.dart';
import 'package:jobstellen/data/providers.dart';
import 'package:jobstellen/domain/models.dart';
import 'package:jobstellen/features/company/links.dart';
import 'package:jobstellen/features/company/share.dart';
import 'package:jobstellen/features/letter/letter_templates.dart';
import 'package:jobstellen/features/letter/sender_profile_dialog.dart';
import 'package:jobstellen/l10n/labels.dart';
import 'package:material_ui/material_ui.dart';

/// A saved letter: its template, vacancy and (edited) text.
class LetterDraft {
  const LetterDraft({required this.kind, this.vacancyId, required this.text});

  final LetterKind kind;
  final String? vacancyId;
  final String text;

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'vacancy': vacancyId,
    'text': text,
  };

  static LetterDraft? fromJson(Object? j) {
    if (j is! Map || j['text'] is! String) return null;
    final kind = LetterKind.values
        .where((k) => k.name == j['kind'])
        .firstOrNull;
    if (kind == null) return null;
    return LetterDraft(
      kind: kind,
      vacancyId: j['vacancy'] as String?,
      text: j['text'] as String,
    );
  }
}

/// Where drafts live; overridable in tests.
abstract class LetterDraftStore {
  Future<LetterDraft?> load(String companyId);
  Future<void> save(String companyId, LetterDraft draft);
}

/// Drafts in the cache table (`letter:<companyId>`, ten years).
class CacheLetterDraftStore implements LetterDraftStore {
  CacheLetterDraftStore(this._cache);

  final Future<CacheStore> _cache;
  static const _ttl = Duration(days: 3650);

  @override
  Future<LetterDraft?> load(String companyId) async {
    try {
      return LetterDraft.fromJson(
        await (await _cache).getJson('letter:$companyId'),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(String companyId, LetterDraft draft) async {
    try {
      await (await _cache).putJson('letter:$companyId', draft.toJson(), _ttl);
    } catch (_) {
      // best-effort
    }
  }
}

final letterDraftStoreProvider = Provider<LetterDraftStore>(
  (ref) => CacheLetterDraftStore(ref.watch(cacheStoreProvider.future)),
);

/// Opens the Anschreiben editor for [company].
Future<void> openLetter(BuildContext context, Company company) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => LetterScreen(company: company)));

class LetterScreen extends ConsumerStatefulWidget {
  const LetterScreen({super.key, required this.company});

  final Company company;

  @override
  ConsumerState<LetterScreen> createState() => _LetterScreenState();
}

class _LetterScreenState extends ConsumerState<LetterScreen> {
  final _text = TextEditingController();
  late LetterKind _kind;
  Vacancy? _vacancy;
  String _generated = '';
  bool _loaded = false;
  Timer? _saveTimer;

  /// Bumped on every change attempt, so a cancelled one resets the menu.
  int _revision = 0;

  Company get _company => widget.company;

  String? get _contactPerson => _company.contacts
      .where((c) => c.kind == ContactKind.person)
      .map((c) => c.value)
      .firstOrNull;

  bool get _edited => _text.text != _generated;

  @override
  void initState() {
    super.initState();
    _vacancy = _company.vacancies.firstOrNull;
    _kind = _kindFor(_vacancy);
    _text.addListener(_scheduleSave);
    _load();
  }

  static LetterKind _kindFor(Vacancy? v) => switch (v?.type) {
    null => LetterKind.initiativ,
    VacancyType.ausbildung => LetterKind.ausbildung,
    VacancyType.praktikum => LetterKind.praktikum,
    VacancyType.dualesStudium => LetterKind.dualesStudium,
  };

  Future<void> _load() async {
    final draft = await ref.read(letterDraftStoreProvider).load(_company.id);
    if (!mounted) return;
    setState(() {
      if (draft != null) {
        _kind = draft.kind;
        _vacancy = _company.vacancies
            .where((v) => v.refId == draft.vacancyId)
            .firstOrNull;
        _generated = _build();
        _text.text = draft.text;
      } else {
        _regenerate();
      }
      _loaded = true;
    });
  }

  String _build() => buildLetter(
    _kind,
    sender: ref.read(settingsProvider).sender,
    company: _company,
    vacancy: _vacancy,
    contactPerson: _contactPerson,
  );

  void _regenerate() {
    _generated = _build();
    _text.text = _generated;
  }

  void _scheduleSave() {
    if (!_loaded) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  void _save() {
    _saveTimer?.cancel();
    if (!_loaded) return;
    ref
        .read(letterDraftStoreProvider)
        .save(
          _company.id,
          LetterDraft(
            kind: _kind,
            vacancyId: _vacancy?.refId,
            text: _text.text,
          ),
        );
  }

  @override
  void dispose() {
    if (_saveTimer?.isActive ?? false) _save();
    _text.dispose();
    super.dispose();
  }

  /// Asks before replacing a text the user changed.
  Future<bool> _mayReplace() async {
    if (!_edited) return true;
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.letterReplaceTitle),
        content: Text(l.letterReplaceBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.actionCancel),
          ),
          FilledButton(
            key: const Key('letter.replace.confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.letterReplace),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _change({
    LetterKind? kind,
    Vacancy? vacancy,
    bool? noVacancy,
  }) async {
    final ok = await _mayReplace();
    if (!mounted) return;
    if (!ok) {
      setState(() => _revision++);
      return;
    }
    setState(() {
      _revision++;
      if (kind != null) _kind = kind;
      if (noVacancy == true) _vacancy = null;
      if (vacancy != null) _vacancy = vacancy;
      _regenerate();
    });
    _save();
  }

  Future<void> _editSender() async {
    final wasEdited = _edited;
    final saved = await showSenderProfileDialog(context);
    if (!saved || !mounted) return;
    setState(() {
      if (wasEdited) {
        _generated = _build();
      } else {
        _regenerate();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    final sender = ref.watch(settingsProvider.select((s) => s.sender));
    final vacancies = _company.vacancies;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.letterTitle),
            Text(
              _company.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textStyles.bodySmall!.copyWith(
                color: c.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('letter.sender'),
            tooltip: l.letterSenderTitle,
            onPressed: _editSender,
            icon: const Icon(Icons.badge_outlined),
          ),
          IconButton(
            key: const Key('letter.reset'),
            tooltip: l.letterReset,
            onPressed: _loaded ? () => _change() : null,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
          IconButton(
            key: const Key('letter.copy'),
            tooltip: l.actionCopy,
            onPressed: () => copyToClipboard(context, _text.text),
            icon: const Icon(Icons.copy_rounded),
          ),
          IconButton(
            key: const Key('letter.share'),
            tooltip: l.shareAction,
            onPressed: () => shareText(
              context,
              _text.text,
              subject: _text.text.split('\n\n').elementAtOrNull(3),
            ),
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppTokens.maxContentWidth,
          ),
          child: !_loaded
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.gutter,
                    AppTokens.spaceSm,
                    AppTokens.gutter,
                    AppTokens.space3xl,
                  ),
                  children: [
                    SegmentedButton<LetterKind>(
                      key: const Key('letter.kind'),
                      showSelectedIcon: false,
                      segments: [
                        for (final (kind, text) in [
                          (LetterKind.ausbildung, l.letterKindAusbildung),
                          (LetterKind.dualesStudium, l.typeDualesStudium),
                          (LetterKind.praktikum, l.letterKindPraktikum),
                          (LetterKind.initiativ, l.letterKindInitiativ),
                        ])
                          ButtonSegment(
                            value: kind,
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(text, maxLines: 1),
                            ),
                          ),
                      ],
                      selected: {_kind},
                      onSelectionChanged: (s) => _change(kind: s.first),
                    ),
                    if (vacancies.isNotEmpty) ...[
                      const SizedBox(height: AppTokens.spaceMd),
                      KeyedSubtree(
                        // Rebuilt when a change is cancelled or done.
                        key: ValueKey(_revision),
                        child: DropdownButtonFormField<String>(
                          key: const Key('letter.vacancy'),
                          initialValue: _vacancy?.refId ?? '',
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: l.letterVacancy,
                          ),
                          items: [
                            DropdownMenuItem(
                              value: '',
                              child: Text(l.letterNoVacancy),
                            ),
                            for (final v in vacancies)
                              DropdownMenuItem(
                                value: v.refId,
                                child: Text(
                                  v.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (id) {
                            final v = vacancies
                                .where((v) => v.refId == id)
                                .firstOrNull;
                            _change(vacancy: v, noVacancy: v == null);
                          },
                        ),
                      ),
                    ],
                    if (sender.isEmpty) ...[
                      const SizedBox(height: AppTokens.spaceMd),
                      _SenderBanner(onEdit: _editSender),
                    ],
                    const SizedBox(height: AppTokens.spaceMd),
                    Text(
                      l.letterHint,
                      style: context.textStyles.bodySmall!.copyWith(
                        color: c.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    TextField(
                      key: const Key('letter.text'),
                      controller: _text,
                      maxLines: null,
                      minLines: 16,
                      keyboardType: TextInputType.multiline,
                      style: context.textStyles.bodyMedium!.copyWith(
                        height: 1.5,
                      ),
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _SenderBanner extends StatelessWidget {
  const _SenderBanner({required this.onEdit});

  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.primaryContainer.withValues(alpha: 0.6),
        borderRadius: AppTokens.brMd,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.spaceMd,
          AppTokens.spaceSm,
          AppTokens.spaceSm,
          AppTokens.spaceSm,
        ),
        child: Row(
          children: [
            Icon(Icons.badge_outlined, size: 20, color: c.primary),
            const SizedBox(width: AppTokens.spaceSm),
            Expanded(
              child: Text(
                l.letterNoSender,
                style: context.textStyles.bodySmall,
              ),
            ),
            TextButton(
              key: const Key('letter.sender.banner'),
              onPressed: onEdit,
              child: Text(l.letterSenderTitle),
            ),
          ],
        ),
      ),
    );
  }
}
