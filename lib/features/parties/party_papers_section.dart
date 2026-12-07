import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import 'party_extra_form.dart';

/// The party page's "Papers": father's name, the NID (its last four digits;
/// the owner may ask for the rest), guarantor, the owner's own fields and
/// the papers (plan step 2, API_CONTRACT 3.4).
///
/// Anyone who may add parties adds papers here. Only the owner opens one,
/// through a link that works for five minutes, deletes one, or sees who
/// opened them; the server logs every look.
class PartyPapersSection extends ConsumerWidget {
  const PartyPapersSection({super.key, required this.party, required this.onChanged});

  final Party party;

  /// A paper was added or deleted: the page reloads the party.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final fields = store?.partyFields(party.type) ?? const <PartyFieldSetting>[];
    final extra = party.extra;
    final hasDocuments = extra.documents.isNotEmpty;
    if (fields.isEmpty && !hasDocuments && extra.fatherName == null && !extra.hasNid) return const SizedBox.shrink();

    final l10n = context.l10n;
    final owner = store?.ownsPartyPapers ?? false;
    final canAdd = store?.can('parties', 'create') ?? false;
    final paperFields = [for (final f in fields) if (f.holdsFiles) f];
    final missing = party.isCustomer ? extra.missingForCredit(fields) : const <PartyFieldSetting>[];

