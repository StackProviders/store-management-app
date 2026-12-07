import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/device_caps.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/party_labels.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/custom_field_input.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';

export '../../core/party_labels.dart';

// A party's details beyond name and mobile, as the party form lays them out
// (plan step 2, API_CONTRACT 3.4). The fields and their order come from the
// store's settings; who may change what, from the server.

/// An NID number as the server reads it: Bangla digits and spaces allowed,
/// 10, 13 or 17 digits. Null when it is not one.
String? normalizeNid(String text) {
  final digits = text.replaceAllMapped(RegExp('[০-৯]'), (m) => '${m[0]!.codeUnitAt(0) - 0x09E6}').replaceAll(RegExp(r'[\s-]'), '');
  if (!RegExp(r'^\d+$').hasMatch(digits)) return null;
  return const {10, 13, 17}.contains(digits.length) ? digits : null;
}

/// The server's limit for one paper.
const maxPaperBytes = 5 * 1024 * 1024;

/// A paper picked in the form, sent once the party is saved.
class PendingPaper {
  PendingPaper({required this.field, this.slot, required this.file, required this.name, required this.isPdf});
  final String field;
  final String? slot;
  final XFile file;
  final String name;
  final bool isPdf;
}

enum _PaperSource { camera, gallery, pdf }

/// A photo (from the camera or gallery, shrunk) or a PDF, under 5 MB. Null
/// when the user backs out or the file is too large (they are told).
Future<(XFile, bool)?> pickPaper(BuildContext context, {bool allowPdf = true}) async {
  final l10n = context.l10n;
  final sources = [
    for (final s in DeviceCaps.photoSources) s == ImageSource.camera ? _PaperSource.camera : _PaperSource.gallery,
    if (allowPdf) _PaperSource.pdf,
  ];
  final source = await pickOption<_PaperSource>(
    context,
    title: l10n.addPaper,
    options: sources,
    label: (s) => switch (s) {
      _PaperSource.camera => l10n.takePhoto,
      _PaperSource.gallery => l10n.chooseFromGallery,
      _PaperSource.pdf => l10n.paperPdf,
    },
    icon: (s) => switch (s) {
      _PaperSource.camera => AppIcons.camera,
      _PaperSource.gallery => AppIcons.gallery,
      _PaperSource.pdf => AppIcons.document,
    },
  );
  if (source == null) return null;

  XFile? file;
  var isPdf = false;
  if (source == _PaperSource.pdf) {
    file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf'], uniformTypeIdentifiers: ['com.adobe.pdf']),
    ]);
    isPdf = true;
  } else {
    // The browser has no file on disk for [compressImage]; there the
    // picker scales the photo down instead.
    final picked = await ImagePicker().pickImage(
      source: source == _PaperSource.camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: kIsWeb ? 1600 : null,
      maxHeight: kIsWeb ? 1600 : null,
      imageQuality: kIsWeb ? 80 : null,
    );
    file = picked == null ? null : await compressImage(picked);
  }
  if (file == null) return null;
  if (await file.length() > maxPaperBytes) {
    if (context.mounted) showInfo(context, l10n.paperTooLarge);
    return null;
  }
  return (file, isPdf);
}

/// Asks what a paper is called ("Trade licence"). Null when dismissed; an
/// empty name is fine, the server names it after its field.
Future<String?> askPaperName(BuildContext context, {String initial = ''}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      final l10n = dialogContext.l10n;
      return AlertDialog(
        title: Text(l10n.paperName),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: l10n.paperNameHint),
          onSubmitted: (v) => Navigator.pop(dialogContext, v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(l10n.add)),
        ],
      );
    },
  );
}

/// Sends [papers] to a saved party one by one. Returns how many didn't go up.
Future<int> uploadPapers(ApiClient api, String partyId, List<PendingPaper> papers) async {
  var failed = 0;
  for (final paper in papers) {
    try {
      await api.uploadPartyDocument(partyId, paper.file, field: paper.field, slot: paper.slot, name: paper.name);
    } catch (_) {
      failed++;
    }
  }
  return failed;
}

