import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/item_variants.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/visual_search/visual_search.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/custom_field_input.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../core/widgets/same_item.dart';
import '../../core/widgets/scanner.dart';
import '../../core/widgets/serial_sheet.dart';
import '../../core/widgets/voice_search.dart';
import '../../l10n/l10n.dart';
import '../branches/branch_catalog.dart' show BranchPushTick, confirmBranchPrices, mayPushToBranches;
import '../shop/shop_type_widgets.dart' show saveModule;
import 'category_picker.dart';
import 'variant_stock_editor.dart';

/// Create / edit a product or service. Field visibility follows the store's
/// item settings, exactly like the web item form.
class ItemFormScreen extends ConsumerStatefulWidget {
  const ItemFormScreen({super.key, this.editId, this.copyFromId, this.initialType = 'product', this.initialCode, this.initialName, this.initialSalePrice, this.returnCreated = false});
  final String? editId;

  /// "Duplicate" on an item's page: a new item filled from this one, without
  /// its code, stock or serials (those belong to one item only).
  final String? copyFromId;
  final String initialType;
  final String? initialCode;
  final String? initialName;

  /// Taka, from a bill line being saved to Items.
  final Money? initialSalePrice;

  /// Opened from an item picker: pop with the created [Item] instead of
  /// opening its detail page, so the caller can use it straight away.
  final bool returnCreated;

  @override
  ConsumerState<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends ConsumerState<ItemFormScreen> with UnsavedChangesGuard {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _sale = TextEditingController();
  final _purchase = TextEditingController();
  final _mrp = TextEditingController();
  final _wholesale = TextEditingController();
  final _minWholesale = TextEditingController();
  final _tax = TextEditingController();
  final _opening = TextEditingController();
  final _minAlert = TextEditingController();
  final _description = TextEditingController();
  // Plan step 5 (ঠ৩, ঠ৪).
  final _generic = TextEditingController();
  final _shelf = TextEditingController();
  bool _emiAllowed = false;
  final _conversion = TextEditingController();
  final _customControllers = <String, TextEditingController>{};

  late String _type = widget.initialType;
  String _status = 'active';
  bool _stockManagement = true;
  bool _serialTracking = false;
  bool _publishOnline = false;

  /// "আরও তথ্য": everything past name, price and stock (plan step 1: a
  /// product needs only a name and a sale price). Open when editing, and
  /// opened by a failed save so a mistake in it is never out of sight.
  late bool _showMore = _isEdit || _isCopy;
  String? _unitId;
  String? _secondaryUnitId;

  /// Asked for with its button, which is there when the box is not.
  bool _wantsSecondUnit = false;
  final _categoryIds = <String>{};
  List<String> _images = [];
  final _serials = <String>[];
  List<String> _soldSerials = [];
  WarrantyPeriod? _warranty;
  Map<String, dynamic> _existingCustomFields = {};

  /// Counting this item's stock by option, if the shop turns it on
  /// (docs/VARIANT_STOCK_PLAN.md).
  final _variants = VariantStockDraft();

  /// What the item holds today: what sharing stock out has to add up to.
  Qty _stockOnHand = 0;

  /// Opening stock and the low-stock alert are typed in the primary unit
  /// ("1.5 kg") unless the shop switches to the secondary one, and saved in
  /// the unit stock is counted in (1500 gm). Only matters with a conversion.
  bool _stockInPrimary = true;

  /// The exact count behind a stock box whose text was converted when the
  /// unit was switched: 1 pc shown as 0.083 Box is still 1 pc until the box is
  /// edited, or the units change under it.
  final _heldCounts = <TextEditingController, ({String text, bool primary, Qty rate, Qty count})>{};

  /// With two units, the prices are typed for the first one (a box) or the
  /// second (a piece), as picked; they are always saved for the first
  /// (NEXT_TASKS ২৪).
  bool _priceInPrimary = true;

  /// What a price box came to for the first unit before it was turned over to
  /// the second, so ৳100 a box of 12 is still ৳100 after a look at the piece.
  final _heldPrices = <TextEditingController, ({String text, Qty rate, Money price})>{};

  /// A price the shop set for the second unit on its own (the website's item
  /// form has it): not the first one's split, so each is changed by itself.
  Money? _ownSecondPrice;
  String? _codeError;
  Map<String, String> _fieldErrors = {};
  bool _loading = false;
  final _key = IdempotencyKey();

  /// "শাখাতেও যোগ করুন / বদলান" (plan step 5গ, ঞ১–ঞ৪): ticked, since the
  /// main store's product is the branches' product.
  bool _toBranches = true;

  /// The person said a same-named item really is another one (NEXT_TASKS ৫).
  bool _allowDuplicate = false;

  bool get _isEdit => widget.editId != null;
  bool get _isCopy => widget.copyFromId != null;

  @override
  void initState() {
    super.initState();
    if (widget.initialCode != null) _code.text = widget.initialCode!;
    if (widget.initialName != null) _name.text = widget.initialName!;
    if ((widget.initialSalePrice ?? 0) > 0) _sale.text = moneyInputText(widget.initialSalePrice!);
    if (_isEdit || _isCopy) {
      _load();
    } else {
      _startAsVariety();
      WidgetsBinding.instance.addPostFrameCallback((_) => rememberPristine());
    }
  }

  /// A new product in a paddy shop starts as a variety: priced by the maund
  /// and counted in kg (docs/SHOP_TYPES.md). Any other shop starts blank.
  void _startAsVariety() {
    final store = ref.read(storeProvider);
    if (store == null || !store.isPaddy) return;
    final units = ref.read(catalogProvider).units;
    final maund = units.where((u) => u.shortName == 'মণ').firstOrNull;
    final kg = units.where((u) => u.shortName == 'কেজি').firstOrNull;
    if (maund == null || kg == null) return;
    _unitId = maund.id;
    _secondaryUnitId = kg.id;
    _conversion.text = quantityInputText(store.maundKg);
  }

  @override
  Object? formFingerprint() {
    final store = ref.read(storeProvider);
    return _payload(store?.itemSettings ?? const ItemSettings(), ref.read(showCostProvider));
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final item = Item.fromJson(await ref.read(apiClientProvider).getJson('/items/${widget.editId ?? widget.copyFromId}'));
      if (!mounted) return;
      final copy = _isCopy;
      final opening = copy ? 0.0 : item.openingStock;
      _name.text = copy ? context.l10n.copyOfName(item.name) : item.name;
      _code.text = copy ? '' : item.itemCode ?? '';
      _type = item.type;
      _status = item.status;
      _sale.text = moneyInputText(item.salePrice);
      _purchase.text = item.purchasePrice == null ? '' : moneyInputText(item.purchasePrice!);
      _mrp.text = item.mrp == 0 ? '' : moneyInputText(item.mrp);
      _wholesale.text = item.wholesalePrice == 0 ? '' : moneyInputText(item.wholesalePrice);
      _minWholesale.text = item.minWholesaleQty == 0 ? '' : quantityInputText(item.minWholesaleQty);
      _tax.text = item.taxRate == 0 ? '' : '${item.taxRate}';
      _opening.text = quantityFieldText(opening);
      _minAlert.text = quantityFieldText(item.minStockAlert);
      // Shown in the primary unit when both figures read exactly in it
      // (1500 gm as 1.5 kg); a count only the small unit can hold stays in it.
      // Same test as [_rate], so the boxes and the save agree on the unit.
      final rate = item.unitId != null && item.secondaryUnitId != null && (item.conversionRate ?? 0) > 0 ? item.conversionRate! : null;
      _stockInPrimary = rate == null || (fitsPrimaryUnit(opening, rate) && fitsPrimaryUnit(item.minStockAlert, rate));
      if (rate != null && _stockInPrimary) {
        _opening.text = quantityFieldText(toPrimaryUnit(opening, rate));
        _minAlert.text = quantityFieldText(toPrimaryUnit(item.minStockAlert, rate));
      }
      _description.text = item.description ?? '';
      _generic.text = item.genericName ?? '';
      _shelf.text = item.shelf ?? '';
      _emiAllowed = item.emiAllowed;
      _conversion.text = item.conversionRate == null ? '' : quantityInputText(item.conversionRate!);
      _stockManagement = item.stockManagement;
      _serialTracking = item.serialNoTracking;
      // A copy is not listed online until the shop chooses to.
      _publishOnline = !copy && item.publishOnline;
      _unitId = item.unitId;
      _secondaryUnitId = item.secondaryUnitId;
      _categoryIds.addAll(item.categoryIds);
      _images = [...item.images];
      if (!copy) {
        _serials.addAll(item.availableSerials);
        _soldSerials = item.serialNumbers.where((s) => s.isSold).map((s) => s.serialNo).toList();
      }
      _existingCustomFields = Map.of(item.customFields ?? const {});
      if (_existingCustomFields['secondarySalePrice'] case final num own when own > 0 && rate != null) _ownSecondPrice = roundMoney(own);
      _stockOnHand = copy ? 0 : item.currentStock;
      if (copy) {
        _variants.copyFrom(item);
      } else {
        _variants.loadFrom(item);
      }
      final w = item.defaultWarranty;
      if (w != null) _warranty = WarrantyPeriod(id: 'item', label: w.label, days: w.days);
      for (final entry in item.customFieldValues.entries) {
        _customControllers[entry.key] = TextEditingController(text: entry.value);
      }
      rememberPristine();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) setState(() => _loading = false);
  }

