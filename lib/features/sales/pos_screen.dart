import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/hardware_scanner.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import 'sale_detail_screen.dart';

/// One cart line. Quantity is in the chosen unit; serial-tracked items carry
/// one serial per unit.
class CartLine {
  CartLine({required this.item, this.quantity = 1, required this.unitPrice, this.useSecondaryUnit = false, List<String>? serials, this.warrantyLabel, this.warrantyDays, Map<String, String>? customFields})
      : serials = serials ?? [],
        customFields = customFields ?? {};

  final Item item;
  int quantity;
  int unitPrice;
  bool useSecondaryUnit;
  final List<String> serials;
  String? warrantyLabel;
  int? warrantyDays;
  final Map<String, String> customFields;

  bool get hasSecondary => item.secondaryUnit != null && (item.conversionRate ?? 0) > 0;
  int get primaryPrice => item.salePrice;
  int get secondaryPrice {
    final custom = item.customFields?['secondarySalePrice'];
    if (custom is num && custom >= 0) return custom.round();
    final rate = item.conversionRate ?? 0;
    return rate > 0 ? (item.salePrice / rate).round() : item.salePrice;
  }

  String? get unitName => useSecondaryUnit ? item.secondaryUnit?.shortName : item.unit?.shortName;
  int get total => quantity * unitPrice;

  /// Stock consumed in base units (secondary when a conversion exists).
  int get baseQuantity => (!useSecondaryUnit && (item.conversionRate ?? 0) > 0) ? quantity * item.conversionRate! : quantity;

  Map<String, dynamic> toPayload() => {
        'itemId': item.id,
        'itemName': item.name,
        'quantity': quantity,
        'unitPrice': unitPrice,
        if (serials.isNotEmpty) 'serialNo': serials.join(','),
        'unit': ?unitName,
        'primaryUnit': ?item.unit?.shortName,
        'secondaryUnit': ?item.secondaryUnit?.shortName,
        if (hasSecondary) 'conversionRate': item.conversionRate,
        'useSecondaryUnit': useSecondaryUnit,
        'primaryUnitPrice': primaryPrice,
        if (hasSecondary) 'secondaryUnitPrice': secondaryPrice,
        if (warrantyLabel != null && warrantyLabel!.isNotEmpty) 'warrantyLabel': warrantyLabel,
        'warrantyDays': ?warrantyDays,
        if (customFields.values.any((v) => v.isNotEmpty)) 'customFields': {for (final e in customFields.entries) if (e.value.isNotEmpty) e.key: e.value},
      };
}

