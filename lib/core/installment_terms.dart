import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'utils/json.dart';
import 'utils/money.dart';

/// How often an installment falls, as the server names it.
const installmentFrequencies = ['daily', 'weekly', 'monthly'];

/// How many installments each kind usually has, until the shop types its own.
const _usualCount = {'daily': 30, 'weekly': 10, 'monthly': 6};

/// What the shop and the customer agree on for a sale on installments
/// (NEXT_TASKS ১৮): how often, how many, what it adds to the price, and the
/// first day. Sent inside `POST /sales` (API_CONTRACT §7).
@immutable
class InstallmentTerms {
  const InstallmentTerms({this.frequency = 'monthly', this.count = 6, this.extra = 0, this.percent = true, this.firstDay});

  /// The terms of an earlier sale, for the next one: all but its first day.
  factory InstallmentTerms.fromJson(Json json) => InstallmentTerms(
        frequency: installmentFrequencies.contains(json.str('frequency')) ? json.str('frequency') : 'monthly',
        count: json.integer('months', 6),
        extra: json.money('serviceCharge'),
        percent: json.str('serviceChargeType') != 'amount',
      );

  final String frequency;
  final int count;

  /// On what is left to pay: a percent of it, or taka.
  final Money extra;
  final bool percent;

  /// The day picked for the first one; null is a day, a week or a month from now.
  final DateTime? firstDay;

  /// What the server takes: a year of daily ones at the most.
  static const maxCount = 366;
  bool get valid => count >= 1 && count <= maxCount;

  /// Midday, so the day stays the same one whatever the phone's time zone.
  DateTime get first {
    if (firstDay case final day?) return DateTime(day.year, day.month, day.day, 12);
    final now = DateTime.now();
    return switch (frequency) {
      'daily' => DateTime(now.year, now.month, now.day + 1, 12),
      'weekly' => DateTime(now.year, now.month, now.day + 7, 12),
      // From 31 January the next month's is the 28th.
      _ => DateTime(now.year, now.month + 1, math.min(now.day, DateTime(now.year, now.month + 2, 0).day), 12),
    };
  }

  InstallmentTerms copyWith({int? count, Money? extra, bool? percent, DateTime? firstDay}) => InstallmentTerms(
        frequency: frequency,
        count: count ?? this.count,
        extra: extra ?? this.extra,
        percent: percent ?? this.percent,
        firstDay: firstDay ?? this.firstDay,
      );

  /// The same terms by another [frequency]: the first day starts over, and so
  /// does a count nobody changed.
  InstallmentTerms every(String frequency) => InstallmentTerms(
        frequency: frequency,
        count: count == _usualCount[this.frequency] ? _usualCount[frequency]! : count,
        extra: extra,
        percent: percent,
      );

  /// [chargeLabel] is what the extra is called on the memo.
  Json toJson({required String chargeLabel}) => {
        'frequency': frequency,
        'months': count,
        'serviceCharge': jsonNumber(extra),
        'serviceChargeType': percent ? 'percent' : 'amount',
        'startDate': first.toUtc().toIso8601String(),
        'chargeLabel': chargeLabel,
      };
}

/// What the server will work out (`planAmounts`), shown while the shopkeeper
/// types: whole takas an installment, rounded up, the last one taking what is
/// left. [count] can come out smaller than asked: ৳100 over 30 days is 25 of
/// ৳4. A preview only.
({Money charge, Money financed, Money monthly, int count}) previewPlan(Money due, int months, Money serviceCharge, bool percent) {
  final charge = math.max<Money>(0, roundMoney(percent ? due * serviceCharge / 100 : serviceCharge));
  final financed = roundMoney(due + charge);
  final monthly = months > 0 ? (financed / months).ceilToDouble() : financed;
  return (charge: charge, financed: financed, monthly: monthly, count: monthly > 0 ? (financed / monthly).ceil() : 0);
}

/// What `installment` in a sale's [body] adds to a memo of [bill]: the server
/// puts it on as a line of its own. 0 for any other sale.
Money installmentExtra(Json body, Money bill) {
  final json = body.objOrNull('installment');
  if (json == null) return 0;
  final terms = InstallmentTerms.fromJson(json);
  final due = roundMoney(bill - body.money('receivedAmount') - body.money('useAdvance'));
  return due <= 0 ? 0 : previewPlan(due, terms.count, terms.extra, terms.percent).charge;
}