    final rows = <Widget>[
      for (final field in fields)
        if (!field.holdsFiles) ?_valueRow(context, ref, field, owner),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: SectionCard(
        title: l10n.partyPapers,
        trailing: owner && (extra.hasNid || hasDocuments)
            ? TextButton.icon(
                onPressed: () => _showAccessLog(context, ref),
                icon: const Icon(AppIcons.clockCounter, size: 18),
                label: Text(l10n.accessLog),
              )
            : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (missing.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(Insets.md),
              decoration: BoxDecoration(
                color: context.status.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(Radii.md),
              ),
              child: Row(children: [
                Icon(AppIcons.warning, size: 18, color: context.status.warning),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: Text(
                    l10n.neededForCreditMissing(missing.map((f) => partyFieldLabel(l10n, f)).join(', ')),
                    style: context.text.bodySmall,
                  ),
                ),
              ]),
            ),
            const SizedBox(height: Insets.sm),
          ],
          ...rows,
          for (final paper in extra.documents) _paperRow(context, ref, paper, fields, owner),
          if (canAdd && paperFields.isNotEmpty) ...[
            const SizedBox(height: Insets.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => _addPaper(context, ref, paperFields),
                icon: const Icon(AppIcons.add),
                label: Text(l10n.addPaper),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Widget? _valueRow(BuildContext context, WidgetRef ref, PartyFieldSetting field, bool owner) {
    final l10n = context.l10n;
    final label = partyFieldLabel(l10n, field);
    final extra = party.extra;
    switch (field.key) {
      case PartyField.fatherName:
        return extra.fatherName == null ? null : KeyValueRow(label, extra.fatherName);
      case PartyField.guarantor:
        return extra.guarantor == null ? null : KeyValueRow(label, extra.guarantor!.line);
      case PartyField.nidNumber:
        if (!extra.hasNid) return null;
        return KeyValueRow(
          label,
          extra.maskedNid,
          valueWidget: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(extra.maskedNid!, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            if (owner) ...[
              const SizedBox(width: Insets.xs),
              TextButton(onPressed: () => _revealNid(context, ref), child: Text(l10n.showNid)),
            ],
          ]),
        );
    }
    final value = extra.values[field.key];
    if (value == null) return null;
    return KeyValueRow(label, field.type == PartyFieldType.date ? formatDate(DateTime.tryParse(value)) : value);
  }

  Widget _paperRow(BuildContext context, WidgetRef ref, PartyDocument paper, List<PartyFieldSetting> fields, bool owner) {
    final l10n = context.l10n;
    final field = fields.where((f) => f.key == paper.field).firstOrNull;
    final fieldLabel = field == null
        ? (paper.field == PartyField.nidPhoto ? l10n.partyFieldNidPhoto : l10n.partyFieldOtherPapers)
        : partyFieldLabel(l10n, field);
    return AppListRow(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs),
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: IconTile(paper.isPdf ? AppIcons.document : AppIcons.image, size: 38),
      title: Text(paper.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [fieldLabel, if (paper.size > 0) _size(paper.size), if (paper.addedAt != null) formatDateShort(paper.addedAt)].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: owner
          ? IconButton(tooltip: l10n.delete, icon: const Icon(AppIcons.delete), onPressed: () => _deletePaper(context, ref, paper))
          : Icon(AppIcons.lock, size: 18, color: context.palette.subtle),
      onTap: owner ? () => _openPaper(context, ref, paper) : () => showInfo(context, l10n.paperOwnerOnly),
    );
  }

  static String _size(int bytes) =>
      bytes >= 1024 * 1024 ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB' : '${(bytes / 1024).ceil()} KB';

  Future<void> _revealNid(BuildContext context, WidgetRef ref) async {
    final data = await runWithProgress<Json?>(
      context,
      () async => Json.from(await ref.read(apiClientProvider).post('/parties/${party.id}/nid') as Map),
    );
    final nid = data?.strOrNull('nidNumber');
    if (nid == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final l10n = dialogContext.l10n;
        return AlertDialog(
          title: Text(l10n.partyFieldNid),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(nid, style: dialogContext.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1.2)),
            const SizedBox(height: Insets.sm),
            Text(l10n.nidRevealLogged, style: dialogContext.text.bodySmall?.copyWith(color: dialogContext.palette.muted)),
          ]),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: nid));
                showSuccess(dialogContext, l10n.copied);
              },
              child: Text(l10n.copy),
            ),
            FilledButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.ok)),
          ],
        );
      },
    );
  }

  Future<void> _openPaper(BuildContext context, WidgetRef ref, PartyDocument paper) async {
    final data = await runWithProgress<Json?>(
      context,
      () async => Json.from(await ref.read(apiClientProvider).post('/parties/${party.id}/documents/${paper.id}/link') as Map),
    );
    final url = data?.strOrNull('url');
    if (url == null || !context.mounted) return;
    if (paper.isPdf) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(Insets.lg),
        clipBehavior: Clip.antiAlias,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(paper.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(icon: const Icon(AppIcons.close), onPressed: () => Navigator.pop(dialogContext)),
          ),
          Flexible(
            child: InteractiveViewer(
              maxScale: 5,
              child: Image.network(
                url,
                fit: BoxFit.contain,
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : const Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()),
                // A browser may refuse to draw it here; it still opens on its own.
                errorBuilder: (_, _, _) => Padding(
                  padding: const EdgeInsets.all(Insets.xl),
                  child: OutlinedButton.icon(
                    onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                    icon: const Icon(AppIcons.export),
                    label: Text(dialogContext.l10n.openInBrowser),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _deletePaper(BuildContext context, WidgetRef ref, PartyDocument paper) async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.deleteItemTitle(paper.name),
      message: l10n.deletePaperBody,
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    if (await runTask(context, () => ref.read(apiClientProvider).delete('/parties/${party.id}/documents/${paper.id}'), success: l10n.paperDeleted)) {
      onChanged();
    }
  }

  Future<void> _addPaper(BuildContext context, WidgetRef ref, List<PartyFieldSetting> paperFields) async {
    final l10n = context.l10n;
    final extra = party.extra;
    final field = paperFields.length == 1
        ? paperFields.single
        : await pickOption<PartyFieldSetting>(
            context,
            title: l10n.addPaper,
            options: paperFields,
            label: (f) => partyFieldLabel(l10n, f),
            icon: (f) => f.key == PartyField.nidPhoto ? AppIcons.badge : AppIcons.document,
          );
    if (field == null || !context.mounted) return;

    String? slot;
    if (field.key == PartyField.nidPhoto) {
      final owner = ref.read(storeProvider)?.ownsPartyPapers ?? false;
      // A side that has a photo is the owner's to replace.
      final sides = [for (final s in const ['front', 'back']) if (owner || extra.nidSide(s) == null) s];
      if (sides.isEmpty) {
        showInfo(context, l10n.paperOwnerReplaces);
        return;
      }
      slot = await pickOption<String>(
        context,
        title: l10n.partyFieldNidPhoto,
        options: sides,
        label: (s) => [s == 'front' ? l10n.nidFront : l10n.nidBack, if (extra.nidSide(s) != null) '(${l10n.paperSaved})'].join(' '),
        icon: (_) => AppIcons.badge,
      );
      if (slot == null || !context.mounted) return;
    } else if (extra.documents.length >= PartyField.maxDocuments) {
      showInfo(context, l10n.papersMax);
      return;
    }

    final picked = await pickPaper(context, allowPdf: slot == null);
    if (picked == null || !context.mounted) return;
    final name = slot != null
        ? 'NID ${slot == 'front' ? l10n.nidFront : l10n.nidBack}'
        : await askPaperName(context, initial: field.isBuiltIn ? '' : partyFieldLabel(l10n, field));
    if (name == null || !context.mounted) return;
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).uploadPartyDocument(party.id, picked.$1, field: field.key, slot: slot, name: name),
      success: l10n.paperAdded,
    );
    if (ok) onChanged();
  }

  Future<void> _showAccessLog(BuildContext context, WidgetRef ref) async {
    final rows = await runWithProgress<List<Json>>(context, () => ref.read(apiClientProvider).getList('/parties/${party.id}/access-log', cache: false));
    if (rows == null || !context.mounted) return;
    await showAppSheet<void>(
      context,
      title: context.l10n.accessLog,
      subtitle: party.name,
      builder: (sheetContext) {
        final l10n = sheetContext.l10n;
        if (rows.isEmpty) {
          return Padding(padding: const EdgeInsets.all(Insets.xl), child: Text(l10n.accessLogEmpty));
        }
        return Column(mainAxisSize: MainAxisSize.min, children: [
          for (final row in rows)
            ListTile(
              leading: Icon(row.str('kind') == 'nid' ? AppIcons.badge : AppIcons.document),
              title: Text(row.str('userName')),
              subtitle: Text(row.str('kind') == 'nid' ? l10n.accessLogNid : l10n.accessLogDocument(row.str('documentName'))),
              trailing: Text(formatDateTime(row.date('at')), style: sheetContext.text.bodySmall),
            ),
        ]);
      },
    );
  }
}
