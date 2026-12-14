import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/shop_types.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../store/memo_templates.dart';
import 'admin_screens.dart' show adminChanged, adminRevisionProvider;

// Platform console → Memo templates (server API_CONTRACT §16.4, NEXT_TASKS
// §৬). A template is a file (server docs/mobile-api/INVOICE_TEMPLATES.md);
// the console uploads new ones and says which kinds of shop see each and
// which kind starts with it. Nothing is deleted, only hidden.

/// One row of `GET /admin/invoice-templates`.
class AdminTemplate {
  const AdminTemplate({
    required this.key,
    required this.nameBn,
    required this.nameEn,
    required this.descriptionBn,
    required this.descriptionEn,
    required this.spec,
    required this.template,
    required this.builtIn,
    required this.shopTypes,
    required this.defaultFor,
    required this.hidden,
    required this.storesUsing,
  });

  final String key;
  final String nameBn;
  final String nameEn;
  final String descriptionBn;
  final String descriptionEn;

  /// The file as the server keeps it; null for classic.
  final Json? spec;

  /// The file as this app draws it; null for classic, or a file this app
  /// version can't draw.
  final MemoTemplate? template;
  final bool builtIn;
  final Set<String> shopTypes;
  final Set<String> defaultFor;
  final bool hidden;
  final int? storesUsing;

  bool get isClassic => key == classicTemplate;
  String name(bool bangla) => bangla ? nameBn : nameEn;
  String description(bool bangla) => bangla ? descriptionBn : descriptionEn;

  factory AdminTemplate.fromJson(Json json) {
    final key = json.str('key', classicTemplate);
    final name = json.obj('name');
    final description = json.obj('description');
    final spec = json['spec'];
    return AdminTemplate(
      key: key,
      nameBn: name.str('bn', key),
      nameEn: name.str('en', key),
      descriptionBn: description.str('bn', ''),
      descriptionEn: description.str('en', ''),
      spec: spec is Map ? Json.from(spec) : null,
      template: MemoTemplate.tryParse(spec),
      builtIn: json.boolean('builtIn'),
      shopTypes: {...json.strList('shopTypes')},
      defaultFor: {...json.strList('defaultFor')},
      hidden: json.boolean('hidden'),
      storesUsing: json.intOrNull('storesUsing'),
    );
  }
}

final _templatesProvider = FutureProvider.autoDispose<List<AdminTemplate>>((ref) async {
  ref.watch(adminRevisionProvider);
  final rows = await ref.read(apiClientProvider).getList('/admin/invoice-templates', noStore: true, cache: false);
  return rows.map(AdminTemplate.fromJson).toList();
});

/// The sample sale every console preview draws, in the app's language.
Json _sample(BuildContext context) => sampleInvoice(context.l10n, storeName: 'My Store', qr: true);

/// What a template draws with in a preview: the console's own choices only.
InvoiceSettings _previewSettings(String key) => InvoiceSettings(
      template: key,
      documentTitle: InvoiceDocumentTitle.cashMemo,
      topLine: 'বিসমিল্লাহির রাহমানির রাহিম',
      proprietor: 'মোঃ আব্দুর রহিম',
      tagline: 'এখানে টিভি, ফ্রিজ, এসি, ফ্যান ও সব ধরনের ইলেকট্রিক মাল পাওয়া যায়',
      storeAddress: 'সাতমাথা, বগুড়া',
      phones: const [InvoicePhone('01711-223344', whatsapp: true, bkash: true, nagad: true), InvoicePhone('01811-556677', bkash: true)],
      facebook: 'mystore',
      website: 'mystore.com.bd',
      showVerifyQr: true,
      termsNote: 'বিক্রিত মাল ফেরত নেওয়া হয় না',
    );

void _openPreview(BuildContext context, MemoTemplate? template, String key, String title) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MemoPreviewScreen(invoice: _sample(context), settings: _previewSettings(key), template: template, title: title),
      ),
    );

