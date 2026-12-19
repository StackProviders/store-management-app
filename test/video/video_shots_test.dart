// Screens for the feature tutorial videos (the sibling `mystore-tutorials`
// project, see its PLAYBOOK.md), drawn by the real app in Bangla with a phone shop's demo data and
// saved as 1080x2400 PNGs: the phone the videos show. A tall shot is the same
// screen laid out taller, so a video can scroll it.
//
//   $env:VIDEO_SHOTS = 'C:/Projects/mystore-tutorials/public/shots'; flutter test test/video --plain-name "add item"
//
// Skipped unless VIDEO_SHOTS names the folder to write to. marks.json there
// says where each field and button is, in the shots' pixels.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
// ignore: depend_on_referenced_packages
import 'package:file/local.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:store_management_app/app/app_frame.dart';
import 'package:store_management_app/app/router.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/installment_terms.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/pdf/invoice_pdf.dart' show InvoiceFormat;
import 'package:store_management_app/core/phone_contacts.dart';
import 'package:store_management_app/core/providers.dart' show SessionState;
import 'package:store_management_app/core/share/whatsapp.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/common.dart' show SettingsSwitchRow, statusLabel;
import 'package:store_management_app/core/widgets/filters.dart' show DateRangeChip, FilterBar, FilterPill, OptionFilterChip;
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/core/widgets/premium.dart';
import 'package:store_management_app/core/widgets/qty_stepper.dart';
import 'package:store_management_app/core/widgets/scanner.dart' show ReaderScanScreen, ScannerScreen;
import 'package:store_management_app/features/auth/app_lock.dart';
import 'package:store_management_app/features/items/items_screen.dart' show ItemTile;
import 'package:store_management_app/features/sales/installments.dart' show installmentFrequencyLabel, installmentMonthsLabel;
import 'package:store_management_app/features/sales/sale_detail_screen.dart' show invoiceFormatLabel;
import 'package:store_management_app/l10n/l10n.dart';

import '../screens/fixtures.dart';
import '../screens/harness.dart';

final _out = Platform.environment['VIDEO_SHOTS'];

/// VIDEO_DARK=1 makes the same shots in dark mode.
final _dark = Platform.environment['VIDEO_DARK'] == '1';

/// The light palette with darker hairlines and firmer card shadows. A 1 px field border reads on a phone,
/// but fades to nothing once the screen is scaled into a video and compressed (the user saw borderless,
/// pale fields), so the video shows the same design a little crisper than the app.
final _videoPalette = AppPalette(
  canvas: const Color(0xFFE4ECE8), // a shade darker than the app's, so white cards and fields stand off it
  card: AppPalette.light.card,
  cardRaised: AppPalette.light.cardRaised,
  field: AppPalette.light.field,
  hairline: const Color(0xFFC3CEC9),
  muted: AppPalette.light.muted,
  subtle: AppPalette.light.subtle,
  hero: AppPalette.light.hero,
  heroForeground: AppPalette.light.heroForeground,
  shadow: AppPalette.light.shadow,
  cardShadow: const [
    BoxShadow(color: Color(0x1C0F2A20), blurRadius: 16, offset: Offset(0, 5)),
    BoxShadow(color: Color(0x120F2A20), blurRadius: 3, offset: Offset(0, 1)),
  ],
);

/// The dark palette with brighter hairlines, for the same reason.
final _videoPaletteDark = AppPalette(
  canvas: AppPalette.dark.canvas,
  card: AppPalette.dark.card,
  cardRaised: AppPalette.dark.cardRaised,
  field: AppPalette.dark.field,
  hairline: const Color(0xFF3E5048),
  muted: AppPalette.dark.muted,
  subtle: AppPalette.dark.subtle,
  hero: AppPalette.dark.hero,
  heroForeground: AppPalette.dark.heroForeground,
  shadow: AppPalette.dark.shadow,
  cardShadow: AppPalette.dark.cardShadow,
);
const _ratio = 2.625; // 1080 px across, as on a 420 dpi phone

// A phone shop's units, as the server makes them for a new electronics shop (lib/shop-profile.ts).
const _pcs = {'id': 'u1', 'fullName': 'পিস', 'shortName': 'পিস'};
const _box = {'id': 'u2', 'fullName': 'বক্স', 'shortName': 'বক্স'};
const _set = {'id': 'u3', 'fullName': 'সেট', 'shortName': 'সেট'};
const _dozen = {'id': 'u4', 'fullName': 'ডজন', 'shortName': 'ডজন'};

/// The units video: the dozen is added, and how many pieces of cable are left.
var _dozenAdded = false;
var _cableLeft = 50;
List<Map<String, Object?>> _units() => [_pcs, _box, _set, if (_dozenAdded) _dozen];

/// The photo of each product: `mystore-tutorials/public/products` (real ones, free to use; CREDITS.md there).
const _photos = {
  'Anker 33W Charger': 'd1',
  'JBL Tune 520BT হেডফোন': 'd2',
  'Realme C75 (8/128)': 'd3',
  'Redmi Note 14 (6/128)': 'd4',
  'Redmi Note 14 (8/256)': 'd4',
  'Samsung Galaxy A36 (8/256)': 'd5',
  'Oraimo Watch 5 Lite': 'd6',
  'Tecno Spark 40 (8/256)': 'd7',
  'Type-C ডাটা ক্যাবল': 'd8',
  'Vivo Y19s (6/128)': 'd9',
  'Xiaomi 20000mAh পাওয়ার ব্যাংক': 'd10',
  'টেম্পারড গ্লাস': 'd11',
  'Tempered glass 6.7"': 'd11',
  'সিলিকন ব্যাক কভার': 'd12',
  'Oraimo Earphone': 'd20',
  'Hoco Type-C ক্যাবল': 'd21',
  'Walton ফ্রিজ 252L': 'd24',
  'Walton 43" Smart TV': 'd25',
  'Samsung 25W অ্যাডাপ্টার': 'd26',
  'Samsung 25W Type-C': 'd26',
};

/// [answer] with every product's photo in it, wherever the server would put one; the fixtures' older phone is the shop's newer one.
Object _pictured(Object answer) {
  if (answer is (int, Object)) return (answer.$1, _pictured(answer.$2));
  Object? walk(Object? json) => switch (json) {
        Map() => () {
            final out = {for (final e in json.entries) '${e.key}': walk(e.value)};
            final photo = _photos[out['itemName'] ?? out['name']];
            return photo == null ? out : {...out, 'image': 'https://photos.test/$photo.jpg', 'images': ['https://photos.test/$photo.jpg']};
          }(),
        List() => [for (final e in json) walk(e)],
        final String text => text.replaceAll('Redmi Note 13', 'Redmi Note 14').replaceAll('at Shakib Electronics is', 'at Rahman Mobile House is').replaceAll('Shakib Electronics', 'রহমান মোবাইল হাউস'),
        _ => json,
      };
  return walk(answer)!;
}

/// Hands the app those photos from the folder, as if they were downloaded before.
class _PhotoFolder implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(String url, {String? key, Map<String, String>? headers, bool withProgress = false}) =>
      Stream.value(FileInfo(const LocalFileSystem().file('$_out/../products/${url.split('/').last}'), FileSource.Cache, DateTime(2100), url));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Lets the photos on the page be read and drawn (that takes real time, which a test's clock does not give).
Future<void> _seePhotos(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 20));
  }
  await settleApp(tester);
}

/// The demo shop of the videos (mystore-videos/tools/seed-demo.mjs), at the prices of Bangladeshi shops in December 2026.
List<Map<String, Object?>> _items() => [
      for (final (i, name, sale, cost, stock, code, serial) in [
        (1, 'Anker 33W Charger', 1650, 1200, 14, '8901001', false),
        (2, 'JBL Tune 520BT হেডফোন', 4500, 3600, 6, '8901003', false),
        (3, 'Realme C75 (8/128)', 19999, 17800, 4, null, true),
        (4, 'Redmi Note 14 (6/128)', 24500, 22000, 1, null, true),
        (5, 'Samsung Galaxy A36 (8/256)', 38900, 35500, 3, null, true),
        (6, 'Oraimo Watch 5 Lite', 1850, 1350, 1, '8901007', false),
        (7, 'Tecno Spark 40 (8/256)', 16499, 14700, 2, null, true),
        (8, 'Type-C ডাটা ক্যাবল', 350, 180, 40, '8901002', false),
        (9, 'Vivo Y19s (6/128)', 16999, 15200, 3, null, true),
        (10, 'Xiaomi 20000mAh পাওয়ার ব্যাংক', 2950, 2400, 9, '8901004', false),
        (11, 'টেম্পারড গ্লাস', 250, 70, 60, '8901005', false),
        (12, 'সিলিকন ব্যাক কভার', 300, 110, 45, '8901006', false),
      ])
        {
          'id': 'd$i',
          'name': name,
          'itemCode': code,
          'type': 'product',
          'status': 'active',
          'salePrice': sale,
          'purchasePrice': cost,
          // The price checker's video: every price an item can have.
          if (_priceVideo && i == 1) ...{'wholesalePrice': 1500, 'minWholesaleQty': 5, 'mrp': 1990},
          'currentStock': switch (i) {
            1 when _stockReduced => 12,
            // The low-stock video: the back covers are gone, the Redmi is not short.
            4 when _restockVideo => 3,
            12 when _restockVideo => _purchaseSaved ? 20 : 0,
            _ => stock,
          },
          'minStockAlert': serial ? 1 : 2,
          'stockManagement': true,
          'serialNoTracking': serial,
          if (serial) 'availableSerialCount': stock,
          'unitId': 'u1',
          'unit': _pcs,
          'images': <String>[],
          if (_categories.isNotEmpty) 'categoryIds': _categoryOf['d$i'],
        },
    ];

/// The products the videos add.
const _earphone = {
  'id': 'd20',
  'name': 'Oraimo Earphone',
  'itemCode': '8901008',
  'type': 'product',
  'status': 'active',
  'salePrice': 450,
  'purchasePrice': 300,
  'currentStock': 20,
  'minStockAlert': 5,
  'stockManagement': true,
  'unitId': 'u1',
  'unit': _pcs,
  'images': <String>[],
};
const _cable = {
  'id': 'd21',
  'name': 'Hoco Type-C ক্যাবল',
  'itemCode': '8901009',
  'type': 'product',
  'status': 'active',
  'salePrice': 1500,
  'purchasePrice': 1000,
  'currentStock': 50,
  'minStockAlert': 10,
  'stockManagement': true,
  'unitId': 'u2',
  'unit': _box,
  'secondaryUnitId': 'u1',
  'secondaryUnit': _pcs,
  'conversionRate': 10,
  'images': <String>[],
};

/// The low-stock video: two products gone, two nearly, and a purchase that fills three of them.
var _restockVideo = false;

/// The expenses video: how many of its three new ones are written (van fare, generator oil, the house's groceries).
var _expenseVideo = false;
var _expensesSaved = 0;

Map<String, Object?> _spent(String id, String category, num amount, int daysAgo, {String? description, bool personal = false, String method = 'cash', String? vendor, String? bill}) => {
      'id': id,
      'category': category,
      'amount': amount,
      'description': description,
      'expenseDate': DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day - daysAgo, 11).toUtc().toIso8601String(),
      'paymentMethod': method,
      'vendorName': vendor,
      'referenceNumber': bill,
      'attachments': <String>[],
      'personal': personal,
      'linked': false,
    };

/// The month so far, newest first.
List<Map<String, Object?>> _spending() => [
      if (_expensesSaved > 2) _spent('x12', 'household', 2000, 0, personal: true),
      if (_expensesSaved > 1) _spent('x11', 'জেনারেটরের_তেল', 450, 0),
      if (_expensesSaved > 0) _spent('x10', 'transportation', 250, 0, description: 'চকবাজার যাওয়ার ভ্যান ভাড়া'),
      _spent('x1', 'tea_and_cigarette', 120, 0),
      _spent('x2', 'household', 5000, 2, personal: true),
      _spent('x3', 'tea_and_cigarette', 150, 3),
      _spent('x4', 'transportation', 600, 4, description: 'মাল আনার গাড়ি ভাড়া'),
      _spent('x5', 'utilities', 3200, 7, description: 'নভেম্বরের কারেন্ট বিল', method: 'bkash', vendor: 'DESCO', bill: '4471920'),
      _spent('x6', 'salaries', 12000, 12, description: 'রাসেলের বেতন'),
      _spent('x7', 'rent', 15000, 14),
    ];

num _spentOn(bool Function(Map<String, Object?>) wanted) => [for (final e in _spending()) if (wanted(e)) e['amount']! as num].fold<num>(0, (a, b) => a + b);

/// Added up as the server does: by kind and by day.
Map<String, Object?> _spendingSummary() {
  final kinds = {for (final e in _spending()) (e['category']! as String, e['personal']! as bool)};
  final categories = [
    for (final (category, personal) in kinds)
      {
        'category': category,
        'kind': personal ? 'personal' : 'shop',
        'amount': _spentOn((e) => e['category'] == category && e['personal'] == personal),
        'count': _spending().where((e) => e['category'] == category && e['personal'] == personal).length,
      },
  ]..sort((a, b) => (b['amount']! as num).compareTo(a['amount']! as num));
  String day(Map<String, Object?> e) => isoDay(DateTime.parse(e['expenseDate']! as String).toLocal());
  return {
    'shop': _spentOn((e) => e['personal'] == false),
    'personal': _spentOn((e) => e['personal'] == true),
    'loan': 0,
    'count': _spending().length,
    'categories': categories,
    'days': [
      for (final d in {for (final e in _spending()) day(e)})
        {'day': d, 'shop': _spentOn((e) => day(e) == d && e['personal'] == false), 'personal': _spentOn((e) => day(e) == d && e['personal'] == true), 'loan': 0},
    ],
  };
}

/// The same month day by day, up to today, adding up to its ৳১৮,৪২,০০০.
List<Map<String, Object?>> _monthTrend() {
  const days = [62400, 88150, 71300, 54900, 96700, 103250, 38600, 79800, 91450, 112300, 84700, 66900, 97500, 41200, 118600, 92350, 106800, 198750];
  final now = DateTime.now();
  return [
    for (final (i, revenue) in [...days, 236350].indexed)
      {'key': isoDay(DateTime(now.year, now.month, i + 1)), 'label': 'Dec ${i + 1}', 'revenue': revenue, 'cost': (revenue * 0.85).round(), 'profit': revenue - (revenue * 0.85).round(), 'orders': 5 + i % 9},
  ];
}

/// The month's account: what was sold, less what it cost, less the expenses.
Map<String, Object?> _monthStatement() {
  const sales = 1842000, returns = 7350, cost = 1566250, gross = sales - returns - cost;
  final shop = _spentOn((e) => e['personal'] == false), own = _spentOn((e) => e['personal'] == true);
  return {
    'sales': sales,
    'returns': returns,
    'tax': 0,
    'uncosted': 0,
    'goodsCost': cost,
    'grossProfit': gross,
    'expenses': shop,
    'netProfit': gross - shop,
    'personal': own,
    'loanRepaid': 0,
    'left': gross - shop - own,
    'categories': <Object>[],
  };
}

/// The report video: the same month with what was sold in it, the month before, and one customer's part.
/// Goods, kinds, customers and ways of paying each add up to the month's ৳১৮,৪২,০০০ and its ৳২,৭৫,৭৫০ of profit.
var _reportVideo = false;

/// The price checker's video.
var _priceVideo = false;

/// The categories video: the shop's list, in the order it is kept, and which products are in each.
var _categories = <(String, String)>[];
const _categoryOf = {
  'd1': ['k3'], 'd2': ['k2'], 'd3': ['k1'], 'd4': ['k1'], 'd5': ['k1'], 'd6': ['k2'], 'd7': ['k1'], 'd8': ['k4'], 'd9': ['k1'], 'd10': ['k3'], 'd11': ['k4'], 'd12': ['k4'], //
};

/// The ready list's video: a new shop with nothing in it (null: the other videos' shop), then what it ticked.
List<String>? _ticked;
var _bankPriced = false;

/// The server's list for an electronics shop (lib/preset-items.ts there), by category.
const _readyList = {
  'মোবাইল': 'Samsung Galaxy A05, Samsung Galaxy A06, Samsung Galaxy A15, Samsung Galaxy A16, Samsung Galaxy A25, Samsung Galaxy A35, Samsung Galaxy A55, Samsung Galaxy M15, Samsung Galaxy S24, Xiaomi Redmi A3, Xiaomi Redmi 13C, Xiaomi Redmi 13, Xiaomi Redmi Note 13, Xiaomi Redmi Note 13 Pro, Xiaomi Poco X6, Realme C51, Realme C53, Realme C61, Realme C65, Realme Note 50, Realme 12, Oppo A18, Oppo A38, Oppo A58, Oppo A60, Oppo Reno 11, Vivo Y03, Vivo Y18, Vivo Y28, Vivo Y58, Vivo V30, Infinix Smart 8, Infinix Hot 40i, Infinix Hot 40, Infinix Note 40, Tecno Spark Go, Tecno Spark 20, Tecno Pova 6, Symphony Z70, Walton Primo NF6, iPhone 13, iPhone 15, Nokia 105, Nokia 106, Symphony B12, Walton Olvio MM20, itel it2163',
  'এক্সেসরিজ': 'চার্জার 20W, চার্জার 33W, টাইপ-সি কেবল, মাইক্রো USB কেবল, লাইটনিং কেবল, পাওয়ার ব্যাংক 10000mAh, পাওয়ার ব্যাংক 20000mAh, ইয়ারফোন, ব্লুটুথ ইয়ারবাড, নেকব্যান্ড, ব্লুটুথ স্পিকার, স্মার্ট ওয়াচ, টেম্পার্ড গ্লাস, ব্যাক কভার, মেমোরি কার্ড 32GB, মেমোরি কার্ড 64GB, মেমোরি কার্ড 128GB, পেনড্রাইভ 32GB, পেনড্রাইভ 64GB, OTG অ্যাডাপ্টার, কার চার্জার, সেলফি স্টিক, মোবাইল স্ট্যান্ড, রিং লাইট, হেডফোন, কম্পিউটার মাউস, কি-বোর্ড, HDMI কেবল, মাল্টিপ্লাগ, ব্যাটারি AA, ব্যাটারি AAA',
  'টিভি': 'Walton LED TV 24", Walton Smart TV 32", Walton Smart TV 43", Samsung LED TV 32", Samsung Smart TV 43", Samsung Smart TV 55", Sony Bravia 43", LG Smart TV 43", Singer LED TV 32", Vision LED TV 24", Vision Smart TV 32", Minister LED TV 32", Jamuna LED TV 32", Xiaomi TV A 43", টিভি ওয়াল মাউন্ট, Android TV বক্স, সেট-টপ বক্স, টিভি রিমোট',
  'ফ্রিজ': 'Walton ফ্রিজ 252L, Walton ফ্রিজ 312L, Walton ডিপ ফ্রিজ 205L, Singer ফ্রিজ 250L, Samsung ফ্রিজ 253L, LG ফ্রিজ 260L, Vision ফ্রিজ 220L, Minister ফ্রিজ 240L, Jamuna ফ্রিজ 250L, Walton বেভারেজ কুলার, ভোল্টেজ স্ট্যাবিলাইজার',
  'ফ্যান': 'সিলিং ফ্যান 56", সিলিং ফ্যান 48", টেবিল ফ্যান 16", স্ট্যান্ড ফ্যান, ওয়াল ফ্যান, এগজস্ট ফ্যান, রিচার্জেবল ফ্যান, চার্জার ফ্যান 12", Walton সিলিং ফ্যান, GFC সিলিং ফ্যান, Vision রিচার্জেবল ফ্যান, ফ্যান রেগুলেটর, IPS 600VA, IPS 1000VA',
  'এসি': 'Walton AC 1 টন, Walton AC 1.5 টন, Gree AC 1.5 টন, General AC 1.5 টন, Samsung AC 1.5 টন, Midea AC 1 টন, Singer AC 1.5 টন',
  'রান্নাঘর': 'রাইস কুকার 1.8L, রাইস কুকার 2.8L, ব্লেন্ডার, ইলেকট্রিক কেটলি, মাইক্রোওয়েভ ওভেন, ইনডাকশন কুকার, ইনফ্রারেড কুকার, গ্যাসের চুলা (ডাবল), প্রেশার কুকার, রুটি মেকার, স্যান্ডউইচ মেকার, এয়ার ফ্রায়ার, ওয়াটার পিউরিফায়ার, গিজার, ইস্ত্রি, ওয়াশিং মেশিন, ভ্যাকুয়াম ক্লিনার, হেয়ার ড্রায়ার, ট্রিমার',
  'লাইট': 'LED বাল্ব 9W, LED বাল্ব 12W, LED বাল্ব 18W, LED টিউব লাইট 20W, রিচার্জেবল লাইট, টর্চ লাইট, সোলার লাইট, ইমার্জেন্সি লাইট, ফেয়ারি লাইট',
};

String _listId(String name) => 'r${_readyList.values.join(', ').split(', ').indexOf(name)}';

Map<String, Object?> _fromList(String name) {
  final priced = _bankPriced && name == 'পাওয়ার ব্যাংক 20000mAh';
  return {
    'id': _listId(name),
    'name': name,
    'itemCode': null,
    'type': 'product',
    'status': 'active',
    'salePrice': priced ? 2950 : 0,
    'purchasePrice': priced ? 2400 : 0,
    'openingStock': priced ? 8 : 0,
    'currentStock': priced ? 8 : 0,
    'minStockAlert': 0,
    'stockManagement': true,
    'unitId': 'u1',
    'unit': _pcs,
    'images': <String>[],
    'categoryIds': [_readyList.entries.firstWhere((e) => e.value.split(', ').contains(name)).key],
  };
}

/// The scanner's camera, seeing a picture from the photos' folder.
class _Camera extends MobileScannerPlatform {
  _Camera(this.photo);
  final String photo;

  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Widget buildCameraView() => Image.file(File('$_out/../products/$photo.jpg'), fit: BoxFit.cover);
  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async =>
      const MobileScannerViewAttributes(cameraDirection: CameraFacing.back, currentTorchMode: TorchState.off, size: Size(1080, 2400));
  @override
  Future<void> stop({bool force = false}) async {}
  @override
  Future<void> dispose() async {}
  @override
  Future<void> updateScanWindow(Rect? window) async {}
}

