import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import '../branches/branches_screen.dart' show openStore;

// Plan & billing (../store-management/docs/mobile-api/API_CONTRACT.md §17).
//
// The server decides everything here: what a plan costs this store, what a
// payment buys, and whether a payment went through, which it learns from
// bKash itself, never from this app. The app shows the plans, starts a
// checkout, opens bKash's page and then asks the server until it knows.

// ── Labels ─────────────────────────────────────────────────────────────────

String planName(AppLocalizations l10n, String plan) => switch (plan) {
      'free' => l10n.planFree,
      'basic' => l10n.planBasic,
      'business' => l10n.planBusiness,
      'pro' => l10n.planPro,
      'unlimited' => l10n.planUnlimited,
      _ => plan,
    };

String featureName(AppLocalizations l10n, String feature) => switch (feature) {
      PlanFeature.returns => l10n.featureReturns,
      PlanFeature.fullReports => l10n.featureFullReports,
      PlanFeature.customBranding => l10n.featureCustomBranding,
      PlanFeature.memoTemplates => l10n.featureMemoTemplates,
      PlanFeature.memoDesign => l10n.featureMemoDesign,
      PlanFeature.advancedPricing => l10n.featureAdvancedPricing,
      PlanFeature.sms => l10n.featureSms,
      PlanFeature.serials => l10n.featureSerials,
      PlanFeature.variants => l10n.featureVariants,
      PlanFeature.customFields => l10n.featureCustomFields,
      PlanFeature.visualSearch => l10n.featureVisualSearch,
      PlanFeature.warranty => l10n.featureWarranty,
      PlanFeature.loans => l10n.featureLoans,
      PlanFeature.staff => l10n.featureStaff,
      PlanFeature.customRoles => l10n.featureCustomRoles,
      PlanFeature.duePromises => l10n.featureDuePromises,
      PlanFeature.dueAutoSms => l10n.featureDueAutoSms,
      PlanFeature.lowStockSoon => l10n.featureLowStockSoon,
      PlanFeature.dailyReport => l10n.featureDailyReport,
      PlanFeature.reportDigests => l10n.featureReportDigests,
      PlanFeature.onlineStore => l10n.featureOnlineStore,
      PlanFeature.apiKeys => l10n.featureApiKeys,
      _ => feature,
    };

String billingStatusName(AppLocalizations l10n, String status) => switch (status) {
      'trialing' => l10n.billingStatusTrial,
      'active' => l10n.billingStatusActive,
      'past_due' => l10n.billingStatusGrace,
      'expired' => l10n.billingStatusEnded,
      'canceled' => l10n.billingStatusCancelled,
      _ => status,
    };

Tone billingStatusTone(String status) => switch (status) {
      'active' => Tone.success,
      'trialing' => Tone.info,
      'past_due' => Tone.warning,
      _ => Tone.danger,
    };

String cycleName(AppLocalizations l10n, String? cycle) => switch (cycle) {
      'monthly' => l10n.cycleMonthly,
      'yearly' => l10n.cycleYearly,
      'three_year' => l10n.cycleThreeYears,
      'trial' => l10n.billingStatusTrial,
      'lifetime' => l10n.cycleNoEnd,
      'custom' => l10n.cycleCustom,
      _ => cycle ?? '',
    };

String paymentStatusName(AppLocalizations l10n, String status) => switch (status) {
      'initiated' || 'pending' => l10n.paymentStatusPending,
      'completed' => l10n.paymentStatusPaid,
      'review' => l10n.paymentStatusReview,
      'failed' => l10n.paymentStatusFailed,
      'cancelled' => l10n.paymentStatusCancelled,
      'expired' => l10n.paymentStatusExpired,
      'refunded' => l10n.paymentStatusRefunded,
      _ => status,
    };

Tone paymentStatusTone(String status) => switch (status) {
      'completed' => Tone.success,
      'initiated' || 'pending' => Tone.info,
      'review' => Tone.warning,
      'refunded' => Tone.neutral,
      _ => Tone.danger,
    };

