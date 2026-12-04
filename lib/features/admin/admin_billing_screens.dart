import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart';
import 'admin_screens.dart' show adminChanged, adminRevisionProvider;

// The platform console's billing (API_CONTRACT §16.3): every store's plan,
// what was paid, and the levers an administrator has: set any plan
// (Unlimited never ends), add days, discounts, SMS credits, seats, a payment
// taken by hand, and bKash payments to verify, approve or refund. The server
// re-checks the administrator on every call and audits every write.

const _adminPageSize = 20;

/// The SMS packs a store can buy (`SMS_PACKS`, ../store-management/lib/billing/plans.ts),
/// for recording one paid by hand. The server refuses an unknown id.
const _smsPacks = [('sms_500', 500), ('sms_1000', 1000), ('sms_5000', 5000)];

const _plans = ['free', 'basic', 'business', 'pro', 'unlimited'];
const _paidPlans = ['basic', 'business', 'pro'];

// ── Providers ──────────────────────────────────────────────────────────────

final _billingOverviewProvider = FutureProvider.autoDispose<AdminBillingOverview>((ref) async {
  ref.watch(adminRevisionProvider);
  final json = await ref.read(apiClientProvider).getJson('/admin/billing/overview', noStore: true, cache: false);
  return AdminBillingOverview.fromJson(json);
});

final _storeBillingProvider = FutureProvider.autoDispose.family<AdminStoreBilling, String>((ref, storeId) async {
  ref.watch(adminRevisionProvider);
  final json = await ref.read(apiClientProvider).getJson('/admin/stores/$storeId/subscription', noStore: true, cache: false);
  return AdminStoreBilling.fromJson(json);
});

/// The badge on a store row: "Business", "Pro · Trial", "Free".
String billingBadgeLabel(AppLocalizations l10n, BillingBadge badge) {
  final plan = planName(l10n, badge.effectivePlan == 'free' && badge.plan != 'free' ? 'free' : badge.plan);
  return badge.status == 'active' || badge.plan == 'unlimited' ? plan : '$plan · ${billingStatusName(l10n, badge.status)}';
}

Tone billingBadgeTone(BillingBadge badge) => switch (badge.plan) {
      'unlimited' => Tone.primary,
      'free' => Tone.neutral,
      _ => billingStatusTone(badge.status),
    };

// ── Overview ───────────────────────────────────────────────────────────────