Map<String, Object?> _soldReport(RequestOptions o) {
  final base = salesReport()['data']! as Map<String, Object?>;
  final now = DateTime.now();
  final lastMonth = o.queryParameters['from'] == isoDay(DateTime(now.year, now.month - 1));
  final oneCustomer = o.queryParameters['partyId'] != null;
  Map<String, Object?> part(String label, num revenue, num profit, num of) => {'key': label, 'label': label, 'revenue': revenue, 'profit': profit, 'share': (revenue / of * 1000).round() / 10};
  Map<String, Object?> sold(String name, num quantity, int orders, num revenue, num profit, {num due = 0, bool service = false}) => {
        'itemId': name,
        'name': name,
        'quantity': quantity,
        'orders': orders,
        'revenue': revenue,
        'cost': revenue - profit,
        'profit': profit,
        'margin': (profit / revenue * 1000).round() / 10,
        'due': due,
        'isService': service,
      };
  Map<String, Object?> buyer(String name, int orders, num revenue, num profit, num due) => {'partyId': name, 'name': name, 'orders': orders, 'revenue': revenue, 'profit': profit, 'due': due};

  /// By day, or a week's days together, as the page asks.
  List<Map<String, Object?>> trend(List<Map<String, Object?>> days) {
    if (o.queryParameters['groupBy'] != 'week') return days;
    final weeks = <String, (num, num)>{};
    for (final d in days) {
      final day = DateTime.parse(d['key']! as String);
      final monday = isoDay(day.subtract(Duration(days: day.weekday - 1)));
      final (revenue, profit) = weeks[monday] ?? (0, 0);
      weeks[monday] = (revenue + (d['revenue']! as num), profit + (d['profit']! as num));
    }
    return [for (final MapEntry(:key, value: (revenue, profit)) in weeks.entries) {'key': key, 'label': key, 'revenue': revenue, 'profit': profit, 'orders': 40}];
  }

  if (oneCustomer) {
    return {
      ...base,
      'summary': {'revenue': 248000, 'cost': 221600, 'profit': 26400, 'margin': 10.6, 'orders': 9, 'avgOrderValue': 27555.5, 'itemsSold': 20, 'discount': 2200, 'tax': 0, 'due': 32000, 'returnsAmount': 0, 'returnsCount': 0, 'netRevenue': 248000},
      'deltas': {'revenue': 12.2, 'profit': 10.4, 'orders': 12.5},
      'trend': trend([
        for (final (i, revenue) in [0, 24500, 0, 0, 38900, 0, 0, 19500, 0, 24000, 0, 0, 19100, 0, 0, 112000, 0, 0, 10000].indexed)
          {'key': isoDay(DateTime(now.year, now.month, i + 1)), 'label': 'Dec ${i + 1}', 'revenue': revenue, 'profit': (revenue * 0.106).round(), 'orders': revenue > 0 ? 1 : 0},
      ]),
      'categories': [part('মোবাইল ফোন', 210000, 15500, 248000), part('হেডফোন ও ঘড়ি', 38000, 10900, 248000)],
      'paymentMethods': [part('bank_transfer', 148000, 15800, 248000), part('cash', 100000, 10600, 248000)],
      'products': [
        sold('Samsung Galaxy A36 (8/256)', 3, 3, 114000, 7500, due: 20000),
        sold('Redmi Note 14 (6/128)', 4, 3, 96000, 8000, due: 12000),
        sold('JBL Tune 520BT হেডফোন', 6, 2, 26000, 4500),
        sold('Oraimo Watch 5 Lite', 7, 2, 12000, 6400),
      ],
      'customers': [buyer('Dhaka Gadget House', 9, 248000, 26400, 32000)],
    };
  }
  return {
    ...base,
    'summary': lastMonth
        ? {'revenue': 1698500, 'cost': 1446900, 'profit': 251600, 'margin': 14.8, 'orders': 197, 'avgOrderValue': 8621.8, 'itemsSold': 602, 'discount': 27900, 'tax': 0, 'due': 12300, 'returnsAmount': 5200, 'returnsCount': 2, 'netRevenue': 1693300, 'services': 21300}
        : {'revenue': 1842000, 'cost': 1566250, 'profit': 275750, 'margin': 15.0, 'orders': 214, 'avgOrderValue': 8607.5, 'itemsSold': 659, 'discount': 30630, 'tax': 0, 'due': 46700, 'returnsAmount': 7350, 'returnsCount': 3, 'netRevenue': 1834650, 'services': 24000},
    'deltas': lastMonth ? {'revenue': 3.1, 'profit': 2.4, 'orders': 2.6} : {'revenue': 8.4, 'profit': 9.6, 'orders': 8.6},
    'statement': lastMonth
        ? {'sales': 1698500, 'returns': 5200, 'tax': 0, 'uncosted': 0, 'goodsCost': 1446900, 'grossProfit': 246400, 'expenses': 38650, 'netProfit': 207750, 'personal': 9000, 'loanRepaid': 0, 'left': 198750, 'categories': <Object>[]}
        : _monthStatement(),
    'trend': trend(_monthTrend()),
    'categories': [
      part('মোবাইল ফোন', 1408000, 115300, 1842000),
      part('হেডফোন ও ঘড়ি', 144700, 29000, 1842000),
      part('চার্জার ও পাওয়ার ব্যাংক', 142350, 31950, 1842000),
      part('কভার, গ্লাস, ক্যাবল', 122950, 75500, 1842000),
      part('সার্ভিস', 24000, 24000, 1842000),
    ],
    'paymentMethods': [
      part('cash', 994680, 148900, 1842000),
      part('bkash', 442080, 66200, 1842000),
      part('bank_transfer', 257880, 38600, 1842000),
      part('nagad', 147360, 22050, 1842000),
    ],
    'products': [
      sold('Samsung Galaxy A36 (8/256)', 11, 11, 418000, 27500, due: 14500),
      sold('Realme C75 (8/128)', 17, 16, 331330, 28730, due: 9700),
      sold('Redmi Note 14 (6/128)', 13, 12, 312000, 26000, due: 12000),
      sold('Vivo Y19s (6/128)', 11, 11, 183670, 16900),
      sold('Tecno Spark 40 (8/256)', 10, 10, 163000, 16170),
      sold('JBL Tune 520BT হেডফোন', 24, 22, 104000, 18000, due: 4900),
      sold('Xiaomi 20000mAh পাওয়ার ব্যাংক', 27, 25, 79650, 14850, due: 3600),
      sold('Anker 33W Charger', 38, 35, 62700, 17100),
      sold('টেম্পারড গ্লাস', 184, 121, 46000, 33120),
      sold('Type-C ডাটা ক্যাবল', 123, 88, 43050, 20910),
      sold('Oraimo Watch 5 Lite', 22, 20, 40700, 11000, due: 2000),
      sold('সিলিকন ব্যাক কভার', 113, 79, 33900, 21470),
      sold('টিভি মেরামত', 42, 42, 12600, 12600, service: true),
      sold('লেবার', 24, 24, 11400, 11400, service: true),
    ],
    'customers': [
      // The till's sales, under the name the server books them to.
      buyer('Cash Sale', 187, 1344600, 216250, 0),
      buyer('Dhaka Gadget House', 9, 248000, 26400, 32000),
      buyer('Karim Traders', 7, 126500, 15600, 0),
      buyer('Nusrat Jahan', 6, 68400, 9200, 5800),
      buyer('Sumon Ahmed', 5, 54500, 8300, 8900),
    ],
  };
}

/// The cash video: the owner's drawer since last night's count, right to the taka; then Rasel's, counted without seeing the figure, ৳৫০ short.
var _cashSaved = false;

/// Rasel has counted today too: what the owner sees afterwards.
var _cashRaselCounted = false;

Map<String, Object?> _cashClose(String id, String userId, String name, {required int daysAgo, required num expected, required num counted, required num kept, Map<String, int> notes = const {}, Map<String, num> parts = const {}, List<Object> others = const [], String? note}) => {
      'id': id,
      'userId': userId,
      'userName': name,
      'periodStart': _at(daysAgo + 1, 21, 10).toUtc().toIso8601String(),
      'closedAt': (daysAgo == 0 ? DateTime.now() : _at(daysAgo, 21, 10)).toUtc().toIso8601String(),
      'opening': 5000, 'sales': expected - 5000, 'received': 0, 'expenses': 0, 'refunds': 0, 'suppliers': 0,
      ...parts,
      'expected': expected,
      'counted': counted,
      'difference': counted - expected,
      'kept': kept,
      'handedOver': counted - kept,
      'notes': notes,
      'otherMethods': others,
      'note': note,
    };

const _cashParts = {'opening': 5000, 'sales': 64500, 'received': 12000, 'expenses': 2820, 'refunds': 350, 'suppliers': 20000};
const _cashElsewhere = [
  {'method': 'bkash', 'in': 41000, 'out': 0},
  {'method': 'nogod', 'in': 8500, 'out': 0},
];

/// ৳৫৮,৩৩০ note by note.
const _cashNotes = {'1000': 45, '500': 23, '100': 17, '50': 2, '20': 1, '10': 1};
Map<String, Object?> _cashToday() => _cashClose('cc9', 'm1', 'Rahim Uddin', daysAgo: 0, expected: 58330, counted: 58330, kept: 5000, notes: _cashNotes, parts: _cashParts, others: _cashElsewhere);
Map<String, Object?> _cashRasel() => _cashClose('cc8', 'm2', 'Rasel Ahmed', daysAgo: 0, expected: 23400, counted: 23350, kept: 2000, notes: const {'1000': 18, '500': 10, '100': 3, '50': 1}, parts: const {'opening': 2000, 'sales': 19900, 'received': 1500});

var _cashSeller = false;

List<Map<String, Object?>> _cashCloses() => [
      if (_cashSaved) _cashToday(),
      if (_cashRaselCounted) _cashRasel(),
      _cashClose('cc7', 'm1', 'Rahim Uddin', daysAgo: 1, expected: 47250, counted: 47250, kept: 5000),
      _cashClose('cc6', 'm2', 'Rasel Ahmed', daysAgo: 1, expected: 21900, counted: 21900, kept: 2000),
      _cashClose('cc5', 'm1', 'Rahim Uddin', daysAgo: 2, expected: 52600, counted: 52700, kept: 5000),
      _cashClose('cc4', 'm2', 'Rasel Ahmed', daysAgo: 2, expected: 18750, counted: 18730, kept: 2000),
    ];

/// Rasel sells: his own count, and not what should be in the drawer.
final _seller = StoreContext(
  id: 's1',
  name: 'রহমান মোবাইল হাউস',
  role: 'seller',
  memberId: 'm2',
  permissions: const {
    'parties': ['create', 'update', 'read'], 'categories': ['create', 'update', 'read'], 'units': ['create', 'update', 'read'], 'items': ['create', 'read'], 'sales': ['create', 'read'],
    'warranty': ['create', 'update', 'read'], 'payment': ['create', 'read'], 'expenses': ['create', 'read'], 'notifications': ['read'],
  },
  viewPurchasePrice: false,
  manageAllSales: false,
  itemSettings: _shop.itemSettings,
  modules: _shop.modules,
  shopProfile: _shop.shopProfile,
);

/// The services the add-item video makes: one with a set charge, one charged by the job.
const _repair = {
  'id': 'd22',
  'name': 'টিভি মেরামত',
  'type': 'service',
  'status': 'active',
  'salePrice': 300,
  'stockManagement': false,
  'images': <String>[],
};
const _labour = {
  'id': 'd23',
  'name': 'লেবার',
  'type': 'service',
  'status': 'active',
  'salePrice': 0,
  'stockManagement': false,
  'images': <String>[],
};
const _fridge = {
  'id': 'd24',
  'name': 'Walton ফ্রিজ 252L',
  'itemCode': '8901024',
  'type': 'product',
  'status': 'active',
  'salePrice': 45000,
  'purchasePrice': 38000,
  'currentStock': 6,
  'minStockAlert': 2,
  'stockManagement': true,
  'emiAllowed': true,
  'unitId': 'u1',
  'unit': _pcs,
  'images': <String>[],
};

/// Rafiq's installment was taken in the installments video.
var _kistiTaken = false;

/// The installments video's SMS settings have the installment reminder.
var _kistiSms = false;

/// A running plan as `GET /modules/installments` lists it.
Map<String, Object?> _kistiPlan(String id, String party, String memo, String frequency, double each, int count, int paidCount,
    {double late = 0, double today = 0, double part = 0, required DateTime next}) {
  final financed = each * count;
  final paid = each * paidCount + part;
  return {
    'id': id,
    'saleId': 's$id',
    'invoiceNumber': memo,
    'partyId': 'p$id',
    'partyName': party,
    'frequency': frequency,
    'monthly': each,
    'months': count,
    'financed': financed,
    'paid': paid,
    'status': 'active',
    'late': late,
    'left': financed - paid,
    'paidCount': paidCount,
    'next': next.toIso8601String(),
    'nextAmount': late > 0 ? each - part : each,
    'dueToday': today,
    'isLate': late > 0,
  };
}

List<Map<String, Object?>> _kistiPlans() {
  final now = DateTime.now();
  final day = DateTime(now.year, now.month, now.day, 12);
  return [
    _kistiPlan('k4', 'Mitu Akter', 'INV-1021', 'monthly', 4000, 12, 3, late: 6500, part: 1500, next: day.subtract(const Duration(days: 38))),
    _kistiPlan('k5', 'Jahid Hossain', 'INV-1029', 'every-15', 2000, 10, 4, late: 2000, next: day.subtract(const Duration(days: 3))),
    if (_kistiTaken)
      _kistiPlan('k2', 'Rafiq Hasan', 'INV-1032', 'monthly', 5834, 6, 3, next: day.add(const Duration(days: 30)))
    else
      _kistiPlan('k2', 'Rafiq Hasan', 'INV-1032', 'monthly', 5834, 6, 2, today: 5834, next: day),
    _kistiPlan('k3', 'Sumon Ahmed', 'INV-1036', 'weekly', 1250, 24, 10, today: 1250, next: day),
    _kistiPlan('k1', 'Nusrat Jahan', 'INV-A-125', 'monthly', 6417, 6, 0, next: day.add(const Duration(days: 31))),
  ];
}

/// Mitu's card: three paid, the fourth part paid and late, the fifth late, the rest to come.
List<Map<String, Object?>> _kistiRows() {
  final now = DateTime.now();
  DateTime month(int back) => DateTime(now.year, now.month - back, 10, 12);
  return [
    for (var no = 1; no <= 12; no++)
      {
        'no': no,
        'date': month(5 - no).toIso8601String(),
        'amount': 4000,
        'paid': no <= 3 ? 4000 : (no == 4 ? 1500 : 0),
        'paidOn': no <= 3 ? month(5 - no).subtract(Duration(days: no == 3 ? -2 : 1)).toIso8601String() : null,
        'state': no <= 3 ? 'paid' : (no <= 5 ? 'late' : 'upcoming'),
      },
  ];
}

/// The memo video: its list, and Nusrat's memo (cancelled once the video cancels it).
var _memoVideo = false;
var _memoCancelled = false;

List<Map<String, Object?>> _memoSales() {
  final now = DateTime.now();
  return [
    for (final (i, number, party, partyId, hours, total, paid, status, items) in [
      (1, 'INV-1052', 'Karim Traders', 'p1', 1, 24500, 24500, 'paid', 3),
      (2, 'INV-1051', _bn.walkInCustomer, null, 2, 1300, 1300, 'paid', 2),
      (3, 'INV-1050', 'Nusrat Jahan', 'p2', 3, 26000, 20000, 'partial', 3),
      (4, 'INV-1049', 'Sumon Ahmed', 'p5', 5, 8900, 0, 'unpaid', 2),
      (5, 'INV-1048', 'Rahman Mobile Center', 'p4x', 7, 62000, 62000, 'paid', 6),
      (6, 'INV-1046', 'Dhaka Gadget House', 'p3', 26, 112000, 80000, 'partial', 9),
      (7, 'INV-1045', 'Farhana Akter', 'p8', 29, 3200, 3200, 'paid', 1),
    ])
      {
        'id': i == 3 ? 'sm1' : 'sm$i$i',
        'invoiceNumber': number,
        'invoiceDate': now.subtract(Duration(hours: hours)).toIso8601String(),
        'createdAt': now.subtract(Duration(hours: hours)).toIso8601String(),
        'partyName': party,
        'partyId': partyId,
        'total': total,
        'receivedAmount': paid,
        'dueAmount': total - paid,
        'due': total - paid,
        'paymentStatus': status,
        'status': i == 3 && _memoCancelled ? 'cancelled' : 'completed',
        'itemCount': items,
        'paymentMethod': i.isEven ? 'bkash' : 'cash',
      },
    {
      'id': 'smd',
      'invoiceNumber': 'INV-1053',
      'invoiceDate': now.subtract(const Duration(minutes: 20)).toIso8601String(),
      'createdAt': now.subtract(const Duration(minutes: 20)).toIso8601String(),
      'partyName': 'Mitu Akter',
      'partyId': 'pk4',
      'total': 4500,
      'receivedAmount': 0,
      'dueAmount': 4500,
      'due': 4500,
      'paymentStatus': 'unpaid',
      'status': 'draft',
      'itemCount': 1,
    },
  ];
}

/// `GET /sales` for the memo video: searched, and filtered as the server does.
List<Map<String, Object?>> _memoList(RequestOptions o) {
  final q = o.queryParameters;
  final search = (q['search'] ?? '').toString().toLowerCase();
  final status = q['status']?.toString();
  return [
    for (final row in byPayment(_memoSales(), o))
      if ((search.isEmpty || '${row['invoiceNumber']} ${row['partyName']}'.toLowerCase().contains(search)) &&
          (status == null || status.isEmpty ? row['status'] != 'draft' : row['status'] == status))
        row,
  ];
}

Map<String, Object?> _memoDetail() {
  final made = _stockVideo ? _at(0, 16, 25) : DateTime.now().subtract(const Duration(hours: 3));
  return {
    'id': 'sm1',
    'invoiceNumber': 'INV-1050',
    'invoiceDate': made.toIso8601String(),
    'createdAt': made.toIso8601String(),
    'partyId': 'p2',
    'partyName': 'Nusrat Jahan',
    'customerPhone': '01819-556677',
    'subtotal': 26650,
    'discount': 650,
    'total': 26000,
    'receivedAmount': 20000,
    'due': _memoCancelled ? 0 : 6000,
    'status': _memoCancelled ? 'cancelled' : 'completed',
    'paymentStatus': 'partial',
    'paymentMethod': 'cash',
    'profit': 2660,
    'items': [
      {'id': 'l1', 'itemId': 'd4', 'itemName': 'Redmi Note 14 (6/128)', 'quantity': 1, 'price': 24500, 'total': 24500, 'serialNo': '864213057712349', 'warrantyLabel': '১ বছর', 'unit': 'পিস'},
      {'id': 'l2', 'itemId': 'd1', 'itemName': 'Anker 33W Charger', 'quantity': 1, 'price': 1650, 'total': 1650, 'unit': 'পিস'},
      {'id': 'l3', 'itemId': 'd11', 'itemName': 'টেম্পারড গ্লাস', 'quantity': 2, 'price': 250, 'total': 500, 'unit': 'পিস'},
    ],
    'payments': [
      {'id': 'pm1', 'amount': 5000, 'paymentAmount': 5000, 'paymentMethod': 'bkash', 'paymentDate': made.add(const Duration(hours: 2)).toIso8601String(), 'receiptNo': 'RCPT-298'},
    ],
    'history': [
      {'action': 'created', 'userName': 'Rahim Uddin', 'at': made.toIso8601String()},
      {
        'action': 'edited',
        'userName': 'Rahim Uddin',
        'at': made.add(const Duration(minutes: 10)).toIso8601String(),
        'changes': [
          {'field': 'discount', 'from': 0, 'to': 650},
        ],
      },
      if (_memoCancelled) {'action': 'cancelled', 'userName': 'Rahim Uddin', 'at': DateTime.now().toIso8601String(), 'reason': 'কাস্টমার মত বদলেছেন'},
    ],
    if (_memoCancelled) ...{'cancelRefund': 20000, 'cancelRefundMethod': 'cash'},
  };
}

/// The sales-return video: the returns so far, Karim's memo to take back from, and the exchange once saved.
var _returnVideo = false;
var _returnSaved = false;

List<Map<String, Object?>> _returnRows() {
  final now = DateTime.now();
  return [
    if (_returnSaved)
      {
        'id': 'sr9',
        'returnDate': now.toIso8601String(),
        'totalRefundAmount': 4500,
        'type': 'exchange',
        'status': 'completed',
        'sale': {'id': 'sm44', 'invoiceNumber': 'INV-1044', 'partyName': 'Karim Traders'},
        'items': [<String, Object?>{}],
      },
    {
      'id': 'sr2',
      'returnDate': now.subtract(const Duration(days: 1)).toIso8601String(),
      'totalRefundAmount': 1650,
      'type': 'refund',
      'status': 'completed',
      'sale': {'id': 'sa1', 'invoiceNumber': 'INV-1041', 'partyName': 'Farhana Akter'},
      'items': [<String, Object?>{}],
    },
    {
      'id': 'sr1',
      'returnDate': now.subtract(const Duration(days: 3)).toIso8601String(),
      'totalRefundAmount': 1200,
      'type': 'refund',
      'status': 'completed',
      'sale': {'id': 'sa9', 'invoiceNumber': 'INV-1033', 'partyName': _bn.walkInCustomer},
      'items': [<String, Object?>{}, <String, Object?>{}],
    },
  ];
}

Map<String, Object?> _returnable() => {
      'id': 'sm44',
      'invoiceNumber': 'INV-1044',
      'saleDate': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
      'partyId': 'p1',
      'partyName': 'Karim Traders',
      'total': 9050,
      'items': [
        {'saleItemId': 'si1', 'itemId': 'd2', 'itemName': 'JBL Tune 520BT হেডফোন', 'price': 4500, 'soldQty': 1, 'returnableQty': 1, 'unit': 'পিস', 'serialNo': ''},
        {'saleItemId': 'si2', 'itemId': 'd1', 'itemName': 'Anker 33W Charger', 'price': 1650, 'soldQty': 2, 'returnableQty': 2, 'unit': 'পিস', 'serialNo': ''},
        {'saleItemId': 'si3', 'itemId': 'd11', 'itemName': 'টেম্পারড গ্লাস', 'price': 250, 'soldQty': 5, 'returnableQty': 3, 'unit': 'পিস', 'serialNo': ''},
      ],
    };

Map<String, Object?> _returnDetail() {
  final now = DateTime.now();
  return {
    'id': 'sr9',
    'returnDate': now.toIso8601String(),
    'type': 'exchange',
    'refundMode': 'goods',
    'status': 'completed',
    'totalRefundAmount': 4500,
    'exchangeDifference': 1400,
    'reason': 'হেডফোনের এক পাশে শব্দ নেই',
    'sale': {'id': 'sm44', 'invoiceNumber': 'INV-1044', 'partyName': 'Karim Traders', 'partyId': 'p1'},
    'items': [
      {
        'id': 'ri1',
        'itemName': 'JBL Tune 520BT হেডফোন',
        'quantity': 1,
        'unitPrice': 4500,
        'refundAmount': 4500,
        'condition': 'defective',
        'item': {'id': 'd2', 'name': 'JBL Tune 520BT হেডফোন'},
      },
    ],
    'exchangeSale': {
      'id': 'sx1',
      'invoiceNumber': 'INV-1054',
      'invoiceDate': now.toIso8601String(),
      'kind': 'exchange',
      'subtotal': 5900,
      'discount': 0,
      'total': 5900,
      'receivedAmount': 1400,
      'paymentStatus': 'paid',
      'paymentMethod': 'cash',
      'items': [
        {'id': 'x1', 'itemId': 'd10', 'itemName': 'Xiaomi 20000mAh পাওয়ার ব্যাংক', 'quantity': 2, 'price': 2950, 'total': 5900, 'unit': 'পিস'},
      ],
    },
  };
}

/// The supplier-return video: two power banks go back for money off the account, then a phone for another one.
var _supplierVideo = false;

/// 1: the power banks are written, 2: the phone too, 3: its replacement came.
var _supplierStep = 0;

const _redmiSerials = ['864213057718842', '864213057718859'];

Map<String, Object?> _supplierBill() => {'id': 'pu3', 'referenceNumber': 'PUR-223', 'partyName': 'Smart Tech Distribution', 'partyId': 'p4'};