/// "Business plan, yearly" or "500 SMS".
String paymentTitle(AppLocalizations l10n, BillingPayment payment) => payment.isSmsPack
    ? l10n.smsPackName(formatNumber(payment.smsParts ?? 0))
    : l10n.planWithCycle(planName(l10n, payment.plan ?? ''), cycleName(l10n, payment.cycle));

/// The plan under "Plan & billing" in the menu: "Business · Trial".
String planHint(AppLocalizations l10n, StoreBilling billing) {
  if (!billing.enforced || billing.unlimited) return planName(l10n, 'unlimited');
  final plan = planName(l10n, billing.isLapsed ? billing.effectivePlan : billing.plan);
  return billing.status == 'active' ? plan : '$plan · ${billingStatusName(l10n, billing.status)}';
}

String _limit(AppLocalizations l10n, int? value) => value == null ? l10n.unlimitedLimit : formatNumber(value);

// ── Upgrade prompts ────────────────────────────────────────────────────────

/// Explains that [feature] needs a bigger plan, with the way to get one for
/// someone who may. Used by [PlanGate], locked buttons and 402 answers.
Future<void> showPlanUpgradeSheet(BuildContext context, {String? feature, String? requiredPlan, String? message}) {
  final l10n = context.l10n;
  final plan = requiredPlan ?? (feature == null ? null : PlanFeature.cheapestPlan(feature));
  return showAppSheet<void>(
    context,
    title: feature == null ? l10n.planUpgradeTitle : l10n.featureNeedsPlan(featureName(l10n, feature), planName(l10n, plan ?? 'business')),
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
      child: _UpgradeBody(message: message, compact: true),
    ),
  );
}

class _UpgradeBody extends ConsumerWidget {
  const _UpgradeBody({this.message, this.compact = false});
  final String? message;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final canManage = store?.canManageBilling ?? false;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          message ?? l10n.planUpgradeBody,
          style: context.text.bodyMedium?.copyWith(color: context.palette.muted),
          textAlign: compact ? TextAlign.start : TextAlign.center,
        ),
        const SizedBox(height: Insets.lg),
        if (canManage)
          FilledButton.icon(
            icon: const Icon(AppIcons.sparkle),
            onPressed: () {
              if (compact) Navigator.of(context).pop();
              GoRouter.of(context).push('/billing');
            },
            label: Text(l10n.seePlans),
          )
        else
          Text(
            l10n.askOwnerToUpgrade,
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: context.palette.subtle),
          ),
      ],
    );
  }
}

/// Stands in front of a page whose feature the store's plan doesn't
/// include: the page is replaced by what it needs, however it was reached.
/// Not a redirect, for the same reason as `WarrantyGate`: a link opened cold
/// arrives before the store has loaded.
class PlanGate extends ConsumerWidget {
  const PlanGate({super.key, required this.feature, required this.child});

