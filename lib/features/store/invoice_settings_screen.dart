import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../l10n/l10n.dart';

/// `GET /invoice-settings` — how this store's invoices print. The web reads
/// the same record, so the two clients cannot drift (docs/INVOICE_PLAN.md).
final invoiceSettingsProvider = FutureProvider.autoDispose<InvoiceSettings>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['store'] ?? 0));
  return InvoiceSettings.fromJson(await ref.read(apiClientProvider).getJson('/invoice-settings'));
});

class InvoiceSettingsScreen extends ConsumerStatefulWidget {
  const InvoiceSettingsScreen({super.key});

  @override
  ConsumerState<InvoiceSettingsScreen> createState() => _InvoiceSettingsScreenState();
}

class _InvoiceSettingsScreenState extends ConsumerState<InvoiceSettingsScreen> with UnsavedChangesGuard {
  /// The edited copy; null until the server's settings arrive.
  InvoiceSettings? _draft;
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _terms = TextEditingController();
  final _footer = TextEditingController();

  @override
  Object? formFingerprint() => _draft == null ? null : _current.toJson();

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    _terms.dispose();
    _footer.dispose();
    super.dispose();
  }

  void _adopt(InvoiceSettings settings) {
    _draft = settings;
    _phone.text = settings.storePhone;
    _address.text = settings.storeAddress;
    _terms.text = settings.termsNote;
    _footer.text = settings.footerNote;
    rememberPristine();
  }

  void _edit(InvoiceSettings next) => setState(() => _draft = next);

  InvoiceSettings get _current => _draft!.copyWith(
        storePhone: _phone.text,
        storeAddress: _address.text,
        termsNote: _terms.text,
        footerNote: _footer.text,
      );

  Future<void> _save() async {
    final body = _current.toJson();
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).put('/invoice-settings', body: body),
      success: context.l10n.settingsSaved,
    );
    if (!ok) return;
    // The store context carries these too (every invoice reads them there).
    await ref.read(storeContextProvider.notifier).reload();
    if (!mounted) return;
    markSaved();
    setState(() => _adopt(_current));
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(invoiceSettingsProvider);
    // Everyone who can print an invoice may look at how it prints; only an
    // owner or manager may change it (server: organization:update).
    final canEdit = ref.watch(storeProvider)?.can('organization', 'update') ?? false;
    // Adopt the server's copy once; later refreshes must not throw away edits.
    if (_draft == null && async.hasValue) _adopt(async.value!);
    final draft = _draft;

    return guardPop(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.invoiceSettingsTitle)),
        bottomNavigationBar: draft == null || !canEdit
            ? null
            : BottomActionBar(
                child: FilledButton(
                  onPressed: hasUnsavedChanges ? _save : null,
                  child: Text(l10n.saveSettings),
                ),
              ),
        body: draft == null
            ? AsyncValueView<InvoiceSettings>(
                value: async,
                onRetry: () => ref.invalidate(invoiceSettingsProvider),
                data: (_) => const SizedBox.shrink(),
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: Insets.xxl),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                    child: Text(l10n.invoiceSettingsHelp, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionLabel(l10n.storeContactSection, padding: const EdgeInsets.fromLTRB(Insets.xs, 0, Insets.xs, Insets.sm)),
                        AppCard(
                          child: Column(children: [
                            Text(l10n.storeContactHelp, style: context.text.bodySmall),
                            const SizedBox(height: Insets.md),
                            AppTextField(
                              controller: _phone,
                              label: l10n.phone,
                              enabled: canEdit,
                              keyboardType: TextInputType.phone,
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: Insets.md),
                            AppTextField(
                              controller: _address,
                              label: l10n.address,
                              enabled: canEdit,
                              maxLines: 2,
                              onChanged: (_) => setState(() {}),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
                  SettingsSection(
                    title: l10n.invoiceShowsSection,
                    children: [
                      for (final (icon, label, value, apply) in <(IconData, String, bool, InvoiceSettings Function(bool))>[
                        (AppIcons.image, l10n.showStoreLogo, draft.showLogo, (v) => _current.copyWith(showLogo: v)),
                        (AppIcons.call, l10n.showCustomerPhoneLabel, draft.showCustomerPhone, (v) => _current.copyWith(showCustomerPhone: v)),
                        (AppIcons.place, l10n.showCustomerAddressLabel, draft.showCustomerAddress, (v) => _current.copyWith(showCustomerAddress: v)),
                        (AppIcons.barcode, l10n.showInvoiceBarcode, draft.showBarcode, (v) => _current.copyWith(showBarcode: v)),
                        (AppIcons.note, l10n.showAmountInWordsLabel, draft.showAmountInWords, (v) => _current.copyWith(showAmountInWords: v)),
                        (AppIcons.checkCircle, l10n.showPaidStamp, draft.showPaymentStatusStamp, (v) => _current.copyWith(showPaymentStatusStamp: v)),
                        (AppIcons.edit, l10n.showSignatureLines, draft.showSignatures, (v) => _current.copyWith(showSignatures: v)),
                        (AppIcons.items, l10n.showTotalQuantityLabel, draft.showTotalQuantity, (v) => _current.copyWith(showTotalQuantity: v)),
                      ])
                        SettingsSwitchRow(
                          icon: icon,
                          iconColor: context.palette.muted,
                          title: label,
                          value: value,
                          onChanged: canEdit ? (v) => _edit(apply(v)) : null,
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionLabel(l10n.invoiceNotesSection, padding: const EdgeInsets.fromLTRB(Insets.xs, 0, Insets.xs, Insets.sm)),
                        AppCard(
                          child: Column(children: [
                            AppTextField(
                              controller: _terms,
                              label: l10n.invoiceTermsLabel,
                              hint: l10n.invoiceTermsHint,
                              enabled: canEdit,
                              maxLines: 2,
                              onChanged: (_) => setState(() {}),
                            ),
                            const SizedBox(height: Insets.md),
                            AppTextField(
                              controller: _footer,
                              label: l10n.invoiceFooterLabel,
                              hint: l10n.invoiceFooterHint,
                              enabled: canEdit,
                              maxLines: 2,
                              onChanged: (_) => setState(() {}),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