class AdminTemplatesScreen extends ConsumerWidget {
  const AdminTemplatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final bangla = l10n.localeName.startsWith('bn');
    final async = ref.watch(_templatesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminTemplates)),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(AppIcons.add),
        label: Text(l10n.adminTemplateUpload),
        onPressed: () => context.push('/admin/templates/upload'),
      ),
      body: AsyncValueView<List<AdminTemplate>>(
        value: async,
        onRetry: () => ref.invalidate(_templatesProvider),
        data: (rows) => RefreshIndicator(
          onRefresh: () => ref.refresh(_templatesProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 96),
            children: [
              Text(l10n.adminTemplatesHelp, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
              const SizedBox(height: Insets.md),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.md),
                  child: AppCard(
                    onTap: () => context.push('/admin/templates/${row.key}'),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      MemoThumbnail(invoice: _sample(context), settings: _previewSettings(row.key), template: row.template, width: 72),
                      const SizedBox(width: Insets.md),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(row.name(bangla), style: context.text.titleMedium),
                          Text(row.key, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                          const SizedBox(height: Insets.xs),
                          Wrap(spacing: Insets.xs, runSpacing: Insets.xs, children: [
                            StatusChip(
                              row.builtIn ? 'builtIn' : 'uploaded',
                              label: row.builtIn ? l10n.adminTemplateBuiltIn : l10n.adminTemplateUploaded,
                              tone: row.builtIn ? Tone.neutral : Tone.info,
                              dense: true,
                            ),
                            if (row.hidden) StatusChip('hidden', label: l10n.adminTemplateHidden, tone: Tone.warning, dense: true),
                            if (row.storesUsing != null)
                              StatusChip('using', label: l10n.adminTemplateStoresUsing(formatNumber(row.storesUsing!)), tone: Tone.success, dense: true),
                          ]),
                          if (row.defaultFor.isNotEmpty) ...[
                            const SizedBox(height: Insets.xs),
                            Text(
                              '${l10n.adminTemplateDefaultFor}: ${_typeNames(l10n, row.defaultFor)}',
                              style: context.text.bodySmall,
                            ),
                          ],
                        ]),
                      ),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _typeNames(AppLocalizations l10n, Set<String> ids) =>
    [for (final type in ShopCatalog.types) if (ids.contains(type.id.name)) type.name(l10n)].join(', ');

/// Ticks for kinds of shop: who sees a template, and who starts with it.
class _TypeChips extends StatelessWidget {
  const _TypeChips({required this.selected, required this.onChanged, this.only});

  final Set<String> selected;
  final ValueChanged<Set<String>>? onChanged;

  /// The kinds that may be ticked; null for all of them.
  final Set<String>? only;

  @override
  Widget build(BuildContext context) => Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: [
        for (final type in ShopCatalog.types)
          FilterChip(
            showCheckmark: true,
            label: Text(type.name(context.l10n)),
            selected: selected.contains(type.id.name),
            onSelected: onChanged == null || (only != null && !only!.contains(type.id.name))
                ? null
                : (on) => onChanged!(on ? {...selected, type.id.name} : ({...selected}..remove(type.id.name))),
          ),
      ]);
}

class AdminTemplateDetailScreen extends ConsumerStatefulWidget {
  const AdminTemplateDetailScreen({super.key, required this.templateKey});

  final String templateKey;

  @override
  ConsumerState<AdminTemplateDetailScreen> createState() => _AdminTemplateDetailScreenState();
}

class _AdminTemplateDetailScreenState extends ConsumerState<AdminTemplateDetailScreen> {
  Set<String>? _shopTypes;
  Set<String>? _defaultFor;
  bool? _hidden;

  Future<void> _save(AdminTemplate row) async {
    final shopTypes = _shopTypes ?? row.shopTypes;
    final body = <String, Object?>{
      if (_shopTypes != null && !row.isClassic) 'shopTypes': shopTypes.toList(),
      // A default must be a kind that sees the template.
      if (_defaultFor != null || _shopTypes != null) 'defaultFor': (_defaultFor ?? row.defaultFor).where(shopTypes.contains).toList(),
      if (_hidden != null) 'hidden': _hidden,
    };
    if (body.isEmpty) return;
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).patch('/admin/invoice-templates/${row.key}', body: body, noStore: true),
      success: context.l10n.settingsSaved,
    );
    if (!ok || !mounted) return;
    adminChanged(ref);
    setState(() {
      _shopTypes = null;
      _defaultFor = null;
      _hidden = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bangla = l10n.localeName.startsWith('bn');
    final async = ref.watch(_templatesProvider);
    AdminTemplate? row;
    for (final candidate in async.value ?? const <AdminTemplate>[]) {
      if (candidate.key == widget.templateKey) row = candidate;
    }
    final changed = _shopTypes != null || _defaultFor != null || _hidden != null;
    return Scaffold(
      appBar: AppBar(title: Text(row?.name(bangla) ?? widget.templateKey)),
      bottomNavigationBar: row == null
          ? null
          : BottomActionBar(
              child: FilledButton(onPressed: changed ? () => _save(row!) : null, child: Text(l10n.saveSettings)),
            ),
      body: row == null
          ? AsyncValueView<List<AdminTemplate>>(
              value: async,
              onRetry: () => ref.invalidate(_templatesProvider),
              data: (_) => Center(child: Text('${l10n.pageNotFound}: ${widget.templateKey}')),
            )
          : _body(context, row, bangla),
    );
  }

  Widget _body(BuildContext context, AdminTemplate row, bool bangla) {
    final l10n = context.l10n;
    final shopTypes = _shopTypes ?? row.shopTypes;
    final defaultFor = (_defaultFor ?? row.defaultFor).where(shopTypes.contains).toSet();
    final hidden = _hidden ?? row.hidden;
    return ListView(
      padding: const EdgeInsets.only(bottom: Insets.xxl),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
              onTap: () => _openPreview(context, row.template, row.key, row.name(bangla)),
              child: MemoThumbnail(invoice: _sample(context), settings: _previewSettings(row.key), template: row.template, width: 120),
            ),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(row.key, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                if (row.description(bangla).isNotEmpty) Text(row.description(bangla), style: context.text.bodyMedium),
                const SizedBox(height: Insets.sm),
                if (row.storesUsing != null) Text(l10n.adminTemplateStoresUsing(formatNumber(row.storesUsing!)), style: context.text.bodySmall),
                if (!row.isClassic && row.template == null)
                  Text(l10n.adminTemplateNotDrawable, style: context.text.bodySmall?.copyWith(color: context.status.danger)),
                TextButton.icon(
                  icon: const Icon(AppIcons.visible),
                  label: Text(l10n.memoPreview),
                  onPressed: () => _openPreview(context, row.template, row.key, row.name(bangla)),
                ),
              ]),
            ),
          ]),
        ),
        _section(context, l10n.adminTemplateShopTypes, [
          if (row.isClassic)
            Text(l10n.adminTemplateClassicNote, style: context.text.bodySmall)
          else
            _TypeChips(selected: shopTypes, onChanged: (next) => setState(() => _shopTypes = next)),
        ]),
        _section(context, l10n.adminTemplateDefaultFor, [
          Text(l10n.adminTemplateDefaultHelp, style: context.text.bodySmall),
          const SizedBox(height: Insets.sm),
          _TypeChips(
            selected: defaultFor,
            only: hidden ? const {} : shopTypes,
            onChanged: (next) => setState(() => _defaultFor = next),
          ),
        ]),
        if (!row.isClassic)
          SettingsSection(children: [
            SettingsSwitchRow(
              icon: AppIcons.visible,
              iconColor: context.palette.muted,
              title: l10n.adminTemplateHide,
              subtitle: l10n.adminTemplateHideHelp,
              value: hidden,
              onChanged: (on) => setState(() {
                _hidden = on;
                // Hiding takes its defaults away (the server does the same).
                if (on) _defaultFor = {};
              }),
            ),
            if (!row.builtIn)
              SettingsRow(
                icon: AppIcons.export,
                iconColor: context.status.info,
                title: l10n.adminTemplateReplace,
                subtitle: l10n.adminTemplateReplaceHelp,
                onTap: () => context.push('/admin/templates/upload?replace=${row.key}'),
              ),
          ]),
      ],
    );
  }

  Widget _section(BuildContext context, String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionLabel(title, padding: const EdgeInsets.fromLTRB(Insets.xs, 0, Insets.xs, Insets.sm)),
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
        ]),
      );
}