  final String feature;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeContext = ref.watch(storeContextProvider);
    final store = storeContext.value;
    if (store == null) {
      return storeContext.hasError ? child : Scaffold(appBar: AppBar(), body: const SkeletonList());
    }
    if (store.has(feature)) return child;
    final l10n = context.l10n;
    // Opened cold from a link there is nothing to go back to: offer Home.
    final router = GoRouter.maybeOf(context);
    return Scaffold(
      appBar: AppBar(
        leading: router == null || router.canPop()
            ? null
            : IconButton(tooltip: l10n.navHome, icon: const Icon(AppIcons.homeTab), onPressed: () => router.go('/home')),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Insets.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconTile(AppIcons.lockFilled, size: 64, color: context.colors.primary),
                const SizedBox(height: Insets.lg),
                Text(
                  l10n.featureNeedsPlan(featureName(l10n, feature), planName(l10n, PlanFeature.cheapestPlan(feature))),
                  textAlign: TextAlign.center,
                  style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: Insets.sm),
                const _UpgradeBody(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Runs [action] when the store's plan has [feature]; otherwise explains the
/// upgrade. For a button that opens a locked flow (photo search, variants).
void ifPlanAllows(BuildContext context, WidgetRef ref, String feature, VoidCallback action) {
  final store = ref.read(storeProvider);
  if (store == null || store.has(feature)) {
    action();
    return;
  }
  showPlanUpgradeSheet(context, feature: feature);
}

/// The plan's state on Home, for whoever manages it: a trial counting down,
/// a period about to end or in its grace days, a plan that has lapsed.
/// Nothing at all while the plan is simply running.
///
/// A trial with more than [trialLastDays] left is in no hurry: [PlanBanner]
/// leaves it out and [PlanBanner.later] says it in one quiet line, further
/// down the page.
class PlanBanner extends ConsumerWidget {
  const PlanBanner({super.key}) : later = false;
  const PlanBanner.later({super.key}) : later = true;
  final bool later;

  static const trialLastDays = 7;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    if (store == null || !store.canManageBilling) return const SizedBox.shrink();
    final billing = store.billing;
    if (!billing.enforced || billing.unlimited) return const SizedBox.shrink();
    final l10n = context.l10n;
    final days = billing.daysLeft;
    final daysText = formatNumber(days ?? 0);
    final inNoHurry = billing.isTrial && !billing.isLapsed && !billing.isPastDue && (days ?? 0) > trialLastDays;
    if (inNoHurry != later) return const SizedBox.shrink();
    if (later) {
      return Padding(
        padding: const EdgeInsets.only(top: Insets.sm),
        child: TextButton.icon(
          onPressed: () => context.push('/billing'),
          icon: Icon(AppIcons.sparkle, size: 16, color: context.palette.muted),
          label: Text(
            l10n.trialDaysLeft(planName(l10n, billing.plan), daysText),
            style: context.text.bodySmall?.copyWith(color: context.palette.muted),
          ),
        ),
      );
    }

    final (String title, String body, Tone tone)? content = switch (billing) {
      _ when billing.isLapsed && billing.plan != 'free' => (l10n.planEndedTitle, l10n.planEndedBody, Tone.danger),
      _ when billing.isPastDue => (l10n.planGraceTitle(daysText), l10n.planGraceBody, Tone.warning),
      _ when billing.isTrial => (
          l10n.trialDaysLeft(planName(l10n, billing.plan), daysText),
          l10n.trialBannerBody,
          (days ?? 0) <= 3 ? Tone.warning : Tone.info,
        ),
      _ when billing.status == 'active' && days != null && days <= 7 => (
          l10n.planEndsInDays(planName(l10n, billing.plan), daysText),
          l10n.planRenewBody,
          Tone.warning,
        ),
      _ => null,
    };
    if (content == null) return const SizedBox.shrink();
    final color = toneColor(context, content.$3);
    return Padding(
      // As wide as Home's other cards (the list has the side padding).
      padding: const EdgeInsets.only(top: Insets.lg, bottom: Insets.sm),
      child: AppCard(
        color: color.withValues(alpha: context.isDark ? 0.16 : 0.08),
        onTap: () => context.push('/billing'),
        child: Row(
          children: [
            IconTile(content.$3 == Tone.danger ? AppIcons.warning : AppIcons.sparkle, color: color, size: 40),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(content.$1, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(content.$2, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                ],
              ),
            ),
            Icon(AppIcons.chevronRight, size: 18, color: context.palette.subtle),
          ],
        ),
      ),
    );
  }
}

// ── The plan screen ────────────────────────────────────────────────────────

final billingSummaryProvider = FutureProvider.autoDispose<BillingSummary>((ref) async {
  final json = await ref.read(apiClientProvider).getJson('/billing', cache: false);
  return BillingSummary.fromJson(json);
});

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key});

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  String _cycle = 'yearly';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final branch = store?.branch;
    if (store != null && branch != null && branch.isBranch) {
      // A branch uses its main store's plan (API_CONTRACT 3.2): it shows here
      // and is changed in the main store, for whoever may open that.
      final canOpenMain = ref.watch(sessionProvider.select((session) => session.stores.any((s) => s.id == branch.mainStoreId)));
      return Scaffold(
        appBar: AppBar(title: Text(l10n.planAndBilling)),
        body: ListView(
          padding: const EdgeInsets.only(bottom: Insets.xxl),
          children: [
            CurrentPlanCard(billing: store.billing),
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.xl, Insets.xl, Insets.md),
              child: Text(
                l10n.branchPlanNote(branch.mainStoreName),
                textAlign: TextAlign.center,
                style: context.text.bodyMedium?.copyWith(color: context.palette.muted),
              ),
            ),
            if (canOpenMain && store.canManageBilling)
              Center(
                child: OutlinedButton.icon(
                  onPressed: () => openStore(context, ref, branch.mainStoreId, to: '/billing'),
                  icon: const Icon(AppIcons.store),
                  label: Text(branch.mainStoreName),
                ),
              ),
          ],
        ),
      );
    }
    if (store != null && !store.canManageBilling) {
      // Only the owner manages the plan; everyone else sees which it is.
      return Scaffold(
        appBar: AppBar(title: Text(l10n.planAndBilling)),
        body: ListView(
          padding: const EdgeInsets.only(bottom: Insets.xxl),
          children: [
            CurrentPlanCard(billing: store.billing),
            Padding(
              padding: const EdgeInsets.all(Insets.xl),
              child: Text(l10n.askOwnerToUpgrade, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
            ),
          ],
        ),
      );
    }
    final summary = ref.watch(billingSummaryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.planAndBilling)),
      body: AsyncValueView<BillingSummary>(
        value: summary,
        onRetry: () => ref.invalidate(billingSummaryProvider),
        data: (data) => RefreshIndicator(
          onRefresh: () async {
            unawaited(ref.read(storeContextProvider.notifier).reload().catchError((_) {}));
            return ref.refresh(billingSummaryProvider.future);
          },
          child: _body(context, data),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, BillingSummary data) {
    final l10n = context.l10n;
    final sub = data.subscription;
    final purchasable = data.plans.where((plan) => plan.purchasable).toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: Insets.xxl),
      children: [
        CurrentPlanCard(billing: sub),
        _UsageCard(summary: data),
        if (sub.unlimited)
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
            child: AppCard(
              child: Row(children: [
                IconTile(AppIcons.shieldStar, color: context.status.success),
                const SizedBox(width: Insets.md),
                Expanded(child: Text(l10n.unlimitedPlanBody, style: context.text.bodyMedium)),
              ]),
            ),
          )
        else ...[
          SectionLabel(l10n.choosePlan),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
            child: PillSegments<String>(
              expand: true,
              segments: [
                ('monthly', l10n.cycleMonthly),
                ('yearly', l10n.cycleYearly),
                ('three_year', l10n.cycleThreeYears),
              ],
              selected: _cycle,
              onChanged: (value) => setState(() => _cycle = value),
            ),
          ),
          if (_cycle != 'monthly')
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
              child: Text(
                _cycle == 'yearly' ? l10n.yearlySaving : l10n.threeYearSaving,
                textAlign: TextAlign.center,
                style: context.text.labelMedium?.copyWith(color: context.status.success, fontWeight: FontWeight.w700),
              ),
            ),
          if (!data.bkashAvailable)
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 0),
              child: Text(l10n.bkashUnavailable, style: context.text.bodySmall?.copyWith(color: context.status.warning)),
            ),
          for (final plan in purchasable)
            _PlanCard(
              plan: plan,
              cycle: _cycle,
              current: sub,
              previous: purchasable.where((other) => other.rank == plan.rank - 1).firstOrNull,
              enabled: data.bkashAvailable,
              onBuy: (price) => _buyPlan(context, plan, price),
            ),
          if (sub.has(PlanFeature.sms) && data.smsPacks.isNotEmpty)
            SettingsSection(
              title: l10n.smsPacks,
              children: [
                for (final pack in data.smsPacks)
                  SettingsRow(
                    icon: AppIcons.sms,
                    iconColor: context.status.info,
                    title: l10n.smsPackName(formatNumber(pack.parts)),
                    subtitle: l10n.smsPackHint,
                    trailing: FilledButton.tonal(
                      onPressed: data.bkashAvailable ? () => _buyPack(context, pack) : null,
                      child: Text(formatMoney(pack.price)),
                    ),
                  ),
              ],
            ),
        ],
        SettingsSection(
          title: l10n.paymentHistory,
          children: [
            if (data.payments.isEmpty)
              SettingsRow(icon: AppIcons.receipt, title: l10n.noBillingPayments)
            else
              for (final payment in data.payments)
                BillingPaymentRow(payment: payment, onTap: () => showBillingPaymentSheet(context, payment)),
          ],
        ),
      ],
    );
  }

  Future<void> _buyPlan(BuildContext context, BillingPlan plan, PlanPrice price) async {
    final l10n = context.l10n;
    await startBillingCheckout(
      context,
      ref,
      title: l10n.planWithCycle(planName(l10n, plan.id), cycleName(l10n, _cycle)),
      amount: price.amount,
      body: {'purpose': 'subscription', 'plan': plan.id, 'cycle': _cycle},
    );
  }

  Future<void> _buyPack(BuildContext context, SmsPack pack) async {
    final l10n = context.l10n;
    await startBillingCheckout(
      context,
      ref,
      title: l10n.smsPackName(formatNumber(pack.parts)),
      amount: pack.price,
      body: {'purpose': 'sms_pack', 'pack': pack.id},
    );
  }
}

