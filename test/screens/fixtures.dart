import 'dart:convert';

// Demo data shaped like /api/mobile/v1 responses (docs/mobile-api/API_CONTRACT.md).
import 'package:dio/dio.dart';

DateTime _ago({int days = 0, int hours = 0, int minutes = 0}) => DateTime.now().subtract(Duration(days: days, hours: hours, minutes: minutes));

Map<String, Object> dashboard() {
  final now = DateTime.now();
  return {
    'data': {
      'metrics': {
        'todayRevenue': 48500,
        'todayProfit': 6200,
        'handCash': 32000,
        'totalDue': 145000,
        'inventoryValue': 2140000,
        'revenue': {'current': 984000, 'growth': 12.4, 'profit': 112300},
        'expenses': {'current': 38400},
        'purchases': {'current': 612000},
      },
      'charts': {
        'bar': [
          for (var i = 29; i >= 0; i--)
            {
              'date': now.subtract(Duration(days: i)).toIso8601String().substring(0, 10),
              'sales': 18000 + ((i * 7919) % 31000) + (i % 6 == 0 ? 22000 : 0),
              'profit': 2400 + (i * 331) % 4000,
            },
        ],
        'area': [
          for (final (m, s, p, e) in [('May', 720000, 510000, 31000), ('Jun', 810000, 560000, 29500), ('Jul', 760000, 590000, 34000), ('Aug', 905000, 600000, 36500), ('Sep', 876000, 580000, 35200), ('Oct', 984000, 612000, 38400)])
            {'month': m, 'desktop': s, 'mobile': p, 'other': e},
        ],
        'pie': [
          {'status': 'paid', 'revenue': 712000},
          {'status': 'partial', 'revenue': 168000},
          {'status': 'unpaid', 'revenue': 104000},
        ],
      },
      'lowStock': [
        {'id': 'i1', 'name': 'Redmi Note 13 (8/256)', 'itemCode': 'RN13-8256', 'currentStock': 2},
        {'id': 'i2', 'name': 'Anker 33W Charger', 'itemCode': 'ANK-33W', 'currentStock': 0},
        {'id': 'i3', 'name': 'Samsung 25W Type-C', 'itemCode': 'SM-25W', 'currentStock': 3},
        {'id': 'i4', 'name': 'Tempered glass 6.7"', 'currentStock': 5},
      ],
      'recentSales': [
        {'id': 'sa1', 'name': 'Karim Traders', 'date': _ago(minutes: 12).toIso8601String(), 'amount': 24500, 'dueAmount': 0},
        {'id': 'sa2', 'name': 'Walk-in customer', 'date': _ago(minutes: 48).toIso8601String(), 'amount': 1300, 'dueAmount': 0},
        {'id': 'sa3', 'name': 'Nusrat Jahan', 'date': _ago(hours: 2).toIso8601String(), 'amount': 15800, 'dueAmount': 5800},
        {'id': 'sa4', 'name': 'Rahman Mobile Center', 'date': _ago(hours: 5).toIso8601String(), 'amount': 62000, 'dueAmount': 0},
      ],
      'criteria': {'viewPurchasePrice': true},
    },
  };
}

List<Map<String, Object?>> sales() => [
      for (final (i, name, total, paid, status, items) in [
        (1, 'Karim Traders', 24500, 24500, 'paid', 3),
        (2, 'Walk-in customer', 1300, 1300, 'paid', 2),
        (3, 'Nusrat Jahan', 15800, 10000, 'partial', 1),
        (4, 'Rahman Mobile Center', 62000, 62000, 'paid', 6),
        (5, 'Sumon Ahmed', 8900, 0, 'unpaid', 2),
        (6, 'Walk-in customer', 650, 650, 'paid', 1),
        (7, 'Dhaka Gadget House', 112000, 80000, 'partial', 9),
        (8, 'Farhana Akter', 3200, 3200, 'paid', 1),
      ])
        {
          'id': 'sa$i',
          'invoiceNumber': 'INV-${1040 + i}',
          'invoiceDate': _ago(hours: i * 3).toIso8601String(),
          'partyName': name,
          'partyId': name == 'Walk-in customer' ? null : 'p$i',
          'total': total,
          'receivedAmount': paid,
          'dueAmount': total - paid,
          'paymentStatus': status,
          'status': 'completed',
          'itemCount': items,
          'paymentMethod': i.isEven ? 'bkash' : 'cash',
        },
    ];

