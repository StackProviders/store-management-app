import '../l10n/l10n.dart';
import 'models/models.dart';

// Names for a party's fields (API_CONTRACT 3.4), shared by the party screens
// and the PDFs.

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
