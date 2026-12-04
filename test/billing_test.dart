import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/admin/admin_billing_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// The console's store billing page, tall enough that every row is on screen.
Future<void> _pumpStoreBilling(WidgetTester tester) async {
  tester.view.physicalSize = const Size(412, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides(adminBillingRoutes());
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: const AdminStoreBillingScreen(storeId: 's9'),
      ),
    ),
  );
  await settleApp(tester);
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Save'));
  await tester.pumpAndSettle();
}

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

    test('"Plan & billing" shows only when the server has billing', () {
      Map<String, dynamic> store({Map<String, Object?>? billing}) => {
            'store': {'id': 's1', 'name': 'Shop'},
            'permissions': {
              'organization': ['update'],
            },
            'billing': ?billing,
          };
      expect(StoreContext.fromJson(store()).billingAvailable, isFalse);
      expect(StoreContext.fromJson(store(billing: trialSubscription())).billingAvailable, isTrue);
      // Enforcement switched off on the server still has the page.
      expect(StoreContext.fromJson(store(billing: {...trialSubscription(), 'enforced': false})).billingAvailable, isTrue);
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

  test('the console counts every store, the paying ones and those not opened yet', () {
    final overview = AdminBillingOverview.fromJson(adminBillingOverview()['data']! as Map<String, dynamic>);
    expect(overview.stores, 140);
    expect(overview.paying, 95);
    expect(overview.notStarted, 12);
    // The plans cover only the stores that have one.
    expect(overview.byPlan.values.fold<int>(0, (sum, count) => sum + count), overview.stores - overview.notStarted);
  });

  group("an admin sheet's complaint", () {
    testWidgets('goes as soon as the admin types', (tester) async {
      await _pumpStoreBilling(tester);
      await tester.tap(find.text('SMS credits'));
      await tester.pumpAndSettle();

      await _save(tester);
      expect(find.text('Enter a number of SMS'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '50');
      await tester.pump();
      expect(find.text('Enter a number of SMS'), findsNothing);
    });

    testWidgets('goes when the admin goes to pick the missing date', (tester) async {
      await _pumpStoreBilling(tester);
      await tester.tap(find.text('Change plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Basic'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Until a date'));
      await tester.pumpAndSettle();

      await _save(tester);
      expect(find.text('Choose the end date'), findsOneWidget);

      await tester.tap(find.text('End date'));
      await tester.pumpAndSettle();
      expect(find.text('Choose the end date'), findsNothing);
    });
  });

  test("the console's store page carries the store's plan badge", () {
    final detail = AdminStoreDetail.fromJson(adminStoreDetail()['data']! as Map<String, dynamic>);
    expect(detail.store.billing?.plan, 'business');
    expect(detail.store.billing?.status, 'trialing');
  });

  test('a store row without a plan badge has none', () {
    expect(BillingBadge.fromJson(null), isNull);
    final badge = BillingBadge.fromJson({'plan': 'pro', 'effectivePlan': 'pro', 'status': 'past_due'});
    expect(badge?.plan, 'pro');
    expect(badge?.status, 'past_due');
  });
}