Map<String, Object> saleDetail() => {
      'data': {
        'id': 'sa3',
        'invoiceNumber': 'INV-1043',
        'invoiceDate': _ago(hours: 2).toIso8601String(),
        'partyId': 'p2',
        'partyName': 'Nusrat Jahan',
        'customerPhone': '01819-556677',
        'subtotal': 16300,
        'discount': 500,
        'total': 15800,
        'receivedAmount': 10000,
        'due': 5800,
        // A bill left part-paid with a promise taken at the counter.
        'dueDate': '2026-11-12T06:00:00.000Z',
        'status': 'completed',
        'paymentStatus': 'partial',
        'paymentMethod': 'bkash',
        'notes': 'Deliver the charger tomorrow.',
        'items': [
          {'id': 'l1', 'itemId': 'i1', 'itemName': 'Redmi Note 13 (8/256)', 'quantity': 1, 'price': 13650, 'total': 13650, 'serialNo': '864213057712349', 'warrantyLabel': '1 year', 'unit': 'pcs'},
          {'id': 'l2', 'itemId': 'i2', 'itemName': 'Anker 33W Charger', 'quantity': 1, 'price': 1650, 'total': 1650, 'unit': 'pcs'},
          {'id': 'l3', 'itemId': 'i4', 'itemName': 'Tempered glass 6.7"', 'quantity': 2, 'price': 500, 'total': 1000, 'unit': 'pcs'},
        ],
      },
    };

/// An autosaved POS cart (`draft.pos.s1`), restored when the POS opens.
Map<String, Object> posDraftPrefs() {
  final all = items();
  Map<String, Object?> line(int index, int qty, {String? warranty}) => {
        'item': all[index],
        'quantity': qty,
        'unitPrice': all[index]['salePrice'],
        'useSecondaryUnit': false,
        'serials': <String>[],
        'warrantyLabel': warranty,
        'warrantyDays': warranty == null ? null : 365,
      };
  return {
    'draft.pos.s1': jsonEncode({
      'v': 1,
      'party': null,
      'walkIn': {'name': '', 'phone': '', 'address': ''},
      'discount': 300,
      'lines': [line(2, 1, warranty: '1 year'), line(3, 2), line(5, 3)],
    }),
  };
}

Map<String, Object> partyDetail() => {
      'data': {'id': 'p3', 'name': 'Dhaka Gadget House', 'type': 'customer', 'contactInfo': {'phone': '01911-889900', 'address': 'Elephant Road, Dhaka'}, 'balance': 32000},
    };

Map<String, Object> partyActivity() => {
      'data': [
        {'id': 'sa7', 'type': 'sale', 'reference': 'INV-1047', 'date': _ago(hours: 21).toIso8601String(), 'amount': 112000, 'status': 'partial'},
        {'id': 'pay1', 'type': 'payment', 'reference': 'PAY-311', 'date': _ago(days: 1).toIso8601String(), 'amount': 80000},
        {'id': 'sa9', 'type': 'sale', 'reference': 'INV-1012', 'date': _ago(days: 6).toIso8601String(), 'amount': 45500, 'status': 'paid'},
      ],
    };

Map<String, Object> itemDetail() => {
      'data': {
        ...items()[2],
        'mrp': 40500,
        'wholesalePrice': 37800,
        'minWholesaleQty': 5,
        'categories': [{'id': 'c1', 'name': 'Smartphones'}],
        'publishOnline': true,
      },
    };

List<Map<String, Object?>> purchases() => [
      for (final (i, name, total, paid, status) in [
        (1, 'Smart Tech Distribution', 186000, 100000, 'partial'),
        (2, 'Global Accessories Ltd', 42500, 42500, 'paid'),
        (3, 'Smart Tech Distribution', 98000, 0, 'unpaid'),
        (4, 'Dhaka Mobile Wholesale', 64200, 64200, 'paid'),
      ])
        {
          'id': 'pu$i',
          'referenceNumber': 'PUR-${220 + i}',
          'invoiceDate': _ago(days: i).toIso8601String(),
          'partyName': name,
          'total': total,
          'paidAmount': paid,
          'due': total - paid,
          'paymentStatus': status,
          'status': 'received',
          'itemCount': i + 2,
        },
    ];

