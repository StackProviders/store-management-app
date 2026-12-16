import '../utils/json.dart';

// Plans and billing (../store-management/docs/mobile-api/API_CONTRACT.md §17).
//
// The server decides what a plan allows and refuses anything else with a
// 402; these models only let the app show the plan, gate its own entry
// points and offer the upgrade before the user runs into the refusal.

/// Everything a plan can unlock, as the server names them.
abstract final class PlanFeature {
  static const returns = 'returns';
  static const fullReports = 'fullReports';

  /// The shop's logo on its memos.
  static const customBranding = 'customBranding';

  /// Picking a memo design; without it the shop type's default prints.
  static const memoTemplates = 'memoTemplates';

  /// A memo's ink, logo place and language, and no "Made with" line.
  static const memoDesign = 'memoDesign';
  static const advancedPricing = 'advancedPricing';
  static const sms = 'sms';
  static const serials = 'serials';
  static const variants = 'variants';
  static const customFields = 'customFields';
  static const visualSearch = 'visualSearch';
  static const warranty = 'warranty';
  static const loans = 'loans';
  static const staff = 'staff';
  static const customRoles = 'customRoles';

  /// The shop is told on the day a customer promised to pay.
  static const duePromises = 'duePromises';

  /// … and the customer is texted by itself, then the shop asked.
  static const dueAutoSms = 'dueAutoSms';

  /// Low stock told within minutes; without it, once a day at night.
  static const lowStockSoon = 'lowStockSoon';
  static const dailyReport = 'dailyReport';

  /// The weekly and monthly reports too.
  static const reportDigests = 'reportDigests';

  /// A supplier's own login: their products' stock, and what the shop asks for.
  static const supplierLogin = 'supplierLogin';
  static const onlineStore = 'onlineStore';
  static const apiKeys = 'apiKeys';

  static const all = [
    returns,
    fullReports,
    customBranding,
    memoTemplates,
    advancedPricing,
    sms,
    duePromises,
    lowStockSoon,
    dailyReport,
    memoDesign,
    dueAutoSms,
    reportDigests,
    supplierLogin,
    serials,
    variants,
    customFields,
    visualSearch,
    warranty,
    loans,
    staff,
    customRoles,
    onlineStore,
    apiKeys,
  ];

  /// Named by servers from the plan split on (NEXT_TASKS ১১). An older one
  /// locks none of these, so neither does the app (`StoreContext.has`).
  static const sinceSplit = {memoTemplates, memoDesign, dueAutoSms, lowStockSoon, dailyReport};

  /// The cheapest plan that has [feature], for "needs Business" copy when the
  /// server's 402 didn't say. Mirrors `cheapestPlanWith` on the server.
  static String cheapestPlan(String feature) => switch (feature) {
        returns || fullReports || customBranding || memoTemplates || advancedPricing || sms || duePromises || lowStockSoon || dailyReport => 'basic',
        onlineStore || apiKeys => 'pro',
        _ => 'business',
      };
}

/// A plan's limits. Null means no limit.
class PlanLimits {
  const PlanLimits({this.members, this.products, this.smsMonthly});

  final int? members;
  final int? products;
  final int? smsMonthly;

  static const none = PlanLimits();

  factory PlanLimits.fromJson(Json json) => PlanLimits(
        members: json.intOrNull('members'),
        products: json.intOrNull('products'),
        smsMonthly: json.intOrNull('smsMonthly'),
      );
}

class PlanDiscount {
  const PlanDiscount({required this.type, required this.value, this.endsAt, this.note});

  /// `percent` or `amount`.
  final String type;
  final double value;
  final DateTime? endsAt;
  final String? note;

  bool get isPercent => type == 'percent';

  static PlanDiscount? fromJson(Json? json) {
    if (json == null) return null;
    final value = json.money('value');
    if (value <= 0) return null;
    return PlanDiscount(type: json.str('type', 'percent'), value: value, endsAt: json.date('endsAt'), note: json.strOrNull('note'));
  }
}

/// The store's plan as `GET /stores/current` (and `/billing`) report it.
class StoreBilling {
  const StoreBilling({
    required this.enforced,
    required this.plan,
    required this.planName,
    required this.effectivePlan,
    required this.effectivePlanName,
    required this.status,
    this.cycle,
    this.unlimited = false,
    this.trialEndsAt,
    this.currentPeriodStart,
    this.currentPeriodEnd,
    this.graceEndsAt,
    this.endsAt,
    this.daysLeft,
    this.features = const {},
    this.limits = PlanLimits.none,
    this.discount,
    this.smsIncluded,
    this.smsUsed = 0,
    this.smsCredits = 0,
    this.extraSeats = 0,
    this.note,
  });