class AdminBillingScreen extends ConsumerWidget {
  const AdminBillingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final overview = ref.watch(_billingOverviewProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminBilling)),
      body: AsyncValueView<AdminBillingOverview>(
        value: overview,
        onRetry: () => ref.invalidate(_billingOverviewProvider),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.refresh(_billingOverviewProvider.future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: Insets.xxl),
            children: [
              _OverviewTiles(data: data),
              SettingsSection(
                title: l10n.adminPayments,
                children: [
                  SettingsRow(
                    icon: AppIcons.warning,
                    iconColor: context.status.warning,
                    title: l10n.adminPaymentsToReview,
                    subtitle: l10n.adminPaymentsToReviewHelp,
                    trailing: data.reviewPayments > 0
                        ? StatusChip('review', label: formatNumber(data.reviewPayments), tone: Tone.warning, dense: true)
                        : null,
                    onTap: () => context.push('/admin/billing/payments?status=review'),
                  ),
                  SettingsRow(
                    icon: AppIcons.receipt,
                    title: l10n.adminAllPayments,
                    subtitle: data.pendingPayments > 0 ? l10n.adminPaymentsWaiting(formatNumber(data.pendingPayments)) : null,
                    onTap: () => context.push('/admin/billing/payments'),
                  ),
                ],
              ),
              SettingsSection(
                title: l10n.adminStoresByPlan,
                children: [
                  for (final plan in _plans)
                    SettingsRow(
                      icon: plan == 'unlimited' ? AppIcons.shieldStar : AppIcons.sparkle,
                      iconColor: plan == 'free' ? context.palette.subtle : null,
                      title: planName(l10n, plan),
                      trailing: Text(formatNumber(data.byPlan[plan] ?? 0), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                  if (data.notStarted > 0)
                    SettingsRow(
                      icon: AppIcons.store,
                      iconColor: context.palette.subtle,
                      title: l10n.adminNotStarted,
                      subtitle: l10n.adminNotStartedHelp,
                      trailing: Text(formatNumber(data.notStarted), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
              SettingsSection(
                title: l10n.adminRecentPayments,
                children: [
                  if (data.recentPayments.isEmpty)
                    SettingsRow(icon: AppIcons.receipt, title: l10n.noBillingPayments)
                  else
                    for (final payment in data.recentPayments)
                      BillingPaymentRow(payment: payment, onTap: () => showAdminPaymentSheet(context, ref, payment)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OverviewTiles extends StatelessWidget {
  const _OverviewTiles({required this.data});
  final AdminBillingOverview data;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final width = (MediaQuery.sizeOf(context).width - Insets.lg * 2 - Insets.sm) / 2;
    final tileWidth = width.clamp(150.0, 260.0);
    final trials = data.byStatus['trialing'] ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
      child: Wrap(
        spacing: Insets.sm,
        runSpacing: Insets.sm,
        children: [
          KpiCard(
            width: tileWidth,
            icon: AppIcons.chart,
            tone: Tone.primary,
            label: l10n.adminMonthlyRevenue,
            value: MoneyText(data.mrr, compact: true),
            caption: l10n.adminMonthlyRevenueHelp,
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.coins,
            tone: Tone.success,
            label: l10n.adminRevenue30,
            value: MoneyText(data.revenue30d, compact: true),
            caption: l10n.adminPaymentsCount(formatNumber(data.payments30d)),
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.store,
            label: l10n.adminStores,
            value: Text(formatNumber(data.stores)),
            caption: l10n.adminPayingAndTrials(formatNumber(data.paying), formatNumber(trials)),
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.calendar,
            tone: data.expiringSoon > 0 ? Tone.warning : Tone.neutral,
            label: l10n.adminEndingSoon,
            value: Text(formatNumber(data.expiringSoon)),
            caption: l10n.adminEndingSoonHelp,
          ),
        ],
      ),
    );
  }
}

// ── Payments ───────────────────────────────────────────────────────────────

class AdminBillingPaymentsScreen extends ConsumerStatefulWidget {
  const AdminBillingPaymentsScreen({super.key, this.initialStatus});
  final String? initialStatus;

  @override
  ConsumerState<AdminBillingPaymentsScreen> createState() => _AdminBillingPaymentsScreenState();
}

class _AdminBillingPaymentsScreenState extends ConsumerState<AdminBillingPaymentsScreen> {
  static const _statuses = ['all', 'review', 'initiated', 'completed', 'failed', 'cancelled', 'refunded'];
  late String _status = _statuses.contains(widget.initialStatus) ? widget.initialStatus! : 'all';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final api = ref.read(apiClientProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminAllPayments)),
      body: PagedListView<BillingPayment>(
        reloadKey: '$_status|$_query|${ref.watch(adminRevisionProvider)}',
        pageSize: _adminPageSize,
        fetch: (offset, limit) => api.getPage(
          '/admin/billing/payments',
          BillingPayment.fromJson,
          query: {'status': _status, 'q': _query, 'limit': limit, 'offset': offset},
        ),
        header: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SearchField(hint: l10n.adminSearchPayments, onChanged: (value) => setState(() => _query = value)),
              const SizedBox(height: Insets.sm),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final status in _statuses)
                      Padding(
                        padding: const EdgeInsets.only(right: Insets.xs),
                        child: ChoiceChip(
                          label: Text(status == 'all' ? l10n.all : paymentStatusName(l10n, status)),
                          selected: _status == status,
                          onSelected: (_) => setState(() => _status = status),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        empty: EmptyState(icon: AppIcons.receipt, title: l10n.noBillingPayments),
        itemBuilder: (context, payment, _) => AppListRow(
          leading: IconTile(payment.isSmsPack ? AppIcons.sms : AppIcons.mobileMoney, size: 38),
          title: Text(payment.storeName ?? paymentTitle(l10n, payment)),
          subtitle: Text(
            [
              if (payment.storeName != null) paymentTitle(l10n, payment),
              formatDateTime(payment.createdAt),
              if (payment.trxId != null) payment.trxId!,
            ].join(' · '),
            maxLines: 2,
          ),
          trailing: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              MoneyText(payment.amount),
              const SizedBox(height: 2),
              StatusChip(payment.status, label: paymentStatusName(l10n, payment.status), tone: paymentStatusTone(payment.status), dense: true),
            ],
          ),
          onTap: () => showAdminPaymentSheet(context, ref, payment),
        ),
      ),
    );
  }
}

/// A payment's details with what an administrator can do about it: ask bKash
/// again, approve one parked for review, refund one that went through.
Future<void> showAdminPaymentSheet(BuildContext context, WidgetRef ref, BillingPayment payment, {bool fromStore = false}) {
  final l10n = context.l10n;
  final router = GoRouter.of(context);
  final canVerify = payment.provider == 'bkash' && (payment.isOpen || payment.inReview || payment.status == 'failed');
  return showBillingPaymentSheet(
    context,
    payment,
    actions: [
      if (canVerify)
        Builder(
          builder: (sheetContext) => FilledButton.tonalIcon(
            icon: const Icon(AppIcons.refresh),
            onPressed: () => _paymentAction(sheetContext, ref, payment, 'reconcile', success: l10n.adminPaymentVerified),
            label: Text(l10n.adminVerifyWithBkash),
          ),
        ),
      if (payment.inReview) ...[
        const SizedBox(height: Insets.sm),
        Builder(
          builder: (sheetContext) => FilledButton.icon(
            icon: const Icon(AppIcons.check),
            onPressed: () async {
              final ok = await confirmAction(
                sheetContext,
                title: l10n.adminApprovePaymentTitle(formatMoney(payment.amount)),
                message: l10n.adminApprovePaymentBody,
                confirmLabel: l10n.adminApprovePayment,
              );
              if (!ok || !sheetContext.mounted) return;
              await _paymentAction(sheetContext, ref, payment, 'approve', success: l10n.adminPaymentApproved);
            },
            label: Text(l10n.adminApprovePayment),
          ),
        ),
      ],
      if (payment.isCompleted) ...[
        const SizedBox(height: Insets.sm),
        Builder(
          builder: (sheetContext) => OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: sheetContext.colors.error),
            icon: const Icon(AppIcons.returns),
            onPressed: () => _refund(sheetContext, ref, payment),
            label: Text(l10n.adminRefund),
          ),
        ),
      ],
      if (!fromStore && payment.storeId != null) ...[
        const SizedBox(height: Insets.sm),
        Builder(
          builder: (sheetContext) => TextButton(
            onPressed: () {
              Navigator.of(sheetContext).pop();
              router.push('/admin/stores/${payment.storeId}/billing');
            },
            child: Text(l10n.adminOpenStoreBilling),
          ),
        ),
      ],
    ],
  );
}

Future<void> _paymentAction(BuildContext sheetContext, WidgetRef ref, BillingPayment payment, String action, {required String success}) async {
  final done = await runTask(
    sheetContext,
    () => ref.read(apiClientProvider).post('/admin/billing/payments/${payment.id}/$action', noStore: true),
    success: success,
  );
  if (!done) return;
  adminChanged(ref);
  if (sheetContext.mounted) Navigator.of(sheetContext).pop();
}

Future<void> _refund(BuildContext sheetContext, WidgetRef ref, BillingPayment payment) async {
  final l10n = sheetContext.l10n;
  final amount = TextEditingController(text: moneyInputText(payment.amount));
  final reason = TextEditingController();
  final body = await showAppSheet<Json>(
    sheetContext,
    title: l10n.adminRefundTitle(formatMoney(payment.amount)),
    builder: (context) => _SheetForm(
      submitLabel: l10n.adminRefund,
      destructive: true,
      onSubmit: () {
        final value = parseDecimal(amount.text);
        if (value == null || value <= 0 || value > payment.amount) return l10n.adminRefundAmountInvalid;
        if (reason.text.trim().length < 2) return l10n.adminReasonRequired;
        return {
          if (roundMoney(value) != payment.amount) 'amount': roundMoney(value),
          'reason': reason.text.trim(),
        };
      },
      children: [
        Text(
          payment.provider == 'bkash' ? l10n.adminRefundBkashHelp : l10n.adminRefundManualHelp,
          style: context.text.bodySmall?.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: Insets.md),
        MoneyField(controller: amount, label: l10n.amount, isRequired: true),
        const SizedBox(height: Insets.md),
        AppTextField(controller: reason, label: l10n.reason, isRequired: true, maxLines: 2),
      ],
    ),
  );
  if (body == null || !sheetContext.mounted) return;
  final done = await runTask(
    sheetContext,
    () => ref.read(apiClientProvider).post('/admin/billing/payments/${payment.id}/refund', body: body, noStore: true),
    success: l10n.adminRefunded,
  );
  if (!done) return;
  adminChanged(ref);
  if (sheetContext.mounted) Navigator.of(sheetContext).pop();
}

// ── One store's plan ───────────────────────────────────────────────────────

class AdminStoreBillingScreen extends ConsumerWidget {
  const AdminStoreBillingScreen({super.key, required this.storeId});
  final String storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final detail = ref.watch(_storeBillingProvider(storeId));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.planAndBilling)),
      body: AsyncValueView<AdminStoreBilling>(
        value: detail,
        onRetry: () => ref.invalidate(_storeBillingProvider(storeId)),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.refresh(_storeBillingProvider(storeId).future),
          child: _StoreBillingBody(storeId: storeId, data: data),
        ),
      ),
    );
  }
}

