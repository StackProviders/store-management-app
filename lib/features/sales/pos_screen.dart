import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/keyboard_shortcuts.dart' show KeyCap;
import '../../app/theme.dart';
import '../../core/app_gate.dart' show onlineProvider;
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/installment_terms.dart';
import '../../core/item_variants.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/party_labels.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/share/whatsapp.dart' show whatsAppDirectSupportedProvider;
import '../../core/shop_types.dart' show normalizeBdMobile;
import '../../core/sync/memo_numbers.dart';
import '../../core/sync/outbox.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/app_modal.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/custom_field_input.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/hardware_scanner.dart';
import '../../core/widgets/party_balance.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../core/widgets/same_item.dart';
import '../../core/widgets/scan_feedback.dart';
import '../../core/widgets/scanner.dart';
import '../../core/widgets/variant_picker.dart';
import '../../core/widgets/voice_search.dart';
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart' show showPlanUpgradeSheet;
import '../items/serial_picker.dart';
import '../items/shop_modules.dart' show QuickSaleGrid, askLooseQuantity, expiredItemIdsProvider;
import '../printer/printer_screens.dart' show AutoPrintStatus;
import '../sms/sms_actions.dart';
import '../sms/sms_providers.dart';
import 'installments.dart' show InstallmentSection;
import 'sale_detail_screen.dart';
import 'sale_modules.dart' show SitePicker, sitesOn;
import 'unsent_screens.dart' show localInvoice, shareOrPrintUnsent;

/// One cart line. Quantity is in the chosen unit; serial-tracked items carry
/// one serial per unit.
class CartLine {
  CartLine({required this.item, this.quantity = 1, required this.unitPrice, this.useSecondaryUnit = false, List<String>? serials, this.warrantyLabel, this.warrantyDays, Map<String, String>? customFields, this.variantId, this.free = false})
      : serials = serials ?? [],
        customFields = customFields ?? {};

  final Item item;

  /// May be a fraction of the unit: 1.5 kg, 0.25 kg (to a thousandth).
  Qty quantity;
  Money unitPrice;
  bool useSecondaryUnit;
  final List<String> serials;

  /// The seller typed ৳0 for this service: given free, not forgotten.
  bool free;

  /// The combination this line sells, for an item counted by option. One line
  /// sells one combination, so a bill with Green and Black has two lines
  /// (docs/VARIANT_STOCK_PLAN.md).
  String? variantId;
  String? warrantyLabel;
  int? warrantyDays;
  final Map<String, String> customFields;

  /// An additional item: a line typed straight onto the bill. It has no
  /// catalog item, so it moves no stock until it is saved to Items
  /// (docs/INVOICE_PLAN.md).
  bool get isAdditional => item.id.isEmpty;

  /// The synthetic item behind an additional line. Stock management is off,
  /// so nothing on the till treats it as something to count.
  static Item additionalItem(String name, Money price) =>
      Item(id: '', name: name, salePrice: price, stockManagement: false);

  /// A service whose charge nobody has typed yet. Money is not taken until it
  /// is (the owner's rule, NEXT_TASKS ৪৩).
  bool get needsCharge => item.isService && unitPrice == 0 && !free;

  /// The combination picked, while the catalog still has it.
  ItemVariant? get variant => item.variantById(variantId);

  /// True when this line still has to say which combination it sells.
  bool get needsVariant => !isAdditional && item.countsByOption && variant == null;

  /// What the shelf holds for this line: the combination's stock, or the
  /// item's own when it is not counted by option.
  Qty get stockOnHand => item.countsByOption ? item.stockOf(variantId) : item.currentStock;

  bool get hasSecondary => item.hasSecondaryUnit;
  Money get primaryPrice => item.salePrice;
  Money get secondaryPrice => item.secondaryUnitPrice ?? item.salePrice;

  String? get unitName => useSecondaryUnit ? item.secondaryUnit?.shortName : item.unit?.shortName;

  /// The unit the line's switch goes to: what the button says (the owner's word).
  String? get otherUnitName => useSecondaryUnit ? item.unit?.shortName : item.secondaryUnit?.shortName;
  /// Rounded per line, the way the server works the invoice out.
  Money get total => roundMoney(quantity * unitPrice);

  /// Stock consumed in base units (secondary when a conversion exists).
  Qty get baseQuantity => roundQty((!useSecondaryUnit && (item.conversionRate ?? 0) > 0) ? quantity * item.conversionRate! : quantity);

  /// The line as the server takes it. Without [warranty] the line carries no
  /// warranty: a new sale in a store that turned warranty off.
  Map<String, dynamic> toPayload({bool warranty = true}) => {
        // An additional line sends no itemId; the server keeps the name on
        // the invoice and skips every stock write for it.
        if (!isAdditional) 'itemId': item.id,
        'itemName': item.name,
        'quantity': jsonQty(quantity),
        'unitPrice': jsonNumber(unitPrice),
        if (serials.isNotEmpty) 'serialNo': serials.join(','),
        'variantId': ?variantId,
        'unit': ?unitName,
        'primaryUnit': ?item.unit?.shortName,
        'secondaryUnit': ?item.secondaryUnit?.shortName,
        if (hasSecondary) 'conversionRate': jsonQty(item.conversionRate!),
        'useSecondaryUnit': useSecondaryUnit,
        'primaryUnitPrice': jsonNumber(primaryPrice),
        if (hasSecondary) 'secondaryUnitPrice': jsonNumber(secondaryPrice),
        if (warranty && warrantyLabel != null && warrantyLabel!.isNotEmpty) 'warrantyLabel': warrantyLabel,
        if (warranty) 'warrantyDays': ?warrantyDays,
        if (customFields.values.any((v) => v.isNotEmpty) || variant != null)
          'customFields': {
            for (final e in customFields.entries)
              if (e.value.isNotEmpty) e.key: e.value,
            // The combination's options print like any other custom field.
            ...?variant?.options,
          },
      };
}

