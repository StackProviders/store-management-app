import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/pdf/invoice_pdf.dart' show fallbackMemoTemplate;
import '../../core/providers.dart';
import '../../core/setting_help.dart';
import '../../core/widgets/app_modal.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart' show ifPlanAllows, planName;
import 'memo_goods_editor.dart';
import 'memo_templates.dart';

/// `GET /invoice-settings` — how this store's invoices print. The web reads
/// the same record, so the two clients cannot drift (docs/INVOICE_PLAN.md).
final invoiceSettingsProvider = FutureProvider.autoDispose<InvoiceSettings>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['store'] ?? 0));
  return InvoiceSettings.fromJson(await ref.read(apiClientProvider).getJson('/invoice-settings'));
});

/// Inks that print well, like a memo pad's (NEXT_TASKS §৬): dark enough for
/// a black-and-white printer too.
const memoInks = ['#1D4F91', '#0F6E56', '#7A1F2B', '#8A3B12', '#6B2D5C', '#1F3A5F', '#2F2F2F', '#9C1C24'];

Color _color(String hex) => Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

/// One number being edited, with the services it takes.
class _PhoneDraft {
  _PhoneDraft(InvoicePhone phone)
    : number = TextEditingController(text: phone.number),
      whatsapp = phone.whatsapp,
      bkash = phone.bkash,
      nagad = phone.nagad;

  final TextEditingController number;
  bool whatsapp;
  bool bkash;
  bool nagad;

  InvoicePhone get value => InvoicePhone(number.text.trim(), whatsapp: whatsapp, bkash: bkash, nagad: nagad);
}

class InvoiceSettingsScreen extends ConsumerStatefulWidget {
  const InvoiceSettingsScreen({super.key});

  @override
  ConsumerState<InvoiceSettingsScreen> createState() => _InvoiceSettingsScreenState();
}

class _InvoiceSettingsScreenState extends ConsumerState<InvoiceSettingsScreen> with UnsavedChangesGuard {
  /// The edited copy; null until the server's settings arrive.
  InvoiceSettings? _draft;
  final _address = TextEditingController();
  final _terms = TextEditingController();
  final _footer = TextEditingController();
  final _topLine = TextEditingController();
  final _proprietor = TextEditingController();
  final _tagline = TextEditingController();
  final _facebook = TextEditingController();
  final _website = TextEditingController();
  List<_PhoneDraft> _phones = [];
  List<MemoGoodDraft> _goods = [];

  /// The store's logo as it will be after saving (it is the store's own,
  /// so saving changes it everywhere); empty for none.
  List<String> _logo = [];
  String? _savedLogo;

  List<TextEditingController> get _texts => [_address, _terms, _footer, _topLine, _proprietor, _tagline, _facebook, _website];

  @override
  Object? formFingerprint() => _draft == null ? null : {..._current.toJson(), 'logo': _logo.firstOrNull};

  @override
  void dispose() {
    for (final controller in _texts) {
      controller.dispose();
    }
    for (final phone in _phones) {
      phone.number.dispose();
    }
    for (final good in _goods) {
      good.name.dispose();
    }
    super.dispose();
  }

  void _adopt(InvoiceSettings settings, String? logo) {
    _draft = settings;
    _savedLogo = logo;
    _logo = logo == null ? [] : [logo];
    _address.text = settings.storeAddress;
    _terms.text = settings.termsNote;
    _footer.text = settings.footerNote;
    _topLine.text = settings.topLine;
    _proprietor.text = settings.proprietor;
    _tagline.text = settings.tagline;
    _facebook.text = settings.facebook;
    _website.text = settings.website;
    for (final phone in _phones) {
      phone.number.dispose();
    }
    // A store from before the list has its one number in storePhone.
    _phones = [
      for (final phone
          in settings.phones.isNotEmpty ? settings.phones : [if (settings.storePhone.trim().isNotEmpty) InvoicePhone(settings.storePhone.trim())])
        _PhoneDraft(phone),
    ];
    _setGoods([for (final good in settings.goods) MemoGoodDraft(good)]);
    rememberPristine();
  }

  void _edit(InvoiceSettings next) => setState(() => _draft = next);