  /// What an older server (no `billing` in the payload) or one with
  /// enforcement off means: nothing is locked.
  static const unrestricted = StoreBilling(
    enforced: false,
    plan: 'unlimited',
    planName: 'Unlimited',
    effectivePlan: 'unlimited',
    effectivePlanName: 'Unlimited',
    status: 'active',
    unlimited: true,
  );

  final bool enforced;
  final String plan;
  final String planName;

  /// The plan in force right now: Free once a trial or a paid period (and its
  /// grace days) has run out, whatever [plan] says.
  final String effectivePlan;
  final String effectivePlanName;

  /// `trialing`, `active`, `past_due` (in grace days), `expired`, `canceled`.
  final String status;
  final String? cycle;
  final bool unlimited;
  final DateTime? trialEndsAt;
  final DateTime? currentPeriodStart;
  final DateTime? currentPeriodEnd;
  final DateTime? graceEndsAt;

  /// When what the store has now stops; null means never.
  final DateTime? endsAt;
  final int? daysLeft;
  final Set<String> features;
  final PlanLimits limits;
  final PlanDiscount? discount;

  /// SMS parts the plan includes this month (null: no limit), used so far,
  /// and bought credits left.
  final int? smsIncluded;
  final int smsUsed;
  final int smsCredits;

  /// Console only: members granted on top of the plan, and the admin's note.
  final int extraSeats;
  final String? note;

  bool has(String feature) => !enforced || unlimited || features.contains(feature);

  bool get isTrial => status == 'trialing';
  bool get isPastDue => status == 'past_due';

  /// A paid plan or trial ran out and the store fell back to Free.
  bool get isLapsed => status == 'expired' || (plan != effectivePlan && effectivePlan == 'free');

  /// SMS the store can still send this month: what is left of the plan's
  /// allowance plus bought credits. Null: no limit.
  int? get smsLeft {
    final included = smsIncluded;
    if (included == null || !enforced) return null;
    final left = included - smsUsed;
    return (left > 0 ? left : 0) + smsCredits;
  }

  factory StoreBilling.fromJson(Json json) {
    final sms = json.obj('sms');
    final discount = json.objOrNull('discount');
    return StoreBilling(
      enforced: json.boolean('enforced', true),
      plan: json.str('plan', 'free'),
      planName: json.str('planName', 'Free'),
      effectivePlan: json.str('effectivePlan', json.str('plan', 'free')),
      effectivePlanName: json.str('effectivePlanName', json.str('planName', 'Free')),
      status: json.str('status', 'active'),
      cycle: json.strOrNull('cycle'),
      unlimited: json.boolean('unlimited'),
      trialEndsAt: json.date('trialEndsAt'),
      currentPeriodStart: json.date('currentPeriodStart'),
      currentPeriodEnd: json.date('currentPeriodEnd'),
      graceEndsAt: json.date('graceEndsAt'),
      endsAt: json.date('endsAt'),
      daysLeft: json.intOrNull('daysLeft'),
      features: json.strList('features').toSet(),
      limits: PlanLimits.fromJson(json.obj('limits')),
      discount: discount == null
          ? null
          : PlanDiscount.fromJson({...discount, if (json.strOrNull('discountNote') != null) 'note': json.str('discountNote')}),
      smsIncluded: sms.intOrNull('included'),
      smsUsed: sms.integer('used'),
      smsCredits: sms.integer('credits'),
      extraSeats: json.integer('extraSeats'),
      note: json.strOrNull('note'),
    );
  }
}

/// One price of a plan, after this store's discount.
class PlanPrice {
  const PlanPrice({required this.months, required this.list, required this.discount, required this.amount});

  final int months;
  final double list;
  final double discount;
  final double amount;

  factory PlanPrice.fromJson(Json json) => PlanPrice(
        months: json.integer('months', 1),
        list: json.money('list'),
        discount: json.money('discount'),
        amount: json.money('amount'),
      );
}

/// Billing cycles a plan is sold for, in the order the app offers them.
const billingCycles = ['monthly', 'yearly', 'three_year'];

class BillingPlan {
  const BillingPlan({
    required this.id,
    required this.name,
    required this.nameBn,
    required this.rank,
    required this.purchasable,
    required this.limits,
    required this.features,
    required this.prices,
  });

