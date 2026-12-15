import 'dart:math' as math;

import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../l10n/app_localizations.dart';

// The paddy and rice shop's weights and money (docs/SHOP_TYPES.md, NEXT_TASKS
// ১৭), as the server works them out (../store-management/lib/paddy.ts). What
// the app computes here is a preview: the server weighs every purchase and
// truck again and its figures are the ones kept.

const double tonKg = 1000;

/// A weight the way traders say it: 65 kg is 1 maund 25 kg.
({int maunds, Qty kg}) maundParts(Qty kg, double maundKg) {
  final total = math.max<double>(0, roundQty(kg));
  var maunds = roundQty(total / maundKg).floor();
  var rest = roundQty(total - maunds * maundKg);
  // 39.9996 kg left of a 40 kg maund is the next maund.
  if (rest >= maundKg) {
    maunds += 1;
    rest = roundQty(rest - maundKg);
  }
  return (maunds: maunds, kg: math.max<double>(0, rest));
}

/// "১ মণ ২৫ কেজি"; only the part there is when the other is nothing.
String formatMaunds(AppLocalizations l10n, Qty kg, double maundKg) {
  final parts = maundParts(kg, maundKg);
  if (parts.maunds == 0) return l10n.paddyKgOnly(formatQuantity(parts.kg));
  if (parts.kg == 0) return l10n.paddyMaundsOnly(formatNumber(parts.maunds));
  return l10n.paddyMaundKg(formatNumber(parts.maunds), formatQuantity(parts.kg));
}

/// What [kg] comes to at [rate] a maund, or a ton when [perTon].
Money amountFor(Qty kg, Money rate, double maundKg, {bool perTon = false}) => roundMoney(kg * rate / (perTon ? tonKg : maundKg));

/// What a farmer's paddy weighed and what is taken off it.
class PaddyWeigh {
  const PaddyWeigh({this.grossKg = 0, this.bags = 0, this.bagDeductKg = 0, this.maundDeductKg = 0, this.deductPercent = 0, this.ratePerMaund = 0});

  final Qty grossKg;
  final int bags;

  /// Kilos taken off for each bag.
  final Qty bagDeductKg;

  /// Kilos taken off every maund (ধলতা).
  final Qty maundDeductKg;

  /// The same as a percentage (module `paddyPercent`).
  final double deductPercent;
  final Money ratePerMaund;

  /// A purchase line's `paddy` (API_CONTRACT 3.7); null when it has none.
  static PaddyWeigh? fromJson(Json? json) => json == null
      ? null
      : PaddyWeigh(
          grossKg: json.qty('grossKg'),
          bags: json.integer('bags'),
          bagDeductKg: json.qty('bagDeductKg'),
          maundDeductKg: json.qty('maundDeductKg'),
          deductPercent: json.qty('deductPercent'),
          ratePerMaund: json.money('ratePerMaund'),
        );

  Json toJson() => {
        'grossKg': jsonQty(grossKg),
        if (bags > 0) 'bags': bags,
        if (bagDeductKg > 0) 'bagDeductKg': jsonQty(bagDeductKg),
        if (maundDeductKg > 0) 'maundDeductKg': jsonQty(maundDeductKg),
        if (deductPercent > 0) 'deductPercent': jsonQty(deductPercent),
        'ratePerMaund': jsonNumber(ratePerMaund),
      };