class CurrentPlanCard extends StatelessWidget {
  const CurrentPlanCard({super.key, required this.billing});
  final StoreBilling billing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final end = billing.endsAt;
    final days = formatNumber(billing.daysLeft ?? 0);
    final line = switch (billing) {
      _ when billing.unlimited || !billing.enforced => l10n.planNeverEnds,
      _ when billing.isLapsed => l10n.planLapsedLine(planName(l10n, billing.plan)),
      _ when billing.isTrial && end != null => l10n.trialEndsOn(formatDate(end), days),
      _ when billing.isPastDue && end != null => l10n.graceEndsOn(formatDate(end), days),
      _ when end != null => l10n.planActiveUntil(formatDate(end), days),
      _ => l10n.planNeverEnds,
    };
    final discount = billing.discount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
      child: HeroCard(
        padding: const EdgeInsets.all(Insets.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.currentPlan,
                    style: context.text.labelLarge?.copyWith(color: Colors.white.withValues(alpha: 0.8), fontWeight: FontWeight.w600),
                  ),
                ),
                InfoPill(
                  label: billingStatusName(l10n, billing.status),
                  color: AppColors.brandDeep,
                  background: Colors.white,
                ),
              ],
            ),
            const SizedBox(height: Insets.xs),
            Text(
              planName(l10n, billing.isLapsed ? billing.effectivePlan : billing.plan),
              style: context.text.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: Insets.xs),
            Text(line, style: context.text.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.9))),
            if (discount != null) ...[
              const SizedBox(height: Insets.sm),
              InfoPill(
                icon: AppIcons.percent,
                label: discount.isPercent
                    ? l10n.discountPercentOff(formatNumber(discount.value, digits: discount.value % 1 == 0 ? 0 : 1))
                    : l10n.discountAmountOff(formatMoney(discount.value)),
                color: Colors.white,
                background: Colors.white.withValues(alpha: 0.18),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _UsageCard extends StatelessWidget {
  const _UsageCard({required this.summary});
  final BillingSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sub = summary.subscription;
    final limits = sub.limits;
    return SettingsSection(
      title: l10n.planUsage,
      children: [
        _UsageRow(icon: AppIcons.people, label: l10n.members, used: summary.members + summary.pendingInvitations, max: limits.members),
        _UsageRow(icon: AppIcons.items, label: l10n.products, used: summary.products, max: limits.products),
        if (sub.has(PlanFeature.sms))
          _UsageRow(
            icon: AppIcons.sms,
            label: l10n.smsThisMonth,
            used: sub.smsUsed,
            max: sub.smsIncluded,
            extra: sub.smsCredits > 0 ? l10n.smsCreditsLeft(formatNumber(sub.smsCredits)) : null,
          ),
      ],
    );
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow({required this.icon, required this.label, required this.used, required this.max, this.extra});
  final IconData icon;
  final String label;
  final int used;
  final int? max;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final limit = max;
    final share = limit == null || limit == 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);
    final color = share >= 1 ? context.status.danger : (share >= 0.8 ? context.status.warning : context.colors.primary);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
      child: Row(
        children: [
          IconTile(icon, size: 36),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(label, style: context.text.titleSmall)),
                    Text(
                      limit == null ? l10n.usedOfUnlimited(formatNumber(used)) : l10n.usedOfLimit(formatNumber(used), formatNumber(limit)),
                      style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                if (limit != null) ...[
                  const SizedBox(height: Insets.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(value: share, minHeight: 6, color: color, backgroundColor: context.palette.hairline),
                  ),
                ],
                if (extra != null) ...[
                  const SizedBox(height: 2),
                  Text(extra!, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.cycle,
    required this.current,
    required this.previous,
    required this.enabled,
    required this.onBuy,
  });

  final BillingPlan plan;
  final String cycle;
  final StoreBilling current;
  final BillingPlan? previous;
  final bool enabled;
  final void Function(PlanPrice price) onBuy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final price = plan.prices[cycle];
    if (price == null) return const SizedBox.shrink();
    final recommended = plan.id == 'business';
    final isCurrent = current.plan == plan.id && !current.isTrial && !current.isLapsed;
    final currentRank = switch (current.effectivePlan) { 'basic' => 1, 'business' => 2, 'pro' => 3, 'unlimited' => 4, _ => 0 };
    final action = isCurrent
        ? l10n.renewPlan
        : plan.rank > currentRank || current.isTrial
            ? l10n.choosePlanAction(planName(l10n, plan.id))
            : l10n.switchToPlan(planName(l10n, plan.id));
    final perMonth = price.months > 1 ? price.amount / price.months : null;
    final added = previous == null ? plan.features : plan.features.difference(previous!.features);

    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 0),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(planName(l10n, plan.id), style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
                if (isCurrent) StatusChip('current', label: l10n.currentPlan, tone: Tone.success, dense: true),
                if (recommended && !isCurrent) StatusChip('recommended', label: l10n.recommended, tone: Tone.primary, dense: true),
              ],
            ),
            const SizedBox(height: Insets.sm),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: Insets.sm,
              children: [
                Text(formatMoney(price.amount), style: moneyStyle(context.text.headlineSmall, weight: FontWeight.w800)),
                if (price.discount > 0)
                  Text(
                    formatMoney(price.list),
                    style: context.text.bodyMedium?.copyWith(color: context.palette.subtle, decoration: TextDecoration.lineThrough),
                  ),
                Text(cycleName(l10n, cycle), style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
              ],
            ),
            if (perMonth != null)
              Text(l10n.perMonthEquivalent(formatMoney(perMonth)), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            const SizedBox(height: Insets.md),
            _Bullet(text: l10n.limitMembers(_limit(l10n, plan.limits.members))),
            _Bullet(text: l10n.limitProducts(_limit(l10n, plan.limits.products))),
            _Bullet(text: l10n.limitSms(_limit(l10n, plan.limits.smsMonthly))),
            if (previous != null)
              Padding(
                padding: const EdgeInsets.only(top: Insets.xs, bottom: 2),
                child: Text(
                  l10n.everythingInPlus(planName(l10n, previous!.id)),
                  style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            for (final feature in PlanFeature.all)
              if (added.contains(feature)) _Bullet(text: featureName(l10n, feature)),
            const SizedBox(height: Insets.md),
            FilledButton(
              style: recommended ? null : FilledButton.styleFrom(backgroundColor: context.colors.secondaryContainer, foregroundColor: context.colors.onSecondaryContainer),
              onPressed: enabled ? () => onBuy(price) : null,
              child: Text(action),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.checkCircleFilled, size: 16, color: context.status.success),
          const SizedBox(width: Insets.sm),
          Expanded(child: Text(text, style: context.text.bodyMedium)),
        ],
      ),
    );
  }
}