List<Map<String, Object?>> payments() => [
      for (final (i, name, amount, method) in [
        (1, 'Dhaka Gadget House', 80000, 'bank_transfer'),
        (2, 'Nusrat Jahan', 5000, 'bkash'),
        (3, 'Karim Traders', 24500, 'cash'),
        (4, 'Sumon Ahmed', 2000, 'nogod'),
      ])
        {
          'id': 'pay$i',
          'type': 'IN',
          'partyId': 'p$i',
          'party': {'id': 'p$i', 'name': name},
          'partyName': name,
          'amount': amount,
          'paymentMethod': method,
          'receiptNo': 'RCPT-${300 + i}',
          'paymentDate': _ago(hours: i * 7).toIso8601String(),
        },
    ];

/// The list filters the screens send: `paymentStatus` may be a set (`partial,unpaid`).
List<Map<String, Object?>> byPayment(List<Map<String, Object?>> rows, RequestOptions o) {
  final wanted = o.queryParameters['paymentStatus']?.toString().split(',');
  return wanted == null ? rows : rows.where((r) => wanted.contains(r['paymentStatus'])).toList();
}

/// `GET /search` over the fixtures: every word must match, like the server.
Map<String, Object> search(RequestOptions o) {
  final words = o.queryParameters['q'].toString().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final type = o.queryParameters['type']?.toString() ?? 'all';
  bool matches(Iterable<Object?> fields) {
    final text = fields.whereType<String>().join(' ').toLowerCase();
    return words.every(text.contains);
  }

  Map<String, Object>? hits(String kind, Iterable<Map<String, Object?>> rows) {
    if (type != 'all' && type != kind) return null;
    final all = rows.toList();
    return {'items': type == 'all' ? all.take(5).toList() : all, 'total': all.length};
  }

  return {
    'data': {
      'query': o.queryParameters['q'],
      'parties': hits('parties', parties().where((p) => matches([p['name'], (p['contactInfo'] as Map)['phone']]))),
      'sales': hits('sales', sales().where((s) => matches([s['partyName'], s['invoiceNumber'], s['firstItemName']]))),
      'purchases': hits('purchases', purchases().where((p) => matches([p['partyName'], p['referenceNumber']]))),
    },
  };
}

Map<String, Object> page(List<Object?> rows) => {
      'data': rows,
      'meta': {'total': rows.length, 'limit': 20, 'offset': 0, 'hasMore': false},
    };

Map<String, Object> salesSummary() => {
      'data': {'totalSalesAmount': 236350, 'receivedAmount': 190650, 'balance': 45700, 'totalCount': 8, 'profit': 31200},
    };

/// More than the item form shows inline, so the screenshots cover the
/// "N more" affordance as well as the suggestions.
List<Map<String, Object?>> categories() => [
      for (final (i, name) in [
        (1, 'Smartphones'),
        (2, 'Chargers'),
        (3, 'Audio'),
        (4, 'Power banks'),
        (5, 'Cables'),
        (6, 'Wearables'),
        (7, 'Adapters'),
        (8, 'Cases & covers'),
        (9, 'Memory cards'),
        (10, 'Screen protectors'),
        (11, 'Smart home'),
        (12, 'Speakers'),
      ])
        {'id': 'c$i', 'name': name, 'sortOrder': i},
    ];

final _categoryIdByName = {
  for (final category in categories()) category['name'] as String: category['id'] as String,
};

List<Map<String, Object?>> items() => [
      for (final (i, name, code, price, stock, category) in [
        (1, 'Redmi Note 13 (8/256)', 'RN13-8256', 24500, 2, 'Smartphones'),
        (2, 'Anker 33W Charger', 'ANK-33W', 1650, 0, 'Chargers'),
        (3, 'Samsung Galaxy A35', 'SM-A35', 38900, 14, 'Smartphones'),
        (4, 'JBL Tune 510BT', 'JBL-510', 5200, 22, 'Audio'),
        (5, 'Baseus 20000mAh Power Bank', 'BS-20K', 2850, 31, 'Power banks'),
        (6, 'Type-C to Lightning cable', 'TC-LT', 450, 120, 'Cables'),
        (7, 'Xiaomi Smart Band 8', 'MI-B8', 3900, 7, 'Wearables'),
      ])
        {
          'id': 'i$i',
          'name': name,
          'itemCode': code,
          'type': 'product',
          'salePrice': price,
          'purchasePrice': (price * 0.82).round(),
          'currentStock': stock,
          'minStockAlert': 5,
          'stockManagement': true,
          'categoryName': category,
          'categoryIds': [if (_categoryIdByName[category] != null) _categoryIdByName[category]!],
          'unit': {'id': 'u1', 'name': 'Pieces', 'shortName': 'pcs'},
          'images': <String>[],
        },
    ];