class _StoreBillingBody extends ConsumerWidget {
  const _StoreBillingBody({required this.storeId, required this.data});
  final String storeId;
  final AdminStoreBilling data;

  String get _base => '/admin/stores/$storeId/subscription';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final sub = data.subscription;
    final discount = sub.discount;
    return ListView(
      padding: const EdgeInsets.only(bottom: Insets.xxl),
      children: [
        CurrentPlanCard(billing: sub),
        SettingsSection(
          title: l10n.adminPlanControls,
          children: [
            SettingsRow(
              icon: AppIcons.sparkle,
              title: l10n.adminChangePlan,
              subtitle: l10n.adminChangePlanHelp,
              onTap: () => _changePlan(context, ref, sub),
            ),
            if (!sub.unlimited)
              SettingsRow(
                icon: AppIcons.shieldStar,
                iconColor: context.status.success,
                title: l10n.adminMakeUnlimited,
                subtitle: l10n.adminMakeUnlimitedHelp,
                onTap: () => _makeUnlimited(context, ref),
              ),
            if (!sub.unlimited && sub.plan != 'free')
              SettingsRow(
                icon: AppIcons.calendar,
                iconColor: context.status.info,
                title: l10n.adminExtend,
                subtitle: sub.endsAt == null ? null : l10n.adminEndsOn(formatDate(sub.endsAt)),
                onTap: () => _extend(context, ref),
              ),
            SettingsRow(
              icon: AppIcons.percent,
              iconColor: context.status.violet,
              title: l10n.adminDiscount,
              subtitle: discount == null
                  ? l10n.adminNoDiscount
                  : [
                      discount.isPercent
                          ? l10n.discountPercentOff(formatNumber(discount.value, digits: discount.value % 1 == 0 ? 0 : 1))
                          : l10n.discountAmountOff(formatMoney(discount.value)),
                      discount.endsAt == null ? l10n.adminUntilRemoved : l10n.adminUntilDate(formatDate(discount.endsAt)),
                    ].join(' · '),
              onTap: () => _discount(context, ref, discount),
            ),
            SettingsRow(
              icon: AppIcons.sms,
              iconColor: context.status.info,
              title: l10n.adminSmsCredits,
              subtitle: l10n.smsCreditsLeft(formatNumber(sub.smsCredits)),
              onTap: () => _smsCredits(context, ref),
            ),
            SettingsRow(
              icon: AppIcons.people,
              title: l10n.adminExtraSeats,
              subtitle: l10n.adminExtraSeatsValue(formatNumber(sub.extraSeats)),
              onTap: () => _seats(context, ref, sub.extraSeats),
            ),
            SettingsRow(
              icon: AppIcons.coins,
              iconColor: context.status.success,
              title: l10n.adminRecordPayment,
              subtitle: l10n.adminRecordPaymentHelp,
              onTap: () => _recordPayment(context, ref),
            ),
            SettingsRow(
              icon: AppIcons.note,
              title: l10n.adminNote,
              subtitle: sub.note ?? l10n.adminNoNote,
              onTap: () => _note(context, ref, sub.note),
            ),
          ],
        ),
        SettingsSection(
          title: l10n.paymentHistory,
          children: [
            if (data.payments.isEmpty)
              SettingsRow(icon: AppIcons.receipt, title: l10n.noBillingPayments)
            else
              for (final payment in data.payments)
                BillingPaymentRow(payment: payment, onTap: () => showAdminPaymentSheet(context, ref, payment, fromStore: true)),
          ],
        ),
        SettingsSection(
          title: l10n.adminBillingHistory,
          children: [
            if (data.events.isEmpty)
              SettingsRow(icon: AppIcons.clockCounter, title: l10n.adminNoBillingHistory)
            else
              for (final event in data.events)
                SettingsRow(
                  icon: AppIcons.clockCounter,
                  iconColor: context.palette.subtle,
                  title: _eventTitle(l10n, event),
                  subtitle: [
                    formatDateTime(event.createdAt),
                    if (event.data.strOrNull('note') case final note? when note.isNotEmpty) note,
                  ].join(' · '),
                ),
          ],
        ),
      ],
    );
  }

  /// Runs a write against this store's subscription, then reloads the
  /// console (the store list's badge included).
  Future<bool> _write(BuildContext context, WidgetRef ref, Future<void> Function() action, String success) async {
    final done = await runTask(context, action, success: success);
    if (done) adminChanged(ref);
    return done;
  }

  Future<void> _changePlan(BuildContext context, WidgetRef ref, StoreBilling sub) async {
    final body = await showAppSheet<Json>(
      context,
      title: context.l10n.adminChangePlan,
      builder: (_) => _PlanSheet(current: sub),
    );
    if (body == null || !context.mounted) return;
    await _write(context, ref, () => ref.read(apiClientProvider).patch(_base, body: body, noStore: true), context.l10n.adminPlanUpdated);
  }

  Future<void> _makeUnlimited(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.adminMakeUnlimitedTitle,
      message: l10n.adminMakeUnlimitedBody,
      confirmLabel: l10n.adminMakeUnlimited,
    );
    if (!ok || !context.mounted) return;
    await _write(
      context,
      ref,
      () => ref.read(apiClientProvider).patch(_base, body: {'plan': 'unlimited', 'periodEnd': null}, noStore: true),
      l10n.adminPlanUpdated,
    );
  }

  Future<void> _extend(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final days = TextEditingController(text: '30');
    final note = TextEditingController();
    final body = await showAppSheet<Json>(
      context,
      title: l10n.adminExtend,
      builder: (sheetContext) => _SheetForm(
        submitLabel: l10n.save,
        onSubmit: () {
          final value = int.tryParse(days.text.trim());
          if (value == null || value == 0 || value < -365 || value > 3650) return l10n.adminDaysInvalid;
          return {'days': value, if (note.text.trim().isNotEmpty) 'note': note.text.trim()};
        },
        children: [
          Wrap(
            spacing: Insets.sm,
            children: [
              for (final preset in const [7, 30, 90, 365])
                ActionChip(label: Text(l10n.adminDaysCount(formatNumber(preset))), onPressed: () => days.text = '$preset'),
            ],
          ),
          const SizedBox(height: Insets.md),
          AppTextField(
            controller: days,
            label: l10n.adminDays,
            helperText: l10n.adminDaysHelp,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*'))],
          ),
          const SizedBox(height: Insets.md),
          AppTextField(controller: note, label: l10n.adminNote),
        ],
      ),
    );
    if (body == null || !context.mounted) return;
    await _write(context, ref, () => ref.read(apiClientProvider).post('$_base/extend', body: body, noStore: true), l10n.adminPlanUpdated);
  }

  Future<void> _discount(BuildContext context, WidgetRef ref, PlanDiscount? current) async {
    final l10n = context.l10n;
    final result = await showAppSheet<Json>(
      context,
      title: l10n.adminDiscount,
      builder: (_) => _DiscountSheet(current: current),
    );
    if (result == null || !context.mounted) return;
    if (result['remove'] == true) {
      await _write(context, ref, () => ref.read(apiClientProvider).delete('$_base/discount', noStore: true), l10n.adminDiscountRemoved);
      return;
    }
    await _write(context, ref, () => ref.read(apiClientProvider).put('$_base/discount', body: result, noStore: true), l10n.adminDiscountSaved);
  }

  Future<void> _smsCredits(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final parts = TextEditingController();
    final note = TextEditingController();
    final body = await showAppSheet<Json>(
      context,
      title: l10n.adminSmsCredits,
      builder: (_) => _SheetForm(
        submitLabel: l10n.save,
        onSubmit: () {
          final value = int.tryParse(parts.text.trim());
          if (value == null || value == 0 || value.abs() > 100000) return l10n.adminSmsInvalid;
          return {'parts': value, if (note.text.trim().isNotEmpty) 'note': note.text.trim()};
        },
        children: [
          AppTextField(
            controller: parts,
            label: l10n.adminSmsToAdd,
            helperText: l10n.adminSmsToAddHelp,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*'))],
          ),
          const SizedBox(height: Insets.md),
          AppTextField(controller: note, label: l10n.adminNote),
        ],
      ),
    );
    if (body == null || !context.mounted) return;
    await _write(context, ref, () => ref.read(apiClientProvider).post('$_base/sms-credits', body: body, noStore: true), l10n.adminSmsCreditsSaved);
  }

  Future<void> _seats(BuildContext context, WidgetRef ref, int current) async {
    final l10n = context.l10n;
    final seats = TextEditingController(text: '$current');
    final body = await showAppSheet<Json>(
      context,
      title: l10n.adminExtraSeats,
      builder: (_) => _SheetForm(
        submitLabel: l10n.save,
        onSubmit: () {
          final value = int.tryParse(seats.text.trim());
          if (value == null || value < 0 || value > 500) return l10n.adminSeatsInvalid;
          return {'seats': value};
        },
        children: [
          AppTextField(
            controller: seats,
            label: l10n.adminExtraSeats,
            helperText: l10n.adminExtraSeatsHelp,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ],
      ),
    );
    if (body == null || !context.mounted) return;
    await _write(context, ref, () => ref.read(apiClientProvider).put('$_base/seats', body: body, noStore: true), l10n.adminPlanUpdated);
  }

  Future<void> _note(BuildContext context, WidgetRef ref, String? current) async {
    final l10n = context.l10n;
    final note = TextEditingController(text: current ?? '');
    final body = await showAppSheet<Json>(
      context,
      title: l10n.adminNote,
      builder: (_) => _SheetForm(
        submitLabel: l10n.save,
        onSubmit: () => {'note': note.text.trim().isEmpty ? null : note.text.trim()},
        children: [
          AppTextField(controller: note, label: l10n.adminNote, helperText: l10n.adminNoteHelp, maxLines: 4, autofocus: true),
        ],
      ),
    );
    if (body == null || !context.mounted) return;
    await _write(context, ref, () => ref.read(apiClientProvider).put('$_base/note', body: body, noStore: true), l10n.adminPlanUpdated);
  }

  Future<void> _recordPayment(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final body = await showAppSheet<Json>(
      context,
      title: l10n.adminRecordPayment,
      builder: (_) => const _RecordPaymentSheet(),
    );
    if (body == null || !context.mounted) return;
    // A create: the API client gives it an idempotency key, so a retry after
    // a dropped answer can't record the payment twice.
    await _write(context, ref, () => ref.read(apiClientProvider).create('$_base/payments', body, noStore: true), l10n.adminPaymentRecorded);
  }
}