class BillingPaymentRow extends StatelessWidget {
  const BillingPaymentRow({super.key, required this.payment, this.onTap});
  final BillingPayment payment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppListRow(
      leading: IconTile(payment.isSmsPack ? AppIcons.sms : AppIcons.mobileMoney, size: 38),
      title: Text(paymentTitle(l10n, payment)),
      subtitle: Text([formatDateTime(payment.createdAt), payment.invoiceNumber].join(' · ')),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MoneyText(payment.amount),
          const SizedBox(height: 2),
          StatusChip(payment.status, label: paymentStatusName(l10n, payment.status), tone: paymentStatusTone(payment.status), dense: true),
        ],
      ),
      onTap: onTap,
    );
  }
}

/// A payment's details: what it bought, the bKash transaction, why it failed.
Future<void> showBillingPaymentSheet(BuildContext context, BillingPayment payment, {List<Widget> actions = const []}) {
  final l10n = context.l10n;
  return showAppSheet<void>(
    context,
    title: paymentTitle(l10n, payment),
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: StatusChip(payment.status, label: paymentStatusName(l10n, payment.status), tone: paymentStatusTone(payment.status)),
          ),
          const SizedBox(height: Insets.md),
          if (payment.storeName != null) KeyValueRow(l10n.groupStore, payment.storeName),
          KeyValueRow(l10n.amount, formatMoney(payment.amount), emphasize: true),
          if (payment.discountAmount > 0) KeyValueRow(l10n.discount, '− ${formatMoney(payment.discountAmount)}'),
          KeyValueRow(l10n.pdfInvoiceNo, payment.invoiceNumber),
          KeyValueRow(l10n.paidWith, payment.provider == 'bkash' ? 'bKash' : (payment.method ?? payment.provider)),
          if (payment.trxId != null) KeyValueRow(l10n.bkashTrxId, payment.trxId),
          if (payment.payerAccount != null) KeyValueRow(l10n.bkashWallet, payment.payerAccount),
          if (payment.periodEnd != null) KeyValueRow(l10n.coversUntil, formatDate(payment.periodEnd)),
          KeyValueRow(l10n.date, formatDateTime(payment.createdAt)),
          if (payment.failureReason != null && !payment.isCompleted)
            Padding(
              padding: const EdgeInsets.only(top: Insets.sm),
              child: Text(payment.failureReason!, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ),
          if (payment.note != null)
            Padding(
              padding: const EdgeInsets.only(top: Insets.sm),
              child: Text(payment.note!, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ),
          if (actions.isNotEmpty) ...[const SizedBox(height: Insets.lg), ...actions],
        ],
      ),
    ),
  );
}