  /// Gross weight, less the bags, less the per-maund and percentage cut on
  /// what is left after the bags, gives the net weight; the amount is the
  /// net weight at the maund rate.
  PaddyWeighed weighed(double maundKg) {
    final gross = math.max<double>(0, roundQty(grossKg));
    final bagDeduct = math.min(gross, roundQty(math.max(0, bags) * bagDeductKg));
    final afterBags = roundQty(gross - bagDeduct);
    final maundDeduct = roundQty(afterBags / maundKg * maundDeductKg);
    final percentDeduct = roundQty(afterBags * math.min<double>(100, deductPercent) / 100);
    final net = math.max<double>(0, roundQty(afterBags - maundDeduct - percentDeduct));
    return PaddyWeighed(
      grossKg: gross,
      bagDeduct: bagDeduct,
      maundDeduct: maundDeduct,
      percentDeduct: percentDeduct,
      netKg: net,
      amount: amountFor(net, ratePerMaund, maundKg),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PaddyWeigh &&
      other.grossKg == grossKg &&
      other.bags == bags &&
      other.bagDeductKg == bagDeductKg &&
      other.maundDeductKg == maundDeductKg &&
      other.deductPercent == deductPercent &&
      other.ratePerMaund == ratePerMaund;

  @override
  int get hashCode => Object.hash(grossKg, bags, bagDeductKg, maundDeductKg, deductPercent, ratePerMaund);
}

class PaddyWeighed {
  const PaddyWeighed({required this.grossKg, required this.bagDeduct, required this.maundDeduct, required this.percentDeduct, required this.netKg, required this.amount});

  final Qty grossKg;
  final Qty bagDeduct;
  final Qty maundDeduct;
  final Qty percentDeduct;
  final Qty netKg;
  final Money amount;

  Qty get deductKg => roundQty(grossKg - netKg);

  /// The server's figures for a saved line (`paddy` on a purchase line).
  factory PaddyWeighed.fromJson(Json json) => PaddyWeighed(
        grossKg: json.qty('grossKg'),
        bagDeduct: json.qty('bagDeduct'),
        maundDeduct: json.qty('maundDeduct'),
        percentDeduct: json.qty('percentDeduct'),
        netKg: json.qty('netKg'),
        amount: json.money('amount'),
      );
}

/// What a truck's costs come to for the shop: the fare only when the shop pays it.
Money truckCosts({required Money fare, required bool fareByShop, required Money labour, Money commission = 0}) =>
    roundMoney((fareByShop ? fare : 0) + labour + commission);

/// A truck's profit: what the mill pays, less what the paddy cost, less the shop's costs on it.
Money truckProfit({required Money amount, required Money cost, required Money fare, required bool fareByShop, required Money labour, Money commission = 0}) =>
    roundMoney(amount - cost - truckCosts(fare: fare, fareByShop: fareByShop, labour: labour, commission: commission));

/// "বস্তা ৫০ · ধলতা ৫০": what the deducted kilos are made of.
String paddyDeductionParts(AppLocalizations l10n, PaddyWeighed w) => [
      if (w.bagDeduct > 0) l10n.paddyDeductBags(formatQuantity(w.bagDeduct)),
      if (w.maundDeduct > 0) l10n.paddyDeductMaund(formatQuantity(w.maundDeduct)),
      if (w.percentDeduct > 0) l10n.paddyDeductPercent(formatQuantity(w.percentDeduct)),
    ].join(' · ');

/// A weighed purchase line's weights for the printed memo, one to a line:
/// gross weight, what was deducted, net weight. [paddy] is the line's
/// `paddy` (API_CONTRACT 3.7). The rate and the amount have their own columns.
List<String> paddyMemoLines(AppLocalizations l10n, Json paddy) {
  final w = PaddyWeighed.fromJson(paddy);
  final bags = paddy.integer('bags');
  final parts = paddyDeductionParts(l10n, w);
  return [
    '${l10n.paddyGrossWeight}: ${[l10n.paddyKgOnly(formatQuantity(w.grossKg)), if (bags > 0) l10n.paddyBagsCount(formatNumber(bags))].join(' · ')}',
    if (w.deductKg > 0) '${l10n.paddyDeduction}: ${[l10n.paddyKgOnly(formatQuantity(w.deductKg)), if (parts.isNotEmpty) '($parts)'].join(' ')}',
    '${l10n.paddyNetWeight}: ${l10n.paddyKgOnly(formatQuantity(w.netKg))}',
  ];
}