String _eventTitle(AppLocalizations l10n, BillingEvent event) {
  final data = event.data;
  String plan(String? id) => planName(l10n, id ?? '');
  return switch (event.type) {
    'plan_changed' => l10n.eventPlanChanged(plan(data.objOrNull('to')?.strOrNull('plan') ?? data.strOrNull('plan'))),
    'trial_started' => l10n.eventTrialStarted(plan(data.strOrNull('plan'))),
    'payment_completed' => l10n.eventPaymentCompleted(formatMoney(data.money('amount'))),
    'sms_pack' => l10n.eventSmsPack(formatMoney(data.money('amount'))),
    'period_extended' => l10n.eventPeriodExtended(formatNumber(data.integer('days'))),
    'discount_set' => l10n.eventDiscountSet,
    'discount_cleared' => l10n.eventDiscountCleared,
    'sms_credits' => l10n.eventSmsCredits(formatNumber(data.integer('parts'))),
    'seats_changed' => l10n.eventSeatsChanged(formatNumber(data.integer('extraSeats'))),
    'payment_review' => l10n.eventPaymentReview,
    'payment_failed' => l10n.eventPaymentFailed,
    'refunded' => l10n.eventRefunded(formatMoney(data.money('amount'))),
    'expired' => l10n.eventExpired(plan(data.strOrNull('plan'))),
    'past_due' => l10n.billingStatusGrace,
    _ => event.type,
  };
}