// ── Checkout ───────────────────────────────────────────────────────────────

/// Asks, starts the checkout on the server, opens bKash's page, then waits
/// for the server to learn the outcome from bKash.
Future<void> startBillingCheckout(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required double amount,
  required Json body,
}) async {
  final l10n = context.l10n;
  final ok = await confirmAction(
    context,
    title: l10n.payWithBkashTitle(formatMoney(amount)),
    message: l10n.payWithBkashBody(title),
    confirmLabel: l10n.payWithBkash,
  );
  if (!ok || !context.mounted) return;
  final api = ref.read(apiClientProvider);
  final result = await runWithProgress<Json>(context, () async {
    final data = await api.create('/billing/checkout', body);
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  });
  if (result == null || !context.mounted) return;
  final payment = BillingPayment.fromJson(result.obj('payment'));
  final url = result.strOrNull('bkashUrl');
  if (url == null) {
    // Nothing to pay (a full discount): already applied.
    await _afterPayment(ref);
    if (context.mounted) showSuccess(context, l10n.planActivated);
    return;
  }
  final opened = await _openBkash(url);
  if (!context.mounted) return;
  if (!opened) {
    showError(context, ApiException(code: 'BKASH_OPEN', message: l10n.couldNotOpenBkash));
    return;
  }
  final finished = await showModalBottomSheet<BillingPayment>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => _PaymentWaitSheet(paymentId: payment.id, bkashUrl: url),
  );
  await _afterPayment(ref);
  if (!context.mounted || finished == null) return;
  if (finished.isCompleted) showSuccess(context, l10n.paymentReceived);
}