/// [items] with what a purchase can meet: the Redmi tracked by serial, the
/// Galaxy bought by colour, and a wire bought by the coil or by the metre.
List<Map<String, Object?>> purchaseItems() => [
      for (final item in items())
        switch (item['id']) {
          'i1' => {...item, 'serialNoTracking': true},
          'i3' => {
              ...item,
              'variantFields': ['Color'],
              'variants': [
                {'id': 'v-green', 'options': {'Color': 'Green'}, 'label': 'Green', 'stock': 6, 'status': 'active'},
                {'id': 'v-black', 'options': {'Color': 'Black'}, 'label': 'Black', 'stock': 8, 'status': 'active'},
              ],
            },
          _ => item,
        },
      {
        'id': 'i8',
        'name': 'Copper wire 1.5mm',
        'itemCode': 'CW-15',
        'type': 'product',
        'salePrice': 2900,
        'purchasePrice': 2400,
        'currentStock': 400,
        'minStockAlert': 100,
        'stockManagement': true,
        'unit': {'id': 'u3', 'name': 'Coil', 'shortName': 'coil'},
        'secondaryUnit': {'id': 'u4', 'name': 'Meter', 'shortName': 'm'},
        'conversionRate': 100,
        'images': <String>[],
      },
    ];

List<Map<String, Object?>> parties() => [
      for (final (i, name, type, phone, balance) in [
        (1, 'Karim Traders', 'customer', '01711-223344', 0),
        (2, 'Nusrat Jahan', 'customer', '01819-556677', 5800),
        (3, 'Dhaka Gadget House', 'customer', '01911-889900', 32000),
        (4, 'Smart Tech Distribution', 'supplier', '01555-123456', -86000),
        (5, 'Sumon Ahmed', 'customer', '01612-345678', 8900),
        (6, 'Global Accessories Ltd', 'supplier', '01799-000111', -12500),
      ])
        {'id': 'p$i', 'name': name, 'type': type, 'contactInfo': {'phone': phone}, 'balance': balance},
    ];

/// A sales report with every breakdown filled in.
///
/// The names are long and Bangla on purpose: the detailed report puts a name,
/// its statistics and two money columns on one row, which is where a wide
/// script at 2.0x text scale runs out of room if the layout is wrong.
Map<String, Object> salesReport() => {
      'data': {
        'canViewProfit': true,
        'range': {'from': '2026-11-01', 'to': '2026-11-18', 'groupBy': 'day'},
        'summary': {
          'revenue': 262740, 'cost': 167180, 'profit': 95560, 'margin': 36.4,
          'orders': 70, 'avgOrderValue': 3753.4, 'itemsSold': 241,
          'discount': 1200, 'tax': 0, 'received': 237340, 'due': 25400,
          'returnsAmount': 1300, 'returnsCount': 1, 'netRevenue': 261440,
        },
        'previous': {'revenue': 244400, 'profit': 88700, 'orders': 65, 'avgOrderValue': 3760.0},
        'deltas': {'revenue': 7.5, 'profit': 7.7, 'orders': 7.7, 'avgOrderValue': -0.2},
        'trend': [
          {'key': '2026-11-01', 'label': 'Nov 1', 'revenue': 5620, 'cost': 3500, 'profit': 2120, 'orders': 3},
          {'key': '2026-11-02', 'label': 'Nov 2', 'revenue': 1800, 'cost': 1100, 'profit': 700, 'orders': 2},
        ],
        'categories': [
          {'key': 'c1', 'label': 'এলইডি বাল্ব ও লাইটিং সামগ্রী', 'revenue': 53500, 'profit': 18200, 'share': 20.4},
          {'key': 'uncategorized', 'label': 'Uncategorized', 'revenue': 4420, 'profit': 900, 'share': 1.7},
        ],
        'paymentMethods': [
          {'key': 'cash', 'label': 'Cash', 'revenue': 180000, 'profit': 64000, 'share': 68.5},
          {'key': 'bkash', 'label': 'bKash', 'revenue': 82740, 'profit': 31560, 'share': 31.5},
        ],
        'products': [
          {'itemId': 'i3', 'name': 'ওয়ালটন সিলিং ফ্যান ৫৬ ইঞ্চি সাদা', 'quantity': 24, 'revenue': 53500, 'cost': 35300, 'profit': 18200, 'margin': 34.0, 'orders': 18, 'due': 4200},
          {'itemId': 'i4', 'name': 'এনার্জি সেভিং বাল্ব ১৮ ওয়াট', 'quantity': 60, 'revenue': 12000, 'cost': 8400, 'profit': 3600, 'margin': 30.0, 'orders': 31, 'due': 0},
        ],
        'customers': [
          {'partyId': 'p3', 'name': 'নুসরাত জাহান এন্টারপ্রাইজ', 'orders': 9, 'revenue': 48200, 'profit': 15400, 'due': 12600},
          {'partyId': '', 'name': 'Walk-in Customer', 'orders': 41, 'revenue': 98300, 'profit': 33100, 'due': 0},
        ],
      },
    };