/// New sale / edit sale — the counter screen (docs/UI_UX.md §5.2).
class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key, this.editId, this.startWithScan = false});
  final String? editId;
  final bool startWithScan;

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final _lines = <CartLine>[];
  Party? _party;
  final _walkInName = TextEditingController();
  final _walkInPhone = TextEditingController();
  final _walkInAddress = TextEditingController();
  int _discount = 0;
  String _invoiceNumber = '';
  DateTime? _invoiceDate;
  bool _loadingEdit = false;
  Object? _loadError;
  final _saveKey = IdempotencyKey();
  Timer? _draftTimer;
  String? _lastDraft;

  /// The cart autosaves per store, so an app kill mid-sale loses nothing
  /// (docs/ARCHITECTURE.md §8). Captured up front: `ref` is unusable in dispose.
  late final SharedPreferences _prefs;
  String? _draftKey;

  bool get _isEdit => widget.editId != null;
  int get _subtotal => _lines.fold(0, (sum, l) => sum + l.total);
  int get _total => (_subtotal - _discount).clamp(0, 1 << 52);
  ItemSettings get _settings => ref.read(storeProvider)?.itemSettings ?? const ItemSettings();

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(preferencesProvider);
    final storeId = ref.read(activeStoreIdProvider);
    _draftKey = storeId == null || _isEdit ? null : 'draft.pos.$storeId';
    for (final controller in [_walkInName, _walkInPhone, _walkInAddress]) {
      controller.addListener(_scheduleDraftSave);
    }
    if (_isEdit) {
      _loadSale();
      return;
    }
    final restored = _restoreDraft();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (restored) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.l10n.restoredCart),
          action: SnackBarAction(label: context.l10n.startOver, onPressed: _reset),
        ));
      }
      if (widget.startWithScan) _scanToCart();
    });
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _writeDraft();
    _walkInName.dispose();
    _walkInPhone.dispose();
    _walkInAddress.dispose();
    super.dispose();
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _scheduleDraftSave();
  }

  void _scheduleDraftSave() {
    if (_isEdit) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 800), _writeDraft);
  }

  bool get _cartIsEmpty =>
      _lines.isEmpty && _party == null && _walkInName.text.trim().isEmpty && _walkInPhone.text.trim().isEmpty && _walkInAddress.text.trim().isEmpty;

  void _writeDraft() {
    final key = _draftKey;
    if (key == null) return;
    final prefs = _prefs;
    if (_cartIsEmpty) {
      _lastDraft = null;
      unawaited(prefs.remove(key));
      return;
    }
    final encoded = jsonEncode(PosDraft(
      lines: _lines,
      party: _party,
      walkInName: _walkInName.text,
      walkInPhone: _walkInPhone.text,
      walkInAddress: _walkInAddress.text,
      discount: _discount,
    ).toJson());
    if (encoded == _lastDraft) return;
    _lastDraft = encoded;
    unawaited(prefs.setString(key, encoded));
  }

  bool _restoreDraft() {
    final key = _draftKey;
    final raw = key == null ? null : _prefs.getString(key);
    if (raw == null) return false;
    try {
      final draft = PosDraft.fromJson(jsonDecode(raw) as Json);
      if (draft.lines.isEmpty && draft.party == null) return false;
      final catalog = ref.read(catalogProvider);
      _lines.addAll(draft.lines.map((line) {
        // Prefer the freshest prices/stock from the catalog cache.
        final fresh = catalog.byId(line.item.id);
        return fresh == null
            ? line
            : CartLine(
                item: fresh,
                quantity: line.quantity,
                unitPrice: line.unitPrice,
                useSecondaryUnit: line.useSecondaryUnit,
                serials: line.serials,
                warrantyLabel: line.warrantyLabel,
                warrantyDays: line.warrantyDays,
                customFields: line.customFields,
              );
      }));
      _party = draft.party;
      _walkInName.text = draft.walkInName;
      _walkInPhone.text = draft.walkInPhone;
      _walkInAddress.text = draft.walkInAddress;
      _discount = draft.discount;
      _lastDraft = raw;
      return true;
    } catch (_) {
      unawaited(_prefs.remove(key!));
      return false;
    }
  }

  void _clearDraft() {
    _draftTimer?.cancel();
    _lastDraft = null;
    final key = _draftKey;
    if (key != null) unawaited(_prefs.remove(key));
  }

  Future<void> _loadSale() async {
    setState(() => _loadingEdit = true);
    try {
      final sale = Sale.fromJson(await ref.read(apiClientProvider).getJson('/sales/${widget.editId}'));
      final catalog = ref.read(catalogProvider);
      _lines.clear();
      for (final line in sale.lines) {
        final item = catalog.byId(line.itemId ?? '') ??
            Item(id: line.itemId ?? '', name: line.itemName, salePrice: line.primaryUnitPrice ?? line.price, conversionRate: line.conversionRate);
        _lines.add(CartLine(
          item: item,
          quantity: line.quantity,
          unitPrice: line.price,
          useSecondaryUnit: line.useSecondaryUnit,
          serials: line.serials,
          warrantyLabel: line.warrantyLabel,
          warrantyDays: line.warrantyDays,
          customFields: Map.of(line.customFields),
        ));
      }
      if (sale.partyId != null && sale.partyName != 'Cash Sale') {
        _party = Party(id: sale.partyId!, type: 'customer', name: sale.partyName, phone: sale.customerPhone);
      } else {
        _walkInName.text = sale.billingName ?? '';
        _walkInPhone.text = sale.customerPhone ?? '';
      }
      _walkInAddress.text = sale.billingAddress ?? '';
      _discount = sale.discount;
      _invoiceNumber = sale.invoiceNumber;
      _invoiceDate = sale.invoiceDate;
      _editReceived = sale.receivedAmount;
      _editMethod = sale.paymentMethod ?? 'cash';
      _editNotes = sale.notes ?? '';
    } catch (error) {
      _loadError = error;
    }
    if (mounted) setState(() => _loadingEdit = false);
  }

  int? _editReceived;
  String? _editMethod;
  String? _editNotes;

  // ── Cart operations ──────────────────────────────────────────────────

  int _priceFor(Item item, int quantity, {bool secondary = false}) {
    if (!secondary &&
        _settings.wholesalePrice &&
        item.wholesalePrice > 0 &&
        item.minWholesaleQty > 0 &&
        quantity >= item.minWholesaleQty) {
      return item.wholesalePrice;
    }
    return item.salePrice;
  }

  void _addItem(Item item, {String? serial}) {
    HapticFeedback.selectionClick();
    setState(() {
      final existing = _lines.where((l) => l.item.id == item.id).firstOrNull;
      if (existing != null) {
        if (serial != null) {
          if (!existing.serials.contains(serial)) existing.serials.add(serial);
          existing.quantity = existing.serials.length;
        } else {
          existing.quantity++;
        }
        if (!existing.useSecondaryUnit) existing.unitPrice = _priceFor(item, existing.quantity);
        return;
      }
      final warranty = item.defaultWarranty;
      _lines.add(CartLine(
        item: item,
        unitPrice: _priceFor(item, 1),
        serials: serial == null ? null : [serial],
        warrantyLabel: warranty != null && warranty.days > 0 ? warranty.label : null,
        warrantyDays: warranty != null && warranty.days > 0 ? warranty.days : null,
        customFields: {
          for (final field in _settings.customFields) field.name: item.customFieldValues[field.name] ?? '',
        },
      ));
    });
  }

  /// Resolves a scanned code: item code (local), else serial number (server).
  Future<bool> _handleCode(String code) async {
    final catalog = ref.read(catalogProvider);
    final byCode = catalog.byCode(code);
    if (byCode != null) {
      if (byCode.serialNoTracking) {
        // A tracked item needs a serial: open the serial picker for it.
        _addItem(byCode);
        if (mounted) await _editSerials(_lines.firstWhere((l) => l.item.id == byCode.id));
      } else {
        _addItem(byCode);
      }
      return true;
    }
    try {
      final serial = await ref.read(apiClientProvider).getJson('/serials/lookup', query: {'serialNo': code});
      if (serial['isSold'] == true) {
        if (mounted) showInfo(context, context.l10n.serialAlreadySold(code));
        return false;
      }
      final item = catalog.byId(serial['itemId']?.toString() ?? '');
      if (item != null) {
        _addItem(item, serial: serial['serialNo']?.toString() ?? code);
        return true;
      }
    } on ApiException catch (error) {
      if (!error.isNotFound && mounted) showError(context, error);
    }
    if (mounted) _offerCreate(code);
    return false;
  }

  /// Unknown code: offer to create the item with it (docs/UI_UX.md §5.6).
  void _offerCreate(String code) {
    final canCreate = ref.read(storeProvider)?.can('items', 'create') ?? false;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.l10n.noItemForCode(code)),
        action: canCreate
            ? SnackBarAction(
                label: context.l10n.createItem,
                onPressed: () async {
                  await context.push('/items/new?code=${Uri.encodeComponent(code)}');
                  await ref.read(catalogProvider.notifier).sync();
                  final created = ref.read(catalogProvider).byCode(code);
                  if (created != null && mounted) _addItem(created);
                },
              )
            : null,
      ));
  }

  Future<void> _scanToCart() => scanContinuous(context, title: context.l10n.scanItems, hint: context.l10n.scanItemsHint, onScan: _handleCode);

  Future<void> _visualSearch() async {
    final item = await findItemByPhoto(context, ref);
    if (item == null || !mounted) return;
    _addItem(item);
    if (item.serialNoTracking) await _editSerials(_lines.firstWhere((l) => l.item.id == item.id));
  }

  Future<void> _pickItem() async {
    final item = await pickItem(context);
    if (item == null || !mounted) return;
    _addItem(item);
    if (item.serialNoTracking) await _editSerials(_lines.firstWhere((l) => l.item.id == item.id));
  }

  void _removeLine(CartLine line) {
    final index = _lines.indexOf(line);
    setState(() => _lines.remove(line));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.l10n.removedItem(line.item.name)),
        action: SnackBarAction(label: context.l10n.undo, onPressed: () => setState(() => _lines.insert(index.clamp(0, _lines.length), line))),
      ));
  }

  Future<void> _editSerials(CartLine line) async {
    final selected = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(heightFactor: 0.85, child: _SerialPicker(item: line.item, selected: line.serials)),
    );
    if (selected == null) return;
    setState(() {
      line.serials
        ..clear()
        ..addAll(selected);
      line.quantity = selected.isEmpty ? 1 : selected.length;
    });
  }

  Future<void> _editLine(CartLine line) async {
    final price = TextEditingController(text: '${line.unitPrice}');
    final form = GlobalKey<FormState>();
    final warrantyOptions = _settings.warrantyOptions;
    String? warranty = line.warrantyLabel;
    final customControllers = {for (final f in _settings.customFields) f.name: TextEditingController(text: line.customFields[f.name] ?? '')};
    final maxPrice = line.item.maxSalePrice;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(line.item.name, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: Insets.lg),
                  MoneyField(
                    controller: price,
                    label: sheetContext.l10n.pricePer(line.unitName ?? sheetContext.l10n.unit),
                    autofocus: true,
                    helperText: maxPrice > 0 ? sheetContext.l10n.maxPrice(formatMoney(maxPrice)) : null,
                    validator: (v) {
                      final value = parseMoney(v ?? '');
                      if (maxPrice > 0 && value > maxPrice && !line.useSecondaryUnit) return sheetContext.l10n.priceAboveMax(formatMoney(maxPrice));
                      return null;
                    },
                  ),
                  if (_settings.warrantyEnabled) ...[
                    const SizedBox(height: Insets.md),
                    DropdownButtonFormField<String>(
                      initialValue: warrantyOptions.any((w) => w.label == warranty) ? warranty : null,
                      decoration: InputDecoration(labelText: sheetContext.l10n.warranty),
                      items: [
                        for (final option in warrantyOptions) DropdownMenuItem(value: option.label, child: Text(option.label)),
                      ],
                      onChanged: (v) => setSheet(() => warranty = v),
                    ),
                  ],
                  for (final entry in customControllers.entries) ...[
                    const SizedBox(height: Insets.md),
                    AppTextField(controller: entry.value, label: entry.key),
                  ],
                  const SizedBox(height: Insets.xl),
                  FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate()) Navigator.pop(sheetContext, true);
                    },
                    child: Text(sheetContext.l10n.apply),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (saved != true) return;
    setState(() {
      line.unitPrice = parseMoney(price.text);
      final option = warrantyOptions.where((w) => w.label == warranty).firstOrNull;
      line.warrantyLabel = option == null || option.days == 0 ? null : option.label;
      line.warrantyDays = option == null || option.days == 0 ? null : option.days;
      for (final entry in customControllers.entries) {
        line.customFields[entry.key] = entry.value.text.trim();
      }
    });
  }

  Future<void> _pickCustomer() async {
    final party = await pickParty(context, type: 'customer', title: context.l10n.customer);
    if (party != null) setState(() => _party = party);
  }

  // ── Save ─────────────────────────────────────────────────────────────

  Map<String, dynamic> _payload({required String status, required int received, required String method, String? notes, String? imageUrl}) => {
        if (_invoiceNumber.isNotEmpty) 'invoiceNumber': _invoiceNumber,
        if (_invoiceDate != null) 'invoiceDate': _invoiceDate!.toUtc().toIso8601String(),
        if (_party != null) ...{
          'partyId': _party!.id,
          'partyName': _party!.name,
          if (_party!.phone != null) 'customerPhone': _party!.phone,
        } else ...{
          if (_walkInName.text.trim().isNotEmpty) 'billingName': _walkInName.text.trim(),
          if (_walkInPhone.text.trim().isNotEmpty) 'customerPhone': _walkInPhone.text.trim(),
        },
        if (_walkInAddress.text.trim().isNotEmpty) 'billingAddress': _walkInAddress.text.trim(),
        'items': _lines.map((l) => l.toPayload()).toList(),
        'discount': _discount,
        'paymentMethod': method,
        'receivedAmount': received,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        'imageUrl': ?imageUrl,
        'status': status,
      };

  String? _validateCart() {
    if (_lines.isEmpty) return context.l10n.addAtLeastOneItem;
    for (final line in _lines) {
      if (line.item.serialNoTracking && line.serials.length != line.quantity) {
        return context.l10n.pickSerialsFor(line.quantity, line.item.name);
      }
    }
    return null;
  }

  Future<void> _saveDraft() async {
    if (_lines.isEmpty) {
      showInfo(context, context.l10n.addAtLeastOneItem);
      return;
    }
    await _submit(_payload(status: 'draft', received: 0, method: 'cash'));
  }

  Future<void> _checkout() async {
    final problem = _validateCart();
    if (problem != null) {
      showInfo(context, problem);
      return;
    }
    final result = await showModalBottomSheet<_CheckoutResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CheckoutSheet(
        total: _total,
        initialReceived: _editReceived ?? _total,
        initialMethod: _editMethod ?? 'cash',
        initialNotes: _editNotes ?? '',
        hasParty: _party != null,
      ),
    );
    if (result == null) return;
    await _submit(_payload(status: 'completed', received: result.received, method: result.method, notes: result.notes, imageUrl: result.imageUrl));
  }

  Future<void> _submit(Map<String, dynamic> body) async {
    final api = ref.read(apiClientProvider);
    final id = await runWithProgress<String?>(context, () async {
      if (_isEdit) {
        await api.patch('/sales/${widget.editId}', body: body);
        return widget.editId;
      }
      final created = await api.create('/sales', body, idempotencyKey: _saveKey.forBody(body)) as Map;
      return created['id']?.toString();
    });
    if (id == null || !mounted) return;
    ref.notifyChanged(['sales', 'items', 'parties', 'payments']);
    unawaited(ref.read(catalogProvider.notifier).sync());
    if (_isEdit) {
      showSuccess(context, context.l10n.saleUpdated);
      context.pop();
      return;
    }
    final total = _total;
    // The sale is on the server: the cart and its draft are done.
    _reset();
    await _showSuccess(id, total, body['status'] == 'draft');
  }

  Future<void> _showSuccess(String saleId, int total, bool draft) async {
    unawaited(HapticFeedback.heavyImpact());
    final action = await showModalBottomSheet<String>(
      context: context,
      isDismissible: false,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.check_circle_rounded, size: 64, color: sheetContext.status.success),
              const SizedBox(height: Insets.md),
              Text(draft ? sheetContext.l10n.draftSaved : sheetContext.l10n.saleCompleted, textAlign: TextAlign.center, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              Text(formatMoney(total), textAlign: TextAlign.center, style: moneyStyle(sheetContext.text.headlineSmall)),
              const SizedBox(height: Insets.xl),
              if (!draft) ...[
                FilledButton.icon(onPressed: () => Navigator.pop(sheetContext, 'share'), icon: const Icon(Icons.share_outlined), label: Text(sheetContext.l10n.shareInvoice)),
                const SizedBox(height: Insets.sm),
                OutlinedButton.icon(onPressed: () => Navigator.pop(sheetContext, 'print'), icon: const Icon(Icons.print_outlined), label: Text(sheetContext.l10n.print)),
                const SizedBox(height: Insets.sm),
              ],
              OutlinedButton.icon(onPressed: () => Navigator.pop(sheetContext, 'new'), icon: const Icon(Icons.add_rounded), label: Text(sheetContext.l10n.newSale)),
              TextButton(onPressed: () => Navigator.pop(sheetContext, 'view'), child: Text(sheetContext.l10n.viewSale)),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'share':
      case 'print':
        await shareOrPrintInvoice(context, ref, '/sales/$saleId/invoice', print: action == 'print');
      case 'view':
        context.pushReplacement('/sales/$saleId');
    }
  }

  void _reset() {
    setState(() {
      _lines.clear();
      _party = null;
      _walkInName.clear();
      _walkInPhone.clear();
      _walkInAddress.clear();
      _discount = 0;
      _saveKey.reset();
    });
    _clearDraft();
  }

  /// Back with items in the cart: keep it for later (autosaved), discard, or stay.
  Future<void> _confirmLeave() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(sheetContext.l10n.leaveSaleTitle, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.sm),
            Text(sheetContext.l10n.leaveSaleBody, style: sheetContext.text.bodyMedium?.copyWith(color: sheetContext.colors.onSurfaceVariant)),
            const SizedBox(height: Insets.xl),
            FilledButton(onPressed: () => Navigator.pop(sheetContext, 'keep'), child: Text(sheetContext.l10n.keepCartForLater)),
            const SizedBox(height: Insets.sm),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: sheetContext.colors.error),
              onPressed: () => Navigator.pop(sheetContext, 'discard'),
              child: Text(sheetContext.l10n.discardSale),
            ),
            TextButton(onPressed: () => Navigator.pop(sheetContext), child: Text(sheetContext.l10n.stay)),
          ]),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'discard') {
      _reset();
    } else {
      _writeDraft();
      _leaving = true;
      setState(() {});
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.pop();
    });
  }

  /// Set once the user chose to leave with a kept cart (lets the pop through).
  bool _leaving = false;

  Future<void> _editDiscount() async {
    final controller = TextEditingController(text: _discount == 0 ? '' : '$_discount');
    final value = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(sheetContext.l10n.discount, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.lg),
            MoneyField(controller: controller, label: sheetContext.l10n.discountAmount, autofocus: true),
            const SizedBox(height: Insets.md),
            Wrap(spacing: Insets.sm, children: [
              for (final pct in [5, 10, 15])
                ActionChip(label: Text('$pct%'), onPressed: () => controller.text = '${(_subtotal * pct / 100).round()}'),
              ActionChip(label: Text(sheetContext.l10n.roundDown), onPressed: () => controller.text = '${_subtotal % 10}'),
            ]),
            const SizedBox(height: Insets.xl),
            FilledButton(onPressed: () => Navigator.pop(sheetContext, parseMoney(controller.text).clamp(0, _subtotal)), child: Text(sheetContext.l10n.apply)),
          ],
        ),
      ),
    );
    if (value != null) setState(() => _discount = value);
  }

  // ── UI ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    if (store != null && !store.can('sales', _isEdit ? 'update' : 'create')) {
      return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.lock_outline_rounded, title: context.l10n.errorNoAccess, message: context.l10n.noAccessSales));
    }
    if (_loadingEdit) return Scaffold(appBar: AppBar(title: Text(context.l10n.editSale)), body: const SkeletonList());
    if (_loadError != null) {
      return Scaffold(appBar: AppBar(title: Text(context.l10n.editSale)), body: ErrorView(error: _loadError!, onRetry: _loadSale));
    }

    return PopScope(
      canPop: _lines.isEmpty || _leaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!_isEdit) return _confirmLeave();
        final leave = await confirmAction(context, title: context.l10n.discardChangesTitle, message: context.l10n.discardSaleChanges, confirmLabel: context.l10n.discard, destructive: true);
        if (!leave || !context.mounted) return;
        setState(() => _leaving = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) context.pop();
        });
      },
      // USB / Bluetooth scanners add items without opening the camera.
      child: HardwareScanListener(onScan: (code) => unawaited(_handleCode(code)), child: _buildCounter(context)),
    );
  }

  Widget _buildCounter(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? context.l10n.editSaleTitle(_invoiceNumber) : context.l10n.newSale),
        actions: [
          if (!_isEdit)
            TextButton(onPressed: _lines.isEmpty ? null : _saveDraft, child: Text(context.l10n.saveDraft)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          _CustomerCard(
            party: _party,
            name: _walkInName,
            phone: _walkInPhone,
            address: _walkInAddress,
            onPick: _pickCustomer,
            onClear: () => setState(() => _party = null),
          ),
          const SizedBox(height: Insets.md),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _pickItem,
                  child: InputDecorator(
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), isDense: true),
                    child: Text(context.l10n.searchOrAddItem, style: TextStyle(color: context.colors.onSurfaceVariant)),
                  ),
                ),
              ),
              const SizedBox(width: Insets.sm),
              IconButton.filledTonal(tooltip: context.l10n.scan, onPressed: _scanToCart, icon: const Icon(Icons.qr_code_scanner_rounded)),
              IconButton.filledTonal(tooltip: context.l10n.findByPhoto, onPressed: _visualSearch, icon: const Icon(Icons.image_search_rounded)),
            ],
          ),
          const SizedBox(height: Insets.md),
          if (_lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.xxl),
              child: EmptyState(icon: Icons.shopping_cart_outlined, title: context.l10n.cartEmpty, message: context.l10n.cartEmptyHelp),
            )
          else
            for (final line in _lines)
              Padding(
                padding: const EdgeInsets.only(bottom: Insets.sm),
                child: Dismissible(
                  key: ObjectKey(line),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: Insets.xl),
                    decoration: BoxDecoration(color: context.colors.errorContainer, borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.delete_outline_rounded, color: context.colors.onErrorContainer),
                  ),
                  onDismissed: (_) => _removeLine(line),
                  child: _LineCard(
                    line: line,
                    onChanged: () => setState(() {
                      if (!line.useSecondaryUnit) line.unitPrice = _priceFor(line.item, line.quantity);
                    }),
                    onUnitToggle: () => setState(() {
                      line.useSecondaryUnit = !line.useSecondaryUnit;
                      line.unitPrice = line.useSecondaryUnit ? line.secondaryPrice : _priceFor(line.item, line.quantity);
                    }),
                    onEdit: () => _editLine(line),
                    onSerials: () => _editSerials(line),
                  ),
                ),
              ),
          if (_lines.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.sm),
                child: Column(children: [
                  KeyValueRow(context.l10n.subtotal, formatMoney(_subtotal)),
                  InkWell(
                    onTap: _editDiscount,
                    child: KeyValueRow(
                      context.l10n.discount,
                      null,
                      valueWidget: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(_discount == 0 ? context.l10n.add : '- ${formatMoney(_discount)}', style: TextStyle(color: context.colors.primary, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 4),
                        Icon(Icons.edit_outlined, size: 16, color: context.colors.primary),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l10n.itemCount(_lines.fold<int>(0, (s, l) => s + l.quantity)), style: context.text.labelMedium),
                  MoneyText(_total, style: context.text.headlineSmall, weight: FontWeight.w800),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: _lines.isEmpty ? null : _checkout,
              style: FilledButton.styleFrom(minimumSize: const Size(150, 52)),
              icon: const Icon(Icons.payments_outlined),
              label: Text(_isEdit ? context.l10n.save : context.l10n.collect),
            ),
          ],
        ),
      ),
    );
  }
}