Future<bool> _openBkash(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

Future<void> _afterPayment(WidgetRef ref) async {
  ref.invalidate(billingSummaryProvider);
  try {
    await ref.read(storeContextProvider.notifier).reload();
  } catch (_) {}
}

/// Asks the server about the payment every few seconds, and at once when the
/// app comes back from bKash's page, until it has an outcome. The server asks
/// bKash itself when the callback hasn't arrived.
class _PaymentWaitSheet extends ConsumerStatefulWidget {
  const _PaymentWaitSheet({required this.paymentId, required this.bkashUrl});
  final String paymentId;
  final String bkashUrl;

  @override
  ConsumerState<_PaymentWaitSheet> createState() => _PaymentWaitSheetState();
}

class _PaymentWaitSheetState extends ConsumerState<_PaymentWaitSheet> {
  static const _every = Duration(seconds: 4);
  static const _giveUpAfter = Duration(minutes: 15);

  Timer? _timer;
  late final AppLifecycleListener _lifecycle;
  final _started = DateTime.now();
  BillingPayment? _payment;
  bool _checking = false;
  bool _gaveUp = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
    _timer = Timer.periodic(_every, (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking || !mounted) return;
    if (DateTime.now().difference(_started) > _giveUpAfter) {
      _timer?.cancel();
      setState(() => _gaveUp = true);
      return;
    }
    _checking = true;
    try {
      final json = await ref.read(apiClientProvider).getJson('/billing/payments/${widget.paymentId}', cache: false);
      final payment = BillingPayment.fromJson(json.obj('payment'));
      if (!mounted) return;
      setState(() => _payment = payment);
      if (!payment.isOpen) _timer?.cancel();
    } catch (_) {
      // Offline for a moment: the next tick tries again.
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final payment = _payment;
    final open = payment == null || payment.isOpen;
    final (IconData icon, Color color, String title, String body) = switch (payment?.status) {
      'completed' => (AppIcons.checkCircleFilled, context.status.success, l10n.paymentReceived, l10n.paymentReceivedBody),
      'review' => (AppIcons.warning, context.status.warning, l10n.paymentInReview, l10n.paymentInReviewBody),
      'cancelled' => (AppIcons.xCircle, context.status.danger, l10n.paymentStatusCancelled, l10n.paymentNotCharged),
      'failed' || 'expired' => (AppIcons.xCircle, context.status.danger, l10n.paymentFailed, l10n.paymentNotCharged),
      _ => (
          AppIcons.mobileMoney,
          context.colors.primary,
          _gaveUp ? l10n.paymentStillWaiting : l10n.waitingForBkash,
          _gaveUp ? l10n.paymentStillWaitingBody : l10n.waitingForBkashBody,
        ),
    };
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.xl, Insets.xl, Insets.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: IconTile(icon, color: color, size: 64)),
            const SizedBox(height: Insets.lg),
            Text(title, textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: Insets.sm),
            Text(body, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
            if (payment?.trxId != null) ...[
              const SizedBox(height: Insets.sm),
              Text(l10n.bkashTrxIdValue(payment!.trxId!), textAlign: TextAlign.center, style: context.text.labelMedium),
            ],
            if (open && !_gaveUp) ...[
              const SizedBox(height: Insets.lg),
              const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3))),
            ],
            const SizedBox(height: Insets.xl),
            if (open) ...[
              FilledButton.tonal(onPressed: () => _openBkash(widget.bkashUrl), child: Text(l10n.openBkashAgain)),
              const SizedBox(height: Insets.sm),
              TextButton(onPressed: _check, child: Text(l10n.checkAgain)),
            ],
            FilledButton(
              onPressed: () => Navigator.of(context).pop(payment),
              child: Text(open ? l10n.close : l10n.done),
            ),
          ],
        ),
      ),
    );
  }
}