Map<String, Object Function(RequestOptions)> routes({bool emptyDashboard = false}) => {
      '/dashboard': (_) => dashboard(),
      '/reports/sales': (_) => salesReport(),
      '/reports/filter-options': (_) => {'data': <String, Object>{}},
      '/notifications/unread-count': (_) => {'data': {'count': 3}},
      '/online-orders/count': (_) => {'data': {'count': 2}},
      '/me/invitations': (_) => {'data': <Object>[]},
      '/sales': (o) => page(byPayment(sales(), o)),
      '/sales/summary': (_) => salesSummary(),
      '/sales/sa3': (_) => saleDetail(),
      '/items': (_) => page(items()),
      '/items/count': (_) => {'data': {'count': 7}},
      '/items/i3': (_) => itemDetail(),
      '/items/i3/transactions': (_) => {
            'data': [
              // `change`, the field the server sends (prisma InventoryTransaction).
              {'id': 't1', 'type': 'sale', 'change': -1, 'referenceNumber': 'INV-1046', 'createdAt': _ago(hours: 4).toIso8601String(), 'partyName': 'Walk-in customer'},
              {'id': 't2', 'type': 'purchase', 'change': 10, 'referenceNumber': 'PUR-221', 'createdAt': _ago(days: 3).toIso8601String(), 'partyName': 'Smart Tech Distribution'},
            ],
          },
      '/parties/p3': (_) => partyDetail(),
      '/purchases': (o) => page(byPayment(purchases(), o)),
      '/search': search,
      '/purchases/summary': (_) => {'data': {'totalAmount': 390700, 'paidAmount': 206700, 'balance': 184000, 'totalCount': 4}},
      '/payments': (_) => page(payments()),
      '/payments/summary': (_) => {'data': {'totalAmount': 111500, 'count': 4}},
      '/parties/p3/transactions': (_) => partyActivity(),
      '/parties': (_) => page(parties()),
      '/catalog/sync': (_) => {'data': {'serverTime': DateTime.now().toIso8601String(), 'items': items(), 'categories': categories(), 'units': <Object>[], 'ids': items().map((e) => e['id']).toList()}},
      '/sms/settings': (_) => smsSettings(),
      '/sms/parties/p3/preview': (_) => smsPreview(),
      '/sms/parties/p3/messages': (_) => {'data': [smsMessage()]},
    };

/// Customer SMS (API_CONTRACT §15): a store with every message on and both
/// templates worded, and a server that can send.
Map<String, Object> smsSettings({bool enabled = true, bool configured = true, Map<String, Object>? events}) => {
      'data': {
        'enabled': enabled,
        'configured': configured,
        'defaultLanguage': 'en',
        'events': {
          'dueReminder': true,
          'saleDue': true,
          'salePaid': true,
          'dueToday': true,
          'paymentReceived': true,
          ...?events,
        },
        'templates': {
          'dueReminderEn': 'Dear {name}, your due at {store} is {due}. Please clear it at your earliest convenience. Thank you.',
          'dueReminderBn': 'প্রিয় {name}, {store}-এ আপনার বাকি {due}। অনুগ্রহ করে দ্রুত পরিশোধ করুন। ধন্যবাদ।',
          'saleDueEn': '{store}: bill {total}, paid {received}, due {due}. Thank you.',
          'saleDueBn': '{store}: বিল {total}, জমা {received}, বাকি {due}। ধন্যবাদ।',
          'saleDueDatedEn': '{store}: bill {total}, paid {received}, due {due}. Please pay by {payDate}. Thank you.',
          'saleDueDatedBn': '{store}: bn dated {due} {payDate}',
          'salePaidEn': '{store}: bill {total} paid in full. Thank you.',
          'salePaidBn': '{store}: বিল {total} সম্পূর্ণ পরিশোধিত। ধন্যবাদ।',
          'dueTodayEn': '{store}: {due} is due today, as agreed. Please pay today. Thank you.',
          'dueTodayBn': '{store}: bn due today {due}',
          'paymentReceivedEn': '{store}: {received} received, thank you. Due now {due}.',
          'paymentReceivedBn': '{store}: {received} জমা হয়েছে, ধন্যবাদ। এখন বাকি {due}।',
        },
        'kinds': ['due_reminder', 'sale_due', 'sale_due_dated', 'sale_paid', 'payment_due_today', 'payment_received'],
        'placeholders': {
          'due_reminder': ['store', 'name', 'due', 'date', 'storePhone'],
          'sale_due': ['store', 'name', 'total', 'received', 'due', 'invoice', 'date', 'storePhone'],
          'sale_due_dated': ['store', 'name', 'total', 'received', 'due', 'invoice', 'date', 'payDate', 'storePhone'],
          'sale_paid': ['store', 'name', 'total', 'invoice', 'date', 'storePhone'],
          'payment_due_today': ['store', 'name', 'due', 'invoice', 'date', 'payDate', 'storePhone'],
          'payment_received': ['store', 'name', 'received', 'due', 'reference', 'date', 'storePhone'],
        },
        'templateMaxLength': 480,
      },
    };