/// A new template from its file, looked at before it goes up; or, with
/// [replace], a new version of an uploaded one.
class AdminTemplateUploadScreen extends ConsumerStatefulWidget {
  const AdminTemplateUploadScreen({super.key, this.replace});

  final String? replace;

  @override
  ConsumerState<AdminTemplateUploadScreen> createState() => _AdminTemplateUploadScreenState();
}

class _AdminTemplateUploadScreenState extends ConsumerState<AdminTemplateUploadScreen> {
  final _file = TextEditingController();
  String? _error;
  Json? _spec;
  MemoTemplate? _template;
  Set<String> _shopTypes = {};
  Set<String> _defaultFor = {};

  @override
  void dispose() {
    _file.dispose();
    super.dispose();
  }

  void _show({String? error, Json? spec, MemoTemplate? template}) => setState(() {
        _error = error;
        _spec = spec;
        _template = template;
      });

  void _check() {
    final l10n = context.l10n;
    Object? decoded;
    try {
      decoded = jsonDecode(_file.text);
    } on FormatException {
      _show(error: l10n.adminTemplateNotJson);
      return;
    }
    final template = MemoTemplate.tryParse(decoded);
    if (template == null || decoded is! Map) {
      _show(error: l10n.adminTemplateNotDrawable);
      return;
    }
    if (widget.replace != null && template.key != widget.replace) {
      _show(error: 'key: "${template.key}" ≠ "${widget.replace}"');
      return;
    }
    _show(spec: Json.from(decoded), template: template);
  }

