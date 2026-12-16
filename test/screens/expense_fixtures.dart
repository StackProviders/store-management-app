// A shop's month as the server answers it (API_CONTRACT §9, §12.1), for the
// expense tests and their screenshots. The figures add up, as the server's do.
import 'package:dio/dio.dart';

import 'fixtures.dart';

Map<String, Object?> _expense(String id, String category, num amount, int hoursAgo, {String? description, bool personal = false, String method = 'cash', String? vendor}) => {
      'id': id,
      'category': category,
      'amount': amount,
      'description': description,
      'expenseDate': DateTime.now().toUtc().subtract(Duration(hours: hoursAgo)).toIso8601String(),
      'paymentMethod': method,
      'vendorName': vendor,
      'attachments': <String>[],
      'personal': personal,
      'linked': false,
    };

List<Map<String, Object?>> expenseRows() => [
      _expense('e1', 'transportation', 250, 0, description: 'Van fare'),
      _expense('e2', 'tea_and_cigarette', 120, 0),
      _expense('e3', 'household', 1500, 30, personal: true),
      _expense('e4', 'utilities', 2900, 31, method: 'bkash', vendor: 'DESCO'),
      _expense('e5', 'generator_oil', 450, 55),
    ];

Map<String, Object?> expenseSummary() => {
      'shop': 21850,
      'personal': 15000,
      'loan': 5000,
      'count': 14,
      'categories': [
        {'category': 'household', 'kind': 'personal', 'amount': 15000, 'count': 3},
        {'category': 'rent', 'kind': 'shop', 'amount': 8000, 'count': 1},
        {'category': 'salaries', 'kind': 'shop', 'amount': 7000, 'count': 1},
        {'category': 'installment', 'kind': 'loan', 'amount': 5000, 'count': 1},
        {'category': 'utilities', 'kind': 'shop', 'amount': 2900, 'count': 1},
        {'category': 'tea_and_cigarette', 'kind': 'shop', 'amount': 1850, 'count': 5},
        {'category': 'transportation', 'kind': 'shop', 'amount': 1650, 'count': 2},
        {'category': 'generator_oil', 'kind': 'shop', 'amount': 450, 'count': 1},
      ],
      'days': [
        {'day': _day(0), 'shop': 370, 'personal': 0, 'loan': 0},
      ],
    };

String _day(int ago) => DateTime.now().subtract(Duration(days: ago)).toIso8601String().substring(0, 10);

/// [seesProfit] false is a role without cost prices.
Map<String, Object?> profitStatement({bool seesProfit = true, num netProfit = 42150}) => {
      'sales': 330500,
      'returns': 10000,
      'tax': 0,
      'uncosted': seesProfit ? 500 : null,
      'goodsCost': seesProfit ? 256000 : null,
      'grossProfit': seesProfit ? netProfit + 21850 : null,
      'expenses': 21850,
      'netProfit': seesProfit ? netProfit : null,
      'personal': 15000,
      'loanRepaid': 5000,
      'left': seesProfit ? netProfit - 20000 : null,
      'categories': <Object>[],
    };

/// What was asked of the server, newest last: `GET /expenses?…`.
final expenseCalls = <RequestOptions>[];

Map<String, Object Function(RequestOptions)> expenseRoutes({Map<String, Object?>? statement}) => {
      ...routes(),
      '/expenses': (options) {
        expenseCalls.add(options);
        if (options.method == 'POST') return (201, {'data': {'ok': true}});
        final personal = options.queryParameters['personal'];
        final category = options.queryParameters['category'];
        final rows = [
          for (final row in expenseRows())
            if ((personal == null || '${row['personal']}' == personal) && (category == null || row['category'] == category)) row,
        ];
        return {
          'data': rows,
          'meta': {'total': rows.length, 'limit': 50, 'offset': 0, 'hasMore': false},
        };
      },
      '/expenses/summary': (options) {
        expenseCalls.add(options);
        return {'data': expenseSummary()};
      },
      '/expenses/categories': (_) => {
            'data': [
              {'category': 'tea_and_cigarette', 'personal': false, 'count': 5},
              {'category': 'generator_oil', 'personal': false, 'count': 3},
              {'category': 'household', 'personal': true, 'count': 3},
            ],
          },
      '/expenses/e4': (options) {
        expenseCalls.add(options);
        return {'data': expenseRows()[3]};
      },
      '/reports/profit': (_) => {
            'data': {'statement': statement ?? profitStatement()},
          },
    };