Map<String, Object> smsPreview() => {
      'data': {
        'kind': 'due_reminder',
        'party': {'id': 'p3', 'name': 'Dhaka Gadget House', 'type': 'customer', 'due': 32000},
        'to': '8801911889900',
        'toDisplay': '01911-889900',
        'language': 'en',
        'body': 'Dear Dhaka Gadget House, your due at Shakib Electronics is Tk 32,000. Please clear it at your earliest convenience. Thank you.',
        'encoding': 'gsm7',
        'characters': 128,
        'segments': 1,
        'charactersPerSegment': 160,
        'canSend': true,
      },
    };

Map<String, Object?> smsMessage() => {
      'id': 'sm1',
      'kind': 'due_reminder',
      'partyId': 'p3',
      'language': 'bn',
      'to': '8801911889900',
      'toDisplay': '01911-889900',
      'body': 'প্রিয় Dhaka Gadget House, আপনার বাকি ৳৩২,০০০।',
      'encoding': 'unicode',
      'segments': 2,
      'dueAmount': 32000,
      'status': 'sent',
      'sentBy': {'id': 'u1', 'name': 'Rahim Uddin'},
      'createdAt': _ago(hours: 5).toIso8601String(),
    };

// -- Platform console (API_CONTRACT 16) --------------------------------------

Map<String, Object> adminOverview() => {
      'data': {
        'stores': {'total': 12, 'newThisWeek': 2},
        'users': {'total': 30, 'newThisWeek': 4, 'banned': 1},
        'devices': {'total': 18, 'activeToday': 7},
        'sales': {
          'today': {'count': 5, 'total': 7000},
          'last30Days': {'count': 120, 'total': 450000},
        },
        'items': 400,
        'pendingInvitations': 3,
        'generatedAt': DateTime.now().toIso8601String(),
      },
    };

/// One store as the console reads it, with a long Bangla name so the layout
/// safety net covers the width a real shop takes.
Map<String, Object> adminStoreDetail() => {
      'data': {
        'store': {
          'id': 's9',
          'name': 'ঢাকা মোবাইল জোন ও এক্সেসরিজ',
          'slug': 'dhaka-mobile-zone',
          'logo': null,
          'createdAt': _ago(days: 220).toIso8601String(),
          'billing': {'plan': 'business', 'effectivePlan': 'business', 'status': 'trialing', 'endsAt': _ago(days: -12).toIso8601String()},
        },
        'stats': {
          'memberCount': 4,
          'itemCount': 318,
          'partyCount': 96,
          'salesCount': 1240,
          'salesTotal': 4825000,
          'pendingInvitations': 1,
          'apiKeyCount': 2,
          'lastSaleAt': _ago(hours: 3).toIso8601String(),
        },
        'members': [
          {
            'id': 'm1',
            'role': 'owner',
            'rawRole': 'owner',
            'createdAt': _ago(days: 220).toIso8601String(),
            'platformAdmin': false,
            'banned': false,
            'user': {'id': 'u7', 'name': 'শাকিব আল হাসান', 'email': 'shakib@example.com'},
          },
          {
            'id': 'm2',
            'role': 'seller',
            'rawRole': 'seller',
            'createdAt': _ago(days: 90).toIso8601String(),
            'platformAdmin': false,
            'banned': true,
            'user': {'id': 'u8', 'name': 'Rakib Hossain', 'email': 'rakib@example.com'},
          },
        ],
      },
    };

