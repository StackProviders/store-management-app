// A party's details and papers (plan step 2, API_CONTRACT 3.4): the store's
// field lists, what the form sends, the same-NID warning, and what the
// party page shows the owner and staff.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/parties/party_directory.dart';
import 'package:store_management_app/features/parties/party_extra_form.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// [demoStore] with the party field lists a server of step 2 sends.
StoreContext _store({bool owner = true, String? role, PartySettings? settings}) {
  final base = demoStore(owner: owner, role: role);
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: base.itemSettings,
    billing: base.billing,
    partySettings: settings ?? PartySettings.defaults,
  );
}

Map<String, Object?> _party({Map<String, Object?>? extra}) => {
      'id': 'p3',
      'name': 'Dhaka Gadget House',
      'type': 'customer',
      'contactInfo': {'phone': '01911-889900'},
      'balance': 32000,
      'extra': ?extra,
    };

const _savedExtra = {
  'fatherName': 'Abdul Hamid',
  'nidLast4': '7890',
  'guarantor': {'name': 'Rahim', 'phone': '01711111111', 'relation': 'Brother'},
  'documents': [
    {'id': 'd1', 'field': 'nidPhoto', 'slot': 'front', 'name': 'NID Front', 'kind': 'image', 'size': 120000},
    {'id': 'd2', 'field': 'otherPapers', 'name': 'Trade licence', 'kind': 'pdf', 'size': 300000},
  ],
};

Finder _field(String label) => find.descendant(of: find.widgetWithText(LabeledField, label), matching: find.byType(TextFormField)).first;

