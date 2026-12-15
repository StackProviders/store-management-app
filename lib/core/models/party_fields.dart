import '../utils/json.dart';

// A party's details beyond name and phone, and the papers kept with it
// (../store-management/docs/mobile-api/API_CONTRACT.md §3.4).
//
// The server decides who sees and changes what: a party never carries the
// whole NID number, only its last four digits, and a paper never carries a
// link. These models only let the app lay out the form and the party page.

/// How a field the owner added is typed.
enum PartyFieldType {
  text,
  number,
  date,
  option,
  file;

  static PartyFieldType parse(String value) => values.where((t) => t.name == value).firstOrNull ?? text;
}

/// The built-in fields, in the order a new store lists them.
abstract final class PartyField {
  static const fatherName = 'fatherName';
  static const nidNumber = 'nidNumber';
  static const nidPhoto = 'nidPhoto';
  static const guarantor = 'guarantor';
  static const otherPapers = 'otherPapers';

  static const builtIn = [fatherName, nidNumber, nidPhoto, guarantor, otherPapers];

  /// The most fields the owner may add to one list (the server's limit too).
  static const maxCustom = 10;

  /// The most papers one party may keep.
  static const maxDocuments = 10;
}

/// One field of a list: a built-in ([name] and [type] null) or one the owner added.
class PartyFieldSetting {
  const PartyFieldSetting({
    required this.key,
    this.name,
    this.type,
    this.options = const [],
    this.on = true,
    this.neededForCredit = false,
    this.printOnMemo = false,
  });

  final String key;

  /// The owner's own name for a field they added; null for a built-in.
  final String? name;

  /// Null for a built-in.
  final PartyFieldType? type;
  final List<String> options;
  final bool on;

  /// A sale on credit to this customer waits until the field is filled.
  final bool neededForCredit;

  /// Printed under the party's name on a memo and a statement.
  final bool printOnMemo;

  bool get isBuiltIn => PartyField.builtIn.contains(key);

  /// Papers, not a value typed in.
  bool get holdsFiles => key == PartyField.nidPhoto || key == PartyField.otherPapers || type == PartyFieldType.file;

  /// The NID and papers never print.
  bool get canPrint => key != PartyField.nidNumber && !holdsFiles;

  /// [value] as one of [options], spelled as the setting spells it.
  String? optionFor(String value) {
    final wanted = value.trim().toLowerCase();
    return options.where((o) => o.toLowerCase() == wanted).firstOrNull;
  }

  PartyFieldSetting copyWith({String? name, PartyFieldType? type, List<String>? options, bool? on, bool? neededForCredit, bool? printOnMemo}) =>
      PartyFieldSetting(
        key: key,
        name: name ?? this.name,
        type: type ?? this.type,
        options: options ?? this.options,
        on: on ?? this.on,
        neededForCredit: neededForCredit ?? this.neededForCredit,
        printOnMemo: printOnMemo ?? this.printOnMemo,
      );

  factory PartyFieldSetting.fromJson(Json json) {
    final key = json.str('key');
    final builtIn = PartyField.builtIn.contains(key);
    return PartyFieldSetting(
      key: key,
      name: builtIn ? null : json.str('name'),
      type: builtIn ? null : PartyFieldType.parse(json.str('type')),
      options: builtIn ? const [] : json.strList('options'),
      on: json.boolean('on', true),
      neededForCredit: json.boolean('neededForCredit'),
      printOnMemo: json.boolean('printOnMemo'),
    );
  }

  Json toJson() => {
        'key': key,
        if (!isBuiltIn) ...{
          'name': name ?? '',
          'type': (type ?? PartyFieldType.text).name,
          'options': type == PartyFieldType.option ? options : const <String>[],
        },
        'on': on,
        'neededForCredit': neededForCredit,
        'printOnMemo': canPrint && printOnMemo,
      };
}

/// The store's two lists: one for customers, one for suppliers.
class PartySettings {
  const PartySettings({required this.customer, required this.supplier, this.emailOf = const {}});

  final List<PartyFieldSetting> customer;
  final List<PartyFieldSetting> supplier;

  /// The kinds of party whose form asks for an email address: none, until the
  /// owner switches it on (NEXT_TASKS ৩৩). Null from a server without the
  /// switch, where every form asks as it did.
  final Set<String>? emailOf;

  bool asksEmail(String type) => emailOf?.contains(type) ?? true;

  PartySettings withEmail(String type, bool on) =>
      PartySettings(customer: customer, supplier: supplier, emailOf: {...?emailOf?.where((t) => t != type), if (on) type});

  List<PartyFieldSetting> forType(String type) => type == 'supplier' ? supplier : customer;

  PartySettings withType(String type, List<PartyFieldSetting> fields) =>
      PartySettings(customer: type == 'supplier' ? customer : fields, supplier: type == 'supplier' ? fields : supplier, emailOf: emailOf);

  /// What a new store starts with, the server's default too.
  static final defaults = PartySettings(
    customer: [for (final key in PartyField.builtIn) PartyFieldSetting(key: key)],
    supplier: [for (final key in PartyField.builtIn) PartyFieldSetting(key: key, on: key == PartyField.otherPapers)],
  );

  factory PartySettings.fromJson(Json json) => PartySettings(
        customer: json.objList('customer').map(PartyFieldSetting.fromJson).toList(),
        supplier: json.objList('supplier').map(PartyFieldSetting.fromJson).toList(),
        emailOf: switch (json.objOrNull('email')) {
          final email? => {for (final type in const ['customer', 'supplier']) if (email.boolean(type)) type},
          null => null,
        },
      );