  final String id;
  final String name;
  final String nameBn;
  final int rank;
  final bool purchasable;
  final PlanLimits limits;
  final Set<String> features;

  /// By cycle (`monthly`, `yearly`, `three_year`); empty for Free and Unlimited.
  final Map<String, PlanPrice> prices;

  factory BillingPlan.fromJson(Json json) {
    final prices = json.obj('prices');
    return BillingPlan(
      id: json.str('id'),
      name: json.str('name'),
      nameBn: json.str('nameBn', json.str('name')),
      rank: json.integer('rank'),
      purchasable: json.boolean('purchasable'),
      limits: PlanLimits.fromJson(json.obj('limits')),
      features: json.strList('features').toSet(),
      prices: {
        for (final cycle in billingCycles)
          if (prices[cycle] is Map) cycle: PlanPrice.fromJson(Map<String, dynamic>.from(prices[cycle] as Map)),
      },
    );
  }
}

class SmsPack {
  const SmsPack({required this.id, required this.parts, required this.price});

  final String id;
  final int parts;
  final double price;

  factory SmsPack.fromJson(Json json) => SmsPack(id: json.str('id'), parts: json.integer('parts'), price: json.money('price'));
}

class BillingPayment {
  const BillingPayment({
    required this.id,
    required this.purpose,
    this.plan,
    this.planName,
    this.cycle,
    this.smsParts,
    required this.listAmount,
    required this.discountAmount,
    required this.amount,
    required this.provider,
    this.method,
    required this.status,
    required this.invoiceNumber,
    this.trxId,
    this.payerAccount,
    this.failureReason,
    this.periodStart,
    this.periodEnd,
    this.completedAt,
    this.refundedAt,
    this.note,
    this.createdAt,
    this.storeId,
    this.storeName,
  });

  final String id;

  /// `subscription` or `sms_pack`.
  final String purpose;
  final String? plan;
  final String? planName;
  final String? cycle;
  final int? smsParts;
  final double listAmount;
  final double discountAmount;
  final double amount;

  /// `bkash`, `manual` (recorded by an admin) or `discount` (nothing to pay).
  final String provider;
  final String? method;

  /// `initiated`, `pending`, `completed`, `review`, `failed`, `cancelled`,
  /// `expired`, `refunded`.
  final String status;
  final String invoiceNumber;
  final String? trxId;
  final String? payerAccount;
  final String? failureReason;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final DateTime? completedAt;
  final DateTime? refundedAt;
  final String? note;
  final DateTime? createdAt;

  /// Console lists only.
  final String? storeId;
  final String? storeName;

  bool get isOpen => status == 'initiated' || status == 'pending';
  bool get isCompleted => status == 'completed';
  bool get inReview => status == 'review';
  bool get isSmsPack => purpose == 'sms_pack';

  factory BillingPayment.fromJson(Json json) => BillingPayment(
        id: json.str('id'),
        purpose: json.str('purpose', 'subscription'),
        plan: json.strOrNull('plan'),
        planName: json.strOrNull('planName'),
        cycle: json.strOrNull('cycle'),
        smsParts: json.intOrNull('smsParts'),
        listAmount: json.money('listAmount'),
        discountAmount: json.money('discountAmount'),
        amount: json.money('amount'),
        provider: json.str('provider', 'bkash'),
        method: json.strOrNull('method'),
        status: json.str('status', 'initiated'),
        invoiceNumber: json.str('invoiceNumber'),
        trxId: json.strOrNull('trxId'),
        payerAccount: json.strOrNull('payerAccount'),
        failureReason: json.strOrNull('failureReason'),
        periodStart: json.date('periodStart'),
        periodEnd: json.date('periodEnd'),
        completedAt: json.date('completedAt'),
        refundedAt: json.date('refundedAt'),
        note: json.strOrNull('note'),
        createdAt: json.date('createdAt'),
        storeId: json.strOrNull('storeId'),
        storeName: json.strOrNull('storeName'),
      );
}

/// `GET /billing`: the plan screen in one call.
class BillingSummary {
  const BillingSummary({
    required this.subscription,
    required this.plans,
    required this.smsPacks,
    required this.members,
    required this.pendingInvitations,
    required this.products,
    required this.payments,
    required this.bkashAvailable,
  });

  final StoreBilling subscription;
  final List<BillingPlan> plans;
  final List<SmsPack> smsPacks;
  final int members;
  final int pendingInvitations;
  final int products;
  final List<BillingPayment> payments;
  final bool bkashAvailable;