void main() {
  group('settings', () {
    test('reads both lists; built-ins have no name, and the NID never prints', () {
      final settings = PartySettings.fromJson({
        'customer': [
          {'key': 'nidNumber', 'on': true, 'neededForCredit': true, 'printOnMemo': true},
          {'key': 'f_area', 'name': 'Area', 'type': 'option', 'options': ['Mirpur', 'Uttara'], 'on': true, 'printOnMemo': true},
        ],
        'supplier': [
          {'key': 'otherPapers', 'on': true},
        ],
      });
      final nid = settings.customer.first;
      expect(nid.isBuiltIn, isTrue);
      expect(nid.name, isNull);
      expect(nid.toJson()['printOnMemo'], isFalse);
      final area = settings.customer.last;
      expect(area.type, PartyFieldType.option);
      expect(area.optionFor('mirpur'), 'Mirpur');
      expect(area.toJson(), containsPair('options', ['Mirpur', 'Uttara']));
      expect(settings.forType('supplier').single.key, 'otherPapers');
    });

    test('a new store: customers have every built-in on, suppliers their papers only', () {
      expect(PartySettings.defaults.customer.every((f) => f.on), isTrue);
      expect([for (final f in PartySettings.defaults.supplier) if (f.on) f.key], ['otherPapers']);
    });
  });

  group('a party', () {
    final fields = [
      for (final key in PartyField.builtIn) PartyFieldSetting(key: key, neededForCredit: key != PartyField.otherPapers, printOnMemo: true),
    ];

    test('the NID arrives as its last four digits; credit waits for both NID sides and a guarantor with a phone', () {
      final extra = PartyExtra.fromJson({
        'nidLast4': '7890',
        'guarantor': {'name': 'Rahim'},
        'documents': [
          {'id': 'd1', 'field': 'nidPhoto', 'slot': 'front', 'name': 'NID Front', 'kind': 'image'},
        ],
      });
      expect(extra.maskedNid, '•••• 7890');
      expect([for (final f in extra.missingForCredit(fields)) f.key], ['fatherName', 'nidPhoto', 'guarantor']);
    });

    test('prints the guarantor as one line and never the NID', () {
      final extra = PartyExtra.fromJson(_savedExtra);
      expect(extra.printValue(fields[0]), 'Abdul Hamid');
      expect(extra.printValue(fields[1]), isNull);
      expect(extra.printValue(fields[3]), 'Rahim (Brother) 01711111111');
    });

    test('a whole NID typed in the search goes to the server', () {
      expect(nidQuery('১২৩৪ ৫৬৭ ৮৯০'), '1234567890');
      expect(nidQuery('01711111111'), isNull); // a mobile number
      expect(nidQuery('karim'), isNull);
      expect(normalizeNid('1234567890123'), '1234567890123');
      expect(normalizeNid('12345'), isNull);
    });
  });

  group('what the form sends', () {
    final fields = [
      ...PartySettings.defaults.customer,
      const PartyFieldSetting(key: 'f_age', name: 'Age', type: PartyFieldType.number),
    ];

    test('only what changed', () {
      final draft = PartyExtraDraft()..load(PartyExtra.fromJson(_savedExtra));
      expect(draft.body(fields), isNull);
      draft.value('f_age').text = '৪২';
      draft.guarantorRelation.text = 'Cousin';
      expect(draft.body(fields), {
        'guarantor': {'name': 'Rahim', 'phone': '01711111111', 'relation': 'Cousin'},
        'values': {'f_age': '42'},
      });
    });

    test('a saved NID is sent only when the owner replaces or clears it', () {
      final draft = PartyExtraDraft()..load(PartyExtra.fromJson(_savedExtra));
      draft.nid.text = '9999999999';
      expect(draft.body(fields), isNull);
      draft.replacingNid = true;
      expect(draft.body(fields), {'nidNumber': '9999999999'});
      draft
        ..replacingNid = false
        ..clearingNid = true;
      expect(draft.body(fields), {'nidNumber': null});
    });

    test('a field switched off is left alone', () {
      final draft = PartyExtraDraft()..load(PartyExtra.empty);
      draft.fatherName.text = 'Abdul';
      expect(draft.body([const PartyFieldSetting(key: 'fatherName', on: true)]), {'fatherName': 'Abdul'});
      expect(draft.body(const []), isNull);
    });
  });

  group('screens', () {
    testWidgets('the form keeps the details closed, and saves again once a same-NID warning is confirmed', (tester) async {
      final posts = <Map<String, dynamic>>[];
      final router = await pumpRoutedApp(
        tester,
        store: _store(),
        routes: {
          ...routes(),
          '/parties': (o) {
            if (o.method != 'POST') return page(parties());
            posts.add(Map<String, dynamic>.from(o.data as Map));
            if (posts.length == 1) {
              return (409, {
                'error': {'code': 'NID_IN_USE', 'message': 'Selim has this NID number too', 'details': {'partyId': 'p9', 'partyName': 'Selim'}},
              });
            }
            return (201, {'data': _party()});
          },
        },
      );
      unawaited(router.push('/parties/new?type=customer'));
      await settleApp(tester);

      expect(find.text('More details'), findsOneWidget);
      // Closed: the NID field is there (so it validates) but not shown.
      expect(find.text('NID number').hitTestable(), findsNothing);

      await tester.enterText(_field('Name'), 'Karim');
      await tester.tap(find.text('More details'));
      await settleApp(tester);
      await tester.enterText(_field('NID number'), '১২৩৪৫৬৭৮৯০');
      await tester.tap(find.text('Add party'));
      await settleApp(tester);

      expect(find.text('Same NID on another party'), findsOneWidget);
      expect(find.textContaining('Selim'), findsWidgets);
      await tester.tap(find.text('Save anyway'));
      await settleApp(tester);

      expect(posts, hasLength(2));
      expect(posts.first['extra'], {'nidNumber': '১২৩৪৫৬৭৮৯০'});
      expect(posts.first.containsKey('allowSameNid'), isFalse);
      expect(posts.last['allowSameNid'], isTrue);
    });

    testWidgets('the settings page switches a field off for one list and saves both', (tester) async {
      Map<String, dynamic>? saved;
      final router = await pumpRoutedApp(
        tester,
        store: _store(),
        routes: {
          ...routes(),
          '/stores/current/party-settings': (o) {
            saved = Map<String, dynamic>.from(o.data as Map);
            return {'data': saved};
          },
          // The page reloads the store after a save.
          '/stores/current': (_) => {
                'data': {
                  'store': {'id': 's1', 'name': 'Shakib Electronics'},
                  'role': 'owner',
                  'memberId': 'm1',
                  'permissions': ownerPermissions(),
                  'partySettings': saved,
                },
              },
        },
      );
      unawaited(router.push('/party-settings'));
      await settleApp(tester);
      expect(find.text("Father's name"), findsOneWidget);
      await tester.tap(find.descendant(of: find.widgetWithText(ListTile, "Father's name"), matching: find.byType(Switch)));
      await settleApp(tester);
      await tester.tap(find.text('Save settings'));
      await settleApp(tester);

      final customer = (saved!['customer'] as List).cast<Map<String, dynamic>>();
      expect(customer.firstWhere((f) => f['key'] == 'fatherName')['on'], isFalse);
      expect(customer.firstWhere((f) => f['key'] == 'nidNumber')['on'], isTrue);
      expect([for (final f in (saved!['supplier'] as List).cast<Map<String, dynamic>>()) if (f['on'] == true) f['key']], ['otherPapers']);
    });

    Future<void> openParty(WidgetTester tester, {required bool owner}) async {
      final router = await pumpRoutedApp(
        tester,
        store: _store(owner: owner),
        routes: {
          ...routes(),
          '/parties/p3': (_) => {'data': _party(extra: _savedExtra)},
          '/parties/p3/nid': (RequestOptions _) => {
                'data': {'nidNumber': '1234567890'},
              },
        },
      );
      unawaited(router.push('/parties/p3'));
      await settleApp(tester);
      await tester.scrollUntilVisible(find.text('Trade licence'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Papers'), findsOneWidget);
      expect(find.text('Abdul Hamid'), findsOneWidget);
      expect(find.text('•••• 7890'), findsOneWidget);
    }

    testWidgets('the owner sees the whole NID on asking, and who opened what', (tester) async {
      await openParty(tester, owner: true);
      expect(find.text('Who opened them'), findsOneWidget);
      await tester.tap(find.text('Show'));
      await settleApp(tester);
      expect(find.text('1234567890'), findsOneWidget);
      expect(find.text('This look is kept in the log.'), findsOneWidget);
    });

    testWidgets('staff see the last four digits and the papers locked', (tester) async {
      await openParty(tester, owner: false);
      expect(find.text('Who opened them'), findsNothing);
      expect(find.text('Show'), findsNothing);
      await tester.tap(find.text('Trade licence'));
      await settleApp(tester);
      expect(find.text('Only the owner can open papers'), findsOneWidget);
    });
  });
}