Map<String, Object?> _phoneBack() => {
      'id': 'pr9',
      'returnDate': DateTime.now().toIso8601String(),
      'type': 'replacement',
      'status': _supplierStep == 3 ? 'replaced' : 'awaiting_replacement',
      'totalRefundAmount': 0,
      'reason': 'ডিসপ্লেতে দাগ',
      'sentAt': DateTime.now().toIso8601String(),
      'expectedAt': DateTime.now().add(const Duration(days: 7)).toIso8601String(),
      'replacementPurchaseId': _supplierStep == 3 ? 'pu12' : null,
      'purchase': _supplierBill(),
      'items': [
        {
          'id': 'rl9',
          'itemId': 'd4',
          'itemName': 'Redmi Note 14 (6/128)',
          'quantity': 1,
          'refundAmount': 0,
          'serialNo': _redmiSerials.first,
          'item': {'id': 'd4', 'name': 'Redmi Note 14 (6/128)'},
        },
      ],
    };

List<Map<String, Object?>> _supplierReturns() {
  Map<String, Object?> row(String id, int daysAgo, num amount, Map<String, Object?> purchase) => {
        'id': id,
        'returnDate': DateTime.now().subtract(Duration(days: daysAgo)).toIso8601String(),
        'totalRefundAmount': amount,
        'type': 'refund',
        'status': 'completed',
        'purchase': purchase,
        'items': [<String, Object?>{}],
      };
  return [
    if (_supplierStep > 1) _phoneBack(),
    if (_supplierStep > 0) row('pr8', 0, 4800, _supplierBill()),
    row('pr2', 9, 3600, {'id': 'pu6', 'referenceNumber': 'PUR-214', 'partyName': 'Dhaka Mobile Wholesale'}),
    row('pr1', 16, 1250, {'id': 'pu5', 'referenceNumber': 'PUR-209', 'partyName': 'Global Accessories Ltd'}),
  ];
}

/// The bill the goods came on (৳৯৮,০০০, three days ago).
Map<String, Object?> _supplierReturnable() => {
      ..._supplierBill(),
      'purchaseDate': DateTime.now().subtract(const Duration(days: 3)).toIso8601String(),
      'total': 98000,
      'items': [
        for (final (id, name, price, bought, back, serials) in [
          ('d10', 'Xiaomi 20000mAh পাওয়ার ব্যাংক', 2400, 12, _supplierStep > 0 ? 2 : 0, null),
          ('d4', 'Redmi Note 14 (6/128)', 22000, 2, _supplierStep > 1 ? 1 : 0, _redmiSerials.skip(_supplierStep > 1 ? 1 : 0).join(',')),
          ('d2', 'JBL Tune 520BT হেডফোন', 3600, 4, 0, null),
          ('d1', 'Anker 33W Charger', 1200, 6, 0, null),
          ('d8', 'Type-C ডাটা ক্যাবল', 180, 20, 0, null),
        ])
          {'itemId': id, 'itemName': name, 'price': price, 'unit': 'পিস', 'purchasedQty': bought, 'returnedQty': back, 'returnableQty': bought - back, 'serialNo': serials},
      ],
    };

/// The phone while it is at the supplier, as the warranty page reads it.
Map<String, Object?> _phoneAtSupplier() => {
      'id': 'pr9:rl9',
      'source': 'return',
      'status': 'sent',
      'purchaseReturnId': 'pr9',
      'supplierPartyId': 'p4',
      'supplierName': 'Smart Tech Distribution',
      'referenceNumber': 'PUR-223',
      'itemId': 'd4',
      'itemName': 'Redmi Note 14 (6/128)',
      'quantity': 1,
      'receivedQty': 0,
      'serialNo': _redmiSerials.first,
      'serialTracked': true,
      'issue': 'ডিসপ্লেতে দাগ',
      'sentAt': DateTime.now().toIso8601String(),
      'since': DateTime.now().toIso8601String(),
      'expectedAt': DateTime.now().add(const Duration(days: 7)).toIso8601String(),
      'overdue': false,
      'daysOverdue': 0,
      'canReceive': true,
      'canSettle': true,
      'creditAmount': 0,
      'canSendToSupplier': false,
    };

/// The repair's memos, as its page lists them (a service moves no stock).
List<Map<String, Object?>> _repairMemos() => [
      for (final (i, number, party, hours, amount) in [
        (1, 'INV-A-131', 'Karim Traders', 2, 300),
        (2, 'INV-A-128', 'Walk-in customer', 26, 350),
        (3, 'INV-A-122', 'Nusrat Jahan', 50, 300),
      ])
        {
          'id': 'm$i',
          'type': 'sale',
          'referenceId': 'sa$i',
          'referenceNumber': number,
          'partyName': party,
          'createdAt': DateTime.now().subtract(Duration(hours: hours)).toIso8601String(),
          'change': -1,
          'amount': amount,
        },
    ];

/// What the shop paid its suppliers (the payments list's "দিয়েছি").
List<Map<String, Object?>> _paymentsOut() => [
      for (final (i, id, name, amount, method) in [(1, 'p4', 'Smart Tech Distribution', 100000, 'bank_transfer'), (2, 'p6', 'Global Accessories Ltd', 30000, 'cash')])
        {
          'id': 'po$i',
          'type': 'OUT',
          'partyId': id,
          'party': {'id': id, 'name': name},
          'partyName': name,
          'amount': amount,
          'paymentMethod': method,
          'receiptNo': 'PAY-${304 + i}',
          'paymentDate': DateTime.now().subtract(Duration(days: i * 2)).toIso8601String(),
        },
    ];

/// The purchase video's bill, at the top of the list once it is saved.
var _purchaseSaved = false;
Object _purchases(RequestOptions o) {
  if (o.method == 'POST') {
    _purchaseSaved = true;
    return {'data': {'id': 'pu9', 'referenceNumber': 'ST-2041'}};
  }
  return page([
    if (_purchaseSaved)
      {
        'id': 'pu9',
        'referenceNumber': 'ST-2041',
        'invoiceDate': DateTime.now().toIso8601String(),
        'partyName': 'Smart Tech Distribution',
        'total': 8000,
        'paidAmount': 5000,
        'due': 3000,
        'paymentStatus': 'partial',
        'status': 'received',
        'itemCount': 2,
      },
    ...byPayment(purchases(), o),
  ]);
}

/// Items one video adds to the demo shop's list (set at the start of its test).
var _extraItems = <Map<String, Object?>>[];

class _Catalog extends CatalogController {
  @override
  CatalogState build() => CatalogState(
        items: [
          if (_ticked case final ticked?) for (final name in ticked) _fromList(name) else ..._items(),
          for (final item in _extraItems)
            if (item['id'] == 'd21') {...item, 'currentStock': _cableLeft} else if (_restockVideo) {...item, 'currentStock': _restockStock[item['id']]![_purchaseSaved ? 1 : 0]} else item,
        ].map((item) => Item.fromJson(_pictured(item) as Map<String, dynamic>)).toList(),
        units: _units().map(Unit.fromJson).toList(),
        categories: [for (final (i, (id, name)) in _categories.indexed) Category(id: id, name: name, sortOrder: i)],
        loaded: true,
        lastSyncedAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );

  /// The demo shop's list stays as it is (a sale syncs the catalog afterwards).
  @override
  Future<void> sync({bool full = false}) async {
    if (_restockVideo || _dozenAdded || _categories.isNotEmpty || _ticked != null) state = build(); // the goods bought are in, or the new unit or category
  }
}

/// Signed in to that shop (the other pages take its name from here).
class _Owner extends FakeSession {
  @override
  SessionState build() => super.build().copyWith(stores: [StoreSummary(id: _shop.id, name: _shop.name, role: _shop.role)]);
}

/// A phone shop: serials and warranty on, none of a pharmacy's or grocer's extras.
final _shop = StoreContext(
  id: 's1',
  name: 'রহমান মোবাইল হাউস',
  role: 'owner',
  memberId: 'm1',
  permissions: ownerPermissions(),
  viewPurchasePrice: true,
  manageAllSales: true,
  itemSettings: ItemSettings.fromJson({
    'taxRate': false,
    'warranty': {'enabled': true},
  }),
  modules: const {'serial', 'warranty', 'dualUnit', 'variants', 'emi', 'barcodeLabel', 'quickSale', 'photoSearch'},
  installmentSettings: const InstallmentSettings(kinds: {'daily': true, 'weekly': true, 'every-15': true, 'monthly': true}, months: [1, 3, 6, 12]),
  // Chosen, so Home shows the shop's day rather than "what kind of shop?".
  shopProfile: const ShopProfile(type: ShopTypeId.electronics),
);

Map<String, Object Function(RequestOptions)> _routes() => {
      ...routes(),
      '/items': (_) => page(_items()),
      '/items/count': (_) => {'data': {'count': 12}},
      '/items/stock-value': (_) => {
            'data': {'value': [for (final i in _ticked == null ? _items() : _ticked!.map(_fromList)) (i['currentStock']! as num) * (i['purchasePrice']! as num)].fold<num>(0, (a, b) => a + b)},
          },
      '/items/d1': (_) => {'data': _charger()},
      '/items/d1/transactions': (_) => {'data': _chargerMoves()},
      '/items/d1/stock-adjustments': (_) {
        _stockReduced = true;
        return {'data': _charger()};
      },
      for (final item in [_earphone, _cable, _labour]) ...{
        '/items/${item['id']}': (_) => {'data': item == _cable ? {..._cable, 'currentStock': _cableLeft} : item},
        '/items/${item['id']}/transactions': (_) => {'data': <Object>[]},
      },
      '/items/d22': (_) => {'data': _repair},
      '/items/d22/transactions': (_) => {'data': _repairMemos()},
      // Today, with the repairs and labour in it (Home's "সার্ভিস ৳…").
      '/sales/summary': (_) => {
            'data': {'totalSalesAmount': 236350, 'receivedAmount': 190650, 'balance': 45700, 'totalCount': 8, 'profit': 31200, 'serviceAmount': 1250},
          },
      '/categories': (o) {
        if (o.method == 'POST') _categories = [..._categories, ('k5', (o.data as Map)['name'] as String)];
        return {'data': {'id': 'k5', 'name': 'স্মার্ট ওয়াচ'}};
      },
      '/setup/presets': (o) {
        final keys = {for (final MapEntry(key: category, value: names) in _readyList.entries) for (final name in names.split(', ')) 'electronics:$name': (name, category)};
        if (o.method == 'POST') {
          _ticked = [for (final key in (o.data as Map)['keys'] as List) keys[key]!.$1];
          _categories = [for (final kind in {for (final key in (o.data as Map)['keys'] as List) keys[key]!.$2}) (kind, kind)];
          return {'data': {'created': _ticked!.length}};
        }
        return {
          'data': {
            'type': 'electronics',
            'items': [for (final MapEntry(:key, value: (name, category)) in keys.entries) {'key': key, 'name': name, 'unit': 'পিস', 'category': category, 'exists': _ticked?.contains(name) ?? false}],
          },
        };
      },
      for (final name in ['পাওয়ার ব্যাংক 20000mAh']) ...{
        '/items/${_listId(name)}': (o) {
          if (o.method != 'GET') _bankPriced = true;
          return {'data': _fromList(name)};
        },
        '/items/${_listId(name)}/transactions': (_) => {'data': <Object>[]},
      },
      '/units': (o) {
        if (o.method == 'POST') _dozenAdded = true;
        return o.method == 'POST' ? {'data': _dozen} : {'data': _units()};
      },
      // The supplier the purchase video buys from, with the new bill on its page.
      '/parties/p4': (_) => {
            'data': {'id': 'p4', 'name': 'Smart Tech Distribution', 'type': 'supplier', 'contactInfo': {'phone': '01555-123456', 'address': 'Patuatuli, Dhaka'}, 'balance': _supplierVideo ? (_supplierStep > 0 ? -179200 : -184000) : -89000},
          },
      '/parties/p4/transactions': (_) => {
            'data': [
              if (_supplierVideo) ...[
                {'id': 'pu1', 'type': 'purchase', 'reference': 'PUR-221', 'date': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(), 'amount': 186000, 'status': 'partial'},
                {'id': 'pu3', 'type': 'purchase', 'reference': 'PUR-223', 'date': DateTime.now().subtract(const Duration(days: 3)).toIso8601String(), 'amount': 98000, 'status': 'unpaid'},
                {'id': 'pay2', 'type': 'payment', 'reference': 'PAY-305', 'date': DateTime.now().subtract(const Duration(days: 4)).toIso8601String(), 'amount': 100000},
              ] else ...[
                {'id': 'pu9', 'type': 'purchase', 'reference': 'ST-2041', 'date': DateTime.now().subtract(const Duration(minutes: 2)).toIso8601String(), 'amount': 8000, 'status': 'partial'},
                {'id': 'pu1', 'type': 'purchase', 'reference': 'PUR-221', 'date': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(), 'amount': 186000, 'status': 'partial'},
                {'id': 'pay2', 'type': 'payment', 'reference': 'PAY-305', 'date': DateTime.now().subtract(const Duration(days: 3)).toIso8601String(), 'amount': 100000},
              ],
            ],
          },
      // Money in from customers, or out to suppliers, as the server splits them.
      '/payments': (o) => page(o.queryParameters['type'] == 'OUT' ? _paymentsOut() : payments()),
      '/payments/summary': (o) => {
            'data': o.queryParameters['type'] == 'OUT' ? {'totalAmount': 130000, 'count': 2} : {'totalAmount': 111500, 'count': 4},
          },
      // Dhaka Gadget House's two unpaid memos (৳৩২,০০০ in all), for a payment to settle.
      '/parties/p3/due-invoices': (_) => {
            'data': [
              {'id': 'sa7', 'invoiceNumber': 'INV-1047', 'date': DateTime.now().subtract(const Duration(days: 3)).toIso8601String(), 'total': 112000, 'receivedAmount': 92000, 'due': 20000},
              {'id': 'sa12', 'invoiceNumber': 'INV-1051', 'date': DateTime.now().subtract(const Duration(hours: 5)).toIso8601String(), 'total': 12000, 'receivedAmount': 0, 'due': 12000},
            ],
          },
      // A customer's returns and warranty claims (none for the demo customers);
      // the sales-return video's own list, its memo and the exchange it saves.
      '/sales-returns': (o) {
        if (o.method == 'POST') {
          _returnSaved = true;
          return {'data': {'id': 'sr9', 'exchangeSaleId': 'sx1', 'exchangeDifference': 1400}};
        }
        return page(_returnVideo ? _returnRows() : <Object>[]);
      },
      '/sales-returns/summary': (_) => {
            'data': {'totalRefund': _returnSaved ? 7350 : 2850, 'totalCount': _returnSaved ? 3 : 2},
          },
      '/sales-returns/sr9': (_) => {'data': _returnDetail()},
      '/sales/returnable/lookup': (_) => {'data': _returnable()},
      // Goods back to the supplier, for money or for another one.
      '/purchases/returnable/lookup': (_) => {'data': _supplierReturnable()},
      '/purchase-returns': (o) {
        if (o.method == 'POST') {
          _supplierStep++;
          return (201, {'data': {'id': _supplierStep == 1 ? 'pr8' : 'pr9'}});
        }
        return page([
          for (final row in _supplierReturns())
            if (o.queryParameters['status'] == null || row['status'] == o.queryParameters['status']) row,
        ]);
      },
      '/purchase-returns/summary': (_) => {
            'data': {'totalRefund': _supplierStep > 0 ? 9650 : 4850, 'totalCount': _supplierReturns().length},
          },
      '/purchase-returns/pr9': (_) => {'data': _phoneBack()},
      '/warranty/stock': (_) => page([if (_supplierStep == 2) _phoneAtSupplier()]),
      '/warranty/stock/settle': (_) {
        _supplierStep = 3;
        return (201, {'data': {'promotedClaims': 0}});
      },
      '/warranty/claims': (_) => page(<Object>[]),
      // Customers or suppliers, as the server splits them.
      '/parties': (o) => page([
            for (final p in parties())
              if (o.queryParameters['type'] == null || p['type'] == o.queryParameters['type']) p,
          ]),
      '/purchases': _purchases,
      '/purchases/pu9': (_) => {
            'data': {
              'id': 'pu9',
              'referenceNumber': 'ST-2041',
              'invoiceDate': DateTime.now().toIso8601String(),
              'createdAt': DateTime.now().toIso8601String(),
              'partyId': 'p4',
              'partyName': 'Smart Tech Distribution',
              'subtotal': 8000,
              'discount': 0,
              'total': 8000,
              'paidAmount': 5000,
              'paymentMethod': 'cash',
              'due': 3000,
              'status': 'received',
              'paymentStatus': 'partial',
              'itemCount': 2,
              'items': [
                {'id': 'l1', 'itemId': 'd20', 'itemName': 'Oraimo Earphone', 'quantity': 10, 'costPrice': 300, 'total': 3000, 'unit': _pcs},
                {'id': 'l2', 'itemId': 'd21', 'itemName': 'Hoco Type-C ক্যাবল', 'quantity': 5, 'costPrice': 1000, 'total': 5000, 'unit': _box, 'secondaryUnit': _pcs, 'conversionRate': 10, 'useSecondaryUnit': false},
              ],
            },
          },
      // The bill of the supplier-return video.
      '/purchases/pu3': (_) => {
            'data': {
              ..._supplierBill(),
              'invoiceDate': DateTime.now().subtract(const Duration(days: 3)).toIso8601String(),
              'createdAt': DateTime.now().subtract(const Duration(days: 3)).toIso8601String(),
              'subtotal': 98000,
              'discount': 0,
              'total': 98000,
              'paidAmount': 0,
              'due': 98000,
              'status': 'received',
              'paymentStatus': 'unpaid',
              'itemCount': 5,
              'items': [
                for (final (i, line) in (_supplierReturnable()['items']! as List<Map<String, Object?>>).indexed)
                  {
                    'id': 'bl$i',
                    'itemId': line['itemId'],
                    'itemName': line['itemName'],
                    'quantity': line['purchasedQty'],
                    'costPrice': line['price'],
                    'total': (line['purchasedQty']! as num) * (line['price']! as num),
                    'unit': _pcs,
                    'serialNo': line['serialNo'] == null ? null : _redmiSerials.join(','),
                  },
              ],
            },
          },
      '/purchases/summary': (_) => {
            'data': _purchaseSaved
                ? {'totalAmount': 398700, 'paidAmount': 211700, 'balance': 187000, 'totalCount': 5}
                : {'totalAmount': 390700, 'paidAmount': 206700, 'balance': 184000, 'totalCount': 4},
          },
      // The shop's expenses, and the month's account they come off.
      '/expenses': (o) {
        if (o.method == 'POST') {
          _expensesSaved++;
          return (201, {'data': {'ok': true}});
        }
        final personal = o.queryParameters['personal'], category = o.queryParameters['category'];
        return page([
          for (final e in _spending())
            if ((personal == null || '${e['personal']}' == personal) && (category == null || e['category'] == category)) e,
        ]);
      },
      '/expenses/summary': (_) => {'data': _spendingSummary()},
      '/expenses/categories': (_) => {
            'data': [
              {'category': 'tea_and_cigarette', 'personal': false, 'count': 9},
              {'category': 'transportation', 'personal': false, 'count': 6},
              {'category': 'household', 'personal': true, 'count': 4},
            ],
          },
      '/expenses/x5': (_) => {'data': _spending().firstWhere((e) => e['id'] == 'x5')},
      if (_expenseVideo) ...{
        '/reports/sales': (_) {
          final report = salesReport()['data']! as Map<String, Object?>;
          return {
            'data': {
              ...report,
              'summary': {
                ...report['summary']! as Map<String, Object?>,
                'revenue': 1842000, 'cost': 1566250, 'profit': 275750, 'margin': 15.0, 'orders': 214, 'avgOrderValue': 8607.5, 'returnsAmount': 7350, 'returnsCount': 3, 'netRevenue': 1834650,
              },
              'statement': _monthStatement(),
              'trend': _monthTrend(),
            },
          };
        },
        '/reports/profit': (_) => {'data': {'statement': _monthStatement()}},
      },
      if (_reportVideo) ...{
        '/reports/sales': (o) => {'data': _soldReport(o)},
        '/reports/filter-options': (_) => {
              'data': {
                'customers': [for (final (id, name) in [('p3', 'Dhaka Gadget House'), ('p1', 'Karim Traders'), ('p2', 'Nusrat Jahan'), ('p5', 'Sumon Ahmed')]) {'id': id, 'name': name}],
                'categories': [for (final (id, name) in [('c1', 'মোবাইল ফোন'), ('c2', 'হেডফোন ও ঘড়ি'), ('c3', 'চার্জার ও পাওয়ার ব্যাংক'), ('c4', 'কভার, গ্লাস, ক্যাবল')]) {'id': id, 'name': name}],
              },
            },
      },
      '/cash-close/current': (_) => {
            'data': _cashSeller
                ? {'periodStart': _at(1, 21, 10).toUtc().toIso8601String(), 'first': false, 'opening': 2000, 'blind': true, 'lastClose': _cashCloses().firstWhere((c) => c['userId'] == 'm2')}
                : {
                    'periodStart': _at(1, 21, 10).toUtc().toIso8601String(),
                    'first': false,
                    'blind': false,
                    // Just counted: what was kept is all there is.
                    if (_cashSaved) ...{for (final part in _cashParts.keys) part: part == 'opening' ? 5000 : 0} else ..._cashParts,
                    'expected': _cashSaved ? 5000 : 58330,
                    'otherMethods': _cashSaved ? const <Object>[] : _cashElsewhere,
                    'lastClose': _cashCloses().firstWhere((c) => c['userId'] == 'm1'),
                  },
          },
      '/cash-close/people': (_) => {
            'data': {
              'people': [
                {'userId': 'm1', 'name': 'Rahim Uddin', 'role': 'owner', 'first': false, 'expected': _cashSaved ? 5000 : 58330, 'lastClose': _cashCloses().firstWhere((c) => c['userId'] == 'm1')},
                {'userId': 'm2', 'name': 'Rasel Ahmed', 'role': 'seller', 'first': false, 'expected': _cashRaselCounted ? 2000 : 23400, 'lastClose': _cashCloses().firstWhere((c) => c['userId'] == 'm2')},
              ],
              'expectedNow': (_cashSaved ? 5000 : 58330) + (_cashRaselCounted ? 2000 : 23400),
            },
          },
      '/cash-close': (o) {
        if (o.method != 'GET') {
          _cashSaved = true;
          return (201, {'data': _cashSeller ? _cashRasel() : _cashToday()});
        }
        final of = _cashSeller ? 'm2' : o.queryParameters['userId']; // a seller gets his own
        return page([for (final c in _cashCloses()) if (of == null || c['userId'] == of) c]);
      },
      '/cash-close/cc9': (_) => {'data': _cashToday()},
      '/cash-close/cc8': (_) => {'data': _cashRasel()},
      // What the phone is told of, and the wait before "stock is low".
      '/notifications/preferences': (_) => {
            'data': {
              'preferences': {
                'push': true,
                'inapp': true,
                'kinds': <String, Object?>{},
                'quietHours': {'enabled': false, 'start': '22:00', 'end': '07:00'},
                'timezone': 'Asia/Dhaka',
                'language': 'bn',
              },
              'store': {'enabled': true, 'kinds': <String, Object?>{}, 'customerSms': false, 'lowStockDelayMinutes': 15},
              'capabilities': {'push': true, 'schedules': true},
            },
          },
      // Installments: the running plans, Mitu's card on her memo, one taken.
      '/items/d24': (_) => {'data': _fridge},
      '/items/d24/transactions': (_) => {'data': <Object>[]},
      '/modules/installments': (o) {
        final plans = _kistiPlans();
        final of = o.queryParameters['saleId'] ?? o.queryParameters['partyId'];
        if (of == null) return {'data': {'count': plans.length, 'plans': plans}};
        final mitu = {...plans.first, 'rows': _kistiRows()};
        return {'data': {'count': 1, 'plans': of == 'sk4' || of == 'pk4' ? [mitu] : <Object>[]}};
      },
      '/modules/installments/k2/pay': (_) {
        _kistiTaken = true;
        return {'data': {'plan': _kistiPlans()[2]}};
      },
      '/sales/sk4': (_) => {
            'data': {
              'id': 'sk4',
              'invoiceNumber': 'INV-1021',
              'invoiceDate': DateTime(DateTime.now().year, DateTime.now().month - 5, 8, 15).toIso8601String(),
              'partyId': 'pk4',
              'partyName': 'Mitu Akter',
              'customerPhone': '01712-334455',
              'subtotal': 58000,
              'discount': 0,
              'total': 58000,
              'receivedAmount': 23500,
              'due': 34500,
              'status': 'completed',
              'paymentStatus': 'partial',
              'paymentMethod': 'cash',
              'items': [
                {'id': 'l1', 'itemId': 'd25', 'itemName': 'Walton 43" Smart TV', 'quantity': 1, 'price': 52000, 'total': 52000, 'serialNo': 'WTV43A0091822', 'warrantyLabel': '১ বছর', 'unit': 'পিস'},
                {'id': 'l2', 'itemId': 'charge', 'itemName': _bn.serviceChargeLine, 'quantity': 1, 'price': 6000, 'total': 6000, 'unit': 'পিস'},
              ],
            },
          },
      '/sms/settings': (_) => _kistiSms ? _kistiSmsSettings() : smsSettings(),
      // A new sale is saved; the list itself is the screens' fixture.
      '/sales': (o) => o.method == 'POST'
          ? {'data': {'id': 'v1', 'invoiceNumber': 'INV-A-125'}}
          : page(_memoVideo ? _memoList(o) : byPayment(sales(), o)),
      '/sales/sm1': (_) => {'data': _memoDetail()},
      '/sales/sm1/invoice': (_) => {'data': <String, Object?>{}},
      '/sales/sm1/cancel': (_) {
        _memoCancelled = true;
        return {'data': _memoDetail()};
      },
    };