Map<String, Object> adminStoresPage() => page([
      {
        'id': 's9',
        'name': 'ঢাকা মোবাইল জোন ও এক্সেসরিজ',
        'slug': 'dhaka-mobile-zone',
        'createdAt': _ago(days: 220).toIso8601String(),
        'memberCount': 4,
        'itemCount': 318,
        'salesCount': 1240,
        'owner': {'id': 'u7', 'name': 'শাকিব আল হাসান', 'email': 'shakib@example.com'},
      },
      {
        'id': 's10',
        'name': 'Chattogram Electronics',
        'slug': 'ctg-electronics',
        'createdAt': _ago(days: 40).toIso8601String(),
        'memberCount': 1,
        'itemCount': 42,
        'salesCount': 60,
        'owner': null,
      },
    ]);

/// The console's routes, on top of the shop ones.
Map<String, Object Function(RequestOptions)> adminRoutes() => {
      ...routes(),
      '/admin/overview': (_) => adminOverview(),
      '/admin/stores': (_) => adminStoresPage(),
      '/admin/stores/s9': (_) => adminStoreDetail(),
    };

// ── Plans and billing (API_CONTRACT §17, §16.3) ────────────────────────────

const _basicFeatures = ['returns', 'fullReports', 'customBranding', 'advancedPricing', 'sms'];
const _businessFeatures = [
  ..._basicFeatures,
  'serials',
  'variants',
  'customFields',
  'visualSearch',
  'warranty',
  'loans',
  'staff',
  'customRoles',
  'duePromises',
  'reportDigests',
];

Map<String, Object> _prices(int monthly, int yearly, int threeYear, {double percentOff = 0}) {
  Map<String, Object> price(int months, int list) {
    final discount = (list * percentOff / 100).roundToDouble();
    return {'months': months, 'list': list, 'discount': discount, 'amount': list - discount};
  }

  return {'monthly': price(1, monthly), 'yearly': price(12, yearly), 'three_year': price(36, threeYear)};
}

/// A store eleven days into its Business trial, with a 10% discount: every
/// line the plan screen can show, in the longest form it takes.
Map<String, Object?> trialSubscription() => {
      'enforced': true,
      'plan': 'business',
      'planName': 'Business',
      'effectivePlan': 'business',
      'effectivePlanName': 'Business',
      'status': 'trialing',
      'cycle': 'trial',
      'unlimited': false,
      'trialEndsAt': _ago(days: -19).toIso8601String(),
      'endsAt': _ago(days: -19).toIso8601String(),
      'daysLeft': 19,
      'features': _businessFeatures,
      'limits': {'members': 8, 'products': null, 'smsMonthly': 200},
      'discount': {'type': 'percent', 'value': 10, 'endsAt': null},
      'sms': {'included': 200, 'used': 164, 'credits': 500},
      'extraSeats': 2,
      'note': 'অক্টোবরে ক্যাশে পেমেন্ট দিয়েছেন; বকেয়া নেই।',
    };

Map<String, Object?> billingPayment({
  required String id,
  required String status,
  String purpose = 'subscription',
  num amount = 8991,
  String? storeName,
}) =>
    {
      'id': id,
      'purpose': purpose,
      'plan': purpose == 'subscription' ? 'business' : null,
      'cycle': purpose == 'subscription' ? 'yearly' : null,
      'smsParts': purpose == 'sms_pack' ? 500 : null,
      'listAmount': amount,
      'discountAmount': purpose == 'subscription' ? 999 : 0,
      'amount': amount,
      'provider': 'bkash',
      'status': status,
      'invoiceNumber': 'SUB-2026-000$id',
      'trxId': status == 'initiated' ? null : 'DKL8X2QW9$id',
      'payerAccount': '01712****78',
      'failureReason': status == 'review' ? 'bKash reported 8,990.00, the invoice was 8,991.00' : null,
      'createdAt': _ago(days: 2).toIso8601String(),
      'storeId': storeName == null ? null : 's9',
      'storeName': storeName,
    };