  TextEditingController _customController(String name) => _customControllers.putIfAbsent(name, TextEditingController.new);

  /// How many of the secondary unit make one primary unit, while the form has
  /// both units and a conversion; null otherwise.
  Qty? get _rate {
    if (_unitId == null || _secondaryUnitId == null) return null;
    final rate = parseQuantity(_conversion.text);
    return rate != null && rate > 0 ? rate : null;
  }

  /// Whether the stock boxes hold primary units right now.
  bool get _typingPrimary => _stockInPrimary && _rate != null;

  /// A stock box's figure in the unit stock is counted in: "1.5" typed in kg
  /// is 1500 gm.
  Qty _counted(TextEditingController box) {
    final rate = _rate;
    final held = _heldCounts[box];
    if (held != null && held.text == box.text && held.primary == _typingPrimary && held.rate == rate) return held.count;
    return toCountingUnit(parseQuantity(box.text) ?? 0, inPrimary: _typingPrimary, rate: rate);
  }

  /// Retypes both stock boxes in the other unit, so "1.5" kg reads "1500" gm.
  void _switchStockUnit(bool primary) {
    final rate = _rate;
    if (rate == null || primary == _stockInPrimary) return;
    for (final box in [_opening, _minAlert]) {
      if (parseQuantity(box.text) == null) continue;
      final count = _counted(box);
      final text = quantityInputText(primary ? toPrimaryUnit(count, rate) : count);
      box.text = text;
      _heldCounts[box] = (text: text, primary: primary, rate: rate, count: count);
    }
    setState(() => _stockInPrimary = primary);
  }

  /// Whether the price boxes hold the first unit's prices right now.
  bool get _pricesForPrimary => _priceInPrimary || _rate == null;

  /// What [box] comes to for the first unit: ৳10 a piece of a box of 12 is ৳120.
  Money _price(TextEditingController box) {
    final typed = parseMoney(box.text);
    if (_pricesForPrimary) return typed;
    final held = _heldPrices[box];
    if (held != null && held.text == box.text && held.rate == _rate) return held.price;
    return roundMoney(typed * _rate!);
  }