/// The party form's details and papers: what was saved ([load]), what is
/// typed, and the papers waiting for the party to be saved.
class PartyExtraDraft {
  final fatherName = TextEditingController();
  final nid = TextEditingController();
  final guarantorName = TextEditingController();
  final guarantorPhone = TextEditingController();
  final guarantorRelation = TextEditingController();
  final _values = <String, TextEditingController>{};

  PartyExtra original = PartyExtra.empty;

  /// The owner chose to type a new NID over the saved one, or to clear it.
  bool replacingNid = false;
  bool clearingNid = false;

  final pending = <PendingPaper>[];

  TextEditingController value(String key) => _values.putIfAbsent(key, TextEditingController.new);

  void load(PartyExtra extra) {
    original = extra;
    fatherName.text = extra.fatherName ?? '';
    nid.clear();
    guarantorName.text = extra.guarantor?.name ?? '';
    guarantorPhone.text = extra.guarantor?.phone ?? '';
    guarantorRelation.text = extra.guarantor?.relation ?? '';
    for (final entry in extra.values.entries) {
      value(entry.key).text = entry.value;
    }
    replacingNid = false;
    clearingNid = false;
    pending.clear();
  }

  /// Something is filled in, saved or typed: the form opens its details.
  bool get hasAnything =>
      original.fatherName != null || original.hasNid || original.guarantor != null || original.values.isNotEmpty || original.documents.isNotEmpty;

  /// The `extra` to send: only what differs from what the party had, so a
  /// part nobody touched is left as it is. Null when nothing changed.
  Json? body(List<PartyFieldSetting> fields) {
    final out = <String, dynamic>{};
    bool on(String key) => fields.any((f) => f.key == key);

    if (on(PartyField.fatherName) && fatherName.text.trim() != (original.fatherName ?? '')) {
      out['fatherName'] = fatherName.text.trim();
    }
    if (on(PartyField.nidNumber)) {
      if (original.hasNid) {
        if (clearingNid) {
          out['nidNumber'] = null;
        } else if (replacingNid && nid.text.trim().isNotEmpty) {
          out['nidNumber'] = nid.text.trim();
        }
      } else if (nid.text.trim().isNotEmpty) {
        out['nidNumber'] = nid.text.trim();
      }
    }
    if (on(PartyField.guarantor)) {
      final g = original.guarantor;
      final name = guarantorName.text.trim();
      final phone = guarantorPhone.text.trim();
      final relation = guarantorRelation.text.trim();
      if (name != (g?.name ?? '') || phone != (g?.phone ?? '') || relation != (g?.relation ?? '')) {
        out['guarantor'] = name.isEmpty && phone.isEmpty && relation.isEmpty ? null : {'name': name, 'phone': phone, 'relation': relation};
      }
    }
    final values = <String, String>{};
    for (final field in fields) {
      if (field.isBuiltIn || field.holdsFiles) continue;
      final typed = _valueText(field, value(field.key).text);
      if (typed != (original.values[field.key] ?? '')) values[field.key] = typed;
    }
    if (values.isNotEmpty) out['values'] = values;
    return out.isEmpty ? null : out;
  }

  /// What the unsaved-changes guard compares.
  Object fingerprint(List<PartyFieldSetting> fields) => [body(fields), replacingNid, clearingNid, pending.length];

  static String _valueText(PartyFieldSetting field, String text) {
    final typed = text.trim();
    return switch (field.type) {
      PartyFieldType.option => field.optionFor(typed) ?? '',
      PartyFieldType.number => typed.replaceAllMapped(RegExp('[০-৯]'), (m) => '${m[0]!.codeUnitAt(0) - 0x09E6}'),
      _ => typed,
    };
  }

  void dispose() {
    for (final c in [fatherName, nid, guarantorName, guarantorPhone, guarantorRelation, ..._values.values]) {
      c.dispose();
    }
  }
}

/// The fields of [fields], in order, over [draft]. [ownsPapers]: the
/// signed-in member is the owner, who alone changes a saved NID or NID side.
class PartyExtraFields extends StatelessWidget {
  const PartyExtraFields({
    super.key,
    required this.draft,
    required this.fields,
    required this.ownsPapers,
    required this.onChanged,
    this.errors = const {},
  });

  final PartyExtraDraft draft;
  final List<PartyFieldSetting> fields;
  final bool ownsPapers;
  final VoidCallback onChanged;

