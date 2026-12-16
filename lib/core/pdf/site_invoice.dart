import '../../l10n/l10n.dart';
import '../models/models.dart';
import '../utils/dates.dart';
import '../utils/json.dart';
import '../utils/money.dart';
import '../widgets/form_fields.dart' show paymentMethodLabel;

/// A site's whole account as one memo (NEXT_TASKS ৪৫): the store's own memo
/// layout, with every memo's goods on it. It is a print of what is already
/// sold, not a sale: it has no number of its own.

/// Money that came for a site, or went back out of it (less than 0).
class SiteMoney {
  const SiteMoney({required this.kind, required this.date, required this.amount, this.memo, this.method});

  factory SiteMoney.fromJson(Json json) => SiteMoney(
        kind: json.str('kind'),
        date: json.date('date'),
        amount: json.money('amount'),
        memo: json.strOrNull('memo'),
        method: json.strOrNull('method'),
      );

  /// `sale` (with the memo), `payment` (later) or `back` (paid back for a return).
  final String kind;
  final DateTime? date;
  final Money amount;
  final String? memo;
  final String? method;

  String label(AppLocalizations l10n) => switch (kind) {
        'sale' => '${l10n.sitePaidAtSale} · ${memo ?? ''}',
        'back' => '${l10n.siteCashBack} · ${memo ?? ''}',
        _ => paymentMethodLabel(method ?? 'cash'),
      };

  Json toJson() => {'kind': kind, 'date': date?.toUtc().toIso8601String(), 'amount': amount, 'memo': ?memo, 'method': ?method};
}

/// Every taka in a site's `received`, oldest first (`GET /modules/sites/:id/statement`).
List<SiteMoney> siteMoney(Json account) {
  final rows = [
    for (final sale in account.objList('sales')) ...[
      if (sale.money('receivedAtSale') > 0)
        SiteMoney(kind: 'sale', date: sale.date('date'), amount: sale.money('receivedAtSale'), memo: sale.str('invoiceNumber')),
      for (final back in sale.objList('returns'))
        if (back.money('cashBack') > 0)
          SiteMoney(kind: 'back', date: back.date('date'), amount: -back.money('cashBack'), memo: sale.str('invoiceNumber')),
    ],
    for (final payment in account.objList('payments'))
      SiteMoney(kind: 'payment', date: payment.date('date'), amount: payment.money('amount'), method: payment.strOrNull('method')),
  ];
  final epoch = DateTime(2000);
  return rows..sort((a, b) => (a.date ?? epoch).compareTo(b.date ?? epoch));
}

/// [account] as the invoice PDF reads it: a line for each thing sold, with the
/// memo it was on, what came back as lines of less than nothing, and under the
/// totals when the money came and what each product adds up to. The server's
/// own figures, only laid out here.
Json siteInvoice(Json account, StoreContext? store, {DateRangeValue? range}) {
  final totals = account.obj('totals');
  final party = account.objOrNull('party');
  final returned = totals.money('returned');
  final credit = totals.money('credit');
  Json memoOf(Json sale) => {'memo': sale.str('invoiceNumber'), 'memoDate': sale['date']};
  return {
    'type': 'site',
    'referenceNumber': account.obj('site').str('name'),
    'orgName': store?.name ?? '',
    'orgLogo': ?store?.logo,
    'date': DateTime.now().toUtc().toIso8601String(),
    'partyName': party?.str('name') ?? '—',
    'customerPhone': ?party?.strOrNull('phone'),
    'billingAddress': ?account.obj('site').strOrNull('address'),
    'items': [
      for (final sale in account.objList('sales')) ...[
        for (final line in sale.objList('lines'))
          {
            'name': line.str('name'),
            'quantity': line.qty('quantity'),
            'unit': ?line.strOrNull('unit'),
            'unitPrice': line.money('price'),
            'total': line.money('total'),
            'serialNo': ?line.strOrNull('serialNo'),
            ...memoOf(sale),
          },
        for (final back in sale.objList('returns'))
          for (final line in back.objList('lines'))
            {
              'name': line.str('name'),
              'returned': true,
              'quantity': -line.qty('quantity'),
              'unit': ?line.strOrNull('unit'),
              'unitPrice': line.qty('quantity') > 0 ? roundMoney(line.money('amount') / line.qty('quantity')) : line.money('amount'),
              'total': -line.money('amount'),
              'serialNo': ?line.strOrNull('serialNo'),
              ...memoOf(sale),
              'memoDate': back['date'],
            },
      ],
    ],
    'subtotal': roundMoney(totals.money('subtotal') - returned),
    'discount': totals.money('discount'),
    'tax': totals.money('tax'),
    'total': roundMoney(totals.money('billed') - returned),
    'paidAmount': totals.money('received'),
    'due': totals.money('due'),
    'paymentStatus': totals.money('due') > 0 ? 'partial' : 'paid',
    'site': {
      'from': ?range?.from?.toIso8601String(),
      'to': ?range?.to?.toIso8601String(),
      'credit': credit,
      'wholeDue': account['otherDue'] == null ? null : roundMoney(totals.money('due') - credit + account.money('otherDue')),
      'money': [for (final row in siteMoney(account)) row.toJson()],
      'products': account['products'],
    },
  };
}