// ── Sheets ─────────────────────────────────────────────────────────────────

/// A small form in a sheet: its fields, an error line, and one button.
/// [onSubmit] answers the body to send, or a message saying what's wrong.
class _SheetForm extends StatefulWidget {
  const _SheetForm({required this.children, required this.onSubmit, required this.submitLabel, this.destructive = false});

  final List<Widget> children;
  final Object Function() onSubmit;
  final String submitLabel;
  final bool destructive;

  @override
  State<_SheetForm> createState() => _SheetFormState();
}

class _SheetFormState extends State<_SheetForm> {
  String? _error;

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(context).bottom + Insets.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Typing in or tapping any field (a date, a plan, a switch) takes the
          // last complaint away; Save checks again.
          Form(
            onChanged: _clearError,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) => _clearError(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.children,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: Insets.sm),
            Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          ],
          const SizedBox(height: Insets.xl),
          FilledButton(
            style: widget.destructive ? FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError) : null,
            onPressed: () {
              final result = widget.onSubmit();
              if (result is String) {
                setState(() => _error = result);
                return;
              }
              Navigator.of(context).pop(result as Json);
            },
            child: Text(widget.submitLabel),
          ),
        ],
      ),
    );
  }
}

/// Any plan, and how long: one cycle from today, until a date, or with no
/// end at all. Unlimited and Free never end; a trial ends on its date.
class _PlanSheet extends StatefulWidget {
  const _PlanSheet({required this.current});
  final StoreBilling current;

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late String _plan = widget.current.plan;
  String _length = 'cycle'; // cycle | date | never
  String _cycle = 'monthly';
  DateTime? _until;
  bool _trial = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _paid => _paidPlans.contains(_plan);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _SheetForm(
      submitLabel: l10n.save,
      onSubmit: () {
        final note = _note.text.trim().isEmpty ? null : _note.text.trim();
        if (!_paid) return {'plan': _plan, 'periodEnd': null, 'note': ?note};
        if ((_length == 'date' || _trial) && _until == null) return l10n.adminChooseEndDate;
        final end = _until == null ? null : DateTime(_until!.year, _until!.month, _until!.day, 23, 59, 59).toUtc().toIso8601String();
        return {
          'plan': _plan,
          if (_trial) ...{'trial': true, 'periodEnd': end}
          else if (_length == 'cycle') 'cycle': _cycle
          else if (_length == 'date') ...{'periodEnd': end, 'cycle': 'custom'}
          else 'periodEnd': null,
          'note': ?note,
        };
      },
      children: [
        Wrap(
          spacing: Insets.sm,
          runSpacing: Insets.sm,
          children: [
            for (final plan in _plans)
              ChoiceChip(
                label: Text(planName(l10n, plan)),
                selected: _plan == plan,
                onSelected: (_) => setState(() => _plan = plan),
              ),
          ],
        ),
        const SizedBox(height: Insets.md),
        if (!_paid)
          Text(
            _plan == 'unlimited' ? l10n.adminUnlimitedHelp : l10n.adminFreeHelp,
            style: context.text.bodySmall?.copyWith(color: context.palette.muted),
          )
        else ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.adminAsTrial),
            subtitle: Text(l10n.adminAsTrialHelp),
            value: _trial,
            onChanged: (value) => setState(() => _trial = value),
          ),
          if (!_trial) ...[
            PillSegments<String>(
              expand: true,
              segments: [('cycle', l10n.adminOneCycle), ('date', l10n.adminUntilADate), ('never', l10n.cycleNoEnd)],
              selected: _length,
              onChanged: (value) => setState(() => _length = value),
            ),
            const SizedBox(height: Insets.md),
          ],
          if (!_trial && _length == 'cycle')
            PillSegments<String>(
              expand: true,
              segments: [for (final cycle in billingCycles) (cycle, cycleName(l10n, cycle))],
              selected: _cycle,
              onChanged: (value) => setState(() => _cycle = value),
            ),
          if (_trial || _length == 'date')
            DateField(
              label: l10n.adminEndDate,
              value: _until,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 3650)),
              onChanged: (value) => setState(() => _until = value),
            ),
          if (!_trial && _length == 'never')
            Text(l10n.adminNoEndHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        ],
        const SizedBox(height: Insets.md),
        AppTextField(controller: _note, label: l10n.adminNote),
      ],
    );
  }
}