/// New sale / edit sale — the counter screen (docs/UI_UX.md §5.2).
class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key, this.editId, this.startWithScan = false, this.itemId});
  final String? editId;
  final bool startWithScan;

  /// Put on the bill as it opens (an item's "Sell this").
  final String? itemId;

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  final _lines = <CartLine>[];
  Party? _party;

  /// The customer's site this memo is for (plan step 5, ঠ৯).
  String? _siteId;
  final _walkInName = TextEditingController();
  final _walkInPhone = TextEditingController();
  final _walkInAddress = TextEditingController();
  final _discountController = TextEditingController();
  /// The discount in taka, while it is typed in taka.
  Money _discount = 0;

  /// The discount as a percentage of the subtotal, while it is typed in %.
  /// Kept as the percentage so the amount follows the cart as it changes.
  int? _discountPercent;
  String _invoiceNumber = '';
  DateTime? _invoiceDate;
  bool _loadingEdit = false;
  Object? _loadError;
  final _saveKey = IdempotencyKey();

  /// This memo's number from the phone's own run (plan step 4খ), taken at
  /// checkout and kept through a refusal; given back if the sale is dropped.
  String? _memoNumber;

  /// The phone's id for this sale: booked once however often it is sent,
  /// online now or from the phone later (API_CONTRACT §7.4).
  String _clientRef = ApiClient.newIdempotencyKey();

  /// Captured up front: `ref` is unusable in dispose.
  late final MemoNumbers _numbers;
  Timer? _draftTimer;
  String? _lastDraft;

  /// The cart autosaves per store, so an app kill mid-sale loses nothing
  /// (docs/ARCHITECTURE.md §8). Captured up front: `ref` is unusable in dispose.
  late final SharedPreferences _prefs;
  String? _draftKey;

  bool get _isEdit => widget.editId != null;
  Money get _subtotal => roundMoney(_lines.fold<double>(0, (sum, l) => sum + l.total));
  Money get _discountAmount => roundMoney((_discountPercent == null ? _discount : percentOf(_subtotal, _discountPercent!)).clamp(0, _subtotal));
  Money get _total => roundMoney(math.max(0, _subtotal - _discountAmount));
  ItemSettings get _settings => ref.read(storeProvider)?.itemSettings ?? const ItemSettings();

  @override
  void initState() {
    super.initState();
    _prefs = ref.read(preferencesProvider);
    _numbers = ref.read(memoNumbersProvider);
    final storeId = ref.read(activeStoreIdProvider);
    _draftKey = storeId == null || _isEdit ? null : 'draft.pos.$storeId';
    for (final controller in [_walkInName, _walkInPhone, _walkInAddress]) {
      controller.addListener(_scheduleDraftSave);
    }
    if (_isEdit) {
      _loadSale();
      return;
    }
    // Numbers in hand for a sale made without the internet.
    unawaited(_numbers.topUp());
    final restored = _restoreDraft();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (restored) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.l10n.restoredCart),
          action: SnackBarAction(label: context.l10n.startOver, onPressed: _reset),
          // An action would keep it up on every page after this one.
          persist: false,
        ));
      }
      if (widget.startWithScan) unawaited(_scanIfOffered());
      if (widget.itemId case final id?) {
        if (ref.read(catalogProvider).byId(id) case final item?) _addItem(item);
      }
    });
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _writeDraft();
    // The cart may be kept for later, but its number goes back to the run.
    if (_memoNumber != null) _numbers.giveBack(_memoNumber!);
    _walkInName.dispose();
    _walkInPhone.dispose();
    _walkInAddress.dispose();
    _discountController.dispose();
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

  /// Units on the bill for the total's caption: the sum when every line is
  /// counted in whole units, else the number of lines (2.5 kg and 3 pieces
  /// are not 5.5 of anything).
  int get _cartCount {
    final units = _lines.fold<double>(0, (sum, l) => sum + l.quantity);
    return _lines.every((l) => isWholeQty(l.quantity)) ? units.round() : _lines.length;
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
      discountPercent: _discountPercent,
      siteId: _siteId,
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
        // Prefer the freshest prices/stock from the catalog cache. An
        // additional line has no catalog item behind it, so it restores as it was.
        final fresh = line.isAdditional ? null : catalog.byId(line.item.id);
        return fresh == null
            ? line
            : CartLine(
                item: fresh,
                quantity: line.quantity,
                unitPrice: line.unitPrice,
                useSecondaryUnit: line.useSecondaryUnit,
                serials: line.serials,
                variantId: line.variantId,
                warrantyLabel: line.warrantyLabel,
                warrantyDays: line.warrantyDays,
                customFields: line.customFields,
                free: line.free,
              );
      }));
      _party = draft.party;
      _walkInName.text = draft.walkInName;
      _walkInPhone.text = draft.walkInPhone;
      _walkInAddress.text = draft.walkInAddress;
      _siteId = draft.party == null ? null : draft.siteId;
      _discount = draft.discount;
      _discountPercent = draft.discountPercent;
      _discountController.text = _discountPercent != null
          ? (_discountPercent == 0 ? '' : '$_discountPercent')
          : (_discount == 0 ? '' : moneyInputText(_discount));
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
        final itemId = line.itemId ?? '';
        // Built through additionalItem, a line without an item keeps stock
        // management off; a bare Item would read as tracked and out of stock.
        final item = itemId.isEmpty
            ? CartLine.additionalItem(line.itemName, line.price)
            : catalog.byId(itemId) ?? Item(id: itemId, name: line.itemName, salePrice: line.primaryUnitPrice ?? line.price, conversionRate: line.conversionRate);
        _lines.add(CartLine(
          item: item,
          quantity: line.quantity,
          unitPrice: line.price,
          useSecondaryUnit: line.useSecondaryUnit,
          serials: line.serials,
          variantId: line.variantId,
          warrantyLabel: line.warrantyLabel,
          warrantyDays: line.warrantyDays,
          customFields: Map.of(line.customFields),
          // Already taken at ৳0; a draft is still to be asked.
          free: sale.status == 'completed',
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
      _discountController.text = _discount == 0 ? '' : moneyInputText(_discount);
      _invoiceNumber = sale.invoiceNumber;
      _invoiceDate = sale.invoiceDate;
      _editReceived = sale.receivedAmount;
      _editDueDate = sale.dueDate;
      _editMethod = sale.paymentMethod ?? 'cash';
      _editNotes = sale.notes ?? '';
    } catch (error) {
      _loadError = error;
    }
    if (mounted) setState(() => _loadingEdit = false);
  }

  Money? _editReceived;
  /// The promise already on a bill being edited, if it has one.
  DateTime? _editDueDate;
  String? _editMethod;
  String? _editNotes;

  // ── Cart operations ──────────────────────────────────────────────────

  Money _priceFor(Item item, Qty quantity, {bool secondary = false}) {
    if (!secondary &&
        _settings.wholesalePrice &&
        item.wholesalePrice > 0 &&
        item.minWholesaleQty > 0 &&
        quantity >= item.minWholesaleQty) {
      return item.wholesalePrice;
    }
    return item.salePrice;
  }

  /// The retail or wholesale price [line]'s new quantity earns. A price typed
  /// on the bill is neither, and stays.
  void _reprice(CartLine line) {
    final item = line.item;
    final fromCatalog = line.unitPrice == item.salePrice || (item.wholesalePrice > 0 && line.unitPrice == item.wholesalePrice);
    if (!line.useSecondaryUnit && fromCatalog) line.unitPrice = _priceFor(item, line.quantity);
  }

  void _addItem(Item item, {String? serial, Qty quantity = 1, String? variantId}) {
    HapticFeedback.selectionClick();
    setState(() {
      // An item counted by option is one line per combination: the same phone
      // in Green and in Black are two lines, each moving its own stock.
      final existing = _lines
          .where((l) => l.item.id == item.id && (!item.countsByOption || l.variantId == variantId))
          .firstOrNull;
      if (existing != null) {
        if (serial != null) {
          if (!existing.serials.contains(serial)) existing.serials.add(serial);
          existing.quantity = existing.serials.length.toDouble();
        } else {
          existing.quantity = roundQty(existing.quantity + quantity);
        }
        _reprice(existing);
        return;
      }
      _lines.add(_lineFor(item, quantity: serial == null ? quantity : 1, serial: serial, variantId: variantId));
    });
  }

  /// A new cart line for a catalog item, with its default warranty and
  /// custom field values. [unitPrice] defaults to the item's price.
  CartLine _lineFor(Item item, {Qty quantity = 1, Money? unitPrice, String? serial, String? variantId}) {
    // No warranty on a sale while the store gives none.
    final warranty = ref.read(warrantyProvider) ? item.defaultWarranty : null;
    return CartLine(
      item: item,
      quantity: quantity,
      unitPrice: unitPrice ?? _priceFor(item, quantity),
      serials: serial == null ? null : [serial],
      variantId: variantId,
      warrantyLabel: warranty != null && warranty.days > 0 ? warranty.label : null,
      warrantyDays: warranty != null && warranty.days > 0 ? warranty.days : null,
      customFields: {
        for (final field in _settings.customFields) field.name: item.customFieldValues[field.name] ?? '',
      },
    );
  }

  /// Adds [item] to the cart, asking which combination first when its stock
  /// is counted by option — nothing can be sold until that is known. Returns
  /// false when the shop backed out of that choice.
  Future<bool> _addItemAsked(Item item, {Qty quantity = 1, String? variantId}) async {
    if (item.countsByOption && variantId == null) {
      // One tap when the item comes in one combination, a sheet otherwise.
      final only = item.sellableVariants;
      final picked = only.length == 1
          ? only.first
          : await pickVariant(context, item, storeFields: _settings.customFields);
      if (picked == null) return false;
      variantId = picked.id;
    }
    _addItem(item, quantity: quantity, variantId: variantId);
    if (item.serialNoTracking && mounted) {
      await _editSerials(_lines.lastWhere((l) => l.item.id == item.id && l.variantId == variantId));
    }
    // A service with no charge of its own (labour, a ride) is asked for it now.
    final unpriced = _lines.where((l) => l.item.id == item.id && l.needsCharge).firstOrNull;
    if (unpriced != null && mounted) await _editLine(unpriced);
    return true;
  }

  /// Resolves a scanned code: item code (local), else serial number (server).
  ///
  /// Returns what happened rather than a yes/no, because the scanner is a
  /// full-screen route: a snackbar raised here is behind it, which is why a
  /// serial that was already sold used to buzz and say nothing.
  Future<ScanOutcome> _handleCode(String code) async {
    final ScanMatch? match;
    try {
      match = await resolveScannedCode(ref, code);
    } on ApiException catch (error) {
      if (mounted) showError(context, error);
      return ScanOutcome.rejected(ScanReject.failed, message: errorMessage(error));
    }
    if (!mounted) return const ScanOutcome.rejected(ScanReject.failed);
    if (match == null) {
      _offerCreate(code);
      return ScanOutcome.rejected(ScanReject.notFound, message: context.l10n.noItemForCode(code));
    }
    return _addScanned(match);
  }

  /// Puts what a code stands for on the bill: from the scanner, or from a
  /// barcode the live photo search saw.
  Future<ScanOutcome> _addScanned(ScanMatch match) async {
    final item = match.item;
    final serial = match.serial;
    if (serial == null) {
      // An item's code says nothing about the combination, so ask; a size's
      // own barcode says it (NEXT_TASKS ৫৮).
      final variant = item.variantById(match.variantId);
      if (!await _addItemAsked(item, variantId: variant?.id)) return const ScanOutcome.rejected(ScanReject.failed);
      return ScanOutcome.accepted(message: variant == null ? null : '${item.name} · ${variant.label}');
    }
    if (match.sold) {
      return ScanOutcome.rejected(ScanReject.alreadySold, message: context.l10n.serialAlreadySold(serial));
    }
    // A scanned unit knows what it is: the serial carries its combination, so
    // the line is filled in without asking (docs/VARIANT_STOCK_PLAN.md).
    _addItem(item, serial: serial, variantId: match.variantId);
    if (item.countsByOption && match.variantId != null && mounted) {
      final variant = item.variantById(match.variantId);
      // Said on the scanner itself, where the person is looking, instead of
      // on the till behind it.
      if (variant != null) return ScanOutcome.accepted(message: context.l10n.serialIsCombination(serial, variant.label));
    }
    return const ScanOutcome.accepted();
  }

  /// A code from the till's own reader, with no scanner screen over the till.
  ///
  /// [_handleCode] hands its result to the scanner to show and sound; here
  /// there is no scanner, so this does both — otherwise a bench reader was
  /// the one place a scan said nothing at all.
  Future<void> _handleReaderCode(String code) async {
    final outcome = await _handleCode(code);
    if (!mounted) return;
    unawaited(scanFeedback(ref.read(appPrefsProvider), outcome: outcome));
    final message = outcome.message;
    // `_offerCreate` already put up its own offer for an unknown code.
    if (message == null || message.isEmpty || outcome.rejection == ScanReject.notFound) return;
    outcome.accepted ? showInfo(context, message) : showError(context, message);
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

  /// Scan & sell: the scanner over the till, if the till offers one
  /// ([itemScanProvider]). Opened from the app-icon menu on a cold start, the
  /// store's settings may still be loading, so it waits for them; a menu set
  /// before the store stopped tracking serials opens a plain till.
  Future<void> _scanIfOffered() async {
    try {
      await ref.read(storeContextProvider.future);
    } catch (_) {
      // No store context: the till shows its error, and offers no scanner.
      return;
    }
    if (mounted && ref.read(itemScanProvider)) await _scanToCart();
  }

  Future<void> _visualSearch() async {
    final item = await findItemByPhoto(context, ref, onAdd: _addItemAsked, onCode: _addScanned);
    if (item == null || !mounted) return;
    await _addItemAsked(item);
  }

  Future<void> _pickItem() async {
    // A searched name that matches nothing comes back as a new additional
    // line, its name already filled in.
    final item = await pickItem(context, onAddTyped: (name) => _editAdditionalLine(name: name));
    if (item == null || !mounted) return;
    await _addItemAsked(item);
  }

  /// An additional item: a line typed onto this bill with a name, a price and
  /// a quantity, and no catalog item, so no stock moves (docs/INVOICE_PLAN.md).
  /// For the odd repair charge, delivery fee or anything not in Items. [line]
  /// edits one already in the cart; otherwise a new one starts from [name].
  /// Either way the sheet can also save it to Items.
  Future<void> _editAdditionalLine({CartLine? line, String name = ''}) async {
    final nameController = TextEditingController(text: line?.item.name ?? name);
    final price = TextEditingController(text: line == null ? '' : moneyInputText(line.unitPrice));
    final quantity = TextEditingController(text: quantityInputText(line?.quantity ?? 1));
    final form = GlobalKey<FormState>();
    final canSave = ref.read(storeProvider)?.can('items', 'create') ?? false;
    // NEXT_TASKS ৪: what it cost, to save a new name to Items in one step.
    final cost = TextEditingController();
    final showCost = ref.read(showCostProvider);
    final catalog = ref.read(catalogProvider);
    // A name brought from the search leaves the price as the next thing to type.
    final focusPrice = line == null && nameController.text.isNotEmpty;
    Item? suggested;

    final action = await showAppSheet<_AdditionalLineAction>(
      context,
      title: line == null ? context.l10n.additionalItem : context.l10n.editAdditionalItem,
      subtitle: context.l10n.additionalItemHelp,
      builder: (sheetContext) {
        final l10n = sheetContext.l10n;
        void submit(_AdditionalLineAction action) {
          if (form.currentState!.validate()) Navigator.pop(sheetContext, action);
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.lg),
          child: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppTextField(
                controller: nameController,
                label: l10n.name,
                isRequired: true,
                autofocus: line == null && !focusPrice,
                textCapitalization: TextCapitalization.words,
                validator: requiredText,
                suffix: VoiceSearchButton(onText: (text) => appendSpoken(nameController, text)),
              ),
              // What the shop already sells under this name, in either
              // script ("ফ্যান" finds "Fan"): the real item counts its stock.
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: nameController,
                builder: (context, value, _) {
                  final typed = value.text.trim();
                  final matches = typed.runes.length < 2 ? const <Item>[] : catalog.search(typed, activeOnly: true, limit: 3, closeOnly: true);
                  return AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: matches.isEmpty
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: Insets.sm),
                            child: _ItemSuggestions(
                              items: matches,
                              onPick: (item) {
                                suggested = item;
                                Navigator.pop(sheetContext, _AdditionalLineAction.useItem);
                              },
                            ),
                          ),
                  );
                },
              ),
              const SizedBox(height: Insets.md),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: MoneyField(
                    controller: price,
                    label: l10n.salePrice,
                    isRequired: true,
                    autofocus: focusPrice,
                    validator: (v) => parseMoney(v ?? '') > 0 ? null : l10n.enterPrice,
                  ),
                ),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: QtyField(
                    controller: quantity,
                    label: l10n.quantity,
                    isRequired: true,
                    validator: (v) => (parseQuantity(v ?? '') ?? 0) > 0 ? null : l10n.enterQuantity,
                  ),
                ),
              ]),
              // A name the shop may want to keep: its cost and one tap save it
              // to Items and put the real item on this bill (NEXT_TASKS ৪).
              if (canSave)
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: nameController,
                  // Not for the very item listed above: that one is picked, not made.
                  builder: (context, value, _) => value.text.trim().runes.length < 2 || sameNamedItem(catalog, value.text) != null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: Insets.md),
                          child: _QuickSaveCard(
                            cost: showCost ? cost : null,
                            onSave: () => submit(_AdditionalLineAction.quickSave),
                            onMore: () => submit(_AdditionalLineAction.saveToItems),
                          ),
                        ),
                ),
              const SizedBox(height: Insets.xl),
              FilledButton(
                onPressed: () => submit(_AdditionalLineAction.apply),
                child: Text(line == null ? l10n.additionalItemAdd : l10n.apply),
              ),
            ]),
          ),
        );
      },
    );
    if (action == null || !mounted) return;
    if (action == _AdditionalLineAction.useItem) {
      final count = parseQuantity(quantity.text) ?? 1;
      await _useCatalogItem(suggested!, quantity: count <= 0 ? 1 : count, replacing: line);
      return;
    }
    final amount = parseMoney(price.text);
    final updated = CartLine(
      item: CartLine.additionalItem(nameController.text.trim(), amount),
      quantity: (parseQuantity(quantity.text) ?? 0) > 0 ? parseQuantity(quantity.text)! : 1,
      unitPrice: amount,
      warrantyLabel: line?.warrantyLabel,
      warrantyDays: line?.warrantyDays,
      customFields: line == null ? null : Map.of(line.customFields),
    );
    // setState schedules the local cart autosave on its own; calling
    // _saveDraft() here would post a draft sale to the server and clear the
    // cart, which is a different thing entirely.
    setState(() {
      final index = line == null ? -1 : _lines.indexOf(line);
      if (index < 0) {
        _lines.add(updated);
      } else {
        _lines[index] = updated;
      }
    });
    if (action == _AdditionalLineAction.saveToItems) await _saveToItems(updated);
    if (action == _AdditionalLineAction.quickSave) await _quickSave(updated, cost: cost.text.trim().isEmpty ? null : parseMoney(cost.text));
  }

  /// Saves an additional line's name to Items with its price and [cost],
  /// and puts that item on the bill (NEXT_TASKS ৪). Its stock starts at what
  /// this sale takes, so selling it leaves 0, not less (owner's answer). An
  /// item the shop already has by that name is offered first (৫).
  Future<void> _quickSave(CartLine line, {Money? cost}) async {
    final body = <String, dynamic>{
      'name': line.item.name,
      'salePrice': jsonNumber(line.unitPrice),
      'purchasePrice': ?(cost == null ? null : jsonNumber(cost)),
      'openingStock': jsonQty(line.quantity),
    };
    final id = await createItemAsking(context, ref, body, IdempotencyKey());
    if (id == null || !mounted) return;
    ref.notifyChanged(['items']);
    await ref.read(catalogProvider.notifier).sync();
    // Not synced down yet (or the sync failed): ask for the one item.
    final item = ref.read(catalogProvider).byId(id) ??
        await ref.read(apiClientProvider).getJson('/items/$id').then(Item.fromJson, onError: (Object _) => null);
    final index = _lines.indexOf(line);
    if (item == null || index < 0 || !mounted) return;
    // The price already agreed at the till stays on the bill.
    final linked = _lineFor(item, quantity: line.quantity, unitPrice: line.unitPrice);
    setState(() => _lines[index] = linked);
    showSuccess(context, context.l10n.savedToItemsLinked(item.name));
    if (item.serialNoTracking) await _editSerials(linked);
  }

  /// A suggested catalog item instead of the additional line being typed.
  /// An edited line [replacing] is swapped for it where it stands; when the
  /// cart already has the item, that line takes the quantity instead.
  Future<void> _useCatalogItem(Item item, {required Qty quantity, CartLine? replacing}) async {
    // A serial-tracked item takes its quantity from the serials picked next.
    final count = item.serialNoTracking ? 1.0 : quantity;
    final inCart = _lines.any((l) => l.item.id == item.id);
    final index = replacing == null ? -1 : _lines.indexOf(replacing);
    if (index >= 0 && !inCart && !item.countsByOption) {
      unawaited(HapticFeedback.selectionClick());
      setState(() => _lines[index] = _lineFor(item, quantity: count));
      if (item.serialNoTracking) await _editSerials(_lines[index]);
      return;
    }
    if (index >= 0) setState(() => _lines.removeAt(index));
    await _addItemAsked(item, quantity: count);
  }

  /// Opens the item form filled in from an additional line. Once the item is
  /// created the line becomes that item, so from here on this sale counts it
  /// from stock like any other.
  Future<void> _saveToItems(CartLine line) async {
    final created = await context.push<Item>(Uri(path: '/items/new', queryParameters: {
      'pick': '1',
      'name': line.item.name,
      'price': moneyInputText(line.unitPrice),
    }).toString());
    if (created == null || !mounted) return;
    final index = _lines.indexOf(line);
    if (index < 0) return;
    // The price already agreed at the till stays on the bill.
    final linked = _lineFor(created, quantity: line.quantity, unitPrice: line.unitPrice);
    setState(() => _lines[index] = linked);
    showSuccess(context, context.l10n.savedToItemsLinked(created.name));
    if (created.serialNoTracking) await _editSerials(linked);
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
    // Only the combination's own units: a serial of another one would be
    // refused by the server, and is not what the shop is holding.
    if (line.needsVariant) {
      final picked = await _editVariant(line);
      if (!picked) return;
    }
    if (!mounted) return;
    final selected = await pickSerials(
      context,
      line.item,
      selected: line.serials,
      variantId: line.item.countsByOption ? line.variantId : null,
    );
    if (selected == null) return;
    setState(() {
      line.serials
        ..clear()
        ..addAll(selected);
      line.quantity = selected.isEmpty ? 1 : selected.length.toDouble();
    });
  }

  /// Changes which combination a line sells. The serials picked for the old
  /// one are not this one's units, so they go.
  Future<bool> _editVariant(CartLine line) async {
    final picked = await pickVariant(
      context,
      line.item,
      selectedId: line.variantId,
      storeFields: _settings.customFields,
    );
    if (picked == null || !mounted) return false;
    setState(() {
      line.variantId = picked.id;
      line.serials.clear();
      if (line.item.serialNoTracking) line.quantity = 1;
    });
    return true;
  }

  Future<void> _editLine(CartLine line) async {
    // Warranty and custom fields belong to catalog items: an additional line
    // edits the same name, price and quantity it was added with.
    if (line.isAdditional) return _editAdditionalLine(line: line);
    // Empty when there is no price yet, so typing 120 is not "0120".
    final price = TextEditingController(text: line.unitPrice == 0 && !line.free ? '' : moneyInputText(line.unitPrice));
    final form = GlobalKey<FormState>();
    final warrantyOptions = _settings.warrantyOptions;
    String? warranty = line.warrantyLabel;
    final service = line.item.isService;
    final customControllers = {for (final f in service ? const <CustomFieldSetting>[] : _settings.customFields) f: TextEditingController(text: line.customFields[f.name] ?? '')};
    final maxPrice = line.item.maxSalePrice;
    final showCost = ref.read(showCostProvider);
    final costHidden = ref.read(costHiddenProvider);

    final saved = await showAppModal<bool>(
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
                  _LineItemInfo(line: line, price: price, showCost: showCost, costHidden: costHidden),
                  const SizedBox(height: Insets.lg),
                  MoneyField(
                    controller: price,
                    label: line.item.isService ? sheetContext.l10n.serviceCharge : sheetContext.l10n.pricePer(line.unitName ?? sheetContext.l10n.unit),
                    autofocus: true,
                    helperText: maxPrice > 0 ? sheetContext.l10n.maxPrice(formatMoney(maxPrice)) : null,
                    validator: (v) {
                      if (service && (v ?? '').trim().isEmpty) return sheetContext.l10n.serviceChargeNeeded;
                      final value = parseMoney(v ?? '');
                      if (maxPrice > 0 && value > maxPrice && !line.useSecondaryUnit) return sheetContext.l10n.priceAboveMax(formatMoney(maxPrice));
                      return null;
                    },
                  ),
                  if (_settings.warrantyEnabled && !service) ...[
                    const SizedBox(height: Insets.md),
                    AppDropdownField<String>(
                      label: sheetContext.l10n.warranty,
                      value: warrantyOptions.any((w) => w.label == warranty) ? warranty : null,
                      items: [
                        for (final option in warrantyOptions) DropdownMenuItem(value: option.label, child: Text(option.label)),
                      ],
                      onChanged: (v) => setSheet(() => warranty = v),
                    ),
                  ],
                  for (final entry in customControllers.entries) ...[
                    const SizedBox(height: Insets.md),
                    CustomFieldInput(field: entry.key, controller: entry.value),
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
      line.free = service && line.unitPrice == 0;
      final option = warrantyOptions.where((w) => w.label == warranty).firstOrNull;
      line.warrantyLabel = option == null || option.days == 0 ? null : option.label;
      line.warrantyDays = option == null || option.days == 0 ? null : option.days;
      for (final entry in customControllers.entries) {
        line.customFields[entry.key.name] = customFieldValue(entry.key, entry.value.text);
      }
    });
  }

  Future<void> _pickCustomer() async {
    final party = await pickParty(context, type: ref.read(storeProvider)?.saleParty, either: true);
    if (party != null) {
      setState(() {
        _party = party;
        _siteId = null;
      });
    }
  }

  // ── Save ─────────────────────────────────────────────────────────────

  Map<String, dynamic> _payload({
    required String status,
    required Money received,
    required String method,
    String? notes,
    String? imageUrl,
    DateTime? dueDate,
    String? creditPhone,
    Money fromAdvance = 0,
    bool textOnDueDay = false,
    InstallmentTerms? installment,
  }) =>
      {
        if (_invoiceNumber.isNotEmpty)
          'invoiceNumber': _invoiceNumber
        else if (!_isEdit && status == 'completed' && _memoNumber != null)
          'invoiceNumber': _memoNumber,
        if (!_isEdit && status == 'completed') 'clientRef': _clientRef,
        if (_invoiceDate != null) 'invoiceDate': _invoiceDate!.toUtc().toIso8601String(),
        if (_party != null) ...{
          'partyId': _party!.id,
          'partyName': _party!.name,
          if (!_isEdit && _siteId != null) 'siteId': _siteId,
          // A saved customer with no number gets the one typed at checkout
          // (a sale on credit needs one, plan answer ঘ৬).
          if ((creditPhone ?? _party!.phone) != null) 'customerPhone': creditPhone ?? _party!.phone,
        } else ...{
          if (_walkInName.text.trim().isNotEmpty) 'billingName': _walkInName.text.trim(),
          if (_walkInPhone.text.trim().isNotEmpty) 'customerPhone': _walkInPhone.text.trim(),
        },
        if (_walkInAddress.text.trim().isNotEmpty) 'billingAddress': _walkInAddress.text.trim(),
        // An edit keeps the warranty the sale was made with; a new sale has
        // none while warranty is off (a cart kept from before still may).
        'items': _lines.map((l) => l.toPayload(warranty: _isEdit || ref.read(warrantyProvider))).toList(),
        // Always taka: a percentage is worked out here, and the server
        // checks the amount like any other.
        'discount': jsonNumber(_discountAmount),
        'paymentMethod': method,
        'receivedAmount': jsonNumber(received),
        // Paid from the customer's advance, besides what was taken (NEXT_TASKS ০খ).
        if (fromAdvance > 0) 'useAdvance': jsonNumber(fromAdvance),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        'imageUrl': ?imageUrl,
        // UTC on the wire, chosen in the store's timezone. Always sent on an
        // edit, so clearing the promise clears it on the server too.
        if (dueDate != null || _isEdit) 'dueDate': dueDate?.toUtc().toIso8601String(),
        // "Text the customer" with a date: they are texted again on that day,
        // by the server itself (NEXT_TASKS ১০).
        if (dueDate != null && textOnDueDay) 'notifyCustomerOnDue': true,
        // The rest on installments (NEXT_TASKS ১৮), in the same call, so a
        // memo made offline carries it too.
        if (installment != null) 'installment': installment.toJson(chargeLabel: context.l10n.serviceChargeLine),
        'status': status,
      };

  String? _validateCart() {
    if (_lines.isEmpty) return context.l10n.addAtLeastOneItem;
    for (final line in _lines) {
      if (line.needsVariant) {
        return context.l10n.chooseCombination(variantFieldList(line.item.variantFields));
      }
      if (line.item.serialNoTracking && line.serials.length != line.quantity) {
        return context.l10n.pickSerialsFor(line.quantity.round(), line.item.name);
      }
    }
    return null;
  }

  Future<void> _saveDraft() async {
    if (_lines.isEmpty) {
      showInfo(context, context.l10n.addAtLeastOneItem);
      return;
    }
    // An edit keeps the promise it already had: a draft save is not the
    // place to throw one away (`_payload` sends `dueDate` on every edit, so
    // leaving it out here would clear it).
    await _submit(_payload(status: 'draft', received: 0, method: 'cash', dueDate: _editDueDate));
  }

  String get _termsKey => 'cache.installment.${ref.read(activeStoreIdProvider)}';

  /// What this phone last sold on installments with in this shop: the next
  /// sale starts from the same extra.
  InstallmentSettings get _installmentSettings => ref.read(storeProvider)?.installmentSettings ?? InstallmentSettings.defaults;

  InstallmentTerms get _lastTerms {
    final raw = _prefs.getString(_termsKey);
    return InstallmentTerms.next(_installmentSettings, raw == null ? null : Json.from(jsonDecode(raw) as Map));
  }

  Future<void> _checkout() async {
    final problem = _validateCart();
    if (problem != null) {
      showInfo(context, problem);
      return;
    }
    for (final line in _lines.where((line) => line.needsCharge).toList()) {
      await _editLine(line);
      if (!mounted || line.needsCharge) return;
    }
    // Asked before the sheet opens, so the switch is there from the first
    // frame rather than appearing under the cashier's thumb.
    final smsOffered = _party != null && await smsAvailable(ref, kind: 'sale_due', phone: _party!.phone);
    // What the customer's advance can pay (NEXT_TASKS ০খ). Online only: the
    // phone cannot know offline what is left of it.
    final advance = !_isEdit && _party != null && _party!.isCustomer && _party!.inAdvance && ref.read(onlineProvider).value != false
        ? await usableAdvance(ref, _party!.id)
        : 0.0;
    if (!mounted) return;
    final store = ref.read(storeProvider);
    final onInstallments = !_isEdit && _party != null && (store?.isOn('emi') ?? false) && _lines.any((line) => line.item.emiAllowed);
    final result = await showAppModal<CheckoutResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CheckoutSheet(
        total: _total,
        advance: advance,
        advanceHeld: _party?.isCustomer == true && _party!.inAdvance ? _party!.due.abs() : 0,
        // The advance pays first; the rest is what to take.
        initialReceived: _editReceived ?? roundMoney(_total - math.min(advance, _total)),
        initialMethod: _editMethod ?? 'cash',
        initialNotes: _editNotes ?? '',
        hasParty: _party != null,
        smsOffered: smsOffered,
        textsOnDueDay: ref.read(storeProvider)?.has(PlanFeature.dueAutoSms) ?? true,
        initialDueDate: _editDueDate,
        needsName: _party == null,
        needsPhone: _party == null || normalizeBdMobile(_party!.phone ?? '') == null,
        initialName: _walkInName.text.trim(),
        initialPhone: _party == null ? _walkInPhone.text.trim() : '',
        installment: onInstallments ? _lastTerms : null,
        installmentSettings: _installmentSettings,
        onInstallmentLocked: store?.has(PlanFeature.loans) ?? true ? null : () => showPlanUpgradeSheet(context, feature: PlanFeature.loans),
      ),
    );
    if (result == null) return;
    if (result.installment case final terms?) {
      unawaited(_prefs.setString(_termsKey, jsonEncode({...terms.toJson(chargeLabel: ''), 'over': ?terms.over})));
    }
    // What was typed for the credit customer stays on the bill, as if it had
    // been typed in the customer card.
    if (_party == null) {
      if (result.creditName != null) _walkInName.text = result.creditName!;
      if (result.creditPhone != null) _walkInPhone.text = result.creditPhone!;
    }
    if (!_isEdit) _memoNumber ??= _numbers.take();
    await _submit(
      _payload(
        status: 'completed',
        received: result.received,
        method: result.method,
        notes: result.notes,
        imageUrl: result.imageUrl,
        dueDate: result.dueDate,
        creditPhone: _party != null ? result.creditPhone : null,
        fromAdvance: result.fromAdvance,
        textOnDueDay: result.sendSms,
        installment: result.installment,
      ),
      sendSms: result.sendSms,
    );
  }

  Future<void> _submit(Map<String, dynamic> body, {bool sendSms = false}) async {
    final api = ref.read(apiClientProvider);
    ApiException? infoNeeded;
    // A completed new sale has happened at the counter whether or not the
    // shop's server hears of it now: without it, it is kept on the phone
    // (plan step 4খ). A draft or an edit needs the server.
    final canKeep = !_isEdit && body['status'] == 'completed';
    var keep = false;
    final id = await runWithProgress<String?>(context, () async {
      if (_isEdit) {
        await api.patch('/sales/${widget.editId}', body: body);
        return widget.editId;
      }
      // Known to be offline: no waiting for a request to time out.
      if (canKeep && ref.read(onlineProvider).value == false) {
        keep = true;
        return null;
      }
      try {
        final created = await api.create('/sales', body, idempotencyKey: _saveKey.forBody(body)) as Map;
        return created['id']?.toString();
      } on ApiException catch (error) {
        if (canKeep && keepOnPhone(error)) {
          keep = true;
          return null;
        }
        // A sale on credit to a customer missing what the owner marked
        // "needed before credit" (API_CONTRACT 3.4): said below, the cart kept.
        if (error.code != 'PARTY_INFO_NEEDED') rethrow;
        infoNeeded = error;
        return null;
      }
    });
    if (!mounted) return;
    if (keep) {
      await _keepOnPhone(body, sendSms: sendSms);
      return;
    }
    if (infoNeeded != null) {
      await _askPartyInfo(infoNeeded!);
      return;
    }
    if (id == null) return;
    ref.notifyChanged(['sales', 'items', 'parties', 'payments']);
    unawaited(ref.read(catalogProvider.notifier).sync());
    if (_isEdit) {
      showSuccess(context, context.l10n.saleUpdated);
      context.pop();
      return;
    }
    // With what selling on installments put on the memo.
    final total = roundMoney(_total + installmentExtra(body, _total));
    // Who to text about it, read before the cart is cleared. A walk-in with
    // no saved customer has nobody to text.
    final customer = _party;
    // Paid from the advance is paid, for the message too.
    final received = ((body['receivedAmount'] as num?)?.toDouble() ?? 0) + ((body['useAdvance'] as num?)?.toDouble() ?? 0);
    // The sale is on the server: the cart, its draft and its number are done.
    _memoNumber = null;
    _reset();

    // Told to text the customer at the counter: do it now, before the
    // success sheet, so the gateway's answer is the next thing they see. The
    // sale is already saved — nothing here can undo it.
    var smsSent = false;
    if (sendSms && customer != null) {
      smsSent = await sendSmsNow(
        context,
        ref,
        SmsTarget.sale(
          saleId: id,
          partyId: customer.id,
          partyName: customer.name,
          paidInFull: received >= total,
        ),
      );
      if (!mounted) return;
    }
    await _showSuccess(
      id,
      total,
      body['status'] == 'draft',
      customer: customer,
      paidInFull: received >= total,
      // Already sent just now: offering "text them" again here is how the
      // same customer ends up with two messages about one bill.
      smsSent: smsSent,
    );
  }

  /// Names what the customer's details still lack and, for someone who may
  /// edit parties, opens their form at "More details".
  Future<void> _askPartyInfo(ApiException error) async {
    final l10n = context.l10n;
    final store = ref.read(storeProvider);
    final partyId = error.details['partyId']?.toString() ?? _party?.id;
    final keys = [for (final k in (error.details['fields'] as List?) ?? const []) k.toString()];
    final fields = store?.partySettings?.customer ?? const <PartyFieldSetting>[];
    final names = [
      for (final key in keys) partyFieldLabel(l10n, fields.where((f) => f.key == key).firstOrNull ?? PartyFieldSetting(key: key, name: key)),
    ].join(', ');
    final canEdit = partyId != null && (store?.can('parties', 'update') ?? false);
    final fill = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(AppIcons.badge),
        title: Text(l10n.partyInfoNeededTitle),
        content: Text([l10n.partyInfoNeededBody(_party?.name ?? l10n.customer, names), if (!canEdit) l10n.partyInfoNeededNoEdit].join('\n\n')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(canEdit ? l10n.cancel : l10n.ok)),
          if (canEdit) FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.fillDetails)),
        ],
      ),
    );
    if (fill != true || !mounted) return;
    await context.push('/parties/$partyId/edit');
    // The cart is still here: the cashier checks out again.
  }

  Future<void> _showSuccess(
    String saleId,
    Money total,
    bool draft, {
    Party? customer,
    bool paidInFull = false,
    bool smsSent = false,
  }) async {
    unawaited(HapticFeedback.heavyImpact());
    // A draft is not a bill yet, so there is nothing to tell a customer.
    final smsTarget = draft || customer == null
        ? null
        : SmsTarget.sale(
            saleId: saleId,
            partyId: customer.id,
            partyName: customer.name,
            paidInFull: paidInFull,
          );
    final offerSms =
        !smsSent && smsTarget != null && await smsAvailable(ref, kind: smsTarget.kind, phone: customer?.phone);
    if (!mounted) return;
    final api = ref.read(apiClientProvider);
    Future<Json> invoice() => api.getJson('/sales/$saleId/invoice');
    // One copy on the Bluetooth printer when the phone is set to (plan answer 4ঘ).
    final printJob = draft ? null : autoPrintCopy(ref, invoice);
    final whatsApp = ref.read(whatsAppDirectSupportedProvider);
    final action = await showAppModal<String>(
      context: context,
      isDismissible: false,
      // Sized to its buttons: with "Text the customer" too they are taller
      // than a default sheet allows on a small phone.
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SuccessBadge()),
              const SizedBox(height: Insets.lg),
              Text(draft ? sheetContext.l10n.draftSaved : sheetContext.l10n.saleCompleted, textAlign: TextAlign.center, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: Insets.xs),
              Center(child: CountUpMoney(total, style: sheetContext.text.headlineMedium)),
              if (printJob != null) ...[
                const SizedBox(height: Insets.md),
                AutoPrintStatus(job: printJob),
              ],
              const SizedBox(height: Insets.xl),
              if (offerSms) ...[
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(sheetContext, 'sms'),
                  icon: const Icon(AppIcons.sms, size: 18),
                  label: Text(sheetContext.l10n.smsTellCustomer),
                ),
                const SizedBox(height: Insets.sm),
              ],
              if (!draft) ...[
                SaleDoneActions(whatsApp: whatsApp),
              ] else
                OutlinedButton.icon(onPressed: () => Navigator.pop(sheetContext, 'new'), icon: const Icon(AppIcons.add), label: Text(sheetContext.l10n.newSale)),
              const SizedBox(height: Insets.xs),
              TextButton(onPressed: () => Navigator.pop(sheetContext, 'view'), child: Text(sheetContext.l10n.viewSale)),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'sms':
        await offerTransactionSms(context, ref, target: smsTarget!, phone: customer?.phone);
      case 'whatsapp':
        await sendInvoiceOnWhatsApp(context, ref, invoice);
      case 'share':
      case 'print':
        await shareOrPrintInvoice(context, ref, '/sales/$saleId/invoice', print: action == 'print');
      case 'view':
        context.pushReplacement('/sales/$saleId');
    }
  }

  /// Keeps the sale on this phone until the shop's server can be reached,
  /// then clears the counter for the next customer.
  Future<void> _keepOnPhone(Json body, {required bool sendSms}) async {
    final storeId = ref.read(activeStoreIdProvider);
    if (storeId == null) return;
    final entry = OutboxEntry.sale(
      storeId: storeId,
      body: body,
      // The cart as it was, to make it again if the server refuses it.
      cart: PosDraft(
        lines: _lines,
        party: _party,
        walkInName: _walkInName.text,
        walkInPhone: _walkInPhone.text,
        walkInAddress: _walkInAddress.text,
        discount: _discount,
        discountPercent: _discountPercent,
      ).toJson(),
      sendSms: sendSms,
    );
    await ref.read(outboxProvider.notifier).add(entry);
    // The shelf on this phone follows until the next sync brings the shop's count.
    ref.read(catalogProvider.notifier).takeOffline(stockTaken(body));
    _memoNumber = null;
    _reset();
    if (!mounted) return;
    await _showKept(entry);
  }

  Future<void> _showKept(OutboxEntry entry) async {
    unawaited(HapticFeedback.heavyImpact());
    final store = ref.read(storeProvider);
    Future<Json> invoice() async => localInvoice(entry, store: store);
    // The memo on the phone prints like any other (plan answer 4ঘ).
    final printJob = autoPrintCopy(ref, invoice);
    final whatsApp = ref.read(whatsAppDirectSupportedProvider);
    final action = await showAppModal<String>(
      context: context,
      isDismissible: false,
      isScrollControlled: true,
      builder: (sheetContext) {
        final l10n = sheetContext.l10n;
        final warning = toneColor(sheetContext, Tone.warning);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: Insets.lg),
                Center(child: IconTile(AppIcons.cloudOff, color: warning, size: 64, iconSize: 30)),
                const SizedBox(height: Insets.lg),
                Text(l10n.keptOnPhone, textAlign: TextAlign.center, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: Insets.xs),
                Text(
                  entry.invoiceNumber.isEmpty ? l10n.numberComesLater : entry.invoiceNumber,
                  textAlign: TextAlign.center,
                  style: sheetContext.text.titleSmall?.copyWith(color: sheetContext.palette.muted),
                ),
                const SizedBox(height: Insets.xs),
                Center(child: CountUpMoney(entry.total, style: sheetContext.text.headlineMedium)),
                if (printJob != null) ...[
                  const SizedBox(height: Insets.md),
                  AutoPrintStatus(job: printJob),
                ],
                const SizedBox(height: Insets.sm),
                Text(l10n.keptOnPhoneBody, textAlign: TextAlign.center, style: sheetContext.text.bodyMedium?.copyWith(color: sheetContext.palette.muted)),
                if (entry.sendSms) ...[
                  const SizedBox(height: Insets.xs),
                  Text(l10n.smsAfterSending, textAlign: TextAlign.center, style: sheetContext.text.bodySmall?.copyWith(color: sheetContext.palette.muted)),
                ],
                const SizedBox(height: Insets.xl),
                SaleDoneActions(whatsApp: whatsApp),
                const SizedBox(height: Insets.xs),
                TextButton(onPressed: () => Navigator.pop(sheetContext, 'view'), child: Text(l10n.viewSale)),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    switch (action) {
      case 'whatsapp':
        await sendInvoiceOnWhatsApp(context, ref, invoice);
      case 'share':
      case 'print':
        await shareOrPrintUnsent(context, ref, entry, print: action == 'print');
      case 'view':
        context.pushReplacement('/sales/unsent/${entry.id}');
    }
  }

  void _reset() {
    // A number taken for a sale that was not made is the next one again.
    if (_memoNumber != null) _numbers.giveBack(_memoNumber!);
    _memoNumber = null;
    _clientRef = ApiClient.newIdempotencyKey();
    setState(() {
      _lines.clear();
      _party = null;
      _walkInName.clear();
      _walkInPhone.clear();
      _walkInAddress.clear();
      _discountController.clear();
      _discount = 0;
      _discountPercent = null;
      _saveKey.reset();
    });
    _clearDraft();
  }

  /// Back with items in the cart: keep it for later (autosaved), discard, or stay.
  Future<void> _confirmLeave() async {
    final choice = await showAppModal<String>(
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

  // ── UI ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    if (store != null && !store.can('sales', _isEdit ? 'update' : 'create')) {
      return Scaffold(appBar: AppBar(), body: EmptyState(icon: AppIcons.lock, title: context.l10n.errorNoAccess, message: context.l10n.noAccessSales));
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
      child: HardwareScanListener(onScan: (code) => unawaited(_handleReaderCode(code)), child: _buildCounter(context)),
    );
  }

  Widget _buildCounter(BuildContext context) {
    final appBar = AppBar(
      title: Text(_isEdit ? context.l10n.editSaleTitle(_invoiceNumber) : context.l10n.newSale),
      actions: [
        if (!_isEdit)
          TextButton(onPressed: _lines.isEmpty ? null : _saveDraft, child: Text(context.l10n.saveDraft)),
      ],
    );
    final customer = _CustomerCard(
      party: _party,
      name: _walkInName,
      phone: _walkInPhone,
      address: _walkInAddress,
      hint: ref.watch(storeProvider)?.saleParty == 'supplier' ? context.l10n.tapToChooseSupplier : context.l10n.tapToChooseCustomer,
      onPick: _pickCustomer,
      onClear: () => setState(() {
        _party = null;
        _siteId = null;
      }),
    );
    final site = _party != null && !_isEdit && sitesOn(ref.watch(storeProvider))
        ? SitePicker(partyId: _party!.id, selected: _siteId, onChanged: (v) => setState(() => _siteId = v))
        : const SizedBox.shrink();
    final additional = Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: _editAdditionalLine,
        icon: const Icon(AppIcons.add, size: 18),
        label: Text(context.l10n.additionalItem),
      ),
    );
    final bill = BottomActionBar(
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${context.l10n.total} · ${context.l10n.itemCount(_cartCount)}',
                  style: context.text.labelMedium?.copyWith(color: context.palette.muted),
                ),
                CountUpMoney(_total, duration: const Duration(milliseconds: 350), style: context.text.headlineSmall),
              ],
            ),
          ),
          SizedBox(
            width: 170,
            child: GradientButton(
              onPressed: _lines.isEmpty ? null : _checkout,
              icon: _isEdit ? AppIcons.check : AppIcons.payments,
              label: _isEdit ? context.l10n.save : context.l10n.collect,
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(builder: (context, constraints) {
      // Desktop: the catalog stays open on the left, so items go in with a
      // click or a reader scan, and the bill builds up on the right.
      if (constraints.maxWidth >= Layout.split) {
        final theme = Theme.of(context);
        return Theme(
          // A message keeps to the catalog's side: over the bill, its button
          // lies on Collect, and "Start over" there empties the cart.
          data: theme.copyWith(
            snackBarTheme: theme.snackBarTheme.copyWith(
              insetPadding: const EdgeInsets.fromLTRB(Insets.lg, 0, _billWidth + Insets.lg, Insets.lg),
            ),
          ),
          child: Scaffold(
            appBar: appBar,
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.sm, Insets.lg),
                    child: AppCard(
                      padding: const EdgeInsets.only(top: Insets.lg),
                      child: ItemPickerPanel(
                        title: context.l10n.selectItem,
                        allowCreate: true,
                        keepOpen: true,
                        onPicked: (item) => unawaited(_addItemAsked(item)),
                        onAddTyped: (name) => unawaited(_editAdditionalLine(name: name)),
                        onCode: (code) => unawaited(_handleReaderCode(code)),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: _billWidth,
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.sm, Insets.lg, Insets.lg),
                          children: [customer, site, const SizedBox(height: Insets.xs), additional, ..._cart(context)],
                        ),
                      ),
                      bill,
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return Scaffold(
        appBar: appBar,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
          children: [
            customer,
            site,
            const SizedBox(height: Insets.md),
            _searchRow(context),
            // The best sellers and the owner's pins, one tap each (plan step 5, ঠ৬).
            QuickSaleGrid(onPick: (item) => _addItemAsked(item)),
            additional,
            const SizedBox(height: Insets.xs),
            ..._cart(context, addTile: true),
          ],
        ),
        bottomNavigationBar: bill,
      );
    });
  }

  /// The bill's column on desktop: wide enough for a line's name, price and
  /// stepper side by side, as on a large phone.
  static const _billWidth = 440.0;

  /// Search, photo search and scan: how items reach the cart on a phone.
  Widget _searchRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Pressable(
            onTap: _pickItem,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
              decoration: BoxDecoration(
                color: context.palette.card,
                borderRadius: BorderRadius.circular(Radii.md + 2),
                border: Border.all(color: context.palette.hairline),
              ),
              child: Row(children: [
                Icon(AppIcons.search, size: 20, color: context.palette.muted),
                const SizedBox(width: Insets.md),
                Expanded(
                  child: Text(
                    context.l10n.searchOrAddItem,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyMedium?.copyWith(color: context.palette.subtle),
                  ),
                ),
              ]),
            ),
          ),
        ),
        if (ref.watch(photoSearchProvider)) ...[
          const SizedBox(width: Insets.sm),
          Tooltip(
            message: context.l10n.findByPhoto,
            child: Pressable(onTap: _visualSearch, haptic: true, child: const IconTile(AppIcons.photoSearch, size: 52, radius: Radii.md + 2)),
          ),
        ],
        // Only when a scan has something to find: serials, or item codes.
        if (ref.watch(itemScanProvider)) ...[
          const SizedBox(width: Insets.sm),
          Tooltip(
            message: context.l10n.scan,
            child: Pressable(onTap: _scanToCart, haptic: true, child: const IconTile(AppIcons.scan, size: 52, radius: Radii.md + 2, solid: true)),
          ),
        ],
      ],
    );
  }

  /// The cart's lines (swipe to remove) and, once there are any, the totals.
  /// [addTile]: the phone's "+ Add item" button; on desktop the
  /// catalog is already open beside the bill.
  List<Widget> _cart(BuildContext context, {bool addTile = false}) => [
      if (_lines.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Insets.xxl),
          child: EmptyState(
            icon: AppIcons.cart,
            title: context.l10n.cartEmpty,
            message: ref.watch(itemScanProvider) ? context.l10n.cartEmptyHelp : context.l10n.cartEmptyHelpNoScan,
            action: addTile ? AddItemsButton(label: context.l10n.addItem, icon: AppIcons.add, onPressed: _pickItem) : null,
          ),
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
                decoration: BoxDecoration(color: context.status.danger.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(Radii.lg)),
                child: Icon(AppIcons.delete, color: context.status.danger),
              ),
              onDismissed: (_) => _removeLine(line),
              child: _LineCard(
                line: line,
                onVariant: () => _editVariant(line),
                onChanged: () => setState(() => _reprice(line)),
                onUnitToggle: () => setState(() {
                  line.useSecondaryUnit = !line.useSecondaryUnit;
                  line.unitPrice = line.useSecondaryUnit ? line.secondaryPrice : _priceFor(line.item, line.quantity);
                }),
                onEdit: () => _editLine(line),
                onSerials: () => _editSerials(line),
              ),
            ),
          ),
      if (addTile && _lines.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(0, Insets.xs, 0, Insets.md),
          child: AddItemsButton(label: context.l10n.addMoreItems, icon: AppIcons.add, onPressed: _pickItem),
        ),
      if (_lines.isNotEmpty)
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.sm),
          child: Column(children: [
              KeyValueRow(context.l10n.subtotal, formatMoney(_subtotal)),
              DiscountField(
                controller: _discountController,
                max: _subtotal,
                onChanged: (value) => setState(() => _discount = value),
                percent: _discountPercent,
                onPercentChanged: (value) => setState(() => _discountPercent = value),
                percentPicks: const [5, 10, 15],
                quickPicks: [(context.l10n.roundDown, roundMoney(_subtotal % 10))],
              ),
            ]),
        ),
      ];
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
    this.discountPercent,
    this.siteId,
  });

  final List<CartLine> lines;
  final Party? party;
  final String walkInName;
  final String walkInPhone;
  final String walkInAddress;
  final Money discount;

  /// Set when the discount was typed in %.
  final int? discountPercent;

  /// The customer's site the memo is for (ঠ৯).
  final String? siteId;

  Json toJson() => {
        'v': 1,
        'party': party?.toJson(),
        'walkIn': {'name': walkInName, 'phone': walkInPhone, 'address': walkInAddress},
        'discount': discount,
        'discountPercent': discountPercent,
        'siteId': siteId,
        'lines': [
          for (final line in lines)
            {
              'item': line.item.toCacheJson(),
              'quantity': jsonQty(line.quantity),
              'unitPrice': jsonNumber(line.unitPrice),
              'useSecondaryUnit': line.useSecondaryUnit,
              'serials': line.serials,
              'variantId': line.variantId,
              'warrantyLabel': line.warrantyLabel,
              'warrantyDays': line.warrantyDays,
              'customFields': line.customFields,
              if (line.free) 'free': true,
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
      siteId: json.strOrNull('siteId'),
      discount: json.money('discount'),
      discountPercent: json.intOrNull('discountPercent'),
      lines: [
        for (final line in json.objList('lines'))
          CartLine(
            item: Item.fromJson(line.obj('item')),
            quantity: line.qty('quantity', 1),
            unitPrice: line.money('unitPrice'),
            useSecondaryUnit: line.boolean('useSecondaryUnit'),
            serials: line.strList('serials'),
            variantId: line.strOrNull('variantId'),
            warrantyLabel: line.strOrNull('warrantyLabel'),
            warrantyDays: line.intOrNull('warrantyDays'),
            customFields: {for (final e in line.obj('customFields').entries) e.key: e.value?.toString() ?? ''},
            free: line.boolean('free'),
          ),
      ],
    );
  }
}