/// The autosaved POS cart (`draft.pos.<storeId>` in preferences).
class PosDraft {
  const PosDraft({
    required this.lines,
    this.party,
    this.walkInName = '',
    this.walkInPhone = '',
    this.walkInAddress = '',
    this.discount = 0,
  });

  final List<CartLine> lines;
  final Party? party;
  final String walkInName;
  final String walkInPhone;
  final String walkInAddress;
  final int discount;

  Json toJson() => {
        'v': 1,
        'party': party?.toJson(),
        'walkIn': {'name': walkInName, 'phone': walkInPhone, 'address': walkInAddress},
        'discount': discount,
        'lines': [
          for (final line in lines)
            {
              'item': line.item.toCacheJson(),
              'quantity': line.quantity,
              'unitPrice': line.unitPrice,
              'useSecondaryUnit': line.useSecondaryUnit,
              'serials': line.serials,
              'warrantyLabel': line.warrantyLabel,
              'warrantyDays': line.warrantyDays,
              'customFields': line.customFields,
            },
        ],
      };

  factory PosDraft.fromJson(Json json) {
    final walkIn = json.obj('walkIn');
    final party = json.objOrNull('party');
    return PosDraft(
      party: party == null ? null : Party.fromJson(party),
      walkInName: walkIn.str('name'),
      walkInPhone: walkIn.str('phone'),
      walkInAddress: walkIn.str('address'),
      discount: json.integer('discount'),
      lines: [
        for (final line in json.objList('lines'))
          CartLine(
            item: Item.fromJson(line.obj('item')),
            quantity: line.integer('quantity', 1),
            unitPrice: line.integer('unitPrice'),
            useSecondaryUnit: line.boolean('useSecondaryUnit'),
            serials: line.strList('serials'),
            warrantyLabel: line.strOrNull('warrantyLabel'),
            warrantyDays: line.intOrNull('warrantyDays'),
            customFields: {for (final e in line.obj('customFields').entries) e.key: e.value?.toString() ?? ''},
          ),
      ],
    );
  }
}

