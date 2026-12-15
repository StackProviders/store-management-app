import '../l10n/l10n.dart';
import 'models/models.dart';
import 'utils/money.dart';

// Names for a party's fields (API_CONTRACT 3.4), shared by the party screens
// and the PDFs.

/// What this kind of shop calls the people it sells to and buys from
/// (docs/SHOP_TYPES.md). Every shop says customer and supplier; a paddy shop
/// sells to mills and buys from farmers. Only the words change: a farmer is
/// a supplier and a mill is a customer everywhere else.
class PartyWords {
  const PartyWords(this._l10n, {required this.paddy});

  final AppLocalizations _l10n;

  /// A paddy shop's words; every other shop's are the app's own.
  final bool paddy;

  String get customer => paddy ? _l10n.paddyMill : _l10n.customer;
  String get customers => paddy ? _l10n.paddyMills : _l10n.customers;
  String get supplier => paddy ? _l10n.paddyFarmer : _l10n.supplier;
  String get suppliers => paddy ? _l10n.paddyFarmers : _l10n.suppliers;
  String get addCustomer => paddy ? _l10n.paddyAddMill : _l10n.addCustomer;
  String get addSupplier => paddy ? _l10n.paddyAddFarmer : _l10n.addSupplier;
  String get chooseCustomer => paddy ? _l10n.paddyChooseMill : _l10n.chooseCustomer;
  String get chooseSupplier => paddy ? _l10n.paddyChooseFarmer : _l10n.chooseSupplier;
  String get noCustomersYet => paddy ? _l10n.paddyNoMillsYet : _l10n.noCustomersYet;
  String get noSuppliersYet => paddy ? _l10n.paddyNoFarmersYet : _l10n.noSuppliersYet;
  String customersCount(int count) => paddy ? _l10n.paddyMillsCount(formatNumber(count)) : _l10n.partyCustomersCount(count);
  String suppliersCount(int count) => paddy ? _l10n.paddyFarmersCount(formatNumber(count)) : _l10n.partySuppliersCount(count);
}

PartyWords partyWords(AppLocalizations l10n, StoreContext? store) => PartyWords(l10n, paddy: store?.isPaddy ?? false);

/// What a field is called: the owner's name for their own, ours for a built-in.
String partyFieldLabel(AppLocalizations l10n, PartyFieldSetting field) => switch (field.key) {
      PartyField.fatherName => l10n.partyFieldFatherName,
      PartyField.nidNumber => l10n.partyFieldNid,
      PartyField.nidPhoto => l10n.partyFieldNidPhoto,
      PartyField.guarantor => l10n.partyFieldGuarantor,
      PartyField.otherPapers => l10n.partyFieldOtherPapers,
      _ => field.name ?? field.key,
    };

/// How a field's type reads in a list.
String partyFieldTypeLabel(AppLocalizations l10n, PartyFieldType type) => switch (type) {
      PartyFieldType.text => l10n.fieldTypeText,
      PartyFieldType.number => l10n.fieldTypeNumber,
      PartyFieldType.date => l10n.fieldTypeDate,
      PartyFieldType.option => l10n.fieldTypeOption,
      PartyFieldType.file => l10n.fieldTypeFile,
    };
