import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';

import 'screens/fixtures.dart';

// The plan the server reports (API_CONTRACT §17.1) and what the app locks
// from it. The server refuses the write anyway; these keep the app offering
// the upgrade at the same places.
void main() {
  group('StoreBilling', () {
    test('a server without billing locks nothing', () {
      const billing = StoreBilling.unrestricted;
      for (final feature in PlanFeature.all) {
        expect(billing.has(feature), isTrue, reason: feature);
      }
    });

    test('a plan has only its own features', () {
      final billing = StoreBilling.fromJson(trialSubscription());
      expect(billing.isTrial, isTrue);
      expect(billing.has(PlanFeature.loans), isTrue);
      expect(billing.has(PlanFeature.apiKeys), isFalse);
      expect(billing.has(PlanFeature.onlineStore), isFalse);
      expect(billing.limits.members, 8);
      expect(billing.limits.products, isNull);
      expect(billing.discount?.isPercent, isTrue);
      expect(billing.discount?.value, 10);
    });

    test('Unlimited and switched-off enforcement unlock everything', () {
      final unlimited = StoreBilling.fromJson({...trialSubscription(), 'plan': 'unlimited', 'unlimited': true, 'features': <String>[]});
      final off = StoreBilling.fromJson({...trialSubscription(), 'enforced': false, 'features': <String>[]});
      for (final feature in PlanFeature.all) {
        expect(unlimited.has(feature), isTrue, reason: feature);
        expect(off.has(feature), isTrue, reason: feature);
      }
    });

    test('SMS left counts the month and the bought credits', () {
      final billing = StoreBilling.fromJson(trialSubscription());
      // 200 included, 164 used, 500 bought.
      expect(billing.smsLeft, 536);
    });

    test('a lapsed plan reads as lapsed', () {
      final billing = StoreBilling.fromJson({...trialSubscription(), 'status': 'expired', 'effectivePlan': 'free', 'features': <String>[]});
      expect(billing.isLapsed, isTrue);
      expect(billing.has(PlanFeature.returns), isFalse);
    });
  });

  test('each feature names the cheapest plan that has it', () {
    expect(PlanFeature.cheapestPlan(PlanFeature.returns), 'basic');
    expect(PlanFeature.cheapestPlan(PlanFeature.sms), 'basic');
    expect(PlanFeature.cheapestPlan(PlanFeature.loans), 'business');
    expect(PlanFeature.cheapestPlan(PlanFeature.serials), 'business');
    expect(PlanFeature.cheapestPlan(PlanFeature.apiKeys), 'pro');
    expect(PlanFeature.cheapestPlan(PlanFeature.onlineStore), 'pro');
  });

  test('the plan screen reads plans in rank order with their prices', () {
    final summary = BillingSummary.fromJson(billingSummary()['data']! as Map<String, dynamic>);
    expect(summary.plans.map((plan) => plan.id), ['free', 'basic', 'business', 'pro']);
    final business = summary.plan('business')!;
    expect(business.prices['yearly']?.months, 12);
    expect(business.prices['yearly']?.list, 9990);
    expect(business.prices['yearly']?.amount, 8991);
    expect(summary.plan('free')!.prices, isEmpty);
    expect(summary.smsPacks.map((pack) => pack.parts), [500, 1000, 5000]);
    expect(summary.members, 7);
    expect(summary.payments.where((payment) => payment.inReview), hasLength(1));
    expect(summary.bkashAvailable, isTrue);
  });

  test('a store row without a plan badge has none', () {
    expect(BillingBadge.fromJson(null), isNull);
    final badge = BillingBadge.fromJson({'plan': 'pro', 'effectivePlan': 'pro', 'status': 'past_due'});
    expect(badge?.plan, 'pro');
    expect(badge?.status, 'past_due');
  });
}