/// The stock video's charger: 14 on the shelf, then two broken ones taken off.
var _stockReduced = false;
var _stockVideo = false;

/// A time a shop is open, [days] ago: the video may be shot at night.
DateTime _at(int days, int hour, int minute) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - days, hour, minute);
}

/// What the low-stock video's products hold before the purchase and after it.
const _restockStock = {
  'd20': [3, 23],
  'd26': [0, 10],
};

/// Nothing of it left.
const _adapter = {
  'id': 'd26',
  'name': 'Samsung 25W অ্যাডাপ্টার',
  'itemCode': '8901026',
  'type': 'product',
  'status': 'active',
  'salePrice': 1250,
  'purchasePrice': 900,
  'currentStock': 0,
  'minStockAlert': 3,
  'stockManagement': true,
  'unitId': 'u1',
  'unit': _pcs,
  'images': <String>[],
};

Map<String, Object?> _charger() => {..._items().first, 'currentStock': _stockReduced ? 12 : 14};

/// What moved it, newest first, as the server lists it.
List<Map<String, Object?>> _chargerMoves() {
  Map<String, Object?> row(String id, String type, num change, DateTime at, {String? ref, String? number, String? party}) =>
      {'id': id, 'type': type, 'change': change, 'reason': type, 'referenceId': ref, 'referenceNumber': number, 'partyName': party, 'createdAt': at.toIso8601String()};
  return [
    if (_stockReduced) row('m9', 'adjust-out', -2, _at(0, 19, 10)),
    row('m6', 'sale', -1, _at(0, 16, 25), ref: 'sm1', number: 'INV-1050', party: 'Nusrat Jahan'),
    row('m5', 'sales-return', 1, _at(1, 12, 15), ref: 'sr2', number: 'INV-1041', party: 'Farhana Akter'),
    row('m4', 'purchase', 10, _at(2, 11, 5), ref: 'pu1', number: 'PUR-221', party: 'Smart Tech Distribution'),
    row('m3', 'cancel', 2, _at(3, 18, 40), ref: 'sa5', number: 'INV-1036', party: 'Dhaka Gadget House'),
    row('m2', 'sale', -2, _at(3, 18, 5), ref: 'sa5', number: 'INV-1036', party: 'Dhaka Gadget House'),
  ];
}

/// The fixture's SMS settings, with the installment reminder the server sends by itself.
Map<String, Object> _kistiSmsSettings() {
  final base = smsSettings();
  final data = Map<String, Object?>.from(base['data']! as Map);
  return {
    'data': {
      ...data,
      'events': {...data['events']! as Map, 'installmentDue': true},
      'templates': {
        ...data['templates']! as Map,
        'installmentDueEn': '{store}: your installment is {due}, due date {payDate}. Please pay it. Thank you.',
        'installmentDueBn': '{store}: আপনার কিস্তি {due}, দেওয়ার তারিখ {payDate}। অনুগ্রহ করে দিয়ে দেবেন। ধন্যবাদ।',
      },
      'kinds': [...SmsSettings.smsKinds, 'installment_due'],
      'placeholders': {
        ...?(data['placeholders'] as Map?),
        'installment_due': ['store', 'name', 'due', 'invoice', 'date', 'payDate', 'storePhone'],
      },
    },
  };
}

/// The app's Bangla words, to find things by the text a screen shows.
final _bn = lookupAppLocalizations(const Locale('bn'));

/// [extra]: overrides one video needs (a phone with WhatsApp on it).
Future<GoRouter> _pump(WidgetTester tester, GlobalKey key, String location, {Map<String, Object> prefs = const {}, List<Object> extra = const [], StoreContext? store}) async {
  tester.view.devicePixelRatio = _ratio;
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.padding = const FakeViewPadding(top: 26 * _ratio, bottom: 18 * _ratio);
  tester.view.viewPadding = const FakeViewPadding(top: 26 * _ratio, bottom: 18 * _ratio);
  addTearDown(tester.view.reset);
  setMoneyLanguage('bn');
  setDateLanguage('bn');
  final overrides = [
    ...await baseOverrides({for (final MapEntry(:key, :value) in _routes().entries) key: (o) => _pictured(value(o))}, store: store ?? _shop, prefs: {
      for (final MapEntry(:key, :value) in prefs.entries) key: value is String && value.startsWith('{') ? jsonEncode(_pictured(jsonDecode(value) as Object)) : value,
    }, session: _Owner.new),
    catalogProvider.overrideWith(_Catalog.new),
    appLockProvider.overrideWith(FakeUnlocked.new),
    ...extra,
  ];
  late GoRouter router;
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: RepaintBoundary(
        key: key,
        child: Consumer(builder: (context, ref, _) {
          router = ref.watch(routerProvider);
          return MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: _dark ? buildTheme(Brightness.dark, paletteOverride: _videoPaletteDark) : buildTheme(Brightness.light, paletteOverride: _videoPalette),
            locale: const Locale('bn'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
            builder: (context, child) {
              setCurrentL10n(context.l10n);
              return AppSystemUi(child: AppFrame(child: child!));
            },
          );
        }),
      ),
    ),
  );
  router.go(location);
  await settleApp(tester);
  return router;
}

/// Where things are on the supplier return's form.
Map<String, Finder> _supplierForm() => {
      'parent': find.text('Smart Tech Distribution'),
      'refund': find.text(_bn.refundOnly),
      'swap': find.text(_bn.replacementFromSupplier),
      'power': find.text('Xiaomi 20000mAh পাওয়ার ব্যাংক'),
      'redmi': find.text('Redmi Note 14 (6/128)'),
      'serial': find.text(_redmiSerials.first),
      'plus': find.byIcon(AppIcons.add).first,
      'date': find.text(_bn.selectDate),
      'reason': _field(_bn.reasonOptional),
      'total': find.text(_bn.refund),
      'note': find.text(_bn.forAnotherNoMoney),
      'save': find.text(_bn.recordReturn),
    };

/// Writes the screen as `<name>.png`, laid out [height] pixels tall first when given
/// (taller than the phone: every field is built, and a video can scroll it).
///
/// [marks] are things a video points at, saved to `marks.json` as
/// `{shot: {mark: [left, top, width, height]}}` in the shot's pixels.
Future<void> _shot(WidgetTester tester, GlobalKey key, String name, {double? height, Map<String, Finder> marks = const {}}) async {
  if (height != null) {
    tester.view.physicalSize = Size(1080, height);
    await settleApp(tester);
  }
  await _seePhotos(tester);
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final png = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _ratio);
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  });
  File('$_out/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!);
  _marks[name] = {
    for (final MapEntry(:key, :value) in marks.entries) key: _rect(tester, value),
  };
}

/// Where in the shot [finder]'s first match is, or null when it finds nothing (marks.json shows what to fix).
List<int>? _rect(WidgetTester tester, Finder finder) {
  final List<Element> found;
  try {
    found = finder.evaluate().toList();
  } on StateError {
    return null; // a `.first` of nothing
  } on RangeError {
    return null; // an `.at(1)` of one
  }
  if (found.isEmpty) return null;
  final r = tester.getRect(find.byElementPredicate((e) => e == found.first));
  return [for (final v in [r.left, r.top, r.width, r.height]) (v * _ratio).round()];
}

final _marks = <String, Map<String, List<int>?>>{};

/// The card a label sits on (the product page's price and stock tiles, a cart line).
Finder _card(String text) => find.ancestor(of: find.text(text), matching: find.byType(Card));

/// A cart line on New sale (swipe to remove, so it sits in a Dismissible).
Finder _line(String text) => find.ancestor(of: find.text(text), matching: find.byType(Dismissible));

/// The box of the dropdown labelled [label].
Finder _dropdown(String label, {bool last = false}) {
  final dropdowns = find.byWidgetPredicate((w) => w is AppDropdownField && w.label == label);
  return find.descendant(of: last ? dropdowns.last : dropdowns.first, matching: find.byType(InputDecorator));
}

/// The form field whose label is or starts with [wanted].
Finder _labelled(String wanted) => find.byWidgetPredicate((w) => switch (w) {
      AppTextField(:final label) || MoneyField(:final label) || QtyField(:final label) => label.startsWith(wanted),
      _ => false,
    });

/// Its text box.
Finder _field(String wanted) => find.descendant(of: _labelled(wanted), matching: find.byType(TextField));

/// Opens the dropdown labelled [label] and picks the entry whose value is [value].
Future<void> _pick(WidgetTester tester, String label, String value) async {
  await tester.tap(find.byWidgetPredicate((w) => w is AppDropdownField && w.label == label).first);
  await settleApp(tester);
  await tester.tap(find.byWidgetPredicate((w) => w is DropdownMenuItem && w.value == value).last);
  await settleApp(tester);
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.enterText(_field(label).first, text);
  await tester.pump();
}