  Json toJson() => {
        'customer': [for (final f in customer) f.toJson()],
        'supplier': [for (final f in supplier) f.toJson()],
        if (emailOf case final types?) 'email': {for (final type in const ['customer', 'supplier']) type: types.contains(type)},
      };
}

class Guarantor {
  const Guarantor({this.name, this.phone, this.relation});
  final String? name;
  final String? phone;
  final String? relation;

  bool get isEmpty => (name ?? '').isEmpty && (phone ?? '').isEmpty && (relation ?? '').isEmpty;

  /// What the server counts as filled: a name and a phone.
  bool get isFilled => (name ?? '').isNotEmpty && (phone ?? '').isNotEmpty;

  /// "Rahim (Brother) 017…", as a memo prints it.
  String get line => [
        if ((name ?? '').isNotEmpty) (relation ?? '').isNotEmpty ? '$name ($relation)' : name!,
        if ((phone ?? '').isNotEmpty) phone!,
      ].join(' ');

  static Guarantor? fromJson(Json? json) {
    if (json == null) return null;
    final g = Guarantor(name: json.strOrNull('name'), phone: json.strOrNull('phone'), relation: json.strOrNull('relation'));
    return g.isEmpty ? null : g;
  }
}

/// One paper kept with a party. Opened only by the owner, through a link
/// asked for each time ([PartyExtra]).
class PartyDocument {
  const PartyDocument({
    required this.id,
    required this.field,
    this.slot,
    required this.name,
    required this.kind,
    this.size = 0,
    this.addedAt,
  });

  final String id;
  final String field;

  /// `front` or `back`, for an NID photo.
  final String? slot;
  final String name;

  /// `image` or `pdf`.
  final String kind;
  final int size;
  final DateTime? addedAt;

  bool get isPdf => kind == 'pdf';

  factory PartyDocument.fromJson(Json json) => PartyDocument(
        id: json.str('id'),
        field: json.str('field'),
        slot: json.strOrNull('slot'),
        name: json.str('name'),
        kind: json.str('kind', 'image'),
        size: json.integer('size'),
        addedAt: json.date('addedAt'),
      );
}

/// `Party.extra`: father's name, the NID's last four digits, guarantor, the
/// owner's own fields and the papers.
class PartyExtra {
  const PartyExtra({this.fatherName, this.nidLast4, this.guarantor, this.values = const {}, this.documents = const []});

  final String? fatherName;

  /// Only these four digits ever reach the app; the owner asks for the rest.
  final String? nidLast4;
  final Guarantor? guarantor;

  /// Values of the owner's own fields, by key.
  final Map<String, String> values;
  final List<PartyDocument> documents;

  static const empty = PartyExtra();

  bool get hasNid => nidLast4 != null;

  /// "•••• 7890".
  String? get maskedNid => nidLast4 == null ? null : '•••• $nidLast4';

  PartyDocument? nidSide(String slot) => documents.where((d) => d.field == PartyField.nidPhoto && d.slot == slot).firstOrNull;

  List<PartyDocument> papersOf(String field) => [for (final d in documents) if (d.field == field) d];

  /// The field holds what the server asks for before a sale on credit.
  bool isFilled(PartyFieldSetting field) => switch (field.key) {
        PartyField.fatherName => (fatherName ?? '').isNotEmpty,
        PartyField.nidNumber => hasNid,
        PartyField.guarantor => guarantor?.isFilled ?? false,
        PartyField.nidPhoto => nidSide('front') != null && nidSide('back') != null,
        PartyField.otherPapers => papersOf(field.key).isNotEmpty,
        _ => field.holdsFiles ? papersOf(field.key).isNotEmpty : (values[field.key] ?? '').isNotEmpty,
      };

  /// The fields on in [fields], marked needed before credit and still empty.
  List<PartyFieldSetting> missingForCredit(List<PartyFieldSetting> fields) =>
      [for (final f in fields) if (f.on && f.neededForCredit && !isFilled(f)) f];

  /// The text a field prints as, or null when it is empty or never prints.
  String? printValue(PartyFieldSetting field) {
    if (!field.canPrint) return null;
    final value = switch (field.key) {
      PartyField.fatherName => fatherName,
      PartyField.guarantor => guarantor?.line,
      _ => values[field.key],
    };
    return (value ?? '').isEmpty ? null : value;
  }

  factory PartyExtra.fromJson(Json json) => PartyExtra(
        fatherName: json.strOrNull('fatherName'),
        nidLast4: json.strOrNull('nidLast4'),
        guarantor: Guarantor.fromJson(json.objOrNull('guarantor')),
        values: {
          for (final entry in json.obj('values').entries)
            if (entry.value != null && entry.value.toString().isNotEmpty) entry.key: entry.value.toString(),
        },
        documents: json.objList('documents').map(PartyDocument.fromJson).toList(),
      );
}

/// One line a memo prints under the party's name (`partyPrintFields`).
class PartyPrintField {
  const PartyPrintField({required this.key, this.name, required this.value});
  final String key;

  /// Null for a built-in field; the app names it.
  final String? name;
  final String value;

  factory PartyPrintField.fromJson(Json json) =>
      PartyPrintField(key: json.str('key'), name: json.strOrNull('name'), value: json.str('value'));
}
