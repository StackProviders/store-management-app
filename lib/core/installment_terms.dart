import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'utils/json.dart';
import 'utils/money.dart';

/// How often an installment falls, as the server names it. A shop adds its
/// own as `every-15`: every so many days.
const installmentFrequencies = ['daily', 'weekly', 'monthly'];

/// The fewest and most days between two installments of a shop's own kind.
const everyDaysMin = 2, everyDaysMax = 90;

/// Whole days between two installments, or null when they follow the month.
int? installmentDays(String frequency) => switch (frequency) {
      'daily' => 1,
      'weekly' => 7,
      _ => frequency.startsWith('every-') ? int.tryParse(frequency.substring(6)) : null,
    };

/// How many installments pay something off in [months]: one a month, 13
/// weekly ones in three months, 24 of every 15 days in a year.
int installmentsIn(int months, String frequency) {
  final days = installmentDays(frequency);
  if (days == null) return months;
  // A year of days or weeks is 365 of them; a shop's own "every 15 days" is twice a month.
  final span = days == 1 || days == 7 ? months ~/ 12 * 365 + months % 12 * 30 : months * 30;
  return math.max(1, (span / days).round());
}

/// What the till offers (API_CONTRACT 3.5, `installmentSettings`): the kinds,
/// in order, each on or off, and the times to pay in, in months.
@immutable
class InstallmentSettings {
  const InstallmentSettings({required this.kinds, required this.months});

  static final defaults = InstallmentSettings(kinds: {for (final id in installmentFrequencies) id: true}, months: const [1, 3, 6, 12]);

  factory InstallmentSettings.fromJson(Json json) => InstallmentSettings(
        kinds: {for (final kind in json.objList('kinds')) kind.str('id'): kind.boolean('on')},
        months: [for (final m in json['months'] as List? ?? const []) (m as num).toInt()],
      );

  /// Frequency to whether the till offers it.
  final Map<String, bool> kinds;
  final List<int> months;

  List<String> get offered => [for (final kind in kinds.entries) if (kind.value) kind.key];

  Json toJson() => {
        'kinds': [for (final kind in kinds.entries) {'id': kind.key, 'on': kind.value}],
        'months': months,
      };
}

/// What the shop and the customer agree on for a sale on installments
/// (NEXT_TASKS ১৮): how often, how many, what it adds to the price, and the
/// first day. Sent inside `POST /sales` (API_CONTRACT §7).
@immutable
class InstallmentTerms {
  const InstallmentTerms({this.frequency = 'monthly', this.count = 6, this.over, this.extra = 0, this.percent = true, this.firstDay});

  /// What a shop's first sale on installments starts from: monthly for six
  /// months, or the nearest the shop offers.
  factory InstallmentTerms.starting(InstallmentSettings settings) {
    final offered = settings.offered;
    final frequency = offered.isEmpty || offered.contains('monthly') ? 'monthly' : offered.first;
    final over = settings.months.contains(6) || settings.months.isEmpty ? 6 : settings.months.first;
    return InstallmentTerms(frequency: frequency, count: installmentsIn(over, frequency), over: over);
  }

  /// Where the next sale starts: the terms of the [last] one, as long as the
  /// shop still offers them.
  factory InstallmentTerms.next(InstallmentSettings settings, Json? last) {
    if (last == null) return InstallmentTerms.starting(settings);
    final terms = InstallmentTerms.fromJson(last);
    if (!settings.offered.contains(terms.frequency)) return InstallmentTerms.starting(settings).copyWith(extra: terms.extra, percent: terms.percent);
    // A phone from before 3.4 kept no months: six monthly ones were six months.
    final over = terms.over ?? settings.months.where((m) => installmentsIn(m, terms.frequency) == terms.count).firstOrNull;
    return settings.months.contains(over) ? terms.within(over!) : terms.copyWith(count: terms.count);
  }

  /// The terms of an earlier sale, for the next one: all but its first day.
  factory InstallmentTerms.fromJson(Json json) => InstallmentTerms(
        frequency: json.str('frequency', 'monthly'),
        count: json.integer('months', 6),
        over: json.intOrNull('over'),
        extra: json.money('serviceCharge'),
        percent: json.str('serviceChargeType') != 'amount',
      );

  final String frequency;
  final int count;

  /// The months it is to be paid off in, which [count] follows; null when the
  /// number of installments was typed instead.
  final int? over;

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
    return _after(now, 1);
  }

  /// The day of the last of [installments], as the server counts them.
  DateTime last(int installments) => _after(first, installments - 1);

  DateTime _after(DateTime from, int steps) => switch (installmentDays(frequency)) {
        final days? => DateTime(from.year, from.month, from.day + days * steps, 12),
        // From 31 January the next month's is the 28th.
        null => DateTime(from.year, from.month + steps, math.min(from.day, DateTime(from.year, from.month + steps + 1, 0).day), 12),
      };

  /// A typed [count] lets go of the months it was to be paid off in.
  InstallmentTerms copyWith({int? count, Money? extra, bool? percent, DateTime? firstDay}) => InstallmentTerms(
        frequency: frequency,
        count: count ?? this.count,
        over: count == null ? over : null,
        extra: extra ?? this.extra,
        percent: percent ?? this.percent,
        firstDay: firstDay ?? this.firstDay,
      );

  /// The same terms by another [frequency]: the first day starts over, and the
  /// count follows the months, unless it was typed.
  InstallmentTerms every(String frequency) =>
      InstallmentTerms(frequency: frequency, count: over == null ? count : installmentsIn(over!, frequency), over: over, extra: extra, percent: percent);

  /// Paid off in [months]; the count follows.
  InstallmentTerms within(int months) => InstallmentTerms(
        frequency: frequency,
        count: installmentsIn(months, frequency),
        over: months,
        extra: extra,
        percent: percent,
        firstDay: firstDay,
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