/// A code from a barcode reader, on the computer's scan page.
Future<void> _readCode(WidgetTester tester, String code) async {
  await tester.enterText(find.byType(TextField).last, code);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await settleApp(tester);
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    CachedNetworkImageProvider.defaultCacheManager = _PhotoFolder();
    await initializeDateFormatting('bn'); // Bangla dates, as the app loads them at startup
  });
  tearDownAll(() {
    if (_out == null) return;
    // Merged into what is there: one run makes one video's shots, and the others' marks stay.
    final file = File('$_out/marks.json');
    final all = file.existsSync() ? (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>) : <String, dynamic>{};
    file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert({...all, ..._marks}));
  });

  // With the soft shadows the app has (a test draws hard ones, which show through a tinted card).
  void shots(String name, Future<void> Function(WidgetTester tester) body) => testWidgets(name, skip: _out == null, (tester) async {
        debugDisableShadows = false;
        try {
          await body(tester);
        } finally {
          debugDisableShadows = true;
        }
      });

  shots('add item', (tester) async {
    final key = GlobalKey();
    final fab = find.byKey(const ValueKey('fab'));
    final segments = find.byType(SegmentedButton<String>);
    final router = await _pump(tester, key, '/items');
    await _shot(tester, key, 'add-item/list', marks: {'fab': fab});

    // A product.
    await tester.tap(fab);
    await settleApp(tester);
    await _shot(tester, key, 'add-item/form-empty', marks: {
      'type': segments,
      'product': find.descendant(of: segments, matching: find.text(_bn.product)),
      'service': find.descendant(of: segments, matching: find.text(_bn.service)),
      'name': _field('নাম'),
      'price': _field('বিক্রির দাম'),
      'stock': _field('শুরুর স্টক'),
      'unit': _dropdown('একক'),
      'more': find.text('আরও তথ্য'),
      'save': find.text('পণ্য তৈরি করুন'),
    });

    await _type(tester, 'নাম', 'Oraimo Earphone');
    await _type(tester, 'বিক্রির দাম', '450');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'add-item/form-name-price');

    await _type(tester, 'শুরুর স্টক', '20');
    await _pick(tester, 'একক', 'u1');
    await _shot(tester, key, 'add-item/form-stock');

    await tester.tap(find.text('আরও তথ্য'));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 6000); // every field built, to fill them
    await settleApp(tester);
    await _shot(tester, key, 'add-item/form-more-empty', height: 6000); // its parts are lifted before they are filled
    await _type(tester, 'পণ্যের কোড / বারকোড', '8901008');
    await _type(tester, 'কেনা দাম', '300');
    await _type(tester, 'স্টক কম সতর্কতা', '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'add-item/form-more', height: 6000, marks: {
      'more': find.text('আরও তথ্য'),
      'photo': find.byType(PhotoPickerField),
      'code': _field('পণ্যের কোড'),
      'scan': find.descendant(of: _labelled('পণ্যের কোড'), matching: find.byType(IconButton)),
      'pricing': find.text(_bn.pricing),
      'cost': _field('কেনা দাম'),
      'units': find.text(_bn.units),
      'stockSection': find.text(_bn.stock),
      'trackStock': find.text(_bn.trackStock),
      'serial': find.text(_bn.trackSerialNumbers),
      'alert': _field('স্টক কম সতর্কতা'),
      'warranty': _dropdown(_bn.defaultWarranty),
      'emi': find.text(_bn.itemEmiAllowed),
      'category': find.text(_bn.category).last,
      'options': find.textContaining('অপশন'),
      'description': find.text(_bn.description).first,
      'visibility': find.text(_bn.visibility),
      'save': find.text('পণ্য তৈরি করুন'),
    });

    router.go('/items/d20');
    await settleApp(tester);
    await _shot(tester, key, 'add-item/item-detail', height: 2400, marks: {'price': _card('বিক্রির দাম'), 'stock': _card('স্টকে আছে')});

    // A service: the same button, "সার্ভিস" at the top.
    router.go('/items');
    await settleApp(tester);
    await tester.tap(fab);
    await settleApp(tester);
    await tester.tap(find.descendant(of: segments, matching: find.text(_bn.service)));
    await settleApp(tester);
    final serviceMarks = {
      'type': segments,
      'service': find.descendant(of: segments, matching: find.text(_bn.service)),
      'name': _field('নাম'),
      'charge': _field(_bn.serviceCharge),
      'help': find.text(_bn.serviceChargeHelp),
      'save': find.text('পণ্য তৈরি করুন'),
    };
    await _shot(tester, key, 'add-item/service-empty', marks: serviceMarks);
    await _type(tester, 'নাম', 'টিভি মেরামত');
    await _type(tester, _bn.serviceCharge, '300');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'add-item/service-filled', marks: serviceMarks);

    router.go('/items/d22');
    await settleApp(tester);
    await _shot(tester, key, 'add-item/service-detail', height: 2400, marks: {
      'charge': _card(_bn.serviceCharge),
      'history': find.text(_bn.serviceHistory),
      'memo': find.text('INV-A-131', findRichText: true),
    });

    // Home: the day's sales, with the services in them.
    router.go('/home');
    await settleApp(tester);
    await _shot(tester, key, 'add-item/home', marks: {'service': find.textContaining(RegExp('^${_bn.service} '))});
  });

  shots('add item: two units', (tester) async {
    final key = GlobalKey();
    await _pump(tester, key, '/items/new');
    await _type(tester, 'নাম', 'Hoco Type-C ক্যাবল');
    await _type(tester, 'বিক্রির দাম', '1500');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'add-item/units-pre', marks: {'unit': _dropdown('একক')});
    await _pick(tester, 'একক', 'u2'); // the box
    await _shot(tester, key, 'add-item/units-0', marks: {'unit': _dropdown('একক'), 'second': find.text(_bn.addSecondUnit), 'price': _field('বিক্রির দাম')});
    await tester.tap(find.text(_bn.addSecondUnit));
    await settleApp(tester);
    await _shot(tester, key, 'add-item/units-1', marks: {'second': _dropdown(_bn.secondaryUnit), 'unit': _dropdown('একক')});
    await _pick(tester, _bn.secondaryUnit, 'u1'); // the piece
    await _shot(tester, key, 'add-item/units-1b', marks: {'second': _dropdown(_bn.secondaryUnit), 'rate': _field('১ ')});
    await _type(tester, '১ ', '10');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    final priceSwitch = find.byType(StockUnitSwitch).first;
    final unitMarks = {
      'second': _dropdown(_bn.secondaryUnit),
      'rate': _field('১ '),
      'price': _field('বিক্রির দাম'),
      'priceSwitch': priceSwitch,
      'priceHelp': find.textContaining('= '),
    };
    await _shot(tester, key, 'add-item/units-2', marks: unitMarks);
    // The price per piece instead: the box shows ৳150, and "= প্রতি বক্স ৳১,৫০০" under it.
    await tester.tap(find.descendant(of: priceSwitch, matching: find.text('পিস')));
    await settleApp(tester);
    await _shot(tester, key, 'add-item/units-3', marks: unitMarks);
    await tester.tap(find.descendant(of: priceSwitch, matching: find.text('বক্স')));
    await settleApp(tester);
    // The opening stock in boxes, counted in pieces ("= ৫০ পিস" under it).
    await _type(tester, 'শুরুর স্টক', '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'add-item/units-4', marks: {'opening': _field('শুরুর স্টক'), 'counted': find.textContaining('= ').last});

    // The stock typed in boxes: its switch is in More details' stock part.
    await tester.tap(find.text('আরও তথ্য'));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 6000);
    await settleApp(tester);
    final stockSwitch = find.byType(StockUnitSwitch).last;
    await _shot(tester, key, 'add-item/units-more', height: 6000, marks: {
      'stockSwitch': stockSwitch,
      'stockIn': find.text(_bn.enterStockIn),
      'opening': _field('শুরুর স্টক'),
      'unitsSection': find.text(_bn.units),
    });
    await tester.tap(find.descendant(of: stockSwitch, matching: find.text('বক্স')));
    await settleApp(tester);
    await _type(tester, 'শুরুর স্টক', '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'add-item/units-stock', height: 6000, marks: {
      'stockSwitch': stockSwitch,
      'opening': _field('শুরুর স্টক'),
      'counted': find.textContaining('= ').last,
    });
  });

  shots('add item: a service on the bill', (tester) async {
    final key = GlobalKey();
    Map<String, Object?> line(Map<String, Object?> item, num price) =>
        {'item': item, 'quantity': 1, 'unitPrice': price, 'useSecondaryUnit': false, 'serials': <String>[]};
    final draft = {
      'draft.pos.s1': jsonEncode({
        'v': 1,
        'party': null,
        'walkIn': {'name': '', 'phone': '', 'address': ''},
        'discount': 0,
        'lines': [line(_earphone, 450), line(_repair, 300), line(_labour, 0)],
      }),
    };
    await _pump(tester, key, '/pos', prefs: draft);
    await tester.pump(const Duration(seconds: 6)); // the "cart brought back" note goes away
    await settleApp(tester);
    await _shot(tester, key, 'add-item/pos-services', marks: {
      'repair': _line('টিভি মেরামত'),
      'labour': _line('লেবার'),
      'ask': find.text(_bn.typeServiceCharge),
      'collect': find.text(_bn.collect),
    });
    // "টাকা নিন" first asks the charge the labour still lacks.
    await tester.tap(find.text(_bn.collect));
    await settleApp(tester);
    await _shot(tester, key, 'add-item/pos-ask-charge', marks: {'field': find.byType(TextField).last});
  });

  shots('units: the list, and a new one', (tester) async {
    _extraItems = [_cable];
    addTearDown(() {
      _extraItems = [];
      _dozenAdded = false;
      _cableLeft = 50;
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/more');
    final settings = find.text(_bn.storeSettings).first;
    await Scrollable.ensureVisible(tester.element(settings), alignment: 0.5);
    await settleApp(tester);
    await _shot(tester, key, 'units/more', marks: {'row': settings});
    await tester.tap(settings);
    await settleApp(tester);
    final row = find.text(_bn.units).first;
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).last);
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
    await settleApp(tester);
    await _shot(tester, key, 'units/settings', marks: {'row': row});
    await tester.tap(row);
    await settleApp(tester);
    Map<String, Finder> list() => {'add': find.byType(FloatingActionButton), 'usual': find.text(_bn.addUsualUnits), 'box': find.text('বক্স').last, 'dozen': find.text('ডজন').last};
    await _shot(tester, key, 'units/list', marks: list());
    await tester.tap(find.byType(FloatingActionButton));
    await settleApp(tester);
    Map<String, Finder> sheet() => {'full': _field(_bn.fullName), 'short': _field(_bn.shortName), 'save': find.text(_bn.save).last};
    await _shot(tester, key, 'units/new', marks: sheet());
    await _type(tester, _bn.fullName, 'ডজন');
    await _type(tester, _bn.shortName, 'ডজন');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'units/new-filled', marks: sheet());
    await tester.tap(find.text(_bn.save).last);
    await settleApp(tester);
    await _shot(tester, key, 'units/list-after', marks: list());

    // The cable kept in both, before and after three pieces are sold.
    for (final (name, left) in [('item-before', 50), ('item-after', 47)]) {
      _cableLeft = left;
      router.go('/items');
      await settleApp(tester);
      unawaited(router.push('/items/d21'));
      await settleApp(tester);
      await _shot(tester, key, 'units/$name', marks: {'price': _card(_bn.salePrice), 'stock': _card(_bn.inStock)});
    }
  });

  shots('units: selling by the box or the piece', (tester) async {
    final key = GlobalKey();
    final draft = {
      'draft.pos.s1': jsonEncode({
        'v': 1,
        'party': null,
        'walkIn': {'name': '', 'phone': '', 'address': ''},
        'discount': 0,
        'lines': [
          {'item': _cable, 'quantity': 1, 'unitPrice': 1500, 'useSecondaryUnit': false, 'serials': <String>[]},
        ],
      }),
    };
    await _pump(tester, key, '/pos', prefs: draft);
    await tester.pump(const Duration(seconds: 6)); // the "cart brought back" note goes away
    await settleApp(tester);
    await _shot(tester, key, 'units/pos-box', marks: {'line': _card('Hoco Type-C ক্যাবল'), 'chip': find.byType(ActionChip)});
    await tester.tap(find.widgetWithIcon(ActionChip, AppIcons.swap).first);
    await settleApp(tester);
    await _shot(tester, key, 'units/pos-piece', marks: {'line': _card('Hoco Type-C ক্যাবল'), 'chip': find.byType(ActionChip)});
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.descendant(of: find.byType(QtyStepper).first, matching: find.byIcon(AppIcons.add)));
      await settleApp(tester);
    }
    await _shot(tester, key, 'units/pos-three', marks: {'line': _card('Hoco Type-C ক্যাবল'), 'qty': find.byType(QtyStepper).first});
  });

  shots('new sale', (tester) async {
    final key = GlobalKey();
    // An Android phone with WhatsApp: the memo goes there straight from the sale.
    await _pump(tester, key, '/home', extra: [whatsAppDirectSupportedProvider.overrideWithValue(true)]);
    final fab = find.byKey(const ValueKey('fab'));
    await _shot(tester, key, 'new-sale/home', marks: {'fab': fab, 'scanTile': find.text(_bn.qaScanSell)});

    await tester.tap(fab);
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/empty', marks: {
      'customer': find.text(_bn.walkInCustomer),
      'details': find.byTooltip(_bn.walkInDetails),
      'search': find.text('পণ্য খুঁজুন বা যোগ করুন'),
      'photo': find.byTooltip(_bn.findByPhoto),
      'scan': find.byTooltip('স্ক্যান'),
      'extra': find.text(_bn.additionalItem),
      'draft': find.text(_bn.saveDraft),
      'collect': find.text('টাকা নিন'),
    });
    // A walk-in's name, phone and address, without saving a customer.
    await tester.tap(find.byTooltip(_bn.walkInDetails));
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/walkin', marks: {'name': _field(_bn.customerName)});
    await tester.tap(find.byTooltip(_bn.walkInDetails));
    await settleApp(tester);

    /// Opens the item list from the search bar, types [text] and shoots it as `new-sale/<name>`.
    Future<void> search(String text, String name, String row) async {
      await tester.tap(find.text('পণ্য খুঁজুন বা যোগ করুন'));
      await settleApp(tester);
      await _shot(tester, key, 'new-sale/$name-open', marks: {'field': find.byType(TextField).last});
      await tester.enterText(find.byType(TextField).last, text);
      await settleApp(tester);
      await _shot(tester, key, 'new-sale/$name', marks: {'field': find.byType(TextField).last, 'row': find.text(row).last});
      await tester.tap(find.text(row).last);
      await settleApp(tester);
    }

    await search('anker', 'pick-charger', 'Anker 33W Charger');
    await _shot(tester, key, 'new-sale/cart-1', marks: {'line': _line('Anker 33W Charger')});

    await search('গ্লাস', 'pick-glass', 'টেম্পারড গ্লাস');
    final plus = find.descendant(of: _line('টেম্পারড গ্লাস'), matching: find.byIcon(AppIcons.add));
    await _shot(tester, key, 'new-sale/cart-2', marks: {'line': _line('টেম্পারড গ্লাস'), 'plus': plus});
    await tester.tap(plus.first);
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/cart-3', marks: {
      'line': _line('টেম্পারড গ্লাস'),
      'plus': plus,
      'collect': find.text('টাকা নিন'),
      'total': find.textContaining('মোট'),
    });

    // A line's price (and warranty) on a tap; swiped left it leaves the bill.
    await tester.tap(find.text('Anker 33W Charger').last);
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/line-edit', marks: {'price': find.byType(TextField).last});
    await tester.tapAt(const Offset(200, 60)); // closes the sheet unchanged
    await settleApp(tester);
    final swipe = await tester.startGesture(tester.getCenter(_line('টেম্পারড গ্লাস')));
    await swipe.moveBy(const Offset(-30, 0)); // past the touch slop: the drag starts
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await swipe.moveBy(const Offset(-20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await _shot(tester, key, 'new-sale/swipe', marks: {'line': _line('টেম্পারড গ্লাস')});
    await swipe.moveBy(const Offset(150, 0));
    await swipe.up();
    await settleApp(tester);

    // Something not in Items: a delivery charge, on this bill only.
    await tester.tap(find.text(_bn.additionalItem));
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/extra-sheet', marks: {'name': _field(_bn.name), 'help': find.text(_bn.additionalItemHelp)});
    await _type(tester, _bn.name, 'ডেলিভারি চার্জ');
    await _type(tester, 'বিক্রির দাম', '50');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/extra-filled', marks: {'save': find.text(_bn.saveToItems)});
    await tester.tap(find.text(_bn.additionalItemAdd));
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/cart-extra', marks: {'line': _line('ডেলিভারি চার্জ')});

    // A discount off the whole bill, in taka or per cent.
    final discountBox = find.descendant(of: find.ancestor(of: find.text(_bn.discount), matching: find.byType(Row)).first, matching: find.byType(TextField));
    await tester.enterText(discountBox.first, '50');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/cart-discount', marks: {'discount': discountBox.first, 'collect': find.text('টাকা নিন'), 'total': find.textContaining('মোট')});

    await tester.tap(find.text('টাকা নিন'));
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/checkout', marks: {
      'received': _field('কত টাকা পেলেন'),
      'complete': find.text('বিক্রি সম্পন্ন করুন'),
    });
    await _type(tester, 'কত টাকা পেলেন', '2500');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/checkout-change', marks: {
      'received': _field('কত টাকা পেলেন'),
      'change': find.textContaining('ফেরত'),
      'complete': find.text('বিক্রি সম্পন্ন করুন'),
    });

    await tester.tap(find.text('বিক্রি সম্পন্ন করুন'));
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/done', marks: {
      'sms': find.text(_bn.smsTellCustomer),
      'title': find.text(_bn.saleCompleted),
      'send': find.text(_bn.sendOnWhatsApp),
      'print': find.text(_bn.print),
      'new': find.text(_bn.newSale).last,
    });
  });

  shots('new sale: on credit', (tester) async {
    final key = GlobalKey();
    await _pump(tester, key, '/pos');
    // A known customer, picked from the list.
    await tester.tap(find.text(_bn.walkInCustomer));
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/credit-pick', marks: {'row': find.text('Nusrat Jahan').last});
    await tester.tap(find.text('Nusrat Jahan').last);
    await settleApp(tester);
    await tester.tap(find.text('পণ্য খুঁজুন বা যোগ করুন'));
    await settleApp(tester);
    await tester.enterText(find.byType(TextField).last, 'anker');
    await settleApp(tester);
    await tester.tap(find.text('Anker 33W Charger').last);
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/credit-cart', marks: {'customer': find.text('Nusrat Jahan'), 'collect': find.text('টাকা নিন')});
    await tester.tap(find.text('টাকা নিন'));
    await settleApp(tester);
    await _type(tester, 'কত টাকা পেলেন', '1000');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 3200); // the whole sheet, its due date and SMS too
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/credit-checkout', height: 3200, marks: {
      'received': _field('কত টাকা পেলেন'),
      'due': find.textContaining('বাকি থাকবে'),
      'date': find.text(_bn.salePaymentDate),
      'sms': find.text(_bn.smsTellCustomer),
      'complete': find.text('বিক্রি সম্পন্ন করুন'),
    });
    // The day they promised to pay, and the SMS.
    await tester.tap(find.text(_bn.salePaymentDate));
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/credit-date', height: 3200, marks: {'date': find.text(_bn.salePaymentDate), 'promised': find.textContaining(_bn.salePromisedToPay)});
    await tester.tap(find.text(_bn.smsTellCustomer));
    await settleApp(tester);
    await _shot(tester, key, 'new-sale/credit-sms', height: 3200, marks: {'sms': find.text(_bn.smsTellCustomer), 'complete': find.text('বিক্রি সম্পন্ন করুন')});
  });

  shots('purchase', (tester) async {
    _extraItems = [_earphone, _cable];
    addTearDown(() {
      _extraItems = [];
      _purchaseSaved = false;
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/home');
    final tile = find.text(_bn.qaNewPurchase).first;
    await _shot(tester, key, 'purchase/home', marks: {'tile': tile});

    // Home's tile opens the purchases, with their totals; its button opens a new one.
    await tester.tap(tile);
    await settleApp(tester);
    final fab = find.text(_bn.qaNewPurchase).last;
    await _shot(tester, key, 'purchase/list-before', marks: {'summary': find.text(_bn.purchase).first, 'fab': fab});
    await tester.tap(fab);
    await settleApp(tester);
    await _shot(tester, key, 'purchase/empty', marks: {
      'supplier': find.text(_bn.chooseSupplier),
      'bill': find.text(_bn.addBillNo),
      'search': find.text(_bn.searchOrAddItem),
      'add': find.text(_bn.addPurchaseItem),
      'receive': find.text(_bn.receiveStock),
      'draft': find.text(_bn.saveDraft),
    });

    // The supplier: optional, but then the app keeps what is owed.
    await tester.tap(find.text(_bn.chooseSupplier));
    await settleApp(tester);
    await _shot(tester, key, 'purchase/supplier-pick', marks: {'row': find.text('Smart Tech Distribution').last});
    await tester.tap(find.text('Smart Tech Distribution').last);
    await settleApp(tester);
    await _shot(tester, key, 'purchase/supplier', marks: {'supplier': find.text('Smart Tech Distribution'), 'bill': find.text(_bn.addBillNo)});

    await tester.tap(find.text(_bn.addBillNo));
    await settleApp(tester);
    await _shot(tester, key, 'purchase/bill-open', marks: {'ref': _field(_bn.billReferenceNo), 'date': find.text(_bn.date)});
    await _type(tester, _bn.billReferenceNo, 'ST-2041');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'purchase/bill', marks: {'ref': _field(_bn.billReferenceNo)});

    /// Opens the item list, types [text], picks [row] and sets its quantity to [qty].
    Future<void> buy(String text, String row, String qty, String name) async {
      await tester.tap(find.text(_bn.searchOrAddItem).first);
      await settleApp(tester);
      await _shot(tester, key, 'purchase/$name-open', marks: {'field': find.byType(TextField).last});
      await tester.enterText(find.byType(TextField).last, text);
      await settleApp(tester);
      await _shot(tester, key, 'purchase/$name-found', marks: {'field': find.byType(TextField).last, 'row': find.text(row).last});
      await tester.tap(find.text(row).last);
      await settleApp(tester);
      final card = find.ancestor(of: find.text(row), matching: find.byType(AppCard));
      final count = find.descendant(of: card, matching: find.byType(QtyStepper));
      await _shot(tester, key, 'purchase/$name-line', marks: {'line': card, 'qty': count, 'unit': find.descendant(of: card, matching: find.byType(ActionChip))});
      await tester.tap(find.descendant(of: count, matching: find.byType(InkWell)).first);
      await settleApp(tester);
      await _shot(tester, key, 'purchase/$name-qty', marks: {'field': find.byType(TextField).last, 'ok': find.text(_bn.ok)});
      await tester.enterText(find.byType(TextField).last, qty);
      await tester.tap(find.text(_bn.ok));
      await settleApp(tester);
      await _shot(tester, key, 'purchase/$name-done', marks: {
        'line': card,
        'qty': count,
        'unit': find.descendant(of: card, matching: find.byType(ActionChip)),
        'receive': find.text(_bn.receiveStock),
        'discount': find.text(_bn.discountAndNotes),
      });
    }

    await buy('oraimo', 'Oraimo Earphone', '10', 'earphone');
    // Its cost: tap the line.
    await tester.tap(find.textContaining('/ পিস').first);
    await settleApp(tester);
    await _shot(tester, key, 'purchase/cost-sheet', marks: {'field': find.byType(TextField).last, 'done': find.text(_bn.done)});
    await tester.tap(find.text(_bn.done));
    await settleApp(tester);

    await buy('hoco', 'Hoco Type-C ক্যাবল', '5', 'cable');

    // Receive the stock, pay part of it.
    await tester.tap(find.text(_bn.receiveStock).last);
    await settleApp(tester);
    await _shot(tester, key, 'purchase/pay', marks: {
      'paid': _field(_bn.paidNow),
      'full': find.text(_bn.paidInFull),
      'unpaid': find.text(_bn.statusUnpaid),
      'receive': find.text(_bn.receiveStock).last,
    });
    await _type(tester, _bn.paidNow, '5000');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'purchase/pay-due', marks: {
      'paid': _field(_bn.paidNow),
      'owed': find.textContaining('পাওনা থাকবে'),
      'receive': find.text(_bn.receiveStock).last,
    });
    await tester.tap(find.text(_bn.receiveStock).last);
    await settleApp(tester);
    // Back on the list: the new bill on top, "কেনা সেভ হয়েছে" under it; then the same list once that has gone.
    await _shot(tester, key, 'purchase/saved', marks: {'note': find.text(_bn.purchaseSaved), 'first': find.text('Smart Tech Distribution').first});
    await tester.pump(const Duration(seconds: 14));
    await settleApp(tester);
    await _shot(tester, key, 'purchase/list', marks: {'first': find.text('Smart Tech Distribution').first});

    router.go('/purchases/pu9');
    await settleApp(tester);
    await _shot(tester, key, 'purchase/detail', marks: {'menu': find.byType(PopupMenuButton<String>)});
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settleApp(tester);
    await _shot(tester, key, 'purchase/detail-menu', marks: {'return': find.text(_bn.returnItems)});

    router.go('/parties/p4');
    await settleApp(tester);
    await _shot(tester, key, 'purchase/supplier-page', marks: {'bill': find.text('ST-2041', findRichText: true)});
  });

  shots('parties', (tester) async {
    final key = GlobalKey();
    // An Android phone: the phone box offers its contacts.
    final router = await _pump(tester, key, '/parties', extra: [phoneContactsSupportedProvider.overrideWithValue(true)]);
    final fab = find.byKey(const ValueKey('fab'));
    final nusrat = find.text('Nusrat Jahan');
    await _shot(tester, key, 'parties/list', marks: {
      'customers': find.text(_bn.customers).first,
      'suppliers': find.text(_bn.suppliers).first,
      'due': find.textContaining('${_bn.partyFilterToCollect} ·'),
      'advance': find.textContaining('${_bn.partyFilterAdvance} ·'),
      'settled': find.textContaining('${_bn.settled} ·'),
      'sort': find.byTooltip(_bn.sortBy),
      'row': nusrat,
      'fab': fab,
    });
    // Who owes: one filter, its total on top.
    await tester.tap(find.textContaining('${_bn.partyFilterToCollect} ·'));
    await settleApp(tester);
    await _shot(tester, key, 'parties/due', marks: {'total': find.text(_bn.partyTotalToCollect), 'row': nusrat});
    await tester.tap(find.textContaining('${_bn.all} ·'));
    await settleApp(tester);
    await tester.tap(find.byTooltip(_bn.sortBy));
    await settleApp(tester);
    await _shot(tester, key, 'parties/sort', marks: {'biggest': find.text(_bn.partySortBalance)});
    await tester.tap(find.text(_bn.partySortBalance));
    await settleApp(tester);
    await _shot(tester, key, 'parties/sorted', marks: {'row': nusrat});

    /// A row swiped part of the way ([dx] < 0: to collect, > 0: to call), shot, then let go back.
    Future<void> swipe(double dx, String name) async {
      final row = find.ancestor(of: nusrat, matching: find.byType(Dismissible));
      final g = await tester.startGesture(tester.getCenter(row));
      await g.moveBy(Offset(dx.sign * 30, 0));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await g.moveBy(Offset(dx / 6, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await _shot(tester, key, 'parties/$name', marks: {'row': row});
      await g.moveBy(Offset(-dx - dx.sign * 30, 0));
      await g.up();
      await settleApp(tester);
    }

    await swipe(-130, 'swipe-collect');
    await swipe(130, 'swipe-call');
    await tester.longPress(nusrat);
    await settleApp(tester);
    await _shot(tester, key, 'parties/menu', marks: {'sms': find.text(_bn.smsSendButton)});
    await tester.tapAt(const Offset(200, 80));
    await settleApp(tester);

    await tester.tap(find.text(_bn.suppliers).first);
    await settleApp(tester);
    await _shot(tester, key, 'parties/suppliers', marks: {'row': find.text('Smart Tech Distribution')});
    await tester.tap(find.text(_bn.customers).first);
    await settleApp(tester);

    // A new customer: name and phone, the contacts; an old due as the opening balance.
    await tester.tap(fab);
    await settleApp(tester);
    await _shot(tester, key, 'parties/new', marks: {
      'name': _field(_bn.name),
      'phone': _field(_bn.phone),
      'contacts': find.byTooltip(_bn.contactsTitle),
      'more': find.text(_bn.itemMoreInfo),
    });
    await _type(tester, _bn.name, 'Rafiq Hasan');
    await _type(tester, _bn.phone, '01712-345678');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'parties/new-typed', marks: {'more': find.text(_bn.itemMoreInfo)});
    await tester.tap(find.text(_bn.itemMoreInfo));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 3600);
    await settleApp(tester);
    final opening = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == _bn.openingBalance);
    await tester.enterText(opening, '1500');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'parties/new-filled', height: 3600, marks: {
      'name': _field(_bn.name),
      'phone': _field(_bn.phone),
      'opening': opening,
      'help': find.text(_bn.customerBalanceHelp),
      'save': find.text(_bn.addParty),
    });

    tester.view.physicalSize = const Size(1080, 2400);
    router.go('/parties/p3');
    await settleApp(tester);
    // Tall: the reminder card, then the whole history under it.
    await _shot(tester, key, 'parties/detail', height: 4400, marks: {
      'reminder': find.text(_bn.smsSendButton),
      'firstRow': find.textContaining('INV-1047', findRichText: true),
      'balance': find.text(_bn.youWillCollect),
      'call': find.text(_bn.call),
      'whatsapp': find.text(_bn.whatsapp),
      'share': find.byTooltip(_bn.shareStatement),
      'activity': find.text(_bn.activity),
      'collect': find.text(_bn.collectPayment),
    });
  });

  shots('payments', (tester) async {
    final key = GlobalKey();
    final router = await _pump(tester, key, '/more');
    await _shot(tester, key, 'payments/more', marks: {'payments': find.text(_bn.payments).first, 'sms': find.text(_bn.smsSettingsTitle).first});
    router.go('/payments');
    await settleApp(tester);
    await _shot(tester, key, 'payments/list', marks: {'in': find.text(_bn.received).first, 'out': find.text(_bn.paidOut).first, 'add': find.text(_bn.qaPaymentIn).last});
    await tester.tap(find.text(_bn.paidOut).first);
    await settleApp(tester);
    await _shot(tester, key, 'payments/out', marks: {'add': find.text(_bn.qaPaymentOut).last});

    router.go('/payments/new?type=IN');
    await settleApp(tester);
    await _shot(tester, key, 'payments/new', marks: {'party': find.text(_bn.chooseCustomer)});
    await tester.tap(find.text(_bn.chooseCustomer));
    await settleApp(tester);
    await _shot(tester, key, 'payments/pick', marks: {'row': find.text('Dhaka Gadget House').last});
    await tester.tap(find.text('Dhaka Gadget House').last);
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 4200); // the whole form: memos, method, SMS
    await settleApp(tester);
    await _shot(tester, key, 'payments/party', height: 4200, marks: {
      'amount': _field(_bn.amount),
      'memos': find.text(_bn.payForSales),
      'all': find.textContaining(_bn.payAllDue('').trim()),
      'first': find.textContaining('INV-1047', findRichText: true),
    });
    // A typed amount, then "স্বয়ংক্রিয়": the oldest memo first.
    await _type(tester, _bn.amount, '25000');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'payments/amount', height: 4200, marks: {'amount': _field(_bn.amount), 'auto': find.text(_bn.auto)});
    await tester.tap(find.text(_bn.auto));
    await settleApp(tester);
    await _shot(tester, key, 'payments/auto', height: 4200, marks: {
      'summary': find.textContaining('মেমোতে'),
      'first': find.textContaining('INV-1047', findRichText: true),
      'second': find.textContaining('INV-1051', findRichText: true),
    });
    // Everything owed in one tap; more than that stays as an advance.
    await tester.tap(find.textContaining(_bn.payAllDue('').trim()));
    await settleApp(tester);
    await _shot(tester, key, 'payments/all', height: 4200, marks: {'amount': _field(_bn.amount), 'all': find.textContaining(_bn.payAllDue('').trim())});
    await _type(tester, _bn.amount, '35000');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'payments/advance', height: 4200, marks: {'advance': find.textContaining('অগ্রিম থাকবে')});
    await tester.tap(find.textContaining(_bn.payAllDue('').trim()));
    await settleApp(tester);
    await tester.tap(find.text(_bn.methodBkash).first);
    await settleApp(tester);
    final trx = _field(_bn.transactionIdFor(_bn.methodBkash));
    await tester.enterText(trx.first, 'BK7X2Q91');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'payments/bkash', height: 4200, marks: {'bkash': find.text(_bn.methodBkash).first, 'trx': trx, 'sms': find.text(_bn.smsTellCustomer)});
    await tester.tap(find.text(_bn.smsTellCustomer));
    await settleApp(tester);
    await _shot(tester, key, 'payments/sms-on', height: 4200, marks: {'sms': find.text(_bn.smsTellCustomer), 'save': find.text(_bn.savePayment)});
  });

  shots('sms', (tester) async {
    final key = GlobalKey();
    final router = await _pump(tester, key, '/sms-settings');
    tester.view.physicalSize = const Size(1080, 4800);
    await settleApp(tester);
    await _shot(tester, key, 'sms/settings', height: 4800, marks: {
      'master': find.text(_bn.smsEnabledLabel),
      'reminder': find.text(_bn.smsEventDueReminder),
      'saleDue': find.text(_bn.smsEventSaleDue),
      'paid': find.text(_bn.smsEventSalePaid),
      'payment': find.text(_bn.smsEventPayment),
      'today': find.text(_bn.smsEventDueToday),
      'language': find.text(_bn.smsDefaultLanguage),
      'wording': find.text(_bn.smsEditWording).first,
    });
    await tester.tap(find.byTooltip(_bn.smsEditWording).first);
    await settleApp(tester);
    await _shot(tester, key, 'sms/wording', height: 4800, marks: {'example': find.text(_bn.smsExampleLabel).first, 'message': find.text(_bn.smsMessageLabel).first});

    tester.view.physicalSize = const Size(1080, 2400);
    router.go('/parties/p3');
    await settleApp(tester);
    await tester.tap(find.text(_bn.smsSendButton).first);
    await settleApp(tester);
    await _shot(tester, key, 'sms/send', marks: {'to': find.textContaining(_bn.smsTo('').trim()), 'send': find.text(_bn.smsSendButton).last});
  });

  shots('memo', (tester) async {
    _memoVideo = true;
    addTearDown(() {
      _memoVideo = false;
      _memoCancelled = false;
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/home');
    await _shot(tester, key, 'memo/home', marks: {'tab': find.text(_bn.sales).last});
    await tester.tap(find.text(_bn.sales).last);
    await settleApp(tester);
    await _shot(tester, key, 'memo/list', marks: {
      'search': find.byType(TextField).first,
      'range': find.byType(DateRangeChip),
      'payment': find.text(_bn.payment).first,
      'status': find.text(_bn.status).first,
      'summary': find.text(_bn.totalSales),
      'nusrat': find.text('Nusrat Jahan'),
      'returns': find.byTooltip(_bn.salesReturns),
      'warranty': find.byTooltip(_bn.warrantyChecker),
    });

    // Search, by memo, customer, item or serial.
    await tester.tap(find.byType(TextField).first);
    await settleApp(tester);
    await tester.enterText(find.byType(TextField).first, 'nusrat');
    await settleApp(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'memo/search', marks: {'search': find.byType(TextField).first, 'nusrat': find.text('Nusrat Jahan')});
    await tester.enterText(find.byType(TextField).first, '');
    await settleApp(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);

    // The period, the payment, the drafts.
    await tester.tap(find.byType(DateRangeChip));
    await settleApp(tester);
    await _shot(tester, key, 'memo/range', marks: {'today': find.text(_bn.today).last});
    Navigator.of(tester.element(find.text(_bn.today).last)).pop();
    await settleApp(tester);
    await tester.tap(find.text(_bn.payment).first);
    await settleApp(tester);
    await _shot(tester, key, 'memo/payment', marks: {'due': find.text(statusLabel('due')).last, 'unpaid': find.text(statusLabel('unpaid')).last});
    await tester.tap(find.text(statusLabel('due')).last);
    await settleApp(tester);
    await _shot(tester, key, 'memo/due', marks: {'payment': find.text(statusLabel('due')).first, 'nusrat': find.text('Nusrat Jahan')});
    await tester.tap(find.text(statusLabel('due')).first);
    await settleApp(tester);
    await _shot(tester, key, 'memo/payment-again', marks: {'any': find.text(_bn.any).last});
    await tester.tap(find.text(_bn.any).last);
    await settleApp(tester);
    await tester.tap(find.text(_bn.status).first);
    await settleApp(tester);
    await _shot(tester, key, 'memo/status', marks: {'draft': find.text(statusLabel('draft')).last});
    await tester.tap(find.text(statusLabel('draft')).last);
    await settleApp(tester);
    await _shot(tester, key, 'memo/drafts', marks: {'mitu': find.text('Mitu Akter')});
    await tester.tap(find.text(statusLabel('draft')).first);
    await settleApp(tester);
    await tester.tap(find.text(_bn.any).last);
    await settleApp(tester);

    // A long press: the quick actions.
    await tester.longPress(find.text('Nusrat Jahan'));
    await settleApp(tester);
    await _shot(tester, key, 'memo/hold', marks: {
      'share': find.text(_bn.shareInvoice),
      'collect': find.text(_bn.collectAmount(formatMoney(6000))),
      'edit': find.text(_bn.edit).last,
      'cancel': find.text(_bn.cancelSale).last,
    });
    Navigator.of(tester.element(find.text(_bn.shareInvoice))).pop();
    await settleApp(tester);

    // The memo.
    await tester.tap(find.text('Nusrat Jahan'));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 4400);
    await settleApp(tester);
    await _shot(tester, key, 'memo/detail', height: 4400, marks: {
      'print': find.byTooltip(_bn.print),
      'menu': find.byType(PopupMenuButton<String>),
      'phone': find.text('Redmi Note 14 (6/128)'),
      'serial': find.textContaining('864213057712349'),
      'profit': find.text(_bn.profit),
      'payments': find.text(_bn.paymentHistory),
      'history': find.text(_bn.memoHistory),
      'share': find.text(_bn.share),
      'collect': find.text(_bn.collectAmount(formatMoney(6000))),
    });
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await tester.tap(find.byTooltip(_bn.print));
    await settleApp(tester);
    await _shot(tester, key, 'memo/paper', marks: {'a4': find.text(invoiceFormatLabel(_bn, InvoiceFormat.a4)).last, 'roll': find.text(invoiceFormatLabel(_bn, InvoiceFormat.roll80)).last});
    Navigator.of(tester.element(find.text(invoiceFormatLabel(_bn, InvoiceFormat.a4)).last)).pop();
    await settleApp(tester);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settleApp(tester);
    await _shot(tester, key, 'memo/menu', marks: {
      'edit': find.text(_bn.edit).last,
      'return': find.text(_bn.returnItems),
      'claim': find.text(_bn.startClaimForLine),
      'call': find.text(_bn.callCustomer),
      'cancel': find.text(_bn.cancelSale).last,
    });
    await tester.tap(find.text(_bn.edit).last);
    await settleApp(tester);
    await _shot(tester, key, 'memo/edit', marks: {'save': find.textContaining(_bn.save).last});
    router.pop();
    await settleApp(tester);

    // Cancelling: the memo stays, marked.
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settleApp(tester);
    await tester.tap(find.text(_bn.cancelSale).last);
    await settleApp(tester);
    await _shot(tester, key, 'memo/cancel', marks: {
      'refunded': find.text(_bn.cancelRefundedYes),
      'advance': find.text(_bn.cancelRefundedNo),
      'reason': _field(_bn.cancelReasonOptional),
      'keep': find.text(_bn.keepSale),
      'confirm': find.text(_bn.cancelSale).last,
    });
    await tester.tap(find.text(_bn.cancelRefundedYes));
    await settleApp(tester);
    await _shot(tester, key, 'memo/cancel-yes', marks: {'refunded': find.text(_bn.cancelRefundedYes), 'confirm': find.text(_bn.cancelSale).last});
    await tester.tap(find.text(_bn.cancelSale).last);
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 4400);
    await settleApp(tester);
    await _shot(tester, key, 'memo/cancelled', height: 4400, marks: {'history': find.text(_bn.memoHistory), 'chip': find.text(statusLabel('cancelled')).first});
  });

  shots('sales return', (tester) async {
    _returnVideo = true;
    addTearDown(() {
      _returnVideo = false;
      _returnSaved = false;
    });
    final key = GlobalKey();
    await _pump(tester, key, '/sales');
    await _shot(tester, key, 'return/sales', marks: {'returns': find.byTooltip(_bn.salesReturns)});
    await tester.tap(find.byTooltip(_bn.salesReturns));
    await settleApp(tester);
    await _shot(tester, key, 'return/list', marks: {
      'summary': find.text(_bn.refunded),
      'farhana': find.text('Farhana Akter'),
      'new': find.text(_bn.newReturn).last,
      'search': find.byType(TextField).first,
    });
    await tester.tap(find.text(_bn.newReturn).last);
    await settleApp(tester);
    await _shot(tester, key, 'return/new', marks: {'field': find.byType(TextField).first, 'scan': find.byTooltip(_bn.scan).first, 'find': find.byTooltip(_bn.find)});
    await tester.enterText(find.byType(TextField).first, 'INV-1044');
    await settleApp(tester);
    await tester.tap(find.byTooltip(_bn.find));
    await settleApp(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    const tall = 3400.0;
    Map<String, Finder> form() => {
          'parent': find.text('Karim Traders'),
          'refundChip': find.text(_bn.refundOnly).first,
          'exchangeChip': find.text(_bn.exchangeInstead).first,
          'jbl': find.text('JBL Tune 520BT হেডফোন'),
          'charger': find.text('Anker 33W Charger'),
          'glass': find.text('টেম্পারড গ্লাস'),
          'canGlass': find.textContaining('৫টির'),
          'cash': find.text(_bn.refundInCash),
          'credit': find.text(_bn.refundAsCredit),
          'condition': find.text(statusLabel('resellable')),
          'defective': find.text(statusLabel('defective')),
          'reason': _field(_bn.reasonOptional),
          'add': find.text(_bn.addExchangeItem),
          'pays': find.textContaining(_bn.customerPays),
          'save': find.text(_bn.recordReturn),
          'saveExchange': find.text(_bn.recordExchange),
        };
    tester.view.physicalSize = const Size(1080, tall);
    await settleApp(tester);
    await _shot(tester, key, 'return/found', height: tall, marks: form());
    await tester.tap(find.byIcon(AppIcons.add).first);
    await settleApp(tester);
    await _shot(tester, key, 'return/one', height: tall, marks: form());
    await tester.tap(find.text(statusLabel('defective')));
    await settleApp(tester);
    await _shot(tester, key, 'return/defective', height: tall, marks: form());
    await tester.tap(find.text(_bn.refundInCash));
    await settleApp(tester);
    await _shot(tester, key, 'return/cash', height: tall, marks: form());

    // Something else instead.
    await tester.tap(find.text(_bn.exchangeInstead).first);
    await settleApp(tester);
    await _shot(tester, key, 'return/exchange', height: tall, marks: form());
    await tester.tap(find.text(_bn.addExchangeItem));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await tester.enterText(find.byType(TextField).last, 'xiaomi');
    await settleApp(tester);
    await _shot(tester, key, 'return/pick', marks: {'row': find.text('Xiaomi 20000mAh পাওয়ার ব্যাংক').last});
    await tester.tap(find.text('Xiaomi 20000mAh পাওয়ার ব্যাংক').last);
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, tall);
    await settleApp(tester);
    await _shot(tester, key, 'return/added', height: tall, marks: {...form(), 'power': find.text('Xiaomi 20000mAh পাওয়ার ব্যাংক')});
    await tester.tap(find.byIcon(AppIcons.add).last);
    await settleApp(tester);
    await tester.enterText(_field(_bn.reasonOptional).first, 'হেডফোনের এক পাশে শব্দ নেই');
    await settleApp(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'return/two', height: tall, marks: {...form(), 'power': find.text('Xiaomi 20000mAh পাওয়ার ব্যাংক'), 'collected': _field(_bn.collectedNow)});
    await tester.tap(find.text(_bn.recordExchange));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    tester.view.physicalSize = const Size(1080, 2400);
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'return/saved', marks: {'toast': find.text(_bn.exchangeRecorded), 'karim': find.text('Karim Traders').first});
    await settleApp(tester);
    await tester.pump(const Duration(seconds: 6));
    await settleApp(tester);
    await _shot(tester, key, 'return/list-after', marks: {'karim': find.text('Karim Traders').first, 'summary': find.text(_bn.refunded)});

    // The return itself: what came back, what went out instead.
    await tester.tap(find.text('Karim Traders').first);
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 3400);
    await settleApp(tester);
    await _shot(tester, key, 'return/detail', height: 3400, marks: {
      'slip': find.byTooltip(_bn.exchangeSlip),
      'delete': find.byTooltip(_bn.delete),
      'reason': find.textContaining('হেডফোনের'),
      'power': find.text('Xiaomi 20000mAh পাওয়ার ব্যাংক'),
    });
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await tester.tap(find.byTooltip(_bn.delete));
    await settleApp(tester);
    await _shot(tester, key, 'return/delete', marks: {'body': find.text(_bn.deleteReturnBody), 'confirm': find.text(_bn.delete).last});
    Navigator.of(tester.element(find.text(_bn.deleteReturnBody))).pop();
    await settleApp(tester);
  });

  shots('purchase return', (tester) async {
    _supplierVideo = true;
    addTearDown(() {
      _supplierVideo = false;
      _supplierStep = 0;
    });
    final key = GlobalKey();
    const tall = 3400.0;
    final router = await _pump(tester, key, '/purchases');
    await _shot(tester, key, 'supplier/purchases', marks: {'returns': find.byTooltip(_bn.purchaseReturns), 'bill': find.textContaining('PUR-223')});
    await tester.tap(find.byTooltip(_bn.purchaseReturns));
    await settleApp(tester);
    await _shot(tester, key, 'supplier/list', marks: {'summary': find.text(_bn.refunded), 'first': find.text('Dhaka Mobile Wholesale'), 'new': find.text(_bn.newReturn).last, 'waiting': find.text(_bn.statusAwaitingReplacement)});

    Future<void> found(String shot) async {
      await tester.tap(find.text(_bn.newReturn).last);
      await settleApp(tester);
      await _shot(tester, key, 'supplier/new', marks: {'field': find.byType(TextField).first, 'scan': find.byTooltip(_bn.scan).first, 'find': find.byTooltip(_bn.find)});
      await tester.enterText(find.byType(TextField).first, 'PUR-223');
      await settleApp(tester);
      await tester.tap(find.byTooltip(_bn.find));
      await settleApp(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      tester.view.physicalSize = const Size(1080, tall);
      await settleApp(tester);
      await _shot(tester, key, shot, height: tall, marks: _supplierForm());
    }

    Future<void> save(String shot) async {
      await tester.tap(find.text(_bn.recordReturn));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      tester.view.physicalSize = const Size(1080, 2400);
      await tester.pump(const Duration(milliseconds: 300));
      await _shot(tester, key, shot, marks: {'toast': find.text(_bn.returnRecorded), 'first': find.text('Smart Tech Distribution').first, 'summary': find.text(_bn.refunded)});
      await settleApp(tester);
      await tester.pump(const Duration(seconds: 6));
      await settleApp(tester);
    }

    // Money off the account.
    await found('supplier/found');
    await tester.tap(find.byIcon(AppIcons.add).first);
    await settleApp(tester);
    await _shot(tester, key, 'supplier/one', height: tall, marks: _supplierForm());
    await tester.tap(find.byIcon(AppIcons.add).first);
    await settleApp(tester);
    await _shot(tester, key, 'supplier/two', height: tall, marks: _supplierForm());
    await tester.enterText(_field(_bn.reasonOptional).first, 'চার্জ হচ্ছে না');
    await settleApp(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'supplier/reason', height: tall, marks: _supplierForm());
    await save('supplier/saved');
    await _shot(tester, key, 'supplier/list-after', marks: {'first': find.text('Smart Tech Distribution').first, 'summary': find.text(_bn.refunded)});

    // Another one instead.
    await found('supplier/found-2');
    await tester.tap(find.text(_bn.replacementFromSupplier));
    await settleApp(tester);
    await _shot(tester, key, 'supplier/swap', height: tall, marks: _supplierForm());
    await tester.tap(find.text(_redmiSerials.first));
    await settleApp(tester);
    await _shot(tester, key, 'supplier/swap-serial', height: tall, marks: _supplierForm());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await tester.tap(find.text(_bn.selectDate));
    await settleApp(tester);
    await _shot(tester, key, 'supplier/date', marks: {'ok': find.byType(TextButton).last});
    final back = DateTime.now().add(const Duration(days: 7));
    if (back.month != DateTime.now().month) {
      await tester.tap(find.byTooltip(MaterialLocalizations.of(tester.element(find.byType(CalendarDatePicker))).nextMonthTooltip));
      await settleApp(tester);
    }
    await tester.tap(find.descendant(of: find.byType(CalendarDatePicker), matching: find.text(formatNumber(back.day))).first);
    await settleApp(tester);
    await _shot(tester, key, 'supplier/date-picked', marks: {'ok': find.byType(TextButton).last, 'day': find.descendant(of: find.byType(CalendarDatePicker), matching: find.text(formatNumber(back.day))).first});
    await tester.tap(find.byType(TextButton).last);
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, tall);
    await settleApp(tester);
    await tester.enterText(_field(_bn.reasonOptional).first, 'ডিসপ্লেতে দাগ');
    await settleApp(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'supplier/swap-ready', height: tall, marks: _supplierForm());
    await save('supplier/swap-saved');
    await _shot(tester, key, 'supplier/list-two', marks: {'first': find.text('Smart Tech Distribution').first, 'chip': find.text(_bn.statusAwaitingReplacement).last, 'waiting': find.text(_bn.statusAwaitingReplacement).first});
    await tester.tap(find.text(_bn.statusAwaitingReplacement).first);
    await settleApp(tester);
    await _shot(tester, key, 'supplier/waiting', marks: {'first': find.text('Smart Tech Distribution').first});

    // It came: what the supplier did.
    await tester.tap(find.text('Smart Tech Distribution').first);
    await settleApp(tester);
    await _shot(tester, key, 'supplier/detail', marks: {'write': find.text(_bn.writeWhatCame), 'status': find.text(_bn.statusAwaitingReplacement)});
    await tester.tap(find.text(_bn.writeWhatCame));
    await settleApp(tester);
    Map<String, Finder> came() => {
          for (final word in [_bn.outcomeReplaced, _bn.outcomeRepaired, _bn.outcomeCredited, _bn.outcomeRefused]) word: find.text(word),
          'serial': _field(_bn.newUnitSerial),
          'save': find.text(_bn.writeDownCount('১')),
        };
    await _shot(tester, key, 'supplier/came', marks: came());
    await tester.enterText(_field(_bn.newUnitSerial).first, '864213057719104');
    await settleApp(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'supplier/came-serial', marks: came());
    await tester.tap(find.text(_bn.writeDownCount('১')));
    await tester.pump(const Duration(milliseconds: 300));
    await settleApp(tester);
    await _shot(tester, key, 'supplier/done', marks: {'toast': find.text(_bn.writtenDown), 'status': find.text(statusLabel('replaced'))});
    await tester.pump(const Duration(seconds: 6));
    await settleApp(tester);

    // The other way in: the bill's own menu, with less left to send back by now.
    router.go('/purchases/pu3');
    await settleApp(tester);
    await _shot(tester, key, 'supplier/bill', marks: {'menu': find.byType(PopupMenuButton<String>)});
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settleApp(tester);
    await _shot(tester, key, 'supplier/bill-menu', marks: {'return': find.text(_bn.returnItems)});
    await tester.tap(find.text(_bn.returnItems));
    await settleApp(tester);
    await _shot(tester, key, 'supplier/bill-return');

    // The supplier's account, before and after the money one.
    for (final (step, shot) in [(0, 'supplier/party-before'), (1, 'supplier/party-after')]) {
      _supplierStep = step;
      router.go('/purchases');
      await settleApp(tester);
      router.go('/parties/p4');
      await settleApp(tester);
      await _shot(tester, key, shot);
    }
  });

  shots('stock', (tester) async {
    _memoVideo = true; // the memo a movement opens
    _stockVideo = true;
    _extraItems = [_cable, _adapter];
    addTearDown(() {
      _memoVideo = false;
      _stockVideo = false;
      _stockReduced = false;
      _extraItems = [];
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/home');
    const name = 'Anker 33W Charger';
    await _shot(tester, key, 'stock/home', marks: {'tab': find.text(_bn.navItems).last});
    await tester.tap(find.text(_bn.navItems).last);
    await settleApp(tester);
    await _shot(tester, key, 'stock/list', marks: {
      'value': find.text(_bn.stockValueTotal),
      'row': find.text(name),
      'rowStock': find.textContaining('১৪'),
      'filter': find.text(_bn.stock).first,
      'tab': find.text(_bn.navItems).last,
    });

    // The item: what is there, when it warns, and everything that moved it.
    await tester.tap(find.text(name));
    await settleApp(tester);
    const tall = 3400.0;
    Map<String, Finder> page() => {
          'stock': find.text(_bn.inStock),
          'alert': find.textContaining('সতর্কতা'),
          'history': find.text(_bn.stockHistory),
          'sale': find.textContaining('INV-1050'),
          'return': find.textContaining('INV-1041'),
          'purchase': find.textContaining('PUR-221'),
          'cancel': find.textContaining('INV-1036'),
          'out': find.text(_bn.movementAdjustOut),
          'adjust': find.text(_bn.adjustStock).last,
        };
    await _shot(tester, key, 'stock/page', height: tall, marks: page());
    await tester.tap(find.textContaining('INV-1050'));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await _shot(tester, key, 'stock/memo', marks: {'number': find.textContaining('INV-1050').first, 'charger': find.text(name).first});
    router.pop();
    await settleApp(tester);

    // Two are broken.
    await tester.tap(find.text(_bn.adjustStock).last);
    await settleApp(tester);
    Map<String, Finder> sheet() => {
          'title': find.text(_bn.adjustStock).last,
          'add': find.text(_bn.addStock),
          'reduce': find.text(_bn.reduceStock),
          'qty': _field(_bn.quantity),
          'all': find.textContaining('সব ('),
          'cost': _field(_bn.costPerUnit),
          'reason': _field(_bn.reason),
          'saveAdd': find.text(_bn.addStockAction),
          'saveReduce': find.text(_bn.reduceStockAction),
          'switch': find.byType(StockUnitSwitch),
        };
    await _shot(tester, key, 'stock/add', marks: sheet());
    await tester.tap(find.text(_bn.reduceStock));
    await settleApp(tester);
    await _shot(tester, key, 'stock/reduce', marks: sheet());
    await _type(tester, _bn.quantity, '2');
    await _type(tester, _bn.reason, 'নষ্ট');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'stock/reduce-two', marks: sheet());
    await tester.tap(find.text(_bn.reduceStockAction));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await _shot(tester, key, 'stock/saved', marks: {'toast': find.text(_bn.stockUpdated), ...page()});
    await tester.pump(const Duration(seconds: 6));
    await settleApp(tester);
    await _shot(tester, key, 'stock/page-after', height: tall, marks: page());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);

    // Kept by the box, counted by the piece.
    router.go('/items');
    await settleApp(tester);
    unawaited(router.push('/items/d21'));
    await settleApp(tester);
    await _shot(tester, key, 'stock/cable', marks: {'stock': find.text(_bn.inStock)});
    await tester.tap(find.text(_bn.adjustStock).last);
    await settleApp(tester);
    await _shot(tester, key, 'stock/units', marks: sheet());
    await _type(tester, _bn.quantity, '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'stock/units-five', marks: {...sheet(), 'helper': find.textContaining('= ')});
    Navigator.of(tester.element(find.text(_bn.addStockAction))).pop();
    await settleApp(tester);

  });

  // As the first part left it: two chargers fewer.
  shots('stock: short, and more than there is', (tester) async {
    _stockReduced = true;
    _extraItems = [_cable, _adapter];
    addTearDown(() {
      _stockReduced = false;
      _extraItems = [];
    });
    const name = 'Anker 33W Charger';
    final key = GlobalKey();
    final router = await _pump(tester, key, '/items');
    // What is short, with its alert level.
    await _shot(tester, key, 'stock/list-after', marks: {'filter': find.text(_bn.stock).first});
    await tester.tap(find.text(_bn.stock).first);
    await settleApp(tester);
    await _shot(tester, key, 'stock/filter', marks: {'both': find.text(_bn.stockLowOrOut), 'low': find.text(_bn.lowStock), 'out': find.text(_bn.outOfStock)});
    await tester.tap(find.text(_bn.stockLowOrOut));
    await settleApp(tester);
    await _shot(tester, key, 'stock/short', marks: {'first': find.byType(ItemTile).first, 'chip': find.text(_bn.stockLowOrOut).first});

    // Three more turn up.
    router.go('/items');
    await settleApp(tester);
    unawaited(router.push('/items/d1'));
    await settleApp(tester);
    await tester.tap(find.text(_bn.adjustStock).last);
    await settleApp(tester);
    await _shot(tester, key, 'stock/add-after');
    await _type(tester, _bn.quantity, '3');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'stock/add-three');
    Navigator.of(tester.element(find.text(_bn.addStockAction))).pop();
    await settleApp(tester);

    // More on a bill than there is.
    router.go('/items');
    await settleApp(tester);
    unawaited(router.push('/pos?item=d1'));
    await settleApp(tester);
    await _shot(tester, key, 'stock/sale', marks: {'line': _line(name), 'qty': find.byType(QtyStepper).first});
    await tester.tap(find.descendant(of: find.byType(QtyStepper).first, matching: find.byType(InkWell)).first);
    await settleApp(tester);
    await _shot(tester, key, 'stock/sale-type', marks: {'box': find.byType(TextField).last, 'ok': find.text(_bn.ok).last});
    await tester.enterText(find.byType(TextField).last, '20');
    await settleApp(tester);
    await _shot(tester, key, 'stock/sale-typed');
    await tester.tap(find.text(_bn.ok).last);
    await settleApp(tester);
    await _shot(tester, key, 'stock/sale-over', marks: {'line': _line(name), 'only': find.textContaining('স্টকে মাত্র')});

    // Something not worth counting.
    router.go('/items');
    await settleApp(tester);
    unawaited(router.push('/items/d1/edit'));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 6000);
    await settleApp(tester);
    Map<String, Finder> form() => {'track': find.text(_bn.trackStock), 'switch': find.descendant(of: find.ancestor(of: find.text(_bn.trackStock), matching: find.byType(ListTile)), matching: find.byType(Switch)), 'alert': _field(_bn.lowStockAlertAt), 'save': find.text(_bn.save).last};
    await _shot(tester, key, 'stock/edit', height: 6000, marks: form());
    await tester.tap(find.text(_bn.trackStock));
    await settleApp(tester);
    await _shot(tester, key, 'stock/edit-off', height: 6000, marks: form());
  });

  // What ran out or is about to, and one tap that puts it on a purchase.
  shots('restock', (tester) async {
    _restockVideo = true;
    _extraItems = [_earphone, _adapter];
    addTearDown(() {
      _restockVideo = false;
      _purchaseSaved = false;
      _extraItems = [];
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/home');
    Map<String, Finder> home() => {
          'outPill': find.text(_bn.stockOutCount(2)),
          'lowPill': find.textContaining('স্টক কম').first,
          'outTitle': find.textContaining('${_bn.outOfStock} · '),
          'lowTitle': find.textContaining('${_bn.lowStock} · '),
          'all': find.text(_bn.seeAll),
          'adapter': find.text('Samsung 25W অ্যাডাপ্টার'),
          'earphone': find.text('Oraimo Earphone'),
        };
    await _shot(tester, key, 'restock/home', marks: home());
    await _shot(tester, key, 'restock/home-tall', height: 5200, marks: home());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);

    // Where the level is set.
    unawaited(router.push('/items/d20/edit'));
    await settleApp(tester);
    await _shot(tester, key, 'restock/edit', height: 6000, marks: {'alert': _field(_bn.lowStockAlertAt), 'save': find.text(_bn.save).last});
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);

    // When the shop is told.
    router.go('/notification-settings');
    await settleApp(tester);
    Map<String, Finder> notify() => {'kind': find.text(_bn.notifKindLowStock), 'delay': find.text(_bn.lowStockDelayTitle)};
    await _shot(tester, key, 'restock/notify', height: 4200, marks: notify());
    await tester.ensureVisible(find.text(_bn.lowStockDelayTitle));
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await tester.scrollUntilVisible(find.text(_bn.lowStockDelayTitle), 300, scrollable: find.byType(Scrollable).first);
    await settleApp(tester);
    await tester.tap(find.text(_bn.lowStockDelayTitle));
    await settleApp(tester);
    await _shot(tester, key, 'restock/delay', marks: {'m15': find.text(_bn.minutesCount(15)).last, 'm30': find.text(_bn.minutesCount(30)).last});

    // Home's red pill lists what is gone; its filter, what is nearly gone too.
    router.go('/home');
    await settleApp(tester);
    await tester.tap(find.text(_bn.stockOutCount(2)));
    await settleApp(tester);
    Map<String, Finder> list() => {'row': find.byType(ItemTile).first, 'last': find.byType(ItemTile).last, 'chip': find.text(_bn.stockLowOrOut).first, 'buy': find.textContaining('ক্রয় করুন')};
    await _shot(tester, key, 'restock/out', marks: {...list(), 'chip': find.text(_bn.outOfStock).first});
    await tester.tap(find.text(_bn.outOfStock).first);
    await settleApp(tester);
    await _shot(tester, key, 'restock/filter', marks: {'low': find.text(_bn.lowStock), 'out': find.text(_bn.outOfStock), 'both': find.text(_bn.stockLowOrOut).last});
    await tester.tap(find.text(_bn.stockLowOrOut).last);
    await settleApp(tester);
    await _shot(tester, key, 'restock/list', marks: list());

    // All of them on one purchase. The watches can wait.
    await tester.tap(find.textContaining('ক্রয় করুন'));
    await settleApp(tester);
    const watch = 'Oraimo Watch 5 Lite';
    Finder line(String name) => find.ancestor(of: find.text(name), matching: find.byType(AppCard)).first;
    Map<String, Finder> bill() => {
          'supplier': find.text(_bn.chooseSupplier),
          for (final (mark, name) in [('watch', watch), ('earphone', 'Oraimo Earphone'), ('adapter', 'Samsung 25W অ্যাডাপ্টার'), ('cover', 'সিলিকন ব্যাক কভার')]) mark: line(name),
          'watchQty': find.descendant(of: line(watch), matching: find.byType(QtyStepper)),
          'earphoneQty': find.descendant(of: line('Oraimo Earphone'), matching: find.byType(QtyStepper)),
          'adapterQty': find.descendant(of: line('Samsung 25W অ্যাডাপ্টার'), matching: find.byType(QtyStepper)),
          'coverQty': find.descendant(of: line('সিলিকন ব্যাক কভার'), matching: find.byType(QtyStepper)),
          'receive': find.text(_bn.receiveStock),
        };
    await _shot(tester, key, 'restock/buy', marks: bill());
    final swipe = await tester.startGesture(tester.getCenter(find.text(watch)));
    for (var i = 0; i < 6; i++) {
      await swipe.moveBy(const Offset(-30, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await _shot(tester, key, 'restock/swipe');
    await swipe.moveBy(const Offset(-150, 0));
    await swipe.up();
    await settleApp(tester);
    await _shot(tester, key, 'restock/buy-undo', marks: {...bill(), 'undo': find.text(_bn.undo)});
    ScaffoldMessenger.of(tester.element(find.text('Oraimo Earphone'))).clearSnackBars();
    await tester.pump(const Duration(seconds: 1));
    await settleApp(tester);
    await _shot(tester, key, 'restock/buy-three', marks: bill());

    Future<void> count(String name, String qty, String shot) async {
      await tester.tap(find.descendant(of: find.descendant(of: line(name), matching: find.byType(QtyStepper)), matching: find.byType(InkWell)).first);
      await settleApp(tester);
      await _shot(tester, key, 'restock/$shot-qty', marks: {'field': find.byType(TextField).last, 'ok': find.text(_bn.ok)});
      await tester.enterText(find.byType(TextField).last, qty);
      await tester.tap(find.text(_bn.ok));
      await settleApp(tester);
      await _shot(tester, key, 'restock/$shot', marks: bill());
    }

    await count('সিলিকন ব্যাক কভার', '20', 'one');
    await count('Samsung 25W অ্যাডাপ্টার', '10', 'two');
    await count('Oraimo Earphone', '20', 'three');
    await tester.tap(find.text(_bn.chooseSupplier));
    await settleApp(tester);
    await _shot(tester, key, 'restock/supplier', marks: {'row': find.text('Smart Tech Distribution').last});
    await tester.tap(find.text('Smart Tech Distribution').last);
    await settleApp(tester);
    await _shot(tester, key, 'restock/ready', marks: bill());
    await tester.tap(find.text(_bn.receiveStock).last);
    await settleApp(tester);
    await _shot(tester, key, 'restock/pay', marks: {'paid': _field(_bn.paidNow), 'receive': find.text(_bn.receiveStock).last});
    await tester.tap(find.text(_bn.receiveStock).last);
    await settleApp(tester);
    // Back on the list, which the goods have left.
    await _shot(tester, key, 'restock/saved', marks: {'note': find.text(_bn.purchaseSaved), ...list()});
    // First "saved", then the labels' offer.
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(seconds: 14));
      await settleApp(tester);
    }
    await _shot(tester, key, 'restock/list-after', marks: list());
    router.go('/home');
    await settleApp(tester);
    await _shot(tester, key, 'restock/home-after', marks: home());
  });

  shots('expenses', (tester) async {
    _expenseVideo = true;
    addTearDown(() {
      _expenseVideo = false;
      _expensesSaved = 0;
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/more');
    await _shot(tester, key, 'expense/more', marks: {'expenses': find.text(_bn.expenses).first, 'reports': find.text(_bn.reports).first});

    // The month: what went where, and every expense under its day.
    await tester.tap(find.text(_bn.expenses).first);
    await settleApp(tester);
    Map<String, Finder> month() => {
          'total': find.text(_bn.shopExpense),
          for (final (mark, name) in [('rent', _bn.catRent), ('salary', _bn.catSalaries), ('bill', _bn.catUtilities), ('van', _bn.catTransportation), ('tea', _bn.catTeaCigarette)]) mark: find.text(name).first,
          'own': find.text(_bn.personalExpense).first,
          'range': find.byType(DateRangeChip),
          'prev': find.byTooltip(_bn.previousMonth),
          'add': find.text(_bn.qaAddExpense),
          'today': find.text(relativeDay(DateTime.now())).first,
          'billRow': find.text('নভেম্বরের কারেন্ট বিল'),
        };
    await _shot(tester, key, 'expense/month', marks: month());
    await _shot(tester, key, 'expense/month-tall', height: 4200, marks: month());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);

    // The first: how much, one tap for what, a word about it.
    await tester.tap(find.text(_bn.qaAddExpense));
    await settleApp(tester);
    Map<String, Finder> form() => {
          'own': find.text(_bn.personalExpense).first,
          'shop': find.text(_bn.shopExpense).first,
          'amount': find.byType(TextField).first,
          'tea': find.text(_bn.catTeaCigarette),
          'van': find.text(_bn.catTransportation),
          'more': find.text(_bn.moreCategories),
          'note': _field(_bn.expenseNoteOptional),
          'day': find.text(relativeDay(DateTime.now())).last,
          'cash': find.text(paymentMethodLabel('cash')).last,
          'details': find.text(_bn.moreDetails),
          'save': find.text(_bn.saveExpense),
          'another': find.text(_bn.saveAndAddAnother),
        };
    await _shot(tester, key, 'expense/form', marks: form());
    await tester.enterText(find.byType(TextField).first, '250');
    await settleApp(tester);
    await _shot(tester, key, 'expense/amount', marks: form());
    await tester.tap(find.text(_bn.catTransportation));
    await settleApp(tester);
    await _shot(tester, key, 'expense/kind', marks: form());
    await _type(tester, _bn.expenseNoteOptional, 'চকবাজার যাওয়ার ভ্যান ভাড়া');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'expense/note', marks: form());
    // How it was paid, and what is folded away.
    await tester.tap(find.text(paymentMethodLabel('cash')).last);
    await settleApp(tester);
    await _shot(tester, key, 'expense/method', marks: {'bkash': find.text(paymentMethodLabel('bkash')).last});
    router.pop();
    await settleApp(tester);
    await tester.ensureVisible(find.text(_bn.moreDetails));
    await tester.tap(find.text(_bn.moreDetails));
    await settleApp(tester);
    await _shot(tester, key, 'expense/details', height: 3600, marks: {...form(), 'receipts': find.text(_bn.receipts), 'to': _field(_bn.paidToOptional), 'party': find.text(_bn.linkPartyOptional), 'ref': _field(_bn.referenceBillOptional), 'notes': _field(_bn.notes)});
    await tester.tap(find.text(_bn.moreDetails));
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);

    // Saved, and straight to the next: a kind the list does not have.
    await tester.tap(find.text(_bn.saveAndAddAnother));
    await settleApp(tester);
    await _shot(tester, key, 'expense/another-saved', marks: form());
    await tester.pump(const Duration(seconds: 12));
    await settleApp(tester);
    await _shot(tester, key, 'expense/another', marks: form());
    await tester.enterText(find.byType(TextField).first, '450');
    await settleApp(tester);
    await _shot(tester, key, 'expense/oil-amount', marks: form());
    await tester.tap(find.text(_bn.moreCategories));
    await settleApp(tester);
    await _shot(tester, key, 'expense/kinds', marks: {'title': find.text(_bn.whatKindOfExpense), 'new': _field(_bn.writeNewCategory), 'add': find.text(_bn.add).last});
    await _type(tester, _bn.writeNewCategory, 'জেনারেটরের তেল');
    await settleApp(tester);
    await _shot(tester, key, 'expense/kinds-typed', marks: {'new': _field(_bn.writeNewCategory), 'add': find.text(_bn.add).last});
    await tester.tap(find.text(_bn.add).last);
    await settleApp(tester);
    await _shot(tester, key, 'expense/oil', marks: {...form(), 'oil': find.text('জেনারেটরের তেল')});
    await tester.tap(find.text(_bn.saveAndAddAnother));
    await settleApp(tester);
    await tester.pump(const Duration(seconds: 12));
    await settleApp(tester);

    // The owner's own spending, apart from the shop's.
    await tester.tap(find.text(_bn.personalExpense).first);
    await settleApp(tester);
    await _shot(tester, key, 'expense/own', marks: {...form(), 'kind': find.text(_bn.catHousehold), 'hint': find.text(_bn.personalExpenseHint)});
    await tester.enterText(find.byType(TextField).first, '2000');
    await tester.tap(find.text(_bn.catHousehold));
    await settleApp(tester);
    await _shot(tester, key, 'expense/own-filled', marks: {...form(), 'kind': find.text(_bn.catHousehold), 'hint': find.text(_bn.personalExpenseHint)});
    await tester.tap(find.text(_bn.saveExpense));
    await settleApp(tester);
    await _shot(tester, key, 'expense/saved', marks: month());
    await tester.pump(const Duration(seconds: 12));
    await settleApp(tester);
    await _shot(tester, key, 'expense/after', marks: month());
    await _shot(tester, key, 'expense/after-tall', height: 4200, marks: {...month(), 'oil': find.text('জেনারেটরের তেল').last});
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);

    // A line is a filter; an expense opens, to put right or delete.
    await tester.tap(find.text(_bn.catTransportation).first);
    await settleApp(tester);
    await _shot(tester, key, 'expense/only', marks: {...month(), 'chip': find.text(_bn.onlyThis(_bn.catTransportation))});
    router.go('/expenses/x5');
    await settleApp(tester);
    await _shot(tester, key, 'expense/one', marks: {'edit': find.byIcon(AppIcons.edit), 'delete': find.byIcon(AppIcons.delete)});

    // The month's account: what is left once the expenses are off.
    router.go('/reports');
    await settleApp(tester);
    await _shot(tester, key, 'expense/report', marks: {'gross': find.text(_bn.profitFromSales), 'shop': find.text(_bn.shopExpense), 'net': find.text(_bn.realProfit), 'own': find.text(_bn.personalExpense), 'left': find.text(_bn.leftAfterAll)});
  });

  shots('categories', (tester) async {
    _categories = const [('k1', 'মোবাইল ফোন'), ('k2', 'হেডফোন ও ঘড়ি'), ('k3', 'চার্জার ও পাওয়ার ব্যাংক'), ('k4', 'কভার, গ্লাস, ক্যাবল')];
    addTearDown(() => _categories = []);
    final key = GlobalKey();
    final router = await _pump(tester, key, '/more');
    unawaited(router.push('/store-settings'));
    await settleApp(tester);
    final row = find.text(_bn.categories).first;
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
    await settleApp(tester);
    await _shot(tester, key, 'category/settings', marks: {'row': row});
    unawaited(router.push('/categories'));
    await settleApp(tester);
    Map<String, Finder> list() => {'add': find.byType(FloatingActionButton), for (final (id, name) in _categories) id: find.text(name)};
    await _shot(tester, key, 'category/list', marks: list());
    await tester.tap(find.byType(FloatingActionButton));
    await settleApp(tester);
    Map<String, Finder> sheet() => {'name': find.byType(TextField).last, 'save': find.text(_bn.save).last};
    await _shot(tester, key, 'category/new', marks: sheet());
    await tester.enterText(find.byType(TextField).last, 'স্মার্ট ওয়াচ');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'category/new-filled', marks: sheet());
    await tester.tap(find.text(_bn.save).last);
    await settleApp(tester);
    await _shot(tester, key, 'category/list-new', marks: list());
    // Dragged up, above the chargers.
    _categories = [_categories[0], _categories[1], _categories[4], _categories[2], _categories[3]];
    router.pop();
    await settleApp(tester);
    unawaited(router.push('/categories'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    final scope = ProviderScope.containerOf(tester.element(find.byType(Scaffold).last));
    await scope.read(catalogProvider.notifier).sync();
    await settleApp(tester);
    await _shot(tester, key, 'category/list-moved', marks: list());
    await tester.tap(find.text('মোবাইল ফোন'));
    await settleApp(tester);
    await _shot(tester, key, 'category/actions', marks: {'items': find.text(_bn.showItems), 'rename': find.text(_bn.rename), 'delete': find.text(_bn.delete).last});
    await tester.tap(find.text(_bn.showItems));
    await settleApp(tester);
    await _shot(tester, key, 'category/items');
    Navigator.of(tester.element(find.text('Vivo Y19s (6/128)').last)).pop();
    await settleApp(tester);

    // On a product: the watch's page, its form.
    router.go('/items/new');
    await settleApp(tester);
    await _type(tester, 'নাম', 'Oraimo Watch 5 Lite');
    await _type(tester, 'বিক্রির দাম', '1850');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    final details = find.text(_bn.moreDetails);
    await _shot(tester, key, 'category/form', marks: {'more': details});
    await tester.tap(details);
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 6000);
    await settleApp(tester);
    Map<String, Finder> chips() => {'title': find.text(_bn.categories).last, 'watch': find.widgetWithText(FilterChip, 'স্মার্ট ওয়াচ'), 'head': find.widgetWithText(FilterChip, 'হেডফোন ও ঘড়ি'), 'new': find.widgetWithText(ActionChip, _bn.newLabel)};
    await _shot(tester, key, 'category/form-more', height: 6000, marks: chips());
    await tester.tap(find.widgetWithText(FilterChip, 'স্মার্ট ওয়াচ'));
    await settleApp(tester);
    await _shot(tester, key, 'category/form-one', height: 6000, marks: chips());
    await tester.tap(find.widgetWithText(FilterChip, 'হেডফোন ও ঘড়ি'));
    await settleApp(tester);
    await _shot(tester, key, 'category/form-two', height: 6000, marks: chips());
    tester.view.physicalSize = const Size(1080, 2400);

    // The list, only one category.
    router.go('/items');
    await settleApp(tester);
    final chip = find.widgetWithText(OptionFilterChip<String>, _bn.category);
    await Scrollable.ensureVisible(tester.element(chip), alignment: 1);
    await settleApp(tester);
    await _shot(tester, key, 'category/items-all', marks: {'chip': chip});
    await tester.tap(chip);
    await settleApp(tester);
    await _shot(tester, key, 'category/filter', marks: {'pick': find.text('চার্জার ও পাওয়ার ব্যাংক').last});
    await tester.tap(find.text('চার্জার ও পাওয়ার ব্যাংক').last);
    await settleApp(tester);
    await _shot(tester, key, 'category/filtered', marks: {'first': find.byType(ItemTile).first, 'last': find.byType(ItemTile).last});
  });

  shots('ready list', (tester) async {
    _ticked = [];
    _bankPriced = false;
    addTearDown(() {
      _ticked = null;
      _categories = [];
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/items');
    final open = find.text(_bn.presetFromList);
    await _shot(tester, key, 'preset/empty', marks: {'open': open});
    await tester.tap(open);
    await settleApp(tester);
    Finder row(String name) => find.ancestor(of: find.text(name), matching: find.byType(CheckboxListTile));
    Finder add(int n) => find.widgetWithText(FilledButton, _bn.presetAddCount(formatNumber(n)));
    Finder all(String kind) => find.descendant(of: find.ancestor(of: find.text(kind), matching: find.byType(Row)).first, matching: find.text(_bn.tickAll));
    final phones = ['Samsung Galaxy A05', 'Samsung Galaxy A15', 'Samsung Galaxy A16'];
    await _shot(tester, key, 'preset/list', marks: {'add': add(0), 'kind': find.text('মোবাইল'), 'all': all('মোবাইল'), for (final (i, p) in phones.indexed) 'p$i': row(p)});
    for (final (i, phone) in phones.indexed) {
      await tester.tap(row(phone));
      await settleApp(tester);
      await _shot(tester, key, 'preset/pick-${i + 1}', marks: {'add': add(i + 1)});
    }
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (final (name, kind) in [('acc', 'এক্সেসরিজ'), ('tv', 'টিভি'), ('fridge', 'ফ্রিজ')]) {
      for (var i = 0; i < 80 && find.text(kind).evaluate().isEmpty; i++) {
        page.jumpTo(page.pixels + 300);
        await tester.pump();
      }
      await Scrollable.ensureVisible(tester.element(find.text(kind)), alignment: 0);
      await settleApp(tester);
      await _shot(tester, key, 'preset/$name', marks: {'kind': find.text(kind), 'all': all(kind)});
      if (name == 'acc') {
        await tester.tap(all(kind));
        await settleApp(tester);
        await _shot(tester, key, 'preset/acc-all', marks: {'all': all(kind), 'add': add(34)});
      }
    }
    page.jumpTo(0);
    await settleApp(tester);
    await _shot(tester, key, 'preset/top', marks: {'field': find.byType(TextField)});
    await tester.enterText(find.byType(TextField), 'walton');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    final tvs = ['Walton Smart TV 32"', 'Walton Smart TV 43"'];
    await _shot(tester, key, 'preset/search', marks: {'field': find.byType(TextField), for (final (i, t) in tvs.indexed) 't$i': row(t)});
    for (final (i, tv) in tvs.indexed) {
      await tester.tap(row(tv));
      await settleApp(tester);
      await _shot(tester, key, 'preset/search-${i + 1}', marks: {'add': add(35 + i)});
    }
    await tester.tap(add(36));
    for (var i = 0; i < 40 && _ticked!.isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    Future<void> sync() => ProviderScope.containerOf(tester.element(find.byType(Scaffold).last)).read(catalogProvider.notifier).sync();
    await sync();
    await settleApp(tester);
    await _shot(tester, key, 'preset/added', marks: {'toast': find.text(_bn.presetAdded(formatNumber(36)))});
    await tester.pump(const Duration(seconds: 6));
    await settleApp(tester);
    final menu = find.byTooltip(_bn.navMore).first;
    await _shot(tester, key, 'preset/items', marks: {'menu': menu});

    // One of them: its price.
    const bank = 'পাওয়ার ব্যাংক 20000mAh';
    await tester.enterText(find.byType(TextField).first, 'পাওয়ার');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'preset/found', marks: {'row': find.ancestor(of: find.text(bank), matching: find.byType(ItemTile))});
    unawaited(router.push('/items/${_listId(bank)}'));
    await settleApp(tester);
    await _shot(tester, key, 'preset/item', marks: {'edit': find.byTooltip(_bn.edit), 'adjust': find.text(_bn.adjustStock).last});
    await tester.tap(find.byTooltip(_bn.edit).first);
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 4800);
    await settleApp(tester);
    Map<String, Finder> form() => {'sale': _field('বিক্রির দাম').first, 'cost': _field(_bn.purchasePrice).first, 'stock': _field(_bn.openingStock).first, 'save': find.text(_bn.saveChanges)};
    await _shot(tester, key, 'preset/edit', height: 4800, marks: form());
    await _type(tester, 'বিক্রির দাম', '2950');
    await _type(tester, _bn.purchasePrice, '2400');
    await _type(tester, _bn.openingStock, '8');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'preset/edit-filled', height: 4800, marks: form());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await tester.tap(find.text(_bn.saveChanges));
    await settleApp(tester);
    await sync();
    await tester.pump(const Duration(seconds: 6));
    await settleApp(tester);
    await _shot(tester, key, 'preset/item-priced', marks: {'adjust': find.text(_bn.adjustStock).last});

    // The list again, from the three dots.
    router.go('/items');
    await settleApp(tester);
    await tester.enterText(find.byType(TextField).first, '');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await tester.tap(find.byTooltip(_bn.navMore).first);
    await settleApp(tester);
    await _shot(tester, key, 'preset/menu', marks: {'open': find.text(_bn.presetFromList)});
    await tester.tap(find.text(_bn.presetFromList));
    await settleApp(tester);
    await _shot(tester, key, 'preset/again', marks: {for (final (i, p) in phones.indexed) 'p$i': row(p)});
  });

  shots('price checker', (tester) async {
    _priceVideo = true;
    addTearDown(() => _priceVideo = false);
    final key = GlobalKey();
    final router = await _pump(tester, key, '/more');
    await _shot(tester, key, 'price/more', marks: {'row': find.text(_bn.priceChecker).first});

    // It opens on the scanner at once. A test runs on a computer, whose scanner is a box for the reader's code: the
    // phone's scanner is shown over it, then the code goes into the box.
    unawaited(router.push('/price-checker'));
    await settleApp(tester);
    final navigator = Navigator.of(tester.element(find.byType(ReaderScanScreen)));
    // Without its moving line (the video draws that).
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    for (final (name, photo) in [('scanner-far', 'scan-d1-far'), ('scanner', 'scan-d1')]) {
      MobileScannerPlatform.instance = _Camera(photo);
      unawaited(navigator.push<void>(MaterialPageRoute(builder: (_) => ScannerScreen(title: _bn.priceCheck, hint: _bn.scanBarcodeOrSerial))));
      await settleApp(tester);
      await _shot(tester, key, 'price/$name', marks: {'hint': find.text(_bn.scanBarcodeOrSerial).last});
      navigator.pop();
      await settleApp(tester);
      tester.takeException(); // the package says its camera has stopped while the page is taken down
    }
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await _readCode(tester, '8901001');
    Map<String, Finder> card() => {
          'search': find.byType(TextField).first, 'scan': find.byTooltip(_bn.scan), 'photo': find.byTooltip(_bn.findByPhoto),
          'card': find.ancestor(of: find.text(_bn.salePrice), matching: find.byType(Card)), 'sale': find.text(_bn.salePrice), 'price': find.text('৳১,৬৫০'),
          'wholesale': find.text(_bn.wholesale), 'mrp': find.text(_bn.mrp), 'cost': find.text(_bn.cost), 'stock': find.text(_bn.inStock), 'details': find.text(_bn.details), 'sell': find.text(_bn.sell),
        };
    await _shot(tester, key, 'price/card', marks: card());

    // "Hide cost prices", for this phone.
    router.go('/settings');
    await settleApp(tester);
    final row = find.ancestor(of: find.text(_bn.hideCost), matching: find.byType(SettingsSwitchRow));
    await tester.scrollUntilVisible(row, 300, scrollable: find.byType(Scrollable).first);
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
    await settleApp(tester);
    Map<String, Finder> hide() => {'row': row, 'switch': find.descendant(of: row, matching: find.byType(Switch))};
    await _shot(tester, key, 'price/settings', marks: hide());
    await tester.tap(find.descendant(of: row, matching: find.byType(Switch)));
    await settleApp(tester);
    await _shot(tester, key, 'price/settings-on', marks: hide());

    // Back on the card, then by name.
    unawaited(router.push('/price-checker'));
    await settleApp(tester);
    await _readCode(tester, '8901001');
    await _shot(tester, key, 'price/card-hidden', marks: card());
    await tester.enterText(find.byType(TextField).first, 'samsung');
    await tester.pump(const Duration(milliseconds: 400));
    await settleApp(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'price/found', marks: {'search': find.byType(TextField).first, 'phone': find.text('Samsung Galaxy A36 (8/256)')});
    await tester.tap(find.text('Samsung Galaxy A36 (8/256)'));
    await settleApp(tester);
    await _shot(tester, key, 'price/phone', marks: card());
  });

  shots('price checker for a seller', (tester) async {
    _priceVideo = true;
    addTearDown(() => _priceVideo = false);
    final key = GlobalKey();
    final router = await _pump(tester, key, '/more', store: _seller);
    unawaited(router.push('/price-checker'));
    await settleApp(tester);
    await _readCode(tester, '8901001');
    await _shot(tester, key, 'price/seller', marks: {'wholesale': find.text(_bn.wholesale), 'mrp': find.text(_bn.mrp), 'cost': find.text(_bn.cost), 'stock': find.text(_bn.inStock)});
  });

  shots('report', (tester) async {
    _reportVideo = true;
    _expensesSaved = 3;
    addTearDown(() {
      _reportVideo = false;
      _expensesSaved = 0;
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/more');
    await _shot(tester, key, 'report/more', marks: {'reports': find.text(_bn.reports).first});
    await tester.tap(find.text(_bn.reports).first);
    await settleApp(tester);

    // The month's account, then everything under it.
    Map<String, Finder> page() => {
          'export': find.byTooltip(_bn.exportCsv),
          'range': find.byType(DateRangeChip),
          'group': find.byType(OptionFilterChip<String>).first,
          for (final (mark, text) in [
            ('sales', _bn.totalSales), ('cost', _bn.goodsCost), ('gross', _bn.profitFromSales), ('shop', _bn.shopExpense), ('net', _bn.realProfit), ('own', _bn.personalExpense), ('left', _bn.leftAfterAll),
            ('due', _bn.stillToCollect), ('figures', _bn.moreFigures), ('avg', _bn.avgOrder), ('trend', _bn.trend), ('kinds', _bn.byCategory), ('paid', _bn.byPaymentMethod), ('services', _bn.services), ('goods', _bn.topProducts), ('buyers', _bn.topCustomers),
          ])
            mark: find.text(text).first,
          'returns': find.text(_bn.returnsCount(3)).first,
          'all': find.textContaining(_bn.seeAll).at(1),
        };
    await _shot(tester, key, 'report/top', marks: page());
    await _shot(tester, key, 'report/tall', height: 9600, marks: page());
    await tester.tap(find.text(_bn.moreFigures));
    await settleApp(tester);
    await _shot(tester, key, 'report/tall-figures', height: 9600, marks: page());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await tester.tap(find.text(_bn.moreFigures));
    await settleApp(tester);

    // Other days.
    await tester.tap(find.byType(DateRangeChip));
    await settleApp(tester);
    await _shot(tester, key, 'report/dates', marks: {
      'title': find.text(_bn.dateRange),
      for (final (mark, text) in [('today', _bn.rangeToday), ('yesterday', _bn.rangeYesterday), ('week', _bn.rangeLast7Days), ('last', _bn.rangeLastMonth), ('own', _bn.customRange)]) mark: find.text(text).last,
    });
    await tester.tap(find.text(_bn.rangeLastMonth).last);
    await settleApp(tester);
    await _shot(tester, key, 'report/last', marks: page());
    await tester.tap(find.byType(DateRangeChip));
    await settleApp(tester);
    await tester.tap(find.text(_bn.rangeThisMonth).last);
    await settleApp(tester);

    // The graph by week.
    await tester.tap(find.byType(OptionFilterChip<String>).first);
    await settleApp(tester);
    await _shot(tester, key, 'report/group', marks: {'title': find.text(_bn.group).last, 'week': find.text(_bn.byWeek).last, 'month': find.text(_bn.byMonth).last});
    await tester.tap(find.text(_bn.byWeek).last);
    await settleApp(tester);
    await _shot(tester, key, 'report/tall-week', height: 9600, marks: page());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);

    // One customer only.
    await tester.drag(find.byType(FilterBar).first, const Offset(-260, 0));
    await settleApp(tester);
    final customer = find.widgetWithText(OptionFilterChip<String>, _bn.customer);
    await _shot(tester, key, 'report/chips', marks: {'customer': customer, 'kind': find.widgetWithText(OptionFilterChip<String>, _bn.category), 'payment': find.widgetWithText(OptionFilterChip<String>, _bn.payment)});
    await tester.tap(customer);
    await settleApp(tester);
    await _shot(tester, key, 'report/customers', marks: {'title': find.text(_bn.customer).last, 'dhaka': find.text('Dhaka Gadget House').last});
    await tester.tap(find.text('Dhaka Gadget House').last);
    await settleApp(tester);
    await _shot(tester, key, 'report/one', marks: {'chip': find.widgetWithText(OptionFilterChip<String>, 'Dhaka Gadget House'), 'sales': find.text(_bn.revenue).first, 'profit': find.text(_bn.profit).first, 'due': find.text(_bn.due).first});

    // Every product, then by what each earned.
    router.go('/reports');
    await settleApp(tester);
    final month = DateTime(DateTime.now().year, DateTime.now().month);
    unawaited(router.push('/reports/breakdown?from=${isoDay(month)}&groupBy=day&tab=items'));
    await settleApp(tester);
    Map<String, Finder> list() => {
          'sort': find.byType(FilterBar).last,
          for (final (mark, name) in [('a35', 'Samsung Galaxy A36 (8/256)'), ('glass', 'টেম্পারড গ্লাস'), ('realme', 'Realme C75 (8/128)'), ('cash', 'Cash Sale'), ('dhaka', 'Dhaka Gadget House')]) mark: find.text(name),
          for (final (mark, name) in [('products', _bn.products), ('categories', _bn.categories), ('customers', _bn.customers)]) mark: find.text(name).first,
        };
    await _shot(tester, key, 'report/all', marks: list());
    await tester.tap(find.byType(FilterPill).last);
    await settleApp(tester);
    await _shot(tester, key, 'report/sort', marks: {'title': find.text(_bn.sortBy).last, 'profit': find.text(_bn.profit).last});
    await tester.tap(find.text(_bn.profit).last);
    await settleApp(tester);
    await _shot(tester, key, 'report/by-profit', marks: list());
    await tester.tap(find.text(_bn.customers).first);
    await settleApp(tester);
    await _shot(tester, key, 'report/all-customers', marks: list());
  });

  shots('report: cost hidden', (tester) async {
    _reportVideo = true;
    _expensesSaved = 3;
    addTearDown(() {
      _reportVideo = false;
      _expensesSaved = 0;
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/settings');
    final hide = find.text(_bn.hideCost);
    await tester.scrollUntilVisible(hide, 200, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 90));
    await settleApp(tester);
    Map<String, Finder> row() => {'hide': hide, 'switch': find.descendant(of: find.ancestor(of: hide, matching: find.byType(SettingsSwitchRow)), matching: find.byType(Switch))};
    await _shot(tester, key, 'report/settings', marks: row());
    await tester.tap(hide);
    await settleApp(tester);
    await _shot(tester, key, 'report/settings-hidden', marks: row());
    router.go('/more');
    await settleApp(tester);
    await tester.tap(find.text(_bn.reports).first);
    await settleApp(tester);
    await _shot(tester, key, 'report/hidden', marks: {'note': find.text(_bn.costHiddenNote), 'sales': find.text(_bn.totalSales), 'shop': find.text(_bn.shopExpense), 'due': find.text(_bn.stillToCollect)});
  });

  shots('cash', (tester) async {
    addTearDown(() => _cashSaved = _cashRaselCounted = false);
    final key = GlobalKey();
    await _pump(tester, key, '/more');
    await _shot(tester, key, 'cash/more', marks: {'cash': find.text(_bn.cashClose).first});
    await tester.tap(find.text(_bn.cashClose).first);
    await settleApp(tester);

    Map<String, Finder> page() => {
          for (final (mark, text) in [
            ('drawer', _bn.cashYourDrawer), ('opening', _bn.cashOpening), ('sales', _bn.cashSales), ('received', _bn.cashReceived), ('expenses', _bn.cashExpenses), ('refunds', _bn.cashRefunds),
            ('suppliers', _bn.cashSuppliers), ('expected', _bn.cashExpected), ('count', _bn.cashCountAction), ('others', _bn.cashOtherMethods), ('everyone', _bn.cashEveryone), ('total', _bn.cashEveryoneTotal), ('past', _bn.cashPastCloses),
          ])
            mark: find.text(text).first,
          'bkash': find.text(paymentMethodLabel('bkash')),
          'rahim': find.text('Rahim Uddin').first,
          'rasel': find.text('Rasel Ahmed').first,
        };
    await _shot(tester, key, 'cash/top', marks: page());
    await _shot(tester, key, 'cash/tall', height: 5000, marks: page());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);

    // Counting: so many of each note, or the total; what stays in the drawer.
    await tester.tap(find.text(_bn.cashCountAction).first);
    await settleApp(tester);
    Map<String, Finder> count() => {
          'title': find.text(_bn.cashCountTitle),
          'byNotes': find.text(_bn.cashByNotes),
          'byTotal': find.text(_bn.cashByTotal),
          for (final note in [1000, 500, 200, 100, 50, 20, 10, 1]) 'n$note': find.text(formatMoney(note)).first,
          for (final (i, note) in [1000, 500, 200, 100, 50, 20, 10].indexed) 'f$note': find.byType(TextField).at(i),
          'sum': find.text(_bn.cashTotalCounted).last,
          'kept': _field(_bn.cashKeptQuestion),
          'out': find.textContaining(_bn.cashTakingOut('').trim()).first,
          'note': _field(_bn.noteOptional),
          'save': find.text(_bn.cashSave),
        };
    await _shot(tester, key, 'cash/count', height: 4600, marks: count());
    await tester.tap(find.text(_bn.cashByTotal));
    await settleApp(tester);
    await _shot(tester, key, 'cash/by-total', height: 4600, marks: {'byTotal': find.text(_bn.cashByTotal), 'total': _field(_bn.cashTotalCounted)});
    await tester.tap(find.text(_bn.cashByNotes));
    await settleApp(tester);
    final boxes = find.byType(TextField);
    for (final (i, n) in [(0, '45'), (1, '23'), (3, '17'), (4, '2'), (5, '1'), (6, '1')]) {
      await tester.enterText(boxes.at(i), n);
      await settleApp(tester);
      if (i == 0) await _shot(tester, key, 'cash/count-1000', height: 4600, marks: count());
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'cash/counted', height: 4600, marks: count());
    await _type(tester, _bn.cashKeptQuestion, '5000');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'cash/kept', height: 4600, marks: count());
    await tester.tap(find.text(_bn.cashSave));
    await settleApp(tester);
    Map<String, Finder> result() => {
          'result': find.text(_bn.cashMatched),
          for (final (mark, text) in [('how', _bn.cashHowItAddsUp), ('kept', _bn.cashKept), ('out', _bn.cashHandedOver), ('notes', _bn.cashNotesCounted)]) mark: find.text(text).first,
        };
    await _shot(tester, key, 'cash/result', height: 2400, marks: result());
    await _shot(tester, key, 'cash/result-tall', height: 3600, marks: result());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);

    // Back on the page, Rasel's count in as well: everyone's drawer, and the counts before this one.
    _cashRaselCounted = true;
    await _pump(tester, key, '/more');
    await tester.tap(find.text(_bn.cashClose).first);
    await settleApp(tester);
    await _shot(tester, key, 'cash/after', marks: page());
    await _shot(tester, key, 'cash/after-tall', height: 5000, marks: page());
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await tester.ensureVisible(find.text('Rasel Ahmed').first);
    await tester.tap(find.text('Rasel Ahmed').first);
    await settleApp(tester);
    await _shot(tester, key, 'cash/person', marks: {'title': find.text(_bn.cashClosesOf('Rasel Ahmed')), 'short': find.text(_bn.cashShort(formatMoney(50)))});
  });

  shots('cash: a seller', (tester) async {
    _cashSeller = true;
    addTearDown(() => _cashSeller = _cashSaved = false);
    final key = GlobalKey();
    await _pump(tester, key, '/more', store: _seller);
    await tester.tap(find.text(_bn.cashClose).first);
    await settleApp(tester);
    await _shot(tester, key, 'cash/seller', marks: {'hint': find.text(_bn.cashBlindHint), 'count': find.text(_bn.cashCountAction).first});
    await tester.tap(find.text(_bn.cashCountAction).first);
    await settleApp(tester);
    final boxes = find.byType(TextField);
    for (final (i, n) in [(0, '18'), (1, '10'), (3, '3'), (4, '1')]) {
      await tester.enterText(boxes.at(i), n);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'cash/seller-count', marks: {'title': find.text(_bn.cashCountTitle), 'sum': find.text(_bn.cashTotalCounted).last});
    await tester.tap(find.text(_bn.cashSave));
    await settleApp(tester);
    await _shot(tester, key, 'cash/seller-result', marks: {'result': find.text(_bn.cashShort(formatMoney(50))), 'told': find.text(_bn.cashOwnerTold)});
  });

  shots('kisti', (tester) async {
    _extraItems = [_fridge];
    addTearDown(() {
      _extraItems = [];
      _kistiTaken = false;
      _kistiSms = false;
    });
    final key = GlobalKey();
    final router = await _pump(tester, key, '/items/d24/edit');
    final emi = find.text(_bn.itemEmiAllowed);
    tester.view.physicalSize = const Size(1080, 6000);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/item', height: 6000, marks: {'name': find.text('Walton ফ্রিজ 252L').first, 'price': _field(_bn.salePrice), 'emi': emi});

    // The sale: a customer, the fridge, part of it now.
    tester.view.physicalSize = const Size(1080, 2400);
    router.go('/pos');
    await settleApp(tester);
    await tester.tap(find.text(_bn.walkInCustomer));
    await settleApp(tester);
    await tester.tap(find.text('Nusrat Jahan').last);
    await settleApp(tester);
    await tester.tap(find.text('পণ্য খুঁজুন বা যোগ করুন'));
    await settleApp(tester);
    await tester.enterText(find.byType(TextField).last, 'walton');
    await settleApp(tester);
    await _shot(tester, key, 'kisti/found', marks: {'row': find.text('Walton ফ্রিজ 252L').last});
    await tester.tap(find.text('Walton ফ্রিজ 252L').last);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/cart', marks: {'customer': find.text('Nusrat Jahan'), 'line': _line('Walton ফ্রিজ 252L'), 'collect': find.text('টাকা নিন')});
    await tester.tap(find.text('টাকা নিন'));
    await settleApp(tester);
    await _type(tester, 'কত টাকা পেলেন', '10000');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    Map<String, Finder> sheet() => {
          'received': _field('কত টাকা পেলেন'),
          'due': find.textContaining('বাকি থাকবে'),
          'switch': find.text(_bn.installmentSwitch),
          'over': find.text(_bn.installmentOver),
          'often': find.text(_bn.installmentHowOften),
          'sum': find.textContaining(' × '),
          'total': find.textContaining('মোট ৳'),
          'first': find.textContaining(_bn.firstInstallment('').trim()),
          'extra': _field(_bn.serviceChargeOptional),
          'sms': find.text(_bn.smsTellCustomer),
          'complete': find.text('বিক্রি সম্পন্ন করুন'),
        };
    const tall = 4000.0;
    tester.view.physicalSize = const Size(1080, tall);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/checkout', height: tall, marks: sheet());
    await tester.tap(find.text(_bn.installmentSwitch));
    await settleApp(tester);
    await _shot(tester, key, 'kisti/on', height: tall, marks: {
      ...sheet(),
      for (final m in [1, 3, 6, 12]) 'm$m': find.text(installmentMonthsLabel(_bn, m)),
      for (final f in ['daily', 'weekly', 'every-15', 'monthly']) f: find.text(installmentFrequencyLabel(_bn, f)),
    });
    Future<void> pick(String label, String name) async {
      await tester.tap(find.text(label));
      await settleApp(tester);
      await _shot(tester, key, 'kisti/$name', height: tall, marks: sheet());
    }

    await pick(installmentMonthsLabel(_bn, 3), 'm3');
    await pick(installmentMonthsLabel(_bn, 12), 'm12');
    await pick(installmentMonthsLabel(_bn, 6), 'm6');
    await pick(installmentFrequencyLabel(_bn, 'weekly'), 'weekly');
    await pick(installmentFrequencyLabel(_bn, 'daily'), 'daily');
    await pick(installmentFrequencyLabel(_bn, 'monthly'), 'monthly');
    await tester.enterText(_field(_bn.serviceChargeOptional).first, '10');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'kisti/extra', height: tall, marks: sheet());
    await tester.tap(find.textContaining(_bn.firstInstallment('').trim()));
    await settleApp(tester);
    await _shot(tester, key, 'kisti/date', height: tall);
    Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
    await settleApp(tester);
    await tester.tap(find.text('বিক্রি সম্পন্ন করুন'));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 2400);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/done', marks: {'title': find.text(_bn.saleCompleted), 'new': find.text(_bn.newSale).last});

    // Home's tile, the list: today's, the late ones, all.
    router.go('/home');
    await settleApp(tester);
    final tile = find.text(_bn.installments).first;
    await _shot(tester, key, 'kisti/home', marks: {'tile': tile});
    await tester.tap(tile);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/today', marks: {
      'today': find.textContaining(_bn.today).first,
      'late': find.textContaining(_bn.installmentsLate).first,
      'all': find.textContaining(_bn.all).first,
      'rafiq': find.text('Rafiq Hasan'),
      'take': find.text(_bn.takeAmount(formatMoney(5834))),
      'sumon': find.text('Sumon Ahmed'),
      'other': find.text(_bn.takeOther).last,
      'settings': find.byTooltip(_bn.installmentSettingsTitle),
    });
    await tester.tap(find.text(_bn.takeAmount(formatMoney(5834))));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, key, 'kisti/taken', marks: {'toast': find.text(_bn.installmentTaken)});
    await settleApp(tester);
    await tester.pump(const Duration(seconds: 6));
    await settleApp(tester);
    await _shot(tester, key, 'kisti/today-after', marks: {'sumon': find.text('Sumon Ahmed'), 'other': find.text(_bn.takeOther).last});
    await tester.tap(find.text(_bn.takeOther).last);
    await settleApp(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'kisti/other', marks: {'amount': _field(_bn.amount), 'bkash': find.text(paymentMethodLabel('bkash')).last, 'save': find.text(_bn.save).last});
    Navigator.of(tester.element(find.text(_bn.save).last)).pop();
    await settleApp(tester);
    await tester.tap(find.textContaining(_bn.installmentsLate).first);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/late', marks: {'mitu': find.text('Mitu Akter'), 'sms': find.byTooltip(_bn.smsReminder).first, 'chip': find.textContaining(_bn.lateAmount('').trim()).first});
    await tester.tap(find.textContaining(_bn.all).first);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/all', marks: {'nusrat': find.text('Nusrat Jahan')});

    // Mitu's memo, with her card.
    await tester.tap(find.textContaining(_bn.installmentsLate).first);
    await settleApp(tester);
    await tester.tap(find.text('Mitu Akter'));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 4400);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/memo', height: 4400, marks: {
      'card': find.text(_bn.installmentCard),
      'paidOn': find.textContaining(_bn.installmentPaidOn('').trim()).last,
      'late': find.text(_bn.installmentsLate).last,
      'seeAll': find.text(_bn.seeAll),
      'take': find.text(_bn.takeAmount(formatMoney(2500))),
      'menu': find.byType(PopupMenuButton<String>),
    });

    // An old memo left on credit, put on installments from its menu.
    tester.view.physicalSize = const Size(1080, 2400);
    router.go('/sales/sm1');
    await settleApp(tester);
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/menu', marks: {'start': find.text(_bn.onInstallments)});
    await tester.tap(find.text(_bn.onInstallments));
    await settleApp(tester);
    await _shot(tester, key, 'kisti/start', marks: {'down': find.text(_bn.downPayment), 'start': find.text(_bn.startInstallments)});
    Navigator.of(tester.element(find.text(_bn.startInstallments))).pop();
    await settleApp(tester);

    // The shop's own terms.
    router.go('/installment-settings');
    await settleApp(tester);
    await _shot(tester, key, 'kisti/settings', marks: {
      'often': find.text(_bn.installmentHowOften),
      'every15': find.text(installmentFrequencyLabel(_bn, 'every-15')),
      'add': find.text(_bn.installmentAddKind),
      'over': find.text(_bn.installmentOver),
      'm6': find.text(installmentMonthsLabel(_bn, 6)),
      'reminder': find.text(_bn.installmentReminderRow),
    });
    await tester.tap(find.text(_bn.installmentAddKind));
    await settleApp(tester);
    await _shot(tester, key, 'kisti/add-kind', marks: {'days': find.byType(TextField).last, 'add': find.text(_bn.add).last});
    Navigator.of(tester.element(find.text(_bn.add).last)).pop();
    await settleApp(tester);

    // The reminder the app sends by itself.
    _kistiSms = true;
    router.go('/sms-settings');
    tester.view.physicalSize = const Size(1080, 5200);
    await settleApp(tester);
    await _shot(tester, key, 'kisti/sms', height: 5200, marks: {'installment': find.text(_bn.smsEventInstallment)});
  });
}