class _CustomerCard extends StatefulWidget {
  const _CustomerCard({required this.party, required this.name, required this.phone, required this.address, required this.onPick, required this.onClear});
  final Party? party;
  final TextEditingController name;
  final TextEditingController phone;
  final TextEditingController address;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  State<_CustomerCard> createState() => _CustomerCardState();
}

class _CustomerCardState extends State<_CustomerCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final party = widget.party;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: AppAvatar(label: party?.name ?? 'Walk in', icon: party == null ? Icons.person_outline_rounded : null, size: 40),
            title: Text(party?.name ?? context.l10n.walkInCustomer, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(party == null
                ? context.l10n.tapToChooseCustomer
                : [?party.phone, if (party.balance != 0) context.l10n.dueAmount(formatMoney(party.balance))].join(' · ')),
            trailing: party != null
                ? IconButton(tooltip: context.l10n.removeCustomer, icon: const Icon(Icons.close_rounded), onPressed: widget.onClear)
                : IconButton(
                    tooltip: context.l10n.walkInDetails,
                    icon: Icon(_expanded ? Icons.expand_less_rounded : Icons.edit_note_rounded),
                    onPressed: () => setState(() => _expanded = !_expanded),
                  ),
            onTap: widget.onPick,
          ),
          if (party == null && _expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
              child: Column(children: [
                AppTextField(controller: widget.name, label: context.l10n.customerName, textCapitalization: TextCapitalization.words),
                const SizedBox(height: Insets.sm),
                AppTextField(controller: widget.phone, label: context.l10n.phone, keyboardType: TextInputType.phone),
                const SizedBox(height: Insets.sm),
                AppTextField(controller: widget.address, label: context.l10n.address),
              ]),
            ),
        ],
      ),
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({required this.line, required this.onChanged, required this.onUnitToggle, required this.onEdit, required this.onSerials});
  final CartLine line;
  final VoidCallback onChanged;
  final VoidCallback onUnitToggle;
  final VoidCallback onEdit;
  final VoidCallback onSerials;

  @override
  Widget build(BuildContext context) {
    final item = line.item;
    final overStock = item.tracksStock && line.baseQuantity > item.currentStock;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(Insets.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 44),
                  const SizedBox(width: Insets.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text('${formatMoney(line.unitPrice)} / ${line.unitName ?? 'unit'}', style: context.text.bodySmall),
                        if (line.warrantyLabel != null) Text(context.l10n.warrantyWithLabel(line.warrantyLabel!), style: context.text.bodySmall?.copyWith(color: context.status.info)),
                      ],
                    ),
                  ),
                  MoneyText(line.total, style: context.text.titleMedium),
                ],
              ),
              const SizedBox(height: Insets.sm),
              Row(
                children: [
                  if (item.serialNoTracking)
                    ActionChip(
                      avatar: const Icon(Icons.qr_code_2_rounded, size: 18),
                      label: Text(line.serials.isEmpty ? context.l10n.pickSerial : context.l10n.serialCount(line.serials.length)),
                      onPressed: onSerials,
                    )
                  else
                    _Stepper(
                      value: line.quantity,
                      onChanged: (v) {
                        line.quantity = v;
                        onChanged();
                      },
                    ),
                  const SizedBox(width: Insets.sm),
                  if (line.hasSecondary)
                    ActionChip(
                      avatar: const Icon(Icons.swap_horiz_rounded, size: 18),
                      label: Text(line.unitName ?? ''),
                      onPressed: onUnitToggle,
                    ),
                  const Spacer(),
                  if (overStock) StatusChip('low', label: context.l10n.onlyInStock(item.currentStock), dense: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  Future<void> _type(BuildContext context) async {
    final controller = TextEditingController(text: '$value');
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.quantity),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, int.tryParse(controller.text)), child: Text(dialogContext.l10n.ok)),
        ],
      ),
    );
    if (result != null && result > 0) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(border: Border.all(color: context.colors.outlineVariant), borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: value > 1
                ? () {
                    HapticFeedback.selectionClick();
                    onChanged(value - 1);
                  }
                : null,
            icon: const Icon(Icons.remove_rounded),
          ),
          InkWell(
            onTap: () => _type(context),
            child: SizedBox(width: 36, child: Text('$value', textAlign: TextAlign.center, style: moneyStyle(context.text.titleMedium))),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () {
              HapticFeedback.selectionClick();
              onChanged(value + 1);
            },
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }
}