  /// The sale price for the first unit. With a second price of its own, the
  /// box shows that one, and the first stays as it was.
  Money get _salePrice => !_pricesForPrimary && _ownSecondPrice != null ? _heldPrices[_sale]!.price : _price(_sale);

  /// Turns the price boxes over to the other unit.
  void _switchPriceUnit(bool primary) {
    final rate = _rate;
    if (rate == null || primary == _priceInPrimary) return;
    for (final box in [_sale, _purchase, _mrp, _wholesale]) {
      final own = box == _sale ? _ownSecondPrice : null;
      if (box.text.trim().isEmpty && own == null) continue;
      if (primary) {
        final price = box == _sale ? _salePrice : _price(box);
        if (own != null) _ownSecondPrice = parseMoney(box.text);
        box.text = moneyInputText(price);
        _heldPrices.remove(box);
      } else {
        final price = parseMoney(box.text);
        box.text = moneyInputText(own ?? roundMoney(price / rate));
        _heldPrices[box] = (text: box.text, rate: rate, price: price);
      }
    }
    setState(() => _priceInPrimary = primary);
  }

  /// "= ৳10 per piece" under a price typed per box, and the other way round.
  String? _otherPrice(TextEditingController box, String? primaryUnit, String? secondaryUnit) {
    final rate = _rate;
    if (rate == null || primaryUnit == null || secondaryUnit == null || parseMoney(box.text) == 0) return null;
    final own = box == _sale ? _ownSecondPrice : null;
    return _pricesForPrimary
        ? context.l10n.equalsPerUnit(formatMoney(own ?? roundMoney(_price(box) / rate)), secondaryUnit)
        : context.l10n.equalsPerUnit(formatMoney(box == _sale ? _salePrice : _price(box)), primaryUnit);
  }

  /// The secondary unit is going away: boxes typed in it would suddenly mean
  /// the primary unit (1500 gm read as 1500 kg), so carry them over first.
  void _beforeDroppingSecondaryUnit() {
    _switchPriceUnit(true);
    _ownSecondPrice = null;
    final rate = _rate;
    if (rate == null || _stockInPrimary) return;
    for (final box in [_opening, _minAlert]) {
      if (parseQuantity(box.text) == null) continue;
      box.text = quantityInputText(toPrimaryUnit(_counted(box), rate));
    }
    _stockInPrimary = true;
  }

  Future<void> _checkCode() async {
    final code = _code.text.trim();
    if (code.isEmpty) {
      setState(() => _codeError = null);
      return;
    }
    try {
      final result = await ref.read(apiClientProvider).getJson('/items/check-code', query: {'code': code, 'excludeId': widget.editId});
      if (!mounted) return;
      setState(() => _codeError = result['available'] == true ? null : (result['message']?.toString() ?? context.l10n.codeInUse));
    } catch (_) {}
  }

  Future<void> _scanSerials() async {
    final api = ref.read(apiClientProvider);
    await scanContinuous(context, title: context.l10n.scanSerialNumbers, onScan: (code) async {
      if (_serials.any((s) => s.toLowerCase() == code.toLowerCase())) {
        return ScanOutcome.rejected(ScanReject.alreadyAdded, message: context.l10n.serialAlreadyAdded(code));
      }
      try {
        final check = await api.getJson('/serials/check', query: {'serialNo': code, 'excludeItemId': widget.editId});
        if (check['available'] != true) {
          // The server's own wording when it gave one — it knows where the
          // serial already is, and this screen does not.
          return ScanOutcome.rejected(
            ScanReject.alreadyExists,
            message: check['message']?.toString() ?? (mounted ? context.l10n.serialExists : null),
          );
        }
      } catch (_) {
        // Offline: the serial is taken on trust and checked again at save.
      }
      setState(() => _serials.add(code));
      return const ScanOutcome.accepted();
    });
  }

  /// The serials on this item, with room to read, correct and remove them.
  Future<void> _manageSerials() async {
    await showSerialSheet(
      context,
      title: _name.text.trim().isEmpty ? context.l10n.serialNumbersLabel : _name.text.trim(),
      serials: _serials,
      onChanged: () => setState(() {}),
      onScan: _scanSerials,
      onType: _addSerialManually,
    );
    if (mounted) setState(() {});
  }