class _CustomerCard extends StatefulWidget {
  const _CustomerCard({required this.party, required this.name, required this.phone, required this.address, required this.hint, required this.onPick, required this.onClear});
  final Party? party;
  final TextEditingController name;
  final TextEditingController phone;
  final TextEditingController address;
  final String hint;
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
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs),
      child: Column(
        children: [
          ListTile(
            // The + badge and the arrow say the card opens the customer list:
            // people read it as a label without them.
            leading: Stack(clipBehavior: Clip.none, children: [
              AppAvatar(label: party?.name ?? 'Walk in', icon: party == null ? AppIcons.person : null, size: 44),
              if (party == null)
                PositionedDirectional(
                  end: -3,
                  bottom: -3,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: context.colors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: context.palette.card, width: 2),
                    ),
                    child: Icon(AppIcons.add, size: 11, color: context.colors.onPrimary),
                  ),
                ),
            ]),
            title: Text(party?.name ?? context.l10n.walkInCustomer, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: party == null
                ? Text(widget.hint)
                : Row(children: [
                    if (party.phone != null) Flexible(child: Text(party.phone!, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    if (party.phone != null && (party.hasDue || party.inAdvance)) const Text(' · '),
                    Flexible(child: PartyBalance(party, inline: true)),
                  ]),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (party != null)
                IconButton(tooltip: context.l10n.removeCustomer, icon: const Icon(AppIcons.close), onPressed: widget.onClear)
              else
                IconButton(
                  tooltip: context.l10n.walkInDetails,
                  icon: Icon(_expanded ? AppIcons.expandLess : AppIcons.note),
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
              const IconTile(AppIcons.chevronRight, size: 32, iconSize: 16, radius: 16),
            ]),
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

class _LineCard extends ConsumerWidget {
  const _LineCard({required this.line, required this.onChanged, required this.onUnitToggle, required this.onEdit, required this.onSerials, required this.onVariant});
  final CartLine line;
  final VoidCallback onChanged;
  final VoidCallback onUnitToggle;
  final VoidCallback onEdit;
  final VoidCallback onSerials;
  final VoidCallback onVariant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = line.item;
    final warranty = ref.watch(warrantyProvider) && line.warrantyLabel != null;
    // Stock is the combination's own, for an item counted by option.
    final overStock = item.tracksStock && line.baseQuantity > line.stockOnHand;
    // The amount and the quantity control share the right-hand column, so a
    // line takes one block instead of two and more of the cart fits on screen
    // — the till is the screen where that counts most.
    return AppCard(
      onTap: onEdit,
      padding: const EdgeInsets.all(Insets.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 46),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(item.nameWithShelf, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                // Sold anyway, but in red (plan step 5, ঠ২).
                if (ref.watch(expiredItemIdsProvider).contains(item.id))
                  Text(context.l10n.expiredWarning, style: context.text.bodySmall?.copyWith(color: context.status.danger, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  line.needsCharge
                      ? context.l10n.typeServiceCharge
                      // "৳300 / unit" says nothing of a repair.
                      : item.isService
                          ? formatMoney(line.unitPrice)
                          : '${formatMoney(line.unitPrice)} / ${line.unitName ?? context.l10n.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: line.needsCharge ? context.text.bodySmall?.copyWith(color: context.status.warning, fontWeight: FontWeight.w700) : context.text.bodySmall,
                ),
                if (line.isAdditional || warranty || line.hasSecondary || overStock || item.countsByOption) ...[
                  const SizedBox(height: Insets.sm),
                  Wrap(
                    spacing: Insets.sm,
                    runSpacing: Insets.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (line.isAdditional) StatusChip('additional', label: context.l10n.additionalItemBadge, tone: Tone.neutral, dense: true),
                      if (item.countsByOption)
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(
                            line.needsVariant ? AppIcons.warning : AppIcons.swap,
                            size: 16,
                            color: line.needsVariant ? context.status.warning : null,
                          ),
                          label: Text(line.variant?.label ?? context.l10n.chooseCombination(variantFieldList(item.variantFields))),
                          onPressed: onVariant,
                        ),
                      if (warranty)
                        StatusChip('warranty', label: context.l10n.warrantyWithLabel(line.warrantyLabel!), tone: Tone.info, dense: true),
                      if (line.hasSecondary)
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(AppIcons.swap, size: 16),
                          label: Text(line.otherUnitName ?? ''),
                          tooltip: context.l10n.switchToUnit(line.otherUnitName ?? ''),
                          onPressed: onUnitToggle,
                        ),
                      if (overStock)
                        StatusChip(
                          'low',
                          label: line.variant == null
                              ? context.l10n.onlyInStock(stockAmount(item, line.stockOnHand))
                              : context.l10n.onlyCombinationInStock(stockAmount(item, line.stockOnHand), line.variant!.label),
                          dense: true,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: Insets.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              MoneyText(line.total, style: context.text.titleMedium, weight: FontWeight.w800),
              const SizedBox(height: Insets.sm),
              if (item.serialNoTracking)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(AppIcons.qrCode, size: 16),
                  label: Text(line.serials.isEmpty ? context.l10n.pickSerial : context.l10n.serialCount(line.serials.length)),
                  onPressed: onSerials,
                )
              else
                QtyStepper(
                  value: line.quantity,
                  onChanged: (v) {
                    line.quantity = v;
                    onChanged();
                  },
                ),
              // Loose goods: by taka, or 250 g / 500 g / 1 kg (plan step 5, ঠ৫).
              if (!item.serialNoTracking && !item.isService && (ref.watch(storeProvider)?.isOn('loose') ?? false))
                TextButton(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  onPressed: () async {
                    final qty = await askLooseQuantity(context, price: line.unitPrice, unit: line.unitName);
                    if (qty == null) return;
                    line.quantity = qty;
                    onChanged();
                  },
                  child: Text(context.l10n.byTakaShort),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What the till needs to know about the item being priced.
///
/// Cost and profit are for the roles the server grants `viewPurchasePrice`
/// to — owner and manager. A seller's catalog does not carry a purchase price
/// at all (the API omits the field), so [showCost] is a second lock on a door
/// the server already holds shut.
///
/// [costHidden]: the role may see cost but this device hides it (plan step
/// 4ঙ). A price below cost still gets the warning, without the figures.
class _LineItemInfo extends StatelessWidget {
  const _LineItemInfo({required this.line, required this.price, required this.showCost, this.costHidden = false});

  final CartLine line;
  final TextEditingController price;
  final bool showCost;
  final bool costHidden;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final item = line.item;
    final facts = [
      ?item.itemCode,
      // The combination's own stock, for an item counted by option: what the
      // shop can hand over on this line.
      if (item.tracksStock) l10n.stockOnHand(stockAmount(item, line.stockOnHand)),
      ?line.variant?.label,
    ];
    // A purchase price of 0 is one nobody entered: against it the whole
    // sale price would read as profit.
    final cost = item.purchasePrice ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (facts.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(facts.join(' · '), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (showCost && cost > 0) ...[
          const SizedBox(height: Insets.md),
          // Rebuilds as the price is typed: the profit on the price being
          // entered is the point of showing the cost here at all.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: price,
            builder: (context, value, _) => _CostCard(cost: cost, unitPrice: parseMoney(value.text)),
          ),
        ] else if (costHidden && cost > 0)
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: price,
            builder: (context, value, _) => roundMoney(parseMoney(value.text) - cost) < 0
                ? Padding(
                    padding: const EdgeInsets.only(top: Insets.md),
                    child: Row(
                      children: [
                        Icon(AppIcons.warning, size: 16, color: context.status.danger),
                        const SizedBox(width: Insets.xs),
                        Expanded(child: Text(context.l10n.belowCost, style: context.text.bodySmall?.copyWith(color: context.status.danger))),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}

/// Cost of the item and what the entered price earns on it, per unit.
class _CostCard extends StatelessWidget {
  const _CostCard({required this.cost, required this.unitPrice});

  final Money cost;
  final Money unitPrice;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profit = roundMoney(unitPrice - cost);
    final belowCost = profit < 0;
    final tone = belowCost ? context.status.danger : context.status.success;
    // A preview for the person at the till; the server decides the real
    // figures on the invoice.
    final onCost = cost > 0 ? formatNumber((profit / cost * 100).round()) : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.xs),
      decoration: BoxDecoration(
        color: context.palette.field,
        borderRadius: Radii.card,
        border: Border.all(color: context.palette.hairline),
      ),
      child: Column(
        children: [
          KeyValueRow(l10n.purchasePrice, formatMoney(cost)),
          KeyValueRow(
            l10n.profit,
            null,
            valueWidget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (belowCost) ...[
                  Icon(AppIcons.warning, size: 14, color: tone),
                  const SizedBox(width: 4),
                ],
                Text(
                  onCost == null ? formatMoney(profit) : '${formatMoney(profit)} · ${l10n.profitOnCost('$onCost%')}',
                  style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: tone),
                  textAlign: TextAlign.right,
                ),
              ],
            ),
          ),
          if (belowCost)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(l10n.belowCost, style: context.text.bodySmall?.copyWith(color: tone)),
            ),
        ],
      ),
    );
  }
}

/// How the additional item sheet closed: keep the line, keep it and save it
/// to Items, or take a suggested catalog item instead.
enum _AdditionalLineAction { apply, saveToItems, quickSave, useItem }

/// Under an additional line's price: its cost and one tap to keep the name
/// in Items (NEXT_TASKS ৪). [cost] is null where this phone hides cost.
class _QuickSaveCard extends StatelessWidget {
  const _QuickSaveCard({required this.cost, required this.onSave, required this.onMore});
  final TextEditingController? cost;
  final VoidCallback onSave;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.all(Insets.md),
      decoration: BoxDecoration(
        color: context.colors.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: context.colors.primary.withValues(alpha: 0.4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(AppIcons.items, size: 20, color: context.colors.primary),
          const SizedBox(width: Insets.sm),
          Expanded(child: Text(l10n.newItemQuickSave, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
        ]),
        if (cost case final cost?) ...[
          const SizedBox(height: Insets.sm),
          MoneyField(controller: cost, label: l10n.purchasePrice, textInputAction: TextInputAction.done),
        ],
        const SizedBox(height: Insets.sm),
        FilledButton.tonalIcon(onPressed: onSave, icon: const Icon(AppIcons.check, size: 18), label: Text(l10n.saveAndAddToCart)),
        TextButton(onPressed: onMore, child: Text(l10n.saveWithMoreDetails)),
      ]),
    );
  }
}

/// Catalog items that match the name typed for an additional line, so a
/// shop that already sells the thing puts the real item on the bill.
class _ItemSuggestions extends StatelessWidget {
  const _ItemSuggestions({required this.items, required this.onPick});
  final List<Item> items;
  final ValueChanged<Item> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Material(
      color: context.palette.field,
      shape: RoundedRectangleBorder(borderRadius: Radii.field, side: BorderSide(color: context.palette.hairline)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.md, Insets.sm, Insets.md, 2),
            child: Row(children: [
              Icon(AppIcons.items, size: 14, color: context.colors.primary),
              const SizedBox(width: Insets.xs),
              Expanded(child: Text(l10n.alreadyInItems, style: context.text.labelMedium?.copyWith(color: context.palette.muted))),
            ]),
          ),
          for (final item in items)
            Semantics(
              button: true,
              hint: l10n.useItemHint(item.name),
              child: InkWell(
                onTap: () => onPick(item),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.sm),
                  child: Row(children: [
                    AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 36),
                    const SizedBox(width: Insets.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                            [formatItemPrice(item, item.salePrice), if (item.tracksStock) l10n.stockQuantity(stockAmount(item, item.currentStock))].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Insets.sm),
                    Text(l10n.useItem, style: context.text.labelLarge?.copyWith(color: context.colors.primary)),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What the cashier settled on in [CheckoutSheet]. Public, with the sheet,
/// so the layout net and the counter tests can drive it directly.
class CheckoutResult {
  const CheckoutResult({
    required this.received,
    required this.method,
    this.notes,
    this.imageUrl,
    this.dueDate,
    this.sendSms = false,
    this.creditName,
    this.creditPhone,
    this.fromAdvance = 0,
    this.installment,
  });
  final Money received;

  /// Paid from the customer's advance, besides [received] (NEXT_TASKS ০খ).
  final Money fromAdvance;
  final String method;
  final String? notes;
  final String? imageUrl;

  /// When the customer promised to settle what is left, if a promise was taken.
  final DateTime? dueDate;

  /// The cashier ticked "text the customer" before confirming: the short sale
  /// message goes now, at the counter. Nothing is texted on the promised day
  /// unless someone taps Send on that day's notification (plan answer ঘ১০).
  final bool sendSms;

  /// The customer a credit sale is booked to (plan answer ঘ৬), typed in the
  /// sheet when the cart had none: a name for a walk-in, and a mobile number
  /// for anyone without one. Null when nothing had to be asked.
  final String? creditName;
  final String? creditPhone;

  /// What is left goes on installments on these terms (NEXT_TASKS ১৮).
  final InstallmentTerms? installment;
}

/// The amounts a customer is likely to hand over for [bill]: the bill
/// rounded up to the next 50, 100, 500, 1000 and 5000, above the bill,
/// at most four (NEXT_TASKS ৭). ৳20 → 50, 100, 500, 1000; ৳1,270 → 1300,
/// 1500, 2000, 5000; ৳500 → 1000, 5000.
List<Money> notesFor(Money bill) {
  final notes = <Money>{
    for (final step in const [50, 100, 500, 1000, 5000])
      if ((bill / step).ceil() * step case final note when note > bill) note.toDouble(),
  };
  return (notes.toList()..sort()).take(4).toList();
}

class CheckoutSheet extends StatefulWidget {
  const CheckoutSheet({
    super.key,
    required this.total,
    this.advance = 0,
    this.advanceHeld,
    required this.initialReceived,
    required this.initialMethod,
    required this.initialNotes,
    required this.hasParty,
    required this.smsOffered,
    this.textsOnDueDay = true,
    this.initialDueDate,
    this.needsName = false,
    this.needsPhone = false,
    this.initialName = '',
    this.initialPhone = '',
    this.installment,
    this.installmentSettings,
    this.onInstallmentLocked,
  });
  final Money total;

  /// How much of the customer's advance can pay this bill (NEXT_TASKS ০খ);
  /// above zero, the sheet offers it, switched on.
  final Money advance;

  /// All the advance the customer's balance holds, usable or not: what
  /// "stays" is read from it. Defaults to [advance].
  final Money? advanceHeld;
  final Money initialReceived;
  final String initialMethod;
  final String initialNotes;
  final bool hasParty;

  /// Asked only if the bill is left with something owing: a sale on credit
  /// needs a customer the shop can find and ring (plan answer ঘ৬). A walk-in
  /// needs a name and a number; a saved customer with no number, a number.
  final bool needsName;
  final bool needsPhone;
  final String initialName;
  final String initialPhone;

  /// The store's plan also texts them on the promised day by itself
  /// (NEXT_TASKS ১০, ১১); the switch says so.
  final bool textsOnDueDay;

  /// Whether this store would text this customer about a sale left unpaid:
  /// the switch is only worth showing when the answer is yes.
  final bool smsOffered;

  /// A promise already on the bill, when editing one.
  final DateTime? initialDueDate;

  /// The terms "On installments" starts from; null when it is not offered
  /// (no saved customer, nothing on the bill sold that way, or a shop that
  /// does not do it).
  final InstallmentTerms? installment;
  final InstallmentSettings? installmentSettings;

  /// Said instead of switching it on, when the shop's plan has none.
  final VoidCallback? onInstallmentLocked;

  @override
  State<CheckoutSheet> createState() => CheckoutSheetState();
}

class CheckoutSheetState extends State<CheckoutSheet> {
  late String _method = normalizePaymentMethod(widget.initialMethod);
  late final _received = TextEditingController(text: moneyFieldText(widget.initialReceived));
  late final _notes = TextEditingController(text: widget.initialNotes);
  List<String> _photos = const [];
  // Note and photo start folded away; a note carried over from a draft opens them.
  late bool _extrasOpen = widget.initialNotes.trim().isNotEmpty;

  /// The promised payment date starts folded away and switched off: most
  /// sales are settled on the spot, and a date nobody asked for would be a
  /// promise the shop never took. A bill that already has one opens with it.
  late bool _dueDateOn = widget.initialDueDate != null;
  late DateTime _dueDate = widget.initialDueDate ?? nextStoreNoon();

  /// Telling the customer is opt-in, every time: an SMS costs the shop money.
  bool _sendSms = false;

  bool _installmentOn = false;
  late InstallmentTerms _terms = widget.installment ?? const InstallmentTerms();
  late final _installmentSettings = widget.installmentSettings ?? InstallmentSettings.defaults;

  late final _creditName = TextEditingController(text: widget.initialName);
  late final _creditPhone = TextEditingController(text: widget.initialPhone);

  /// Set once the cashier tried to finish without the customer's details.
  bool _showCreditErrors = false;

  Money get _receivedValue => parseMoney(_received.text);

  /// The customer paid ahead for this: on unless the cashier turns it off.
  late bool _useAdvance = widget.advance > 0;
  Money get _fromAdvance => _useAdvance ? math.min(widget.advance, widget.total) : 0;

  /// What is left to take once the advance has paid its part.
  Money get _toTake => roundMoney(widget.total - _fromAdvance);

  String? get _creditNameError => widget.needsName && _creditName.text.trim().isEmpty ? context.l10n.creditNameNeeded : null;
  String? get _creditPhoneError => widget.needsPhone && normalizeBdMobile(_creditPhone.text) == null ? context.l10n.invalidMobileNumber : null;

  @override
  void dispose() {
    _creditName.dispose();
    _creditPhone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final received = _receivedValue;
    final toTake = _toTake;
    final change = roundMoney(received - toTake);
    final due = roundMoney(toTake - received);
    void complete() {
      final asks = due > 0 && (widget.needsName || widget.needsPhone);
      if (asks && (_creditNameError != null || _creditPhoneError != null)) {
        setState(() => _showCreditErrors = true);
        return;
      }
      final installment = due > 0 && _installmentOn ? _terms : null;
      // The section says what is wrong with them.
      if (installment != null && !installment.valid) return;
      Navigator.pop(
        context,
        CheckoutResult(
          received: received.clamp(0, toTake),
          fromAdvance: _fromAdvance,
          method: _method,
          notes: _notes.text,
          imageUrl: _photos.isEmpty ? null : _photos.first,
          // A promise only means something while something is owed.
          dueDate: due > 0 && _dueDateOn && installment == null ? _dueDate : null,
          sendSms: due > 0 && widget.smsOffered && _sendSms,
          creditName: asks && widget.needsName ? _creditName.text.trim() : null,
          creditPhone: asks && widget.needsPhone ? normalizeBdMobile(_creditPhone.text) : null,
          installment: installment,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(context).bottom + Insets.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.l10n.collectPayment, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: Insets.md),
            HeroCard(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md + 2),
              radius: Radii.lg,
              child: Row(children: [
                Text(context.l10n.total, style: context.text.labelLarge?.copyWith(color: Colors.white.withValues(alpha: 0.8))),
                const Spacer(),
                MoneyText(widget.total, style: context.text.headlineSmall?.copyWith(color: Colors.white), weight: FontWeight.w800),
              ]),
            ),
            if (widget.advance > 0) ...[
              const SizedBox(height: Insets.md),
              AdvanceCard(
                held: math.max(widget.advanceHeld ?? 0, widget.advance),
                used: _fromAdvance,
                on: _useAdvance,
                onChanged: (v) => setState(() {
                  _useAdvance = v;
                  _received.text = moneyFieldText(_toTake);
                }),
              ),
            ],
            const SizedBox(height: Insets.lg),
            ChoiceChips<String>(
              options: paymentMethods,
              selected: _method,
              label: paymentMethodLabel,
              icon: paymentMethodIcon,
              logo: paymentMethodLogo,
              onSelected: (v) => setState(() => _method = v),
            ),
            const SizedBox(height: Insets.lg),
            // At a computer the hands are on the keys: type what was given, Enter.
            MoneyField(
              controller: _received,
              label: context.l10n.amountReceived,
              autofocus: context.isExpanded,
              onChanged: (_) => setState(() {}),
              onSubmitted: context.isExpanded ? complete : null,
            ),
            const SizedBox(height: Insets.sm),
            Wrap(spacing: Insets.sm, children: [
              if (toTake > 0) ...[
                ActionChip(label: Text(context.l10n.exact), onPressed: () => setState(() => _received.text = moneyFieldText(toTake))),
                for (final note in notesFor(toTake))
                  ActionChip(label: Text(formatMoney(note)), onPressed: () => setState(() => _received.text = moneyFieldText(note))),
                ActionChip(label: Text(context.l10n.halfAmount), onPressed: () => setState(() => _received.text = moneyFieldText(roundMoney(toTake / 2)))),
                ActionChip(label: Text(context.l10n.statusUnpaid), onPressed: () => setState(() => _received.text = '')),
              ],
            ]),
            const SizedBox(height: Insets.md),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: change > 0
                  ? CheckoutNote(key: const ValueKey('change'), icon: AppIcons.coins, color: context.status.success, text: context.l10n.giveChange(formatMoney(change)))
                  : due > 0
                      ? CheckoutNote(
                          key: ValueKey('due$due'),
                          icon: AppIcons.due,
                          color: received > 0 ? context.status.warning : context.status.danger,
                          text: context.l10n.willBeDue(formatMoney(due)),
                        )
                      : const SizedBox.shrink(),
            ),
            // Both of these are about an unpaid bill, so they appear with
            // one — and go away again if the cashier takes full payment.
            if (due > 0) ...[
              if (widget.needsName || widget.needsPhone) ...[
                const SizedBox(height: Insets.sm),
                Text(context.l10n.creditCustomerTitle, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: Insets.xs),
                Text(context.l10n.creditCustomerHelp, style: context.text.bodySmall),
                const SizedBox(height: Insets.sm),
                if (widget.needsName) ...[
                  AppTextField(
                    controller: _creditName,
                    label: context.l10n.customerName,
                    errorText: _showCreditErrors ? _creditNameError : null,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: Insets.sm),
                ],
                if (widget.needsPhone)
                  AppTextField(
                    controller: _creditPhone,
                    label: context.l10n.mobileNumber,
                    keyboardType: TextInputType.phone,
                    errorText: _showCreditErrors ? _creditPhoneError : null,
                    onChanged: (_) => setState(() {}),
                  ),
              ],
              const SizedBox(height: Insets.sm),
              if (widget.installment != null)
                InstallmentSection(
                  on: _installmentOn,
                  onToggle: (v) {
                    if (widget.onInstallmentLocked case final locked?) return locked();
                    setState(() => _installmentOn = v);
                  },
                  settings: _installmentSettings,
                  terms: _terms,
                  due: due,
                  onChanged: (v) => setState(() => _terms = v),
                ),
              // Installments have their own dates.
              if (!_installmentOn)
                DueDateSection(
                  on: _dueDateOn,
                  value: _dueDate,
                  onToggle: (v) => setState(() => _dueDateOn = v),
                  onChanged: (v) => setState(() => _dueDate = v),
                ),
              if (widget.smsOffered)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  secondary: IconTile(AppIcons.sms, size: 36, color: context.colors.primary),
                  title: Text(context.l10n.smsTellCustomer, style: context.text.titleSmall),
                  subtitle: Text(
                    // Sent now, at the counter; with a date, the server
                    // texts them again on that day (NEXT_TASKS ১০).
                    !_dueDateOn || _installmentOn
                        ? context.l10n.smsSaleHelp
                        : widget.textsOnDueDay
                            ? context.l10n.smsSaleWithDateHelp
                            : context.l10n.smsSaleWithDateNow,
                    style: context.text.bodySmall,
                  ),
                  value: _sendSms,
                  onChanged: (v) => setState(() => _sendSms = v),
                ),
            ],
            const SizedBox(height: Insets.md),
            _ExtrasToggle(
              open: _extrasOpen,
              note: _notes.text.trim(),
              hasPhoto: _photos.isNotEmpty,
              onTap: () => setState(() => _extrasOpen = !_extrasOpen),
            ),
            // A cross-fade keeps the picker mounted while folded, so an upload in flight isn't dropped.
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              sizeCurve: Curves.easeOutCubic,
              crossFadeState: _extrasOpen ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              firstChild: const SizedBox(width: double.infinity),
              secondChild: Padding(
                padding: const EdgeInsets.only(top: Insets.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(controller: _notes, label: context.l10n.noteOptional, maxLines: 2),
                    const SizedBox(height: Insets.md),
                    PhotoPickerField(urls: _photos, purpose: 'sales', maxPhotos: 1, label: context.l10n.attachPhotoOptional, onChanged: (v) => setState(() => _photos = v)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Insets.xl),
            GradientButton(
              onPressed: complete,
              icon: AppIcons.check,
              label: context.l10n.completeSale,
            ),
          ],
        ),
      ),
    );
  }
}

/// What to do with a sale just made. On a phone the memo goes to the customer,
/// WhatsApp first (plan answer 4ঘ). On a computer it goes to the printer
/// beside it, and the keys do the two things a counter does all day: Ctrl+P
/// prints, Enter starts the next sale (the owner's yes, 2026-12-17).
///
/// Each one closes the popup with its name: whatsapp, share, print, new.
class SaleDoneActions extends StatelessWidget {
  const SaleDoneActions({super.key, required this.whatsApp});
  final bool whatsApp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    void pick(String action) => Navigator.pop(context, action);
    final send = whatsApp ? 'whatsapp' : 'share';
    final sendIcon = whatsApp ? AppIcons.whatsapp : AppIcons.share;
    final sendLabel = whatsApp ? l10n.sendOnWhatsApp : l10n.shareInvoice;
    Widget small(String action, IconData icon, String label, {String? key}) => Expanded(
          child: OutlinedButton.icon(
            onPressed: () => pick(action),
            icon: Icon(icon, size: 18),
            label: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(child: Text(label)),
              if (key != null) ...[const SizedBox(width: Insets.sm), KeyCap(key)],
            ]),
          ),
        );
    if (!context.isExpanded) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GradientButton(onPressed: () => pick(send), icon: sendIcon, label: sendLabel),
        const SizedBox(height: Insets.sm),
        Row(children: [small('print', AppIcons.print, l10n.print), const SizedBox(width: Insets.sm), small('new', AppIcons.add, l10n.newSale)]),
      ]);
    }
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyP, control: true, includeRepeats: false): () => pick('print'),
        const SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false): () => pick('new'),
        const SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false): () => pick('new'),
      },
      child: Focus(
        autofocus: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GradientButton(onPressed: () => pick('print'), icon: AppIcons.print, label: l10n.print, trailing: const KeyCap('Ctrl P', onHero: true)),
          const SizedBox(height: Insets.sm),
          Row(children: [small(send, sendIcon, sendLabel), const SizedBox(width: Insets.sm), small('new', AppIcons.add, l10n.newSale, key: 'Enter')]),
        ]),
      ),
    );
  }
}