  BillingPlan? plan(String id) {
    for (final plan in plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }

  factory BillingSummary.fromJson(Json json) {
    final usage = json.obj('usage');
    return BillingSummary(
      subscription: StoreBilling.fromJson(json.obj('subscription')),
      plans: json.objList('plans').map(BillingPlan.fromJson).toList()..sort((a, b) => a.rank.compareTo(b.rank)),
      smsPacks: json.objList('smsPacks').map(SmsPack.fromJson).toList(),
      members: usage.integer('members'),
      pendingInvitations: usage.integer('pendingInvitations'),
      products: usage.integer('products'),
      payments: json.objList('payments').map(BillingPayment.fromJson).toList(),
      bkashAvailable: json.boolean('bkashAvailable'),
    );
  }
}

// ── Console ────────────────────────────────────────────────────────────────

/// The plan badge on a row of the console's store list.
class BillingBadge {
  const BillingBadge({required this.plan, required this.effectivePlan, required this.status, this.endsAt});

  final String plan;
  final String effectivePlan;
  final String status;
  final DateTime? endsAt;

  static BillingBadge? fromJson(Json? json) => json == null
      ? null
      : BillingBadge(
          plan: json.str('plan', 'free'),
          effectivePlan: json.str('effectivePlan', 'free'),
          status: json.str('status', 'active'),
          endsAt: json.date('endsAt'),
        );
}

class BillingEvent {
  const BillingEvent({required this.id, required this.type, this.actorUserId, this.data = const {}, this.createdAt});

  final String id;

  /// `plan_changed`, `trial_started`, `payment_completed`, `sms_pack`,
  /// `period_extended`, `discount_set`, `discount_cleared`, `sms_credits`,
  /// `seats_changed`, `payment_review`, `payment_failed`, `refunded`, `expired`.
  final String type;
  final String? actorUserId;
  final Json data;
  final DateTime? createdAt;

  factory BillingEvent.fromJson(Json json) => BillingEvent(
        id: json.str('id'),
        type: json.str('type'),
        actorUserId: json.strOrNull('actorUserId'),
        data: json.obj('data'),
        createdAt: json.date('createdAt'),
      );
}

/// `GET /admin/stores/:id/subscription` and every billing write's answer.
class AdminStoreBilling {
  const AdminStoreBilling({required this.subscription, required this.payments, required this.events});

  final StoreBilling subscription;
  final List<BillingPayment> payments;
  final List<BillingEvent> events;

  factory AdminStoreBilling.fromJson(Json json) => AdminStoreBilling(
        subscription: StoreBilling.fromJson(json.obj('subscription')),
        payments: json.objList('payments').map(BillingPayment.fromJson).toList(),
        events: json.objList('events').map(BillingEvent.fromJson).toList(),
      );
}

/// `GET /admin/billing/overview`.
class AdminBillingOverview {
  const AdminBillingOverview({
    required this.stores,
    required this.paying,
    required this.notStarted,
    required this.byPlan,
    required this.byStatus,
    required this.mrr,
    required this.revenue30d,
    required this.payments30d,
    required this.pendingPayments,
    required this.reviewPayments,
    required this.expiringSoon,
    required this.recentPayments,
  });

  /// Every store on the platform.
  final int stores;

  /// Stores on a paid plan bought for a billing cycle (not Unlimited, Free
  /// or a trial).
  final int paying;

  /// Stores not opened since billing started: no plan yet, so [byPlan]
  /// leaves them out. Their trial starts on that first visit.
  final int notStarted;
  final Map<String, int> byPlan;
  final Map<String, int> byStatus;
  final double mrr;
  final double revenue30d;
  final int payments30d;
  final int pendingPayments;
  final int reviewPayments;
  final int expiringSoon;
  final List<BillingPayment> recentPayments;

  factory AdminBillingOverview.fromJson(Json json) {
    Map<String, int> counts(Json raw) => {for (final key in raw.keys) key: raw.integer(key)};
    return AdminBillingOverview(
      stores: json.integer('stores'),
      paying: json.integer('paying'),
      notStarted: json.integer('notStarted'),
      byPlan: counts(json.obj('byPlan')),
      byStatus: counts(json.obj('byStatus')),
      mrr: json.money('mrr'),
      revenue30d: json.money('revenue30d'),
      payments30d: json.integer('payments30d'),
      pendingPayments: json.integer('pendingPayments'),
      reviewPayments: json.integer('reviewPayments'),
      expiringSoon: json.integer('expiringSoon'),
      recentPayments: json.objList('recentPayments').map(BillingPayment.fromJson).toList(),
    );
  }
}