  Future<void> _addSerialManually() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.addSerialNumber),
        content: TextField(controller: controller, autofocus: true, decoration: InputDecoration(labelText: dialogContext.l10n.serialImei)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(dialogContext.l10n.add)),
        ],
      ),
    );
    if (value != null && value.isNotEmpty && !_serials.contains(value)) setState(() => _serials.add(value));
  }

  Map<String, dynamic> _payload(ItemSettings settings, bool showCost) {
    final customFields = <String, dynamic>{..._existingCustomFields};
    final values = [
      for (final field in settings.customFields)
        if (customFieldValue(field, _customControllers[field.name]?.text ?? '') case final value when value.isNotEmpty) {'name': field.name, 'value': value},
    ];
    customFields['customFieldValues'] = values;
    customFields['warranty'] = (_warranty == null || _warranty!.days == 0) ? null : {'label': _warranty!.label, 'days': _warranty!.days};

    if (_ownSecondPrice != null) {
      customFields['secondarySalePrice'] = jsonNumber(_pricesForPrimary ? _ownSecondPrice! : parseMoney(_sale.text));
    } else {
      customFields.remove('secondarySalePrice');
    }

    final isProduct = _type == 'product';
    // Only what its form shows; whatever an older service has besides stays.
    if (!isProduct) {
      return {
        'name': _name.text.trim(),
        'type': _type,
        'status': _status,
        'salePrice': jsonNumber(_salePrice),
        if (settings.taxRate) 'taxRate': (parseWholeNumber(_tax.text) ?? 0).clamp(0, 100),
        'categoryIds': _categoryIds.toList(),
        'stockManagement': false,
        if (settings.description) 'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
      };
    }
    // An item counted by option takes its stock from its combinations, so the
    // opening-stock box is replaced by the share-out in the editor.
    final byOption = isProduct && _stockManagement && _variants.on;
    final variantPayload = isProduct && _stockManagement ? _variants.payload() : (_variants.wasOn ? {'variantFields': <String>[]} : null);
    return {
      'name': _name.text.trim(),
      'itemCode': _code.text.trim().isEmpty ? null : _code.text.trim(),
      'type': _type,
      'status': _status,
      'salePrice': jsonNumber(_salePrice),
      if (showCost && _purchase.text.isNotEmpty) 'purchasePrice': jsonNumber(_price(_purchase)),
      if (settings.mrpPrice) 'mrp': jsonNumber(_price(_mrp)),
      if (settings.wholesalePrice) ...{'wholesalePrice': jsonNumber(_price(_wholesale)), 'minWholesaleQty': jsonQty(parseQuantity(_minWholesale.text) ?? 0)},
      if (settings.taxRate) 'taxRate': (parseWholeNumber(_tax.text) ?? 0).clamp(0, 100),
      'categoryIds': _categoryIds.toList(),
      'unitId': _unitId,
      'secondaryUnitId': _secondaryUnitId,
      'conversionRate': _secondaryUnitId == null || parseQuantity(_conversion.text) == null ? null : jsonQty(parseQuantity(_conversion.text)!),
      'images': _images,
      'stockManagement': isProduct && _stockManagement,
      if (isProduct && !_serialTracking && !byOption) 'openingStock': jsonQty(_counted(_opening)),
      'minStockAlert': jsonQty(_counted(_minAlert)),
      if (settings.description) 'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
      if (ref.read(storeProvider)?.isOn('generic') ?? false) 'genericName': _generic.text.trim().isEmpty ? null : _generic.text.trim(),
      if (ref.read(storeProvider)?.isOn('shelf') ?? false) 'shelf': _shelf.text.trim().isEmpty ? null : _shelf.text.trim(),
      if (ref.read(storeProvider)?.isOn('emi') ?? false) 'emiAllowed': _emiAllowed,
      'customFields': customFields,
      'serialNoTracking': isProduct && _serialTracking,
      'publishOnline': _publishOnline,
      if (isProduct && _serialTracking)
        'serialNumbers': byOption ? _variants.serialPayload(_serials) : _serials,
      ...?variantPayload,
    };
  }

  /// All a service asks (NEXT_TASKS ৪১): a repair, labour, a ride. Nothing is
  /// kept in stock or bought for it, so it has no unit, picture, code or cost.
  List<Widget> _serviceFields(ItemSettings settings) {
    final l10n = context.l10n;
    const gap = SizedBox(height: Insets.md);
    return [
      gap,
      MoneyField(controller: _sale, label: l10n.serviceCharge, helperText: l10n.serviceChargeHelp),
      if (settings.category) ...[
        gap,
        CategoryPickerField(
          selected: _categoryIds,
          onChanged: (ids) => setState(() {
            _categoryIds
              ..clear()
              ..addAll(ids);
          }),
        ),
      ],
      if (settings.taxRate) ...[gap, IntField(controller: _tax, label: l10n.taxRate, suffixText: '%')],
      if (settings.description) ...[gap, AppTextField(controller: _description, label: l10n.description, maxLines: 2)],
      if (_isEdit) ...[
        SectionLabel(l10n.visibility, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
        ChoiceChips<String>(options: const ['active', 'draft', 'inactive'], selected: _status, label: statusLabel, onSelected: (v) => setState(() => _status = v)),
      ],
      if (mayPushToBranches(ref.watch(storeProvider))) ...[
        gap,
        BranchPushTick(value: _toBranches, isEdit: _isEdit, service: true, onChanged: (v) => setState(() => _toBranches = v)),
      ],
    ];
  }

  /// The only two keys `_save` can point at on screen. A 422 about anything
  /// else leaves the form showing "Some fields are invalid" and nothing else,
  /// so name the field instead of leaving the user guessing.
  static const _shownInline = {'name', 'itemCode'};

  void _reportHiddenErrors() {
    final hidden = _fieldErrors.entries.where((e) => !_shownInline.contains(e.key)).toList();
    if (hidden.isEmpty) return;
    showError(context, ApiException(code: 'VALIDATION_FAILED', message: '${hidden.first.key}: ${hidden.first.value}'));
  }

  Future<void> _save() async {
    setState(() => _fieldErrors = {});
    if (!_form.currentState!.validate() || _codeError != null) {
      if (!_showMore) setState(() => _showMore = true);
      return;
    }
    if (_secondaryUnitId != null && (parseQuantity(_conversion.text) ?? 0) <= 0) {
      showInfo(context, context.l10n.enterConversion);
      return;
    }
    if (_variantProblem() case final problem?) {
      showInfo(context, problem);
      return;
    }
    // The shop already has it under another spelling (NEXT_TASKS ৫).
    if (!_isEdit && !_allowDuplicate) {
      if (sameNamedItem(ref.read(catalogProvider), _name.text) case final same?) {
        final choice = await askSameItem(context, same.name);
        if (choice == null || !mounted) return;
        if (choice == SameItemChoice.useIt) return _openExisting(same.id);
        _allowDuplicate = true;
      }
    }
    if (!mounted) return;
    final store = ref.read(storeProvider);
    // With cost hidden on this device the field is not on the form, so the
    // item keeps the cost it had (a PATCH without `purchasePrice`).
    final body = _payload(store?.itemSettings ?? const ItemSettings(), ref.read(showCostProvider));
    if (!_isEdit && _allowDuplicate) body['allowDuplicate'] = true;
    if (mayPushToBranches(store) && _toBranches) {
      if (_isEdit &&
          !await confirmBranchPrices(
            context,
            ref,
            itemId: widget.editId!,
            sale: _salePrice,
            wholesale: _price(_wholesale),
            mrp: _price(_mrp),
          )) {
        return;
      }
      if (!mounted) return;
      body['toBranches'] = true;
    }
    final api = ref.read(apiClientProvider);
    Json? created;
    Json? similar;
    final id = await runWithProgress<String?>(
      context,
      () async {
        // Vectors for this item's photos, so photo search can find it. The web
        // item form sends the same two keys; an item saved without them is
        // invisible to photo search until something re-indexes it. Costs
        // nothing on a build with no model installed.
        final embeddings = await ref.read(visualSearchProvider).embedItemImages(_images);
        if (embeddings.sources.isNotEmpty) {
          body['imageEmbeddings'] = embeddings.vectors;
          body['imageEmbeddingSources'] = embeddings.sources;
        }
        if (_isEdit) {
          await api.patch('/items/${widget.editId}', body: body);
          return widget.editId;
        }
        try {
          created = Json.from(await api.create('/items', body, idempotencyKey: _key.forBody(body)) as Map);
        } catch (error) {
          // This phone's catalog was behind: the server knows a same-named item.
          if (ApiException.from(error).code != 'SIMILAR_ITEM') rethrow;
          similar = Json.from(ApiException.from(error).details);
          return null;
        }
        return created!['id']?.toString();
      },
      onFieldErrors: (errors) => setState(() {
        _fieldErrors = errors;
        if (errors['itemCode'] != null) _codeError = errors['itemCode'];
      }),
    );
    if (id == null) {
      if (similar case final same? when mounted) {
        final choice = await askSameItem(context, same['name']?.toString() ?? _name.text);
        if (choice == null || !mounted) return;
        if (choice == SameItemChoice.useIt) return _openExisting(same['id'].toString());
        _allowDuplicate = true;
        return _save();
      }
      if (mounted) _reportHiddenErrors();
      return;
    }
    if (!mounted) return;
    markSaved();
    ref.notifyChanged(['items']);
    await ref.read(catalogProvider.notifier).sync();
    if (!mounted) return;
    showSuccess(context, _type == 'service' ? context.l10n.saved : _isEdit ? context.l10n.itemUpdated : context.l10n.itemCreated);
    if (_isEdit) {
      context.pop();
    } else if (widget.returnCreated) {
      context.pop(ref.read(catalogProvider).byId(id) ?? Item.fromJson(created!));
    } else {
      context.pushReplacement('/items/$id');
    }
  }

  /// Leaves the form for the item the shop already had, as if it had been
  /// the one saved: a picker gets it back, otherwise its page opens.
  Future<void> _openExisting(String id) async {
    markSaved();
    if (!widget.returnCreated) {
      context.pushReplacement('/items/$id');
      return;
    }
    await ref.read(catalogProvider.notifier).sync();
    if (!mounted) return;
    final item = ref.read(catalogProvider).byId(id) ?? Item.fromJson(await ref.read(apiClientProvider).getJson('/items/$id'));
    if (mounted) context.pop(item);
  }

  /// What still has to be chosen before an item counted by option can save.
  /// The server refuses the same things; saying it here keeps the shop from
  /// losing a form to a 400.
  String? _variantProblem() {
    final l10n = context.l10n;
    if (_type != 'product' || !_stockManagement || !_variants.on) return null;
    if (_variants.combinations.isEmpty) return l10n.chooseCombination(variantFieldList(_variants.fields));
    if (_variants.combinations.length > maxVariants) return l10n.combinationsCount(maxVariants);
    if (_serialTracking) {
      final pending = _variants.serialsWithout(_serials);
      if (pending.isNotEmpty) return l10n.serialsNeedCombination(pending.length);
      return null;
    }
    // Sharing out: every unit on the shelf has to be placed, because no
    // document can say which combination it was.
    if (_variants.sharingOut && _isEdit && _variants.placed != _stockOnHand) {
      final left = roundQty(_stockOnHand - _variants.placed);
      return left > 0 ? l10n.stockLeftToPlace(left) : l10n.stockOverPlaced(-left);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  /// Shows the second unit's box. Where the shop has "Two units" off (More
  /// features), that goes on too when this person may change it, so the next
  /// item has the box from the start.
  Future<void> _addSecondUnit() async {
    setState(() => _wantsSecondUnit = true);
    final store = ref.read(storeProvider);
    if (store == null || store.isOn('dualUnit') || !store.can('organization', 'update')) return;
    await runTask(context, () => saveModule(ref, 'dualUnit', true), success: context.l10n.moduleOnSaved(context.l10n.moduleDualUnit));
  }

  Widget _secondUnitButton() => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(onPressed: _addSecondUnit, icon: const Icon(AppIcons.add), label: Text(context.l10n.addSecondUnit)),
      );

  Widget _secondUnitField(List<Unit> units) => AppDropdownField<String?>(
        label: context.l10n.secondaryUnit,
        value: units.any((u) => u.id == _secondaryUnitId) ? _secondaryUnitId : null,
        items: [
          DropdownMenuItem<String?>(value: null, child: Text(context.l10n.none)),
          for (final u in units.where((u) => u.id != _unitId)) DropdownMenuItem<String?>(value: u.id, child: Text(u.shortName)),
        ],
        onChanged: _unitId == null
            ? null
            : (v) => setState(() {
                  if (v == null) _beforeDroppingSecondaryUnit();
                  _secondaryUnitId = v;
                }),
      );

  /// "How many pcs in 1 box?"
  Widget _conversionField(List<Unit> units) => QtyField(
        controller: _conversion,
        // The "= 1,500 gm" under the stock boxes follows the rate.
        onChanged: (_) => setState(() {}),
        label: context.l10n.conversionQuestion(
          units.where((u) => u.id == _unitId).firstOrNull?.shortName ?? context.l10n.unit,
          units.where((u) => u.id == _secondaryUnitId).firstOrNull?.shortName ?? '',
        ),
      );

  Widget _buildForm(BuildContext context) {
    final store = ref.watch(storeProvider);
    final settings = store?.itemSettings ?? const ItemSettings();
    final showCost = ref.watch(showCostProvider);
    // Modules the shop has on (More features); an item that already uses one
    // keeps showing it.
    final variants = store?.isOn('variants') ?? true;
    final secondUnit = (store?.isOn('dualUnit') ?? true) || _wantsSecondUnit || _secondaryUnitId != null;
    final onlineStore = store?.isOn('onlineStore') ?? true;
    final catalog = ref.watch(catalogProvider);
    final isProduct = _type == 'product';
    // Stock is counted in the smallest unit, so the quantities below follow
    // the secondary unit once there is a conversion (see Item.stockUnit).
    final stockUnitId = _secondaryUnitId ?? _unitId;
    final stockUnit = catalog.units.where((u) => u.id == stockUnitId).firstOrNull?.shortName;
    final primaryUnit = catalog.units.where((u) => u.id == _unitId).firstOrNull?.shortName;
    // With two units the boxes can be typed in either; this is the one now.
    final canSwitchUnit = _rate != null && primaryUnit != null && stockUnit != null;
    final typedUnit = canSwitchUnit && _typingPrimary ? primaryUnit : stockUnit;
    // "= 1,500 gm" under a box typed in the primary unit: what gets saved.
    String? counted(TextEditingController box) {
      if (!canSwitchUnit || !_typingPrimary || (parseQuantity(box.text) ?? 0) == 0) return null;
      return '= ${formatQuantity(_counted(box))} $stockUnit';
    }

    if (_loading) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    final l10n = context.l10n;
    // Which unit the prices are for, said in every price box.
    final perUnit = _pricesForPrimary ? primaryUnit : stockUnit;
    String? otherPrice(TextEditingController box) => _otherPrice(box, primaryUnit, stockUnit);
    final openingCounted = counted(_opening);

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? l10n.editItem : (isProduct ? l10n.newProduct : l10n.newService))),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
          children: [
            // First, because a service asks for so much less.
            if (!_isEdit) ...[
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'product', label: Text(l10n.product)),
                  ButtonSegment(value: 'service', label: Text(l10n.service)),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: Insets.md),
            ],
            AppTextField(
              controller: _name,
              label: l10n.name,
              hint: isProduct ? null : l10n.serviceNameHint,
              isRequired: true,
              autofocus: !_isEdit,
              errorText: _fieldErrors['name'],
              textCapitalization: TextCapitalization.words,
              validator: (v) => requiredText(v, l10n.itemNameRequired),
              // Say the name instead of typing it (hidden when voice is off).
              suffix: VoiceSearchButton(onText: (text) => appendSpoken(_name, text)),
            ),
            if (!isProduct) ..._serviceFields(settings) else ...[
              // A medicine's generic name and shelf (plan step 5, ঠ৩, ঠ৪).
              if ((ref.watch(storeProvider)?.isOn('generic') ?? false) || (ref.watch(storeProvider)?.isOn('shelf') ?? false)) ...[
                const SizedBox(height: Insets.md),
                Row(children: [
                  if (ref.watch(storeProvider)?.isOn('generic') ?? false) Expanded(flex: 2, child: AppTextField(controller: _generic, label: l10n.genericName)),
                  if ((ref.watch(storeProvider)?.isOn('generic') ?? false) && (ref.watch(storeProvider)?.isOn('shelf') ?? false)) const SizedBox(width: Insets.sm),
                  if (ref.watch(storeProvider)?.isOn('shelf') ?? false) Expanded(child: AppTextField(controller: _shelf, label: l10n.shelf)),
                ]),
              ],
              const SizedBox(height: Insets.md),
              // One child of the list: the switch comes and goes while the
              // conversion below is typed, and must not move the field it is
              // typed in (the keyboard would jump to another).
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                MoneyField(
                  controller: _sale,
                  label: l10n.salePrice,
                  isRequired: true,
                  perUnit: perUnit,
                  helperText: otherPrice(_sale),
                  onChanged: canSwitchUnit ? (_) => setState(() {}) : null,
                  validator: (v) => requiredText(v),
                ),
                // For this price and the ones under More details.
                if (canSwitchUnit) ...[
                  const SizedBox(height: Insets.sm),
                  Row(children: [
                    Expanded(child: Text(l10n.priceFor, style: context.text.bodyMedium?.copyWith(color: context.palette.muted))),
                    StockUnitSwitch(primaryUnit: primaryUnit, secondaryUnit: stockUnit, primarySelected: _priceInPrimary, onChanged: _switchPriceUnit),
                  ]),
                ],
              ]),
              // A new product's opening stock and its unit; serials and
              // variants count stock themselves, under More details.
              if (!_isEdit && isProduct && _stockManagement && !_serialTracking && !_variants.on) ...[
                const SizedBox(height: Insets.md),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    flex: 3,
                    child: QtyField(controller: _opening, label: l10n.openingStock, suffixText: typedUnit, helperText: openingCounted, onChanged: (_) => setState(() {})),
                  ),
                  const SizedBox(width: Insets.sm),
                  Expanded(
                    flex: 2,
                    child: AppDropdownField<String?>(
                      label: l10n.unitField,
                      value: catalog.units.any((u) => u.id == _unitId) ? _unitId : null,
                      items: [
                        DropdownMenuItem<String?>(value: null, child: Text(l10n.none)),
                        for (final u in catalog.units) DropdownMenuItem<String?>(value: u.id, child: Text(u.shortName)),
                      ],
                      onChanged: (v) => setState(() => _unitId = v),
                    ),
                  ),
                ]),
                if (_wantsSecondUnit || _secondaryUnitId != null) ...[
                  const SizedBox(height: Insets.md),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(child: _secondUnitField(catalog.units)),
                    const SizedBox(width: Insets.sm),
                    Expanded(
                      child: _secondaryUnitId != null
                          ? _conversionField(catalog.units)
                          : _unitId == null
                              ? Text(l10n.pickUnitFirst, style: context.text.bodySmall)
                              : const SizedBox.shrink(),
                    ),
                  ]),
                ] else
                  _secondUnitButton(),
              ],
              const SizedBox(height: Insets.lg),
              _MoreToggle(open: _showMore, onTap: () => setState(() => _showMore = !_showMore)),
              if (_showMore) ...[
              const SizedBox(height: Insets.lg),
              PhotoPickerField(urls: _images, purpose: 'items', onChanged: (v) => setState(() => _images = v)),
              const SizedBox(height: Insets.lg),
              Focus(
                onFocusChange: (focused) {
                  if (!focused) _checkCode();
                },
                child: AppTextField(
                  controller: _code,
                  label: l10n.itemCodeBarcode,
                  textCapitalization: TextCapitalization.none,
                  errorText: _codeError,
                  suffix: IconButton(
                    tooltip: l10n.scanBarcode,
                    icon: const Icon(AppIcons.scan),
                    onPressed: () async {
                      final code = await scanOnce(context, title: l10n.scanBarcode);
                      if (code != null) {
                        _code.text = code;
                        await _checkCode();
                      }
                    },
                  ),
                ),
              ),
              SectionLabel(l10n.pricing, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
              if (showCost) MoneyField(controller: _purchase, label: l10n.purchasePrice, perUnit: perUnit, helperText: otherPrice(_purchase), onChanged: (_) => setState(() {})),
              if (settings.mrpPrice) ...[
                const SizedBox(height: Insets.md),
                MoneyField(controller: _mrp, label: l10n.mrp, perUnit: perUnit, helperText: otherPrice(_mrp), onChanged: (_) => setState(() {})),
              ],
              if (settings.wholesalePrice) ...[
                const SizedBox(height: Insets.md),
                Row(children: [
                  Expanded(
                    child: MoneyField(controller: _wholesale, label: l10n.wholesalePrice, perUnit: perUnit, helperText: otherPrice(_wholesale), onChanged: (_) => setState(() {})),
                  ),
                  const SizedBox(width: Insets.sm),
                  Expanded(child: QtyField(controller: _minWholesale, label: l10n.minQty)),
                ]),
              ],
              if (settings.taxRate) ...[const SizedBox(height: Insets.md), IntField(controller: _tax, label: l10n.taxRate, suffixText: '%')],
              SectionLabel(l10n.units, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: AppDropdownField<String?>(
                    label: l10n.unitField,
                    value: catalog.units.any((u) => u.id == _unitId) ? _unitId : null,
                    items: [
                      DropdownMenuItem<String?>(value: null, child: Text(l10n.none)),
                      for (final u in catalog.units) DropdownMenuItem<String?>(value: u.id, child: Text('${u.fullName} (${u.shortName})')),
                    ],
                    onChanged: (v) => setState(() => _unitId = v),
                  ),
                ),
                // A second unit where the shop counts in two (More features),
                // the item already has one, or it was asked for.
                if (secondUnit) ...[
                  const SizedBox(width: Insets.sm),
                  Expanded(child: _secondUnitField(catalog.units)),
                ],
              ]),
              if (!secondUnit) _secondUnitButton(),
              if (_secondaryUnitId != null) ...[
                const SizedBox(height: Insets.md),
                _conversionField(catalog.units),
              ],
              TextButton.icon(onPressed: () => context.push('/units'), icon: const Icon(AppIcons.add), label: Text(l10n.manageUnits)),
              if (settings.category)
                CategoryPickerField(
                  selected: _categoryIds,
                  onChanged: (ids) => setState(() {
                    _categoryIds
                      ..clear()
                      ..addAll(ids);
                  }),
                ),
              if (isProduct) ...[
                SectionLabel(l10n.stock, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
                Card(
                  child: Column(children: [
                    SwitchListTile(
                      title: Text(l10n.trackStock),
                      value: _stockManagement,
                      onChanged: (v) => setState(() => _stockManagement = v),
                    ),
                    if (settings.serialNoTracking)
                      SwitchListTile(
                        title: Text(l10n.trackSerialNumbers),
                        subtitle: Text(l10n.trackSerialHelp),
                        value: _serialTracking,
                        onChanged: (v) => setState(() => _serialTracking = v),
                      ),
                    // Sold on installments too (NEXT_TASKS ১৮).
                    if (ref.watch(storeProvider)?.isOn('emi') ?? false)
                      SwitchListTile(
                        title: Text(l10n.itemEmiAllowed),
                        subtitle: Text(l10n.itemEmiAllowedHelp),
                        value: _emiAllowed,
                        onChanged: (v) => setState(() => _emiAllowed = v),
                      ),
                  ]),
                ),
                const SizedBox(height: Insets.md),
                if (_stockManagement && canSwitchUnit) ...[
                  Row(children: [
                    Expanded(child: Text(l10n.enterStockIn, style: context.text.bodyMedium?.copyWith(color: context.palette.muted))),
                    StockUnitSwitch(primaryUnit: primaryUnit, secondaryUnit: stockUnit, primarySelected: _stockInPrimary, onChanged: _switchStockUnit),
                  ]),
                  const SizedBox(height: Insets.sm),
                ],
                // A new item's opening stock is typed above, beside its name
                // and price.
                if (_stockManagement && !_serialTracking && !_variants.on && _isEdit) ...[
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: QtyField(
                        controller: _opening,
                        label: l10n.openingStock,
                        suffixText: typedUnit,
                        helperText: openingCounted ?? (_isEdit ? l10n.openingStockHelp : null),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: Insets.sm),
                    Expanded(
                      child: QtyField(controller: _minAlert, label: l10n.lowStockAlertAt, suffixText: typedUnit, helperText: counted(_minAlert), onChanged: (_) => setState(() {})),
                    ),
                  ]),
                  // The "= 1,500 gm" took the help's place under the box.
                  if (_isEdit && openingCounted != null)
                    Padding(
                      padding: const EdgeInsets.only(top: Insets.xs),
                      child: Text(l10n.openingStockHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                    ),
                ] else if (_stockManagement)
                  QtyField(controller: _minAlert, label: l10n.lowStockAlertAt, suffixText: typedUnit, helperText: counted(_minAlert), onChanged: (_) => setState(() {})),
                if (_stockManagement && (variants || _variants.on)) ...[
                  const SizedBox(height: Insets.md),
                  VariantStockEditor(
                    draft: _variants,
                    optionFields: settings.customFields.where((f) => f.isOption).toList(),
                    serialTracking: _serialTracking,
                    serials: _serials,
                    stockOnHand: _isEdit ? _stockOnHand : _counted(_opening),
                    stockUnit: stockUnit,
                    onChanged: () => setState(() {}),
                    locked: !(ref.watch(storeProvider)?.has(PlanFeature.variants) ?? true),
                  ),
                ],
                if (_serialTracking) ...[
                  const SizedBox(height: Insets.md),
                  SectionCard(
                    title: l10n.serialsInStockCount(_serials.length),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(tooltip: l10n.typeIn, onPressed: _addSerialManually, icon: const Icon(AppIcons.keyboard)),
                      IconButton.filledTonal(tooltip: l10n.scan, onPressed: _scanSerials, icon: const Icon(AppIcons.scan)),
                    ]),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (_serials.isEmpty)
                        Text(l10n.scanOrTypeSerials)
                      else
                        // A chip each pushed the form apart once a batch ran to
                        // dozens; the list opens where it has room to be read.
                        SerialSummaryRow(count: _serials.length, onTap: _manageSerials),
                      if (_soldSerials.isNotEmpty) ...[
                        const SizedBox(height: Insets.sm),
                        Text(l10n.soldSerialsKept(_soldSerials.length), style: context.text.bodySmall),
                      ],
                    ]),
                  ),
                ],
              ],
              if (settings.warrantyEnabled && isProduct) ...[
                SectionLabel(l10n.warranty, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
                AppDropdownField<String?>(
                  label: l10n.defaultWarranty,
                  value: _warranty?.label,
                  items: [
                    DropdownMenuItem<String?>(value: null, child: Text(l10n.none)),
                    for (final w in {...settings.warrantyOptions.map((w) => w.label), if (_warranty != null) _warranty!.label})
                      DropdownMenuItem<String?>(value: w, child: Text(w)),
                  ],
                  onChanged: (v) => setState(() {
                    _warranty = v == null
                        ? null
                        : settings.warrantyOptions.where((w) => w.label == v).firstOrNull ?? _warranty;
                  }),
                ),
              ],
              if (settings.customFields.isNotEmpty) ...[
                SectionLabel(l10n.customFields, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
                for (final field in settings.customFields) ...[
                  CustomFieldInput(field: field, controller: _customController(field.name)),
                  const SizedBox(height: Insets.md),
                ],
              ],
              if (settings.description) ...[
                SectionLabel(l10n.description, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
                AppTextField(controller: _description, label: l10n.description, maxLines: 4),
              ],
              SectionLabel(l10n.visibility, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
              ChoiceChips<String>(options: const ['active', 'draft', 'inactive'], selected: _status, label: statusLabel, onSelected: (v) => setState(() => _status = v)),
              if (onlineStore || _publishOnline) ...[
              const SizedBox(height: Insets.sm),
              Card(
                child: SwitchListTile(
                  title: Text(l10n.showInOnlineStore),
                  value: _publishOnline,
                  onChanged: (v) => setState(() => _publishOnline = v),
                ),
              ),
              ],
              if (mayPushToBranches(ref.watch(storeProvider))) ...[
                const SizedBox(height: Insets.sm),
                BranchPushTick(value: _toBranches, isEdit: _isEdit, onChanged: (v) => setState(() => _toBranches = v)),
              ],
              ],
            ],
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(onPressed: _save, child: Text(_isEdit ? l10n.saveChanges : isProduct ? l10n.createItem : l10n.save)),
      ),
    );
  }
}

/// The "আরও তথ্য" row: opens the rest of the form under it.
class _MoreToggle extends StatelessWidget {
  const _MoreToggle({required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
      child: Row(children: [
        Icon(AppIcons.moreHoriz, color: context.colors.primary),
        const SizedBox(width: Insets.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.itemMoreInfo, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(l10n.itemMoreInfoHint, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
          ]),
        ),
        Icon(open ? AppIcons.expandLess : AppIcons.expandMore),
      ]),
    );
  }
}