  /// Field errors from the server, keyed `extra.<key>`.
  final Map<String, String> errors;

  int get _paperCount => draft.original.documents.length + draft.pending.length;

  Future<void> _addPaper(BuildContext context, PartyFieldSetting field, {String? slot}) async {
    final l10n = context.l10n;
    final replacing = slot != null && draft.original.nidSide(slot) != null;
    if (!replacing && _paperCount >= PartyField.maxDocuments) {
      showInfo(context, l10n.papersMax);
      return;
    }
    final picked = await pickPaper(context, allowPdf: slot == null);
    if (picked == null || !context.mounted) return;
    var name = slot == null ? null : (slot == 'front' ? 'NID ${l10n.nidFront}' : 'NID ${l10n.nidBack}');
    if (name == null) {
      name = await askPaperName(context, initial: field.isBuiltIn ? '' : partyFieldLabel(l10n, field));
      if (name == null) return;
    }
    draft.pending
      ..removeWhere((p) => slot != null && p.field == field.key && p.slot == slot)
      ..add(PendingPaper(field: field.key, slot: slot, file: picked.$1, name: name, isPdf: picked.$2));
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final field in fields) {
      if (children.isNotEmpty) children.add(const SizedBox(height: Insets.md));
      children.add(_field(context, field));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _field(BuildContext context, PartyFieldSetting field) {
    final l10n = context.l10n;
    final label = partyFieldLabel(l10n, field);
    switch (field.key) {
      case PartyField.fatherName:
        return AppTextField(
          controller: draft.fatherName,
          label: label,
          textCapitalization: TextCapitalization.words,
          errorText: errors['extra.fatherName'],
          onChanged: (_) => onChanged(),
        );
      case PartyField.nidNumber:
        return _nid(context, label);
      case PartyField.guarantor:
        return LabeledField(
          label: label,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppTextField(controller: draft.guarantorName, label: l10n.guarantorName, textCapitalization: TextCapitalization.words, onChanged: (_) => onChanged()),
            const SizedBox(height: Insets.sm),
            AppTextField(
              controller: draft.guarantorPhone,
              label: l10n.guarantorPhone,
              keyboardType: TextInputType.phone,
              prefixIcon: AppIcons.call,
              onChanged: (_) => onChanged(),
            ),
            const SizedBox(height: Insets.sm),
            AppTextField(
              controller: draft.guarantorRelation,
              label: l10n.guarantorRelation,
              hint: l10n.guarantorRelationHint,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => onChanged(),
            ),
          ]),
        );
      case PartyField.nidPhoto:
        return LabeledField(
          label: label,
          child: Row(children: [
            Expanded(child: _nidSide(context, field, 'front', l10n.nidFront)),
            const SizedBox(width: Insets.sm),
            Expanded(child: _nidSide(context, field, 'back', l10n.nidBack)),
          ]),
        );
    }
    if (field.holdsFiles) return _papers(context, field, label);
    final error = errors['extra.${field.key}'];
    return switch (field.type) {
      PartyFieldType.date => DateField(
          label: label,
          value: DateTime.tryParse(draft.value(field.key).text),
          clearable: true,
          onChanged: (date) {
            draft.value(field.key).text = date == null ? '' : isoDay(date);
            onChanged();
          },
        ),
      _ => _ValueInput(field: field, label: label, controller: draft.value(field.key), errorText: error),
    };
  }

  Widget _nid(BuildContext context, String label) {
    final l10n = context.l10n;
    final saved = draft.original;
    if (saved.hasNid && !draft.replacingNid) {
      return LabeledField(
        label: label,
        child: InputDecorator(
          decoration: InputDecoration(
            prefixIcon: const Icon(AppIcons.badge),
            helperText: draft.clearingNid ? l10n.nidWillBeRemoved : (ownsPapers ? null : l10n.nidSavedOwnerOnly),
            suffixIcon: !ownsPapers
                ? const Icon(AppIcons.lock, size: 18)
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    if (!draft.clearingNid)
                      TextButton(
                        onPressed: () {
                          draft.replacingNid = true;
                          onChanged();
                        },
                        child: Text(l10n.nidChange),
                      ),
                    IconButton(
                      tooltip: draft.clearingNid ? l10n.undo : l10n.remove,
                      icon: Icon(draft.clearingNid ? AppIcons.refresh : AppIcons.delete),
                      onPressed: () {
                        draft.clearingNid = !draft.clearingNid;
                        onChanged();
                      },
                    ),
                  ]),
          ),
          child: Text(
            saved.maskedNid!,
            style: draft.clearingNid ? TextStyle(decoration: TextDecoration.lineThrough, color: context.palette.subtle) : null,
          ),
        ),
      );
    }
    return AppTextField(
      controller: draft.nid,
      label: label,
      autofocus: draft.replacingNid,
      keyboardType: TextInputType.number,
      prefixIcon: AppIcons.badge,
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9০-৯ ]')), LengthLimitingTextInputFormatter(24)],
      helperText: l10n.nidHelp,
      errorText: errors['extra.nidNumber'],
      validator: (v) => (v ?? '').trim().isEmpty || normalizeNid(v!) != null ? null : l10n.nidInvalid,
      onChanged: (_) => onChanged(),
    );
  }

  Widget _nidSide(BuildContext context, PartyFieldSetting field, String slot, String label) {
    final l10n = context.l10n;
    final pending = draft.pending.where((p) => p.field == field.key && p.slot == slot).firstOrNull;
    final saved = draft.original.nidSide(slot);
    final locked = saved != null && pending == null && !ownsPapers;
    final status = pending != null ? l10n.paperNew : (saved != null ? (ownsPapers ? l10n.paperSaved : l10n.paperOwnerReplaces) : l10n.takePhoto);
    return AppCard(
      onTap: locked ? null : () => _addPaper(context, field, slot: slot),
      padding: const EdgeInsets.all(Insets.md),
      child: Row(children: [
        Icon(
          pending != null || saved != null ? AppIcons.checkCircle : AppIcons.addPhoto,
          color: pending != null || saved != null ? context.status.success : context.colors.primary,
        ),
        const SizedBox(width: Insets.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(status, style: context.text.bodySmall?.copyWith(color: context.palette.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
        if (pending != null)
          IconButton(
            tooltip: l10n.remove,
            icon: const Icon(AppIcons.close, size: 18),
            onPressed: () {
              draft.pending.remove(pending);
              onChanged();
            },
          )
        else if (locked)
          Icon(AppIcons.lock, size: 16, color: context.palette.subtle),
      ]),
    );
  }

  Widget _papers(BuildContext context, PartyFieldSetting field, String label) {
    final l10n = context.l10n;
    final saved = draft.original.papersOf(field.key);
    final pending = [for (final p in draft.pending) if (p.field == field.key) p];
    return LabeledField(
      label: label,
      child: Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: [
        for (final paper in saved)
          Chip(
            avatar: Icon(paper.isPdf ? AppIcons.document : AppIcons.image, size: 18),
            label: Text(paper.name, overflow: TextOverflow.ellipsis),
          ),
        for (final paper in pending)
          InputChip(
            avatar: Icon(paper.isPdf ? AppIcons.document : AppIcons.image, size: 18),
            label: Text(paper.name.isEmpty ? label : paper.name, overflow: TextOverflow.ellipsis),
            tooltip: l10n.paperNew,
            onDeleted: () {
              draft.pending.remove(paper);
              onChanged();
            },
          ),
        ActionChip(
          avatar: const Icon(AppIcons.add, size: 18),
          label: Text(l10n.addPaper),
          onPressed: () => _addPaper(context, field),
        ),
      ]),
    );
  }
}

/// A text, number or option field the owner added, through the same input
/// the item form uses for its own fields.
class _ValueInput extends StatelessWidget {
  const _ValueInput({required this.field, required this.label, required this.controller, this.errorText});
  final PartyFieldSetting field;
  final String label;
  final TextEditingController controller;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final setting = CustomFieldSetting(
      name: label,
      type: switch (field.type) {
        PartyFieldType.number => CustomFieldType.number,
        PartyFieldType.option => CustomFieldType.option,
        _ => CustomFieldType.text,
      },
      options: field.options,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CustomFieldInput(field: setting, controller: controller),
      if (errorText != null)
        Padding(
          padding: const EdgeInsets.only(top: 4, left: Insets.md),
          child: Text(errorText!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
        ),
    ]);
  }
}