/// Choose / scan serial numbers for a tracked item (from its unsold serials).
class _SerialPicker extends ConsumerStatefulWidget {
  const _SerialPicker({required this.item, required this.selected});
  final Item item;
  final List<String> selected;

  @override
  ConsumerState<_SerialPicker> createState() => _SerialPickerState();
}

class _SerialPickerState extends ConsumerState<_SerialPicker> {
  late final Set<String> _selected = {...widget.selected};
  List<String>? _available;
  Object? _error;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final detail = Item.fromJson(await ref.read(apiClientProvider).getJson('/items/${widget.item.id}'));
      setState(() => _available = {...detail.availableSerials, ..._selected}.toList()..sort());
    } catch (error) {
      setState(() => _error = error);
    }
  }

  Future<void> _scan() async {
    await scanContinuous(context, title: context.l10n.scanSerials, onScan: (code) {
      final match = _available?.firstWhere((s) => s.toLowerCase() == code.toLowerCase(), orElse: () => '');
      if (match == null || match.isEmpty) return false;
      setState(() => _selected.add(match));
      return true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = (_available ?? const <String>[]).where((s) => s.toLowerCase().contains(_filter.toLowerCase())).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
          child: Row(children: [
            Expanded(child: Text(context.l10n.serialNumbersFor(widget.item.name), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            IconButton.filledTonal(onPressed: _scan, icon: const Icon(Icons.qr_code_scanner_rounded)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded), hintText: context.l10n.filter, isDense: true),
            onChanged: (v) => setState(() => _filter = v),
          ),
        ),
        Expanded(
          child: _error != null
              ? ErrorView(error: _error!, onRetry: _load)
              : _available == null
                  ? const SkeletonList()
                  : list.isEmpty
                      ? EmptyState(icon: Icons.qr_code_2_rounded, title: context.l10n.noSerialsInStock, message: context.l10n.receiveSerialsFirst)
                      : ListView(
                          children: [
                            for (final serial in list)
                              CheckboxListTile(
                                value: _selected.contains(serial),
                                title: Text(serial),
                                onChanged: (v) => setState(() => v == true ? _selected.add(serial) : _selected.remove(serial)),
                              ),
                          ],
                        ),
        ),
        BottomActionBar(
          child: FilledButton(
            onPressed: () => Navigator.pop(context, _selected.toList()),
            child: Text(context.l10n.useSerials(_selected.length)),
          ),
        ),
      ],
    );
  }
}