  Future<void> _pickFile() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'JSON', extensions: ['json'], mimeTypes: ['application/json'], uniformTypeIdentifiers: ['public.json']),
    ]);
    if (file == null) return;
    _file.text = await file.readAsString();
    _check();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text == null) return;
    _file.text = data!.text!;
    _check();
  }

  Future<void> _upload() async {
    final spec = _spec;
    if (spec == null) return;
    final api = ref.read(apiClientProvider);
    final replace = widget.replace;
    final ok = await runTask(
      context,
      () => replace == null
          ? api.create('/admin/invoice-templates', {
              'spec': spec,
              'shopTypes': _shopTypes.toList(),
              'defaultFor': _defaultFor.where(_shopTypes.contains).toList(),
            }, noStore: true)
          : api.patch('/admin/invoice-templates/$replace', body: {'spec': spec}, noStore: true),
      success: context.l10n.adminTemplateUploaded1,
    );
    if (!ok || !mounted) return;
    adminChanged(ref);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bangla = l10n.localeName.startsWith('bn');
    final template = _template;
    return Scaffold(
      appBar: AppBar(title: Text(widget.replace == null ? l10n.adminTemplateUpload : l10n.adminTemplateReplace)),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(onPressed: template == null ? null : _upload, child: Text(l10n.adminTemplateUpload)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Insets.lg),
        children: [
          Text(l10n.adminTemplateFileHelp, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
          const SizedBox(height: Insets.md),
          Wrap(spacing: Insets.sm, children: [
            OutlinedButton.icon(icon: const Icon(AppIcons.document), label: Text(l10n.adminTemplateFile), onPressed: _pickFile),
            OutlinedButton.icon(icon: const Icon(AppIcons.copy), label: Text(l10n.adminTemplatePaste), onPressed: _paste),
          ]),
          const SizedBox(height: Insets.md),
          AppTextField(
            controller: _file,
            label: l10n.adminTemplateFile,
            hint: '{ "format": 1, "key": "…", … }',
            maxLines: 10,
            onChanged: (_) => _show(error: _error),
          ),
          const SizedBox(height: Insets.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonal(onPressed: _file.text.trim().isEmpty ? null : _check, child: Text(l10n.adminTemplateCheck)),
          ),
          if (_error != null) ...[
            const SizedBox(height: Insets.sm),
            Text(_error!, style: context.text.bodyMedium?.copyWith(color: context.status.danger)),
          ],
          if (template != null) ...[
            const SizedBox(height: Insets.lg),
            AppCard(
              onTap: () => _openPreview(context, template, template.key, template.name(bangla)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                MemoThumbnail(
                  key: ValueKey(_file.text.hashCode),
                  invoice: _sample(context),
                  settings: _previewSettings(template.key),
                  template: template,
                  width: 110,
                ),
                const SizedBox(width: Insets.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(template.name(bangla), style: context.text.titleMedium),
                    Text(template.key, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                    if (template.description(bangla).isNotEmpty) Text(template.description(bangla), style: context.text.bodySmall),
                    const SizedBox(height: Insets.sm),
                    Text(l10n.memoPreview, style: context.text.labelLarge?.copyWith(color: context.colors.primary)),
                  ]),
                ),
              ]),
            ),
            if (widget.replace == null) ...[
              const SizedBox(height: Insets.lg),
              SectionLabel(l10n.adminTemplateShopTypes),
              _TypeChips(selected: _shopTypes, onChanged: (next) => setState(() => _shopTypes = next)),
              const SizedBox(height: Insets.lg),
              SectionLabel(l10n.adminTemplateDefaultFor),
              Text(l10n.adminTemplateDefaultHelp, style: context.text.bodySmall),
              const SizedBox(height: Insets.sm),
              _TypeChips(selected: _defaultFor, only: _shopTypes, onChanged: (next) => setState(() => _defaultFor = next)),
            ],
          ],
        ],
      ),
    );
  }
}