/// "Payment date": off and folded away by default, because most bills are
/// settled on the spot and a date nobody asked for would be a promise the
/// shop never took.
///
/// Switched on, it offers midday in the shop's own timezone — the next one,
/// so the default is never a moment already gone — and both the date and the
/// time can be changed.
class DueDateSection extends StatelessWidget {
  const DueDateSection({
    super.key,
    required this.on,
    required this.value,
    required this.onToggle,
    required this.onChanged,
  });
  final bool on;
  final DateTime value;
  final ValueChanged<bool> onToggle;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          secondary: IconTile(AppIcons.event, size: 36, color: context.status.warning),
          title: Text(l10n.salePaymentDate, style: context.text.titleSmall),
          // Folded away, the subtitle still says what was promised, so
          // nothing is hidden by surprise.
          subtitle: Text(on ? formatStoreDateTime(value) : l10n.salePaymentDateHelp, style: context.text.bodySmall),
          value: on,
          onChanged: onToggle,
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 200),
          sizeCurve: Curves.easeOutCubic,
          crossFadeState: on ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          firstChild: const SizedBox(width: double.infinity),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: Insets.xs, bottom: Insets.xs),
            child: DateTimeField(
              // The section header above already says "Payment date"; the
              // field says whose promise it is.
              label: l10n.salePromisedToPay,
              value: value,
              firstDate: DateTime.now().subtract(const Duration(days: 1)),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

/// Header row that folds the optional note and photo away. While folded it
/// previews what was entered so nothing is hidden by surprise.
class _ExtrasToggle extends StatelessWidget {
  const _ExtrasToggle({required this.open, required this.note, required this.hasPhoto, required this.onTap});
  final bool open;
  final String note;
  final bool hasPhoto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    return Semantics(
      button: true,
      expanded: open,
      child: Material(
        color: context.palette.card,
        shape: RoundedRectangleBorder(borderRadius: Radii.field, side: BorderSide(color: context.palette.hairline)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
            child: Row(children: [
              Icon(AppIcons.note, size: 20, color: context.colors.primary),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.l10n.noteAndPhotoOptional, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                    if (!open && note.isNotEmpty) Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: muted)),
                  ],
                ),
              ),
              if (!open && hasPhoto) ...[
                Icon(AppIcons.image, size: 18, color: muted),
                const SizedBox(width: Insets.sm),
              ],
              AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: Icon(AppIcons.expandMore, size: 18, color: muted),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