class _DiscountSheet extends StatefulWidget {
  const _DiscountSheet({required this.current});
  final PlanDiscount? current;

  @override
  State<_DiscountSheet> createState() => _DiscountSheetState();
}

class _DiscountSheetState extends State<_DiscountSheet> {
  late String _type = widget.current?.type ?? 'percent';
  late final _value = TextEditingController(text: widget.current == null ? '' : moneyInputText(widget.current!.value));
  late DateTime? _endsAt = widget.current?.endsAt;
  late final _note = TextEditingController(text: widget.current?.note ?? '');

  @override
  void dispose() {
    _value.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetForm(
          submitLabel: l10n.save,
          onSubmit: () {
            final value = parseDecimal(_value.text);
            if (value == null || value <= 0 || (_type == 'percent' && value > 100)) return l10n.adminDiscountInvalid;
            return {
              'type': _type,
              'value': roundMoney(value),
              'endsAt': _endsAt == null ? null : DateTime(_endsAt!.year, _endsAt!.month, _endsAt!.day, 23, 59, 59).toUtc().toIso8601String(),
              if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
            };
          },
          children: [
            Text(l10n.adminDiscountHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            const SizedBox(height: Insets.md),
            PillSegments<String>(
              expand: true,
              segments: [('percent', l10n.adminPercentOff), ('amount', l10n.adminAmountOff)],
              selected: _type,
              onChanged: (value) => setState(() => _type = value),
            ),
            const SizedBox(height: Insets.md),
            _type == 'percent'
                ? AppTextField(
                    controller: _value,
                    label: l10n.adminPercent,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    isRequired: true,
                  )
                : MoneyField(controller: _value, label: l10n.adminAmountOffEachPayment, isRequired: true),
            const SizedBox(height: Insets.md),
            DateField(
              label: l10n.adminDiscountEnds,
              value: _endsAt,
              clearable: true,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 3650)),
              onChanged: (value) => setState(() => _endsAt = value),
            ),
            const SizedBox(height: Insets.md),
            AppTextField(controller: _note, label: l10n.adminNote),
          ],
        ),
        if (widget.current != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.lg),
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: context.colors.error),
              onPressed: () => Navigator.of(context).pop(<String, dynamic>{'remove': true}),
              child: Text(l10n.adminRemoveDiscount),
            ),
          ),
      ],
    );
  }
}