class _CheckoutResult {
  const _CheckoutResult({required this.received, required this.method, this.notes, this.imageUrl});
  final int received;
  final String method;
  final String? notes;
  final String? imageUrl;
}

class _CheckoutSheet extends StatefulWidget {
  const _CheckoutSheet({required this.total, required this.initialReceived, required this.initialMethod, required this.initialNotes, required this.hasParty});
  final int total;
  final int initialReceived;
  final String initialMethod;
  final String initialNotes;
  final bool hasParty;

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  late String _method = widget.initialMethod;
  late final _received = TextEditingController(text: '${widget.initialReceived}');
  late final _notes = TextEditingController(text: widget.initialNotes);
  List<String> _photos = const [];

  int get _receivedValue => parseMoney(_received.text);

  @override
  Widget build(BuildContext context) {
    final received = _receivedValue;
    final change = received - widget.total;
    final due = widget.total - received;
    return Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(context).bottom + Insets.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text(context.l10n.collectPayment, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
              MoneyText(widget.total, style: context.text.titleLarge, weight: FontWeight.w800),
            ]),
            const SizedBox(height: Insets.lg),
            ChoiceChips<String>(
              options: paymentMethods,
              selected: _method,
              label: paymentMethodLabel,
              icon: paymentMethodIcon,
              onSelected: (v) => setState(() => _method = v),
            ),
            const SizedBox(height: Insets.lg),
            MoneyField(controller: _received, label: context.l10n.amountReceived, onChanged: (_) => setState(() {})),
            const SizedBox(height: Insets.sm),
            Wrap(spacing: Insets.sm, children: [
              ActionChip(label: Text(context.l10n.exact), onPressed: () => setState(() => _received.text = '${widget.total}')),
              for (final note in [500, 1000, 2000, 5000])
                if (note >= widget.total) ActionChip(label: Text(formatMoney(note)), onPressed: () => setState(() => _received.text = '$note')),
              ActionChip(label: Text(context.l10n.statusUnpaid), onPressed: () => setState(() => _received.text = '0')),
            ]),
            const SizedBox(height: Insets.md),
            if (change > 0)
              StatusChip('paid', label: context.l10n.giveChange(formatMoney(change)))
            else if (due > 0)
              StatusChip(
                received > 0 ? 'partial' : 'unpaid',
                label: widget.hasParty ? context.l10n.willBeDue(formatMoney(due)) : context.l10n.addCustomerToTrackDue(formatMoney(due)),
              ),
            const SizedBox(height: Insets.md),
            AppTextField(controller: _notes, label: context.l10n.noteOptional, maxLines: 2),
            const SizedBox(height: Insets.md),
            PhotoPickerField(urls: _photos, purpose: 'sales', maxPhotos: 1, label: context.l10n.attachPhotoOptional, onChanged: (v) => setState(() => _photos = v)),
            const SizedBox(height: Insets.xl),
            FilledButton.icon(
              onPressed: () => Navigator.pop(
                context,
                _CheckoutResult(
                  received: received.clamp(0, widget.total),
                  method: _method,
                  notes: _notes.text,
                  imageUrl: _photos.isEmpty ? null : _photos.first,
                ),
              ),
              icon: const Icon(Icons.check_rounded),
              label: Text(context.l10n.completeSale),
            ),
          ],
        ),
      ),
    );
  }
}