  /// [next] in place of the pictures being edited; a removed one's field goes
  /// once the frame that still shows it is over.
  void _setGoods(List<MemoGoodDraft> next) {
    final gone = [for (final good in _goods) if (!next.contains(good)) good];
    _goods = next;
    if (gone.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final good in gone) {
        good.name.dispose();
      }
    });
  }

  InvoiceSettings get _current {
    final phones = [
      for (final phone in _phones)
        if (phone.number.text.trim().isNotEmpty) phone.value,
    ];
    return _draft!.copyWith(
      // The roll receipt and older apps print this one.
      storePhone: phones.isEmpty ? '' : phones.first.number,
      phones: phones,
      storeAddress: _address.text,
      termsNote: _terms.text,
      footerNote: _footer.text,
      topLine: _topLine.text,
      proprietor: _proprietor.text,
      tagline: _tagline.text,
      goods: [for (final good in _goods) ?good.value(memoL10n(context, _draft!))],
      facebook: _facebook.text,
      website: _website.text,
    );
  }

  Future<void> _save() async {
    final body = _current.toJson();
    final logo = _logo.firstOrNull;
    final logoChanged = logo != _savedLogo;
    final api = ref.read(apiClientProvider);
    final ok = await runTask(context, () async {
      await api.put('/invoice-settings', body: body);
      // The logo is the store's own, as in Store settings.
      if (logoChanged) await api.patch('/stores/current', body: {'logo': logo});
    }, success: context.l10n.settingsSaved);
    if (!ok) return;
    // The store context carries these too (every invoice reads them there),
    // and the chosen design with them.
    await ref.read(storeContextProvider.notifier).reload();
    if (logoChanged) await ref.read(sessionProvider.notifier).reloadMe();
    if (!mounted) return;
    markSaved();
    setState(() => _adopt(_current, logo));
  }

  String _paperLabel(AppLocalizations l10n, InvoicePaper paper) => switch (paper) {
    InvoicePaper.a4 => l10n.a4Invoice,
    InvoicePaper.a5 => l10n.a5Invoice,
    InvoicePaper.roll80 => l10n.receipt80mmPrinter,
    InvoicePaper.roll58 => l10n.receipt58mmPrinter,
  };

  String _titleLabel(AppLocalizations l10n, InvoiceDocumentTitle title) => switch (title) {
    InvoiceDocumentTitle.invoice => l10n.docTitleInvoice,
    InvoiceDocumentTitle.cashMemo => l10n.docTitleCashMemo,
    InvoiceDocumentTitle.both => l10n.docTitleBoth,
  };

  String _languageLabel(AppLocalizations l10n, MemoLanguage language) => switch (language) {
    MemoLanguage.app => l10n.memoLanguageApp,
    MemoLanguage.bn => 'বাংলা',
    MemoLanguage.en => 'English',
  };

  /// The choices from the server, or what is known offline: the design the
  /// store uses now.
  List<MemoTemplateChoice> _choices(AsyncValue<List<MemoTemplateChoice>> async, StoreContext? store) {
    final list = async.value;
    if (list != null && list.isNotEmpty) return list;
    final current = store?.invoiceTemplate ?? fallbackMemoTemplate;
    return [MemoTemplateChoice(key: current.key, nameBn: current.nameBn, nameEn: current.nameEn, template: current)];
  }

  /// The design [key] draws; the memo pad when it can't be had.
  MemoTemplate _templateOf(String key, List<MemoTemplateChoice> choices, StoreContext? store) {
    for (final choice in choices) {
      if (choice.key == key && choice.template != null) return choice.template!;
    }
    return store?.invoiceTemplate?.key == key ? store!.invoiceTemplate! : fallbackMemoTemplate;
  }

  Map<String, Object?> _sample(BuildContext context, InvoiceSettings settings, StoreContext? store) =>
      sampleInvoice(memoL10n(context, settings), storeName: store?.name ?? 'My Store', logo: _logo.firstOrNull, qr: settings.showVerifyQr);

  /// [saved] as the store's plan prints it.
  InvoiceSettings _printed(InvoiceSettings saved, StoreContext? store) => store?.printed(saved) ?? saved;

  Future<void> _pickTemplate(List<MemoTemplateChoice> choices, StoreContext? store) async {
    final settings = _printed(_current, store);
    final picked = await Navigator.of(context).push<MemoTemplateChoice>(
      MaterialPageRoute(
        builder: (_) =>
            MemoTemplatePickerScreen(choices: choices, selected: settings.template, invoice: _sample(context, settings, store), settings: settings),
      ),
    );
    if (picked != null) _edit(_current.copyWith(template: picked.key));
  }

  void _preview(List<MemoTemplateChoice> choices, StoreContext? store) {
    final settings = _printed(_current, store);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MemoPreviewScreen(
          invoice: _sample(context, settings, store),
          settings: settings,
          template: _templateOf(settings.template, choices, store),
        ),
      ),
    );
  }

  Future<void> _pickInk() async {
    final l10n = context.l10n;
    final custom = TextEditingController(text: _draft!.accentColor);
    final picked = await showAppModal<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => Padding(
        padding: EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg + MediaQuery.viewInsetsOf(sheet).bottom),
        child: StatefulBuilder(
          builder: (sheet, setSheet) {
            final hex = custom.text.trim();
            final valid = RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.memoInk, style: sheet.text.titleMedium),
                const SizedBox(height: Insets.xs),
                Text(l10n.memoInkHelp, style: sheet.text.bodySmall),
                const SizedBox(height: Insets.md),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(AppIcons.document),
                  title: Text(l10n.memoInkTemplate),
                  onTap: () => Navigator.of(sheet).pop(''),
                ),
                Wrap(
                  spacing: Insets.md,
                  runSpacing: Insets.md,
                  children: [
                    for (final ink in memoInks)
                      Semantics(
                        button: true,
                        label: ink,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.of(sheet).pop(ink),
                          child: CircleAvatar(radius: 20, backgroundColor: _color(ink)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: Insets.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AppTextField(controller: custom, label: l10n.memoInkCustom, hint: '#1D4F91', onChanged: (_) => setSheet(() {})),
                    ),
                    const SizedBox(width: Insets.sm),
                    Padding(
                      padding: const EdgeInsets.only(top: Insets.xs),
                      child: FilledButton(onPressed: valid ? () => Navigator.of(sheet).pop(hex.toUpperCase()) : null, child: Text(l10n.save)),
                    ),
                  ],
                ),
                if (hex.isNotEmpty && !valid)
                  Padding(
                    padding: const EdgeInsets.only(top: Insets.xs),
                    child: Text(l10n.memoInkInvalid, style: sheet.text.bodySmall?.copyWith(color: sheet.status.danger)),
                  ),
              ],
            );
          },
        ),
      ),
    );
    custom.dispose();
    if (picked != null) _edit(_current.copyWith(accentColor: picked));
  }

  Widget _phoneRow(BuildContext context, _PhoneDraft phone, bool canEdit) {
    final l10n = context.l10n;
    Widget service(String label, bool value, void Function(bool) set) =>
        FilterChip(showCheckmark: true, label: Text(label), selected: value, onSelected: canEdit ? (on) => setState(() => set(on)) : null);
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: phone.number,
                  label: l10n.phone,
                  enabled: canEdit,
                  keyboardType: TextInputType.phone,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (canEdit)
                IconButton(
                  tooltip: l10n.remove,
                  icon: const Icon(AppIcons.close),
                  onPressed: () => setState(() {
                    _phones.remove(phone);
                    phone.number.dispose();
                  }),
                ),
            ],
          ),
          const SizedBox(height: Insets.xs),
          Wrap(
            spacing: Insets.sm,
            children: [
              service(l10n.whatsapp, phone.whatsapp, (on) => phone.whatsapp = on),
              service(l10n.methodBkash, phone.bkash, (on) => phone.bkash = on),
              service(l10n.methodNagad, phone.nagad, (on) => phone.nagad = on),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(title, padding: const EdgeInsets.fromLTRB(Insets.xs, 0, Insets.xs, Insets.sm)),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ],
    ),
  );

  Widget _field(TextEditingController controller, String label, bool canEdit, {String? hint, int maxLines = 1, TextInputType? keyboard}) => Padding(
    padding: const EdgeInsets.only(top: Insets.md),
    child: AppTextField(
      controller: controller,
      label: label,
      hint: hint,
      enabled: canEdit,
      maxLines: maxLines,
      keyboardType: keyboard,
      suffix: settingHelp(context.l10n, label) == null ? null : SettingHelpButton(label),
      onChanged: (_) => setState(() {}),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bangla = l10n.localeName.startsWith('bn');
    final async = ref.watch(invoiceSettingsProvider);
    final store = ref.watch(storeProvider);
    final choicesAsync = ref.watch(memoTemplateChoicesProvider);
    // Everyone who can print an invoice may look at how it prints; only an
    // owner or manager may change it (server: organization:update).
    final canEdit = store?.can('organization', 'update') ?? false;
    // Adopt the server's copy once; later refreshes must not throw away edits.
    if (_draft == null && async.hasValue) _adopt(async.value!, store?.logo);
    final draft = _draft;
    final choices = _choices(choicesAsync, store);
    // What the plan leaves out shows as it prints, with a lock; what was
    // chosen before stays saved for an upgrade (NEXT_TASKS ১১).
    final prints = draft == null ? null : _printed(draft, store);
    bool locked(String feature) => !(store?.has(feature) ?? true);
    Widget? lock(String feature) => locked(feature) ? Icon(AppIcons.lock, size: 18, color: context.palette.subtle) : null;
    VoidCallback? unlessLocked(String feature, VoidCallback action) =>
        !canEdit ? null : () => ifPlanAllows(context, ref, feature, action);
    final ownsLogo = !locked(PlanFeature.customBranding);
    final ownsDesign = !locked(PlanFeature.memoDesign);
    MemoTemplateChoice? chosen;
    for (final choice in choices) {
      if (choice.key == prints?.template) chosen = choice;
    }

    return guardPop(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.invoiceSettingsTitle)),
        bottomNavigationBar: draft == null || !canEdit
            ? null
            : BottomActionBar(
                child: FilledButton(onPressed: hasUnsavedChanges ? _save : null, child: Text(l10n.saveSettings)),
              ),
        body: draft == null
            ? AsyncValueView<InvoiceSettings>(
                value: async,
                onRetry: () => ref.invalidate(invoiceSettingsProvider),
                data: (_) => const SizedBox.shrink(),
              )
            : LayoutBuilder(
                builder: (context, box) {
                  final preview = _livePreview(context, draft, choices, store);
                  final settings = ListView(
                    padding: const EdgeInsets.only(bottom: Insets.xxl),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                        child: Text(l10n.invoiceSettingsHelp, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
                      ),
                      SettingsSection(
                        title: l10n.memoDesign,
                        children: [
                          SettingsRow(
                            icon: AppIcons.document,
                            title: l10n.memoDesign,
                            subtitle: chosen?.name(bangla) ?? prints!.template,
                            trailing: lock(PlanFeature.memoTemplates),
                            onTap: unlessLocked(PlanFeature.memoTemplates, () => unawaited(_pickTemplate(choices, store))),
                          ),
                          SettingsRow(
                            icon: AppIcons.edit,
                            iconColor: prints!.accentColor.isEmpty ? context.palette.muted : _color(prints.accentColor),
                            title: l10n.memoInk,
                            subtitle: prints.accentColor.isEmpty ? l10n.memoInkTemplate : prints.accentColor,
                            trailing: lock(PlanFeature.memoDesign),
                            onTap: unlessLocked(PlanFeature.memoDesign, () => unawaited(_pickInk())),
                          ),
                          SettingsRow(
                            icon: AppIcons.language,
                            iconColor: context.status.violet,
                            title: l10n.memoLanguage,
                            subtitle: _languageLabel(l10n, prints.language),
                            trailing: lock(PlanFeature.memoDesign),
                            onTap: unlessLocked(PlanFeature.memoDesign, () async {
                              final picked = await pickOption<MemoLanguage>(
                                context,
                                title: l10n.memoLanguage,
                                options: MemoLanguage.values,
                                label: (language) => _languageLabel(l10n, language),
                                selected: draft.language,
                              );
                              if (picked != null) _edit(_current.copyWith(language: picked));
                            }),
                          ),
                          if (prints.madeWith case final line? when line.isNotEmpty)
                            SettingsRow(
                              icon: AppIcons.note,
                              iconColor: context.palette.muted,
                              title: l10n.memoMadeWithTitle,
                              subtitle: line,
                              trailing: lock(PlanFeature.memoDesign),
                              onTap: unlessLocked(PlanFeature.memoDesign, () {}),
                            ),
                        ],
                      ),
                      if (choicesAsync.hasError)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
                          child: Text(l10n.memoDesignOffline, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
                        child: Text(l10n.memoLanguageHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                      ),
                      SettingsSection(
                        children: [
                          SettingsRow(
                            icon: AppIcons.print,
                            title: l10n.invoicePaper,
                            subtitle: _paperLabel(l10n, draft.paper),
                            onTap: !canEdit
                                ? null
                                : () async {
                                    final picked = await pickOption<InvoicePaper>(
                                      context,
                                      title: l10n.invoicePaper,
                                      options: InvoicePaper.values,
                                      label: (p) => _paperLabel(l10n, p),
                                      selected: draft.paper,
                                    );
                                    if (picked != null) _edit(_current.copyWith(paper: picked));
                                  },
                          ),
                          SettingsRow(
                            icon: AppIcons.document,
                            iconColor: context.status.info,
                            title: l10n.invoiceDocumentName,
                            subtitle: _titleLabel(l10n, draft.documentTitle),
                            onTap: !canEdit
                                ? null
                                : () async {
                                    final picked = await pickOption<InvoiceDocumentTitle>(
                                      context,
                                      title: l10n.invoiceDocumentName,
                                      options: InvoiceDocumentTitle.values,
                                      label: (t) => _titleLabel(l10n, t),
                                      selected: draft.documentTitle,
                                    );
                                    if (picked != null) _edit(_current.copyWith(documentTitle: picked));
                                  },
                          ),
                        ],
                      ),
                      _card(context, l10n.memoLogoSection, [
                        Text(l10n.memoLogoHelp, style: context.text.bodySmall),
                        if (canEdit) ...[
                          const SizedBox(height: Insets.md),
                          PhotoPickerField(
                            urls: _logo,
                            purpose: 'logos',
                            maxPhotos: 1,
                            label: l10n.logo,
                            onChanged: (urls) => setState(() => _logo = urls),
                          ),
                        ],
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: SettingTitle(l10n.memoShowLogo),
                          secondary: lock(PlanFeature.customBranding),
                          value: prints.showLogo,
                          onChanged: !canEdit
                              ? null
                              : (on) => ifPlanAllows(context, ref, PlanFeature.customBranding, () => _edit(_current.copyWith(showLogo: on))),
                        ),
                        if (prints.showLogo && ownsLogo) ...[
                          Text(l10n.memoLogoPosition, style: context.text.labelLarge),
                          const SizedBox(height: Insets.sm),
                          SegmentedButton<MemoLogoPosition>(
                            segments: [
                              ButtonSegment(value: MemoLogoPosition.left, label: Text(l10n.memoLogoLeft)),
                              ButtonSegment(value: MemoLogoPosition.center, label: Text(l10n.memoLogoCenter)),
                              ButtonSegment(value: MemoLogoPosition.right, label: Text(l10n.memoLogoRight)),
                            ],
                            selected: {prints.logoPosition},
                            onSelectionChanged: !canEdit
                                ? null
                                : (picked) => ifPlanAllows(
                                      context,
                                      ref,
                                      PlanFeature.memoDesign,
                                      () => _edit(_current.copyWith(logoPosition: picked.first)),
                                    ),
                          ),
                          if (!ownsDesign)
                            Padding(
                              padding: const EdgeInsets.only(top: Insets.xs),
                              child: Text(
                                l10n.featureNeedsPlan(l10n.memoLogoPosition, planName(l10n, PlanFeature.cheapestPlan(PlanFeature.memoDesign))),
                                style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                              ),
                            ),
                        ],
                      ]),
                      _card(context, l10n.memoHeaderSection, [
                        Text(l10n.memoHeaderHelp, style: context.text.bodySmall),
                        _field(_topLine, l10n.memoTopLine, canEdit, hint: l10n.memoTopLineHint),
                        _field(_proprietor, l10n.memoProprietor, canEdit),
                        _field(_tagline, l10n.memoTagline, canEdit, hint: l10n.memoTaglineHint, maxLines: 3),
                        _field(_address, l10n.address, canEdit, maxLines: 2),
                        const SizedBox(height: Insets.xs),
                        Text(l10n.memoLineBreakHelp, style: context.text.bodySmall),
                        const SizedBox(height: Insets.md),
                        SettingTitle(l10n.memoHeadFirst, style: context.text.labelLarge),
                        const SizedBox(height: Insets.sm),
                        SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(value: false, label: Text(l10n.memoTagline)),
                            ButtonSegment(value: true, label: Text(l10n.address)),
                          ],
                          selected: {draft.addressFirst},
                          onSelectionChanged: canEdit ? (picked) => _edit(_current.copyWith(addressFirst: picked.first)) : null,
                        ),
                        const SizedBox(height: Insets.lg),
                        MemoGoodsEditor(
                          goods: _goods,
                          words: memoL10n(context, draft),
                          type: store?.shopProfile?.type,
                          ink: prints.accentColor.isEmpty ? null : _color(prints.accentColor),
                          enabled: canEdit,
                          onChanged: (goods) => setState(() => _setGoods(goods)),
                        ),
                      ]),
                      _card(context, l10n.memoPhones, [
                        Text(l10n.memoPhonesHelp, style: context.text.bodySmall),
                        const SizedBox(height: Insets.md),
                        for (final phone in _phones) _phoneRow(context, phone, canEdit),
                        if (canEdit && _phones.length < 4)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              icon: const Icon(AppIcons.add),
                              label: Text(l10n.memoAddPhone),
                              onPressed: () => setState(() => _phones.add(_PhoneDraft(const InvoicePhone('')))),
                            ),
                          ),
                        _field(_facebook, l10n.memoFacebook, canEdit, hint: l10n.memoFacebookHint, keyboard: TextInputType.url),
                        _field(_website, l10n.memoWebsite, canEdit, keyboard: TextInputType.url),
                      ]),
                      SettingsSection(
                        title: l10n.invoiceShowsSection,
                        children: [
                          for (final (icon, label, help, value, apply) in <(IconData, String, String?, bool, InvoiceSettings Function(bool))>[
                            (AppIcons.call, l10n.showContactIconsLabel, null, draft.showContactIcons, (v) => _current.copyWith(showContactIcons: v)),
                            (
                              AppIcons.call,
                              l10n.showCustomerPhoneLabel,
                              null,
                              draft.showCustomerPhone,
                              (v) => _current.copyWith(showCustomerPhone: v),
                            ),
                            (
                              AppIcons.place,
                              l10n.showCustomerAddressLabel,
                              null,
                              draft.showCustomerAddress,
                              (v) => _current.copyWith(showCustomerAddress: v),
                            ),
                            (AppIcons.barcode, l10n.showInvoiceBarcode, null, draft.showBarcode, (v) => _current.copyWith(showBarcode: v)),
                            (
                              AppIcons.barcode,
                              l10n.showVerifyQrLabel,
                              l10n.showVerifyQrHelp,
                              draft.showVerifyQr,
                              (v) => _current.copyWith(showVerifyQr: v),
                            ),
                            (
                              AppIcons.note,
                              l10n.showAmountInWordsLabel,
                              null,
                              draft.showAmountInWords,
                              (v) => _current.copyWith(showAmountInWords: v),
                            ),
                            (
                              AppIcons.checkCircle,
                              l10n.showPaidStamp,
                              l10n.showPaidStampHelp,
                              draft.showPaymentStatusStamp,
                              (v) => _current.copyWith(showPaymentStatusStamp: v),
                            ),
                            (AppIcons.edit, l10n.showSignatureLines, null, draft.showSignatures, (v) => _current.copyWith(showSignatures: v)),
                            (
                              AppIcons.items,
                              l10n.showTotalQuantityLabel,
                              null,
                              draft.showTotalQuantity,
                              (v) => _current.copyWith(showTotalQuantity: v),
                            ),
                          ])
                            SettingsSwitchRow(
                              icon: icon,
                              iconColor: context.palette.muted,
                              title: label,
                              subtitle: help,
                              value: value,
                              onChanged: canEdit ? (v) => _edit(apply(v)) : null,
                            ),
                        ],
                      ),
                      _card(context, l10n.invoiceNotesSection, [
                        _field(_terms, l10n.invoiceTermsLabel, canEdit, hint: l10n.invoiceTermsHint, maxLines: 2),
                        _field(_footer, l10n.invoiceFooterLabel, canEdit, hint: l10n.invoiceFooterHint, maxLines: 2),
                      ]),
                    ],
                  );
                  // Desktop: the memo beside the settings. Phone: the memo on
                  // top, the settings scrolling under it.
                  if (box.maxWidth >= 900) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: settings),
                        SizedBox(width: 480, child: preview),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      SizedBox(height: box.maxHeight * 0.42, child: preview),
                      Expanded(child: settings),
                    ],
                  );
                },
              ),
      ),
    );
  }

  /// The memo as these settings print it, redrawn as they change.
  Widget _livePreview(BuildContext context, InvoiceSettings draft, List<MemoTemplateChoice> choices, StoreContext? store) {
    final settings = _printed(_current, store);
    final template = _templateOf(settings.template, choices, store);
    return ColoredBox(
      color: context.palette.field,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: LiveMemoPreview(
              invoice: _sample(context, settings, store),
              settings: settings,
              template: template,
              onTap: () => _preview(choices, store),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.md, 0, Insets.md, Insets.sm),
            child: Text(
              context.l10n.memoLivePreviewHint,
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(color: context.palette.muted),
            ),
          ),
        ],
      ),
    );
  }
}