/// A payment taken outside the app (cash, bank, bKash sent by hand): it is
/// applied like a checkout, so the plan or SMS follow at once.
class _RecordPaymentSheet extends StatefulWidget {
  const _RecordPaymentSheet();

  @override
  State<_RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends State<_RecordPaymentSheet> {
  String _purpose = 'subscription';
  String _plan = 'business';
  String _cycle = 'monthly';
  String _pack = _smsPacks.first.$1;
  String _method = 'cash';
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _SheetForm(
      submitLabel: l10n.adminRecordPayment,
      onSubmit: () {
        final amount = parseDecimal(_amount.text);
        if (amount == null || amount < 0) return l10n.adminAmountInvalid;
        if (_method == 'bkash' && _reference.text.trim().isEmpty) return l10n.adminTrxRequired;
        return {
          'purpose': _purpose,
          if (_purpose == 'subscription') ...{'plan': _plan, 'cycle': _cycle} else 'pack': _pack,
          'amount': roundMoney(amount),
          'method': _method,
          if (_reference.text.trim().isNotEmpty) 'reference': _reference.text.trim(),
          if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
        };
      },
      children: [
        PillSegments<String>(
          expand: true,
          segments: [('subscription', l10n.adminForPlan), ('sms_pack', l10n.smsPacks)],
          selected: _purpose,
          onChanged: (value) => setState(() => _purpose = value),
        ),
        const SizedBox(height: Insets.md),
        if (_purpose == 'subscription') ...[
          Wrap(
            spacing: Insets.sm,
            children: [
              for (final plan in _paidPlans)
                ChoiceChip(label: Text(planName(l10n, plan)), selected: _plan == plan, onSelected: (_) => setState(() => _plan = plan)),
            ],
          ),
          const SizedBox(height: Insets.sm),
          PillSegments<String>(
            expand: true,
            segments: [for (final cycle in billingCycles) (cycle, cycleName(l10n, cycle))],
            selected: _cycle,
            onChanged: (value) => setState(() => _cycle = value),
          ),
        ] else
          Wrap(
            spacing: Insets.sm,
            children: [
              for (final (id, parts) in _smsPacks)
                ChoiceChip(
                  label: Text(l10n.smsPackName(formatNumber(parts))),
                  selected: _pack == id,
                  onSelected: (_) => setState(() => _pack = id),
                ),
            ],
          ),
        const SizedBox(height: Insets.md),
        MoneyField(controller: _amount, label: l10n.adminAmountReceived, isRequired: true),
        const SizedBox(height: Insets.md),
        Wrap(
          spacing: Insets.sm,
          children: [
            for (final method in const ['cash', 'bank', 'bkash', 'other'])
              ChoiceChip(
                label: Text(switch (method) {
                  'cash' => l10n.methodCash,
                  'bank' => l10n.adminMethodBank,
                  'bkash' => 'bKash',
                  _ => l10n.adminMethodOther,
                }),
                selected: _method == method,
                onSelected: (_) => setState(() => _method = method),
              ),
          ],
        ),
        const SizedBox(height: Insets.md),
        AppTextField(
          controller: _reference,
          label: _method == 'bkash' ? l10n.bkashTrxId : l10n.adminReference,
          textCapitalization: TextCapitalization.characters,
        ),
        const SizedBox(height: Insets.md),
        AppTextField(controller: _note, label: l10n.adminNote),
      ],
    );
  }
}