Map<String, Object> billingSummary() => {
      'data': {
        'subscription': trialSubscription(),
        'plans': [
          {
            'id': 'free',
            'name': 'Free',
            'rank': 0,
            'purchasable': false,
            'limits': {'members': 1, 'products': 100, 'smsMonthly': 0},
            'features': <String>[],
            'prices': <String, Object>{},
          },
          {
            'id': 'basic',
            'name': 'Basic',
            'rank': 1,
            'purchasable': true,
            'limits': {'members': 3, 'products': 1000, 'smsMonthly': 50},
            'features': _basicFeatures,
            'prices': _prices(499, 4990, 12490, percentOff: 10),
          },
          {
            'id': 'business',
            'name': 'Business',
            'rank': 2,
            'purchasable': true,
            'limits': {'members': 8, 'products': null, 'smsMonthly': 200},
            'features': _businessFeatures,
            'prices': _prices(999, 9990, 24990, percentOff: 10),
          },
          {
            'id': 'pro',
            'name': 'Pro',
            'rank': 3,
            'purchasable': true,
            'limits': {'members': 20, 'products': null, 'smsMonthly': 500},
            'features': [..._businessFeatures, 'onlineStore', 'apiKeys'],
            'prices': _prices(1999, 19990, 49990, percentOff: 10),
          },
        ],
        'smsPacks': [
          {'id': 'sms_500', 'parts': 500, 'price': 249},
          {'id': 'sms_1000', 'parts': 1000, 'price': 449},
          {'id': 'sms_5000', 'parts': 5000, 'price': 1999},
        ],
        'usage': {'members': 7, 'pendingInvitations': 1, 'products': 1318, 'smsUsed': 164},
        'payments': [
          billingPayment(id: '1', status: 'completed'),
          billingPayment(id: '2', status: 'review'),
          billingPayment(id: '3', status: 'completed', purpose: 'sms_pack', amount: 249),
        ],
        'bkashAvailable': true,
      },
    };

Map<String, Object> adminBillingOverview() => {
      'data': {
        'stores': 140,
        'paying': 95,
        'notStarted': 12,
        'byPlan': {'free': 31, 'basic': 40, 'business': 44, 'pro': 12, 'unlimited': 1},
        'byStatus': {'trialing': 23, 'active': 89, 'past_due': 6, 'expired': 10, 'canceled': 0},
        'mrr': 84250,
        'revenue30d': 412900,
        'payments30d': 96,
        'pendingPayments': 3,
        'reviewPayments': 2,
        'expiringSoon': 14,
        'recentPayments': [
          billingPayment(id: '4', status: 'review', storeName: 'ঢাকা মোবাইল জোন ও এক্সেসরিজ'),
          billingPayment(id: '5', status: 'completed', storeName: 'Rahman Electronics & Mobile Corner'),
          billingPayment(id: '6', status: 'initiated', purpose: 'sms_pack', amount: 249, storeName: 'নিউ মার্কেট টেলিকম'),
        ],
      },
    };

Map<String, Object> adminStoreBilling() => {
      'data': {
        'subscription': trialSubscription(),
        'payments': [
          billingPayment(id: '7', status: 'completed', storeName: 'ঢাকা মোবাইল জোন ও এক্সেসরিজ'),
          billingPayment(id: '8', status: 'refunded', storeName: 'ঢাকা মোবাইল জোন ও এক্সেসরিজ'),
        ],
        'events': [
          {
            'id': 'e1',
            'type': 'period_extended',
            'data': {'days': 30, 'note': 'ঈদের অফার হিসেবে ৩০ দিন বাড়ানো হলো'},
            'createdAt': _ago(days: 1).toIso8601String(),
          },
          {'id': 'e2', 'type': 'discount_set', 'data': {'type': 'percent', 'value': 10}, 'createdAt': _ago(days: 4).toIso8601String()},
          {'id': 'e3', 'type': 'trial_started', 'data': {'plan': 'business'}, 'createdAt': _ago(days: 11).toIso8601String()},
        ],
      },
    };

/// The shop's routes with the plan screen's.
Map<String, Object Function(RequestOptions)> billingRoutes() => {
      ...routes(),
      '/billing': (_) => billingSummary(),
    };

/// The console's routes with its billing pages.
Map<String, Object Function(RequestOptions)> adminBillingRoutes() => {
      ...adminRoutes(),
      '/admin/billing/overview': (_) => adminBillingOverview(),
      '/admin/billing/payments': (_) => page([
            billingPayment(id: '4', status: 'review', storeName: 'ঢাকা মোবাইল জোন ও এক্সেসরিজ'),
            billingPayment(id: '5', status: 'completed', storeName: 'Rahman Electronics & Mobile Corner'),
            billingPayment(id: '9', status: 'failed', storeName: 'নিউ মার্কেট টেলিকম'),
          ]),
      '/admin/stores/s9/subscription': (_) => adminStoreBilling(),
    };
