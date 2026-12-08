import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_gate.dart' show onlineProvider;
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/sync/memo_numbers.dart';
import '../../core/sync/outbox.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart' show paymentMethodLabel;
import '../../l10n/l10n.dart';
import 'sale_detail_screen.dart' show shareOrPrintInvoiceData;

/// What is on this phone for the open shop and not yet in its account (plan
/// step 4খ): memos and due payments made without the internet.
List<OutboxEntry> _forShop(WidgetRef ref) {
  final storeId = ref.watch(activeStoreIdProvider);
  return ref.watch(outboxProvider).forStore(storeId);
}

String _memoLabel(AppLocalizations l10n, OutboxEntry entry) =>
    entry.invoiceNumber.isEmpty ? l10n.numberComesLater : entry.invoiceNumber;

String _whoLabel(AppLocalizations l10n, OutboxEntry entry) {
  if (!entry.isSale) return l10n.unsentPayment(entry.partyName.isEmpty ? l10n.customer : entry.partyName);
  return entry.partyName.isEmpty ? l10n.walkInCustomer : entry.partyName;
}

/// The memo as the invoice PDF reads it, built on the phone from what the
/// cashier sold: it shares and prints without the internet.
Json localInvoice(OutboxEntry entry, {StoreContext? store}) {
  final body = entry.body;
  final total = entry.total;
  final received = entry.received;
  return {
    'type': 'sale',
    'referenceNumber': entry.invoiceNumber,
    'orgName': store?.name ?? '',
    'orgLogo': ?store?.logo,
    'date': entry.madeAt.toUtc().toIso8601String(),
    'dueDate': ?body.strOrNull('dueDate'),
    'partyName': entry.partyName.isEmpty ? currentL10n.walkInCustomer : entry.partyName,
    'customerPhone': ?entry.customerPhone,
    'billingAddress': ?body.strOrNull('billingAddress'),
    'items': [
      for (final line in body.objList('items'))
        {
          'name': line.str('itemName'),
          'quantity': line.qty('quantity'),
          'unit': ?line.strOrNull('unit'),
          'unitPrice': line.money('unitPrice'),
          'total': roundMoney(line.qty('quantity') * line.money('unitPrice')),
          'serialNo': ?line.strOrNull('serialNo'),
          'extras': {
            'Warranty': ?line.strOrNull('warrantyLabel'),
            for (final field in line.obj('customFields').entries) field.key: '${field.value}',
          },
        },
    ],
    'subtotal': entry.subtotal,
    'discount': entry.discount,
    'tax': 0,
    'total': total,
    'paidAmount': received,
    'paymentStatus': received >= total ? 'paid' : (received > 0 ? 'partial' : 'unpaid'),
    'paymentMethod': ?body.strOrNull('paymentMethod'),
    'notes': ?body.strOrNull('notes'),
  };
}

/// Shares or prints a memo still on the phone.
Future<void> shareOrPrintUnsent(BuildContext context, WidgetRef ref, OutboxEntry entry, {required bool print}) =>
    shareOrPrintInvoiceData(context, ref, () async => localInvoice(entry, store: ref.read(storeProvider)), print: print);

/// Sends what waits and says how it went.
Future<void> sendUnsentNow(BuildContext context, WidgetRef ref) async {
  final outbox = ref.read(outboxProvider.notifier);
  await outbox.flush();
  if (!context.mounted) return;
  final left = ref.read(outboxProvider);
  if (left.isEmpty) {
    showSuccess(context, context.l10n.sentAll);
  } else if (left.waiting > 0) {
    showInfo(context, context.l10n.stillNoInternet);
  }
}

/// Signing out with memos still on the phone would leave them where nobody
/// sends them (plan answer: blocked until they are sent). Tries to send them
/// first; returns true only when nothing is left. [offerList] adds a way to
/// the list (not from the lock screen, which nothing gets past).
Future<bool> guardSignOut(BuildContext context, WidgetRef ref, {bool offerList = true}) async {
  if (ref.read(outboxProvider).isEmpty) return true;
  if (ref.read(onlineProvider).value ?? true) {
    await runWithProgress<void>(context, () => ref.read(outboxProvider.notifier).flush());
  }
  if (!context.mounted) return false;
  final left = ref.read(outboxProvider).entries.length;
  if (left == 0) return true;
  final l10n = context.l10n;
  final open = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(AppIcons.cloudOff),
      title: Text(l10n.signOutUnsentTitle),
      content: Text(l10n.signOutUnsentBody(left)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(l10n.ok)),
        if (offerList) FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(l10n.seeAll)),
      ],
    ),
  );
  if (open == true && context.mounted) unawaited(context.push('/sales/unsent'));
  return false;
}

// ── Home ─────────────────────────────────────────────────────────────────

/// Home's bar: "3 memos are on this phone — they go when the internet is
/// back", or in red when the shop's account refused some. Nothing at all
/// while the phone holds nothing.
class UnsentBar extends ConsumerWidget {
  const UnsentBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = _forShop(ref);
    if (entries.isEmpty) return const SizedBox.shrink();
    final sending = ref.watch(outboxProvider.select((s) => s.sending));
    final stuck = entries.where((e) => e.stuck).length;
    final tone = stuck > 0 ? Tone.danger : Tone.warning;
    final color = toneColor(context, tone);
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.lg),
      child: AppCard(
        color: color.withValues(alpha: context.isDark ? 0.16 : 0.08),
        onTap: () => context.push('/sales/unsent'),
        child: Row(children: [
          IconTile(stuck > 0 ? AppIcons.warning : AppIcons.cloudOff, color: color, size: 40),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                stuck > 0 ? l10n.unsentStuckBar(stuck) : l10n.unsentBar(entries.length),
                style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (sending) ...[
                const SizedBox(height: 2),
                Text(l10n.unsentSending, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              ],
            ]),
          ),
          Icon(AppIcons.chevronRight, size: 18, color: context.palette.subtle),
        ]),
      ),
    );
  }
}

// ── Sales list ───────────────────────────────────────────────────────────

/// The memos on this phone, above the shop's own list, each marked "Not
/// sent" (or "Could not go"). Nothing while there are none.
class UnsentSalesSection extends ConsumerWidget {
  const UnsentSalesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memos = [for (final entry in _forShop(ref)) if (entry.isSale) entry];
    if (memos.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(
          l10n.unsentTitle,
          padding: const EdgeInsets.only(bottom: Insets.sm),
          actionLabel: l10n.sendNow,
          onAction: () => sendUnsentNow(context, ref),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Insets.xs),
          child: Column(children: [
            for (var i = 0; i < memos.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: 70, endIndent: 14, color: context.palette.hairline),
              UnsentTile(entry: memos[i]),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// One memo or payment on the phone.
class UnsentTile extends StatelessWidget {
  const UnsentTile({super.key, required this.entry});
  final OutboxEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppListRow(
      onTap: () => context.push('/sales/unsent/${entry.id}'),
      leading: AppAvatar(label: _whoLabel(l10n, entry), size: 44, square: true, icon: entry.isSale ? null : AppIcons.moneyIn),
      title: Text(_whoLabel(l10n, entry), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [if (entry.isSale) _memoLabel(l10n, entry), timeAgo(entry.madeAt)].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          MoneyText(entry.total, style: context.text.titleSmall, weight: FontWeight.w800),
          const SizedBox(height: 4),
          UnsentChip(entry: entry),
        ],
      ),
    );
  }
}

class UnsentChip extends StatelessWidget {
  const UnsentChip({super.key, required this.entry});
  final OutboxEntry entry;

  @override
  Widget build(BuildContext context) => StatusChip(
        entry.stuck ? 'failed' : 'pending',
        label: entry.stuck ? context.l10n.couldNotGo : context.l10n.notSent,
        tone: entry.stuck ? Tone.danger : Tone.warning,
        dense: true,
      );
}

// ── The list ─────────────────────────────────────────────────────────────

/// Everything on the phone for this shop, memos and payments, oldest first.
class UnsentListScreen extends ConsumerWidget {
  const UnsentListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = _forShop(ref);
    final sending = ref.watch(outboxProvider.select((s) => s.sending));
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.unsentTitle),
        actions: [
          if (entries.any((e) => !e.stuck))
            TextButton.icon(
              onPressed: sending ? null : () => sendUnsentNow(context, ref),
              icon: sending
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(AppIcons.sync, size: 18),
              label: Text(l10n.sendNow),
            ),
          const SizedBox(width: Insets.sm),
        ],
      ),
      body: entries.isEmpty
          ? EmptyState(icon: AppIcons.cloud, title: l10n.sentAll)
          : ListView(
              padding: const EdgeInsets.all(Insets.lg),
              children: [
                Text(l10n.keptOnPhoneBody, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
                const SizedBox(height: Insets.md),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                  child: Column(children: [
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0) Divider(height: 1, indent: 70, endIndent: 14, color: context.palette.hairline),
                      UnsentTile(entry: entries[i]),
                    ],
                  ]),
                ),
              ],
            ),
    );
  }
}

// ── One memo ─────────────────────────────────────────────────────────────

/// A memo (or payment) on the phone: what it holds, why it has not gone,
/// and what can be done about it. Sharing and printing need no internet.
class UnsentMemoScreen extends ConsumerWidget {
  const UnsentMemoScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(outboxProvider.select((s) => s.byId(id)));
    final l10n = context.l10n;
    if (entry == null) {
      // Gone to the shop's account while this was open (or removed).
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: AppIcons.cloud,
          title: l10n.sentAll,
          action: OutlinedButton.icon(
            onPressed: () => context.go('/sales'),
            icon: const Icon(AppIcons.sales),
            label: Text(l10n.sales),
          ),
        ),
      );
    }
    final sending = ref.watch(outboxProvider.select((s) => s.sending));
    final problemColor = toneColor(context, Tone.danger);
    return Scaffold(
      appBar: AppBar(title: Text(entry.isSale ? _memoLabel(l10n, entry) : _whoLabel(l10n, entry))),
      body: ListView(
        padding: const EdgeInsets.all(Insets.lg),
        children: [
          // Why it is still here.
          AppCard(
            color: (entry.stuck ? problemColor : toneColor(context, Tone.warning)).withValues(alpha: context.isDark ? 0.16 : 0.08),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(entry.stuck ? AppIcons.warning : AppIcons.cloudOff, color: entry.stuck ? problemColor : toneColor(context, Tone.warning)),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    entry.stuck ? l10n.couldNotGo : (sending ? l10n.unsentSending : l10n.waitingForInternet),
                    style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.stuck ? entry.problem! : l10n.keptOnPhoneBody,
                    style: context.text.bodyMedium?.copyWith(color: entry.stuck ? problemColor : context.palette.muted),
                  ),
                  if (entry.sendSms && !entry.stuck) ...[
                    const SizedBox(height: Insets.xs),
                    Text(l10n.smsAfterSending, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                  ],
                ]),
              ),
            ]),
          ),
          const SizedBox(height: Insets.md),
          if (entry.isSale) _MemoCard(entry: entry) else _PaymentCard(entry: entry),
          const SizedBox(height: Insets.xl),
          if (entry.isSale) ...[
            GradientButton(onPressed: () => shareOrPrintUnsent(context, ref, entry, print: false), icon: AppIcons.share, label: l10n.shareInvoice),
            const SizedBox(height: Insets.sm),
            OutlinedButton.icon(
              onPressed: () => shareOrPrintUnsent(context, ref, entry, print: true),
              icon: const Icon(AppIcons.print, size: 18),
              label: Text(l10n.print),
            ),
            const SizedBox(height: Insets.sm),
          ],
          if (entry.stuck) ...[
            OutlinedButton.icon(
              onPressed: sending ? null : () => _retry(context, ref, entry),
              icon: const Icon(AppIcons.refresh, size: 18),
              label: Text(l10n.retry),
            ),
            if (entry.isSale && entry.cart != null) ...[
              const SizedBox(height: Insets.sm),
              FilledButton.icon(
                onPressed: () => _makeAgain(context, ref, entry),
                icon: const Icon(AppIcons.edit, size: 18),
                label: Text(l10n.makeAgain),
              ),
              const SizedBox(height: Insets.xs),
              Text(l10n.makeAgainHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted), textAlign: TextAlign.center),
            ],
            const SizedBox(height: Insets.sm),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: problemColor),
              onPressed: () => _remove(context, ref, entry),
              icon: const Icon(AppIcons.delete, size: 18),
              label: Text(l10n.removeFromPhone),
            ),
          ] else
            OutlinedButton.icon(
              onPressed: sending ? null : () => sendUnsentNow(context, ref),
              icon: const Icon(AppIcons.sync, size: 18),
              label: Text(l10n.sendNow),
            ),
        ],
      ),
    );
  }

  Future<void> _retry(BuildContext context, WidgetRef ref, OutboxEntry entry) async {
    await runWithProgress<void>(context, () => ref.read(outboxProvider.notifier).retry(entry.id));
    if (!context.mounted) return;
    final after = ref.read(outboxProvider).byId(entry.id);
    if (after == null) {
      showSuccess(context, context.l10n.sentAll);
    } else if (!after.stuck) {
      showInfo(context, context.l10n.stillNoInternet);
    }
  }

  /// Puts the memo back in the POS cart with its own number, so the cashier
  /// changes what was wrong (another unit, say) and completes it again.
  Future<void> _makeAgain(BuildContext context, WidgetRef ref, OutboxEntry entry) async {
    final prefs = ref.read(preferencesProvider);
    final draftKey = 'draft.pos.${entry.storeId}';
    if (entry.storeId != ref.read(activeStoreIdProvider)) return;
    if (prefs.getString(draftKey) != null) {
      showInfo(context, context.l10n.finishOpenSaleFirst);
      return;
    }
    await prefs.setString(draftKey, jsonEncode(entry.cart));
    if (entry.invoiceNumber.isNotEmpty) ref.read(memoNumbersProvider).giveBack(entry.invoiceNumber);
    await _forget(ref, entry);
    if (!context.mounted) return;
    context.pop();
    unawaited(context.push('/pos'));
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, OutboxEntry entry) async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: entry.isSale ? l10n.removeUnsentTitle(_memoLabel(l10n, entry)) : l10n.removeUnsentTitle(_whoLabel(l10n, entry)),
      message: l10n.removeUnsentBody,
      confirmLabel: l10n.remove,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await _forget(ref, entry);
    if (!context.mounted) return;
    showSuccess(context, l10n.unsentRemoved);
    context.pop();
  }

  /// Off the phone, and the stock it took on this phone's shelf back.
  Future<void> _forget(WidgetRef ref, OutboxEntry entry) async {
    await ref.read(outboxProvider.notifier).remove(entry.id);
    if (entry.isSale) {
      ref.read(catalogProvider.notifier).takeOffline({for (final e in stockTaken(entry.body).entries) e.key: -e.value});
    }
  }
}

class _MemoCard extends StatelessWidget {
  const _MemoCard({required this.entry});
  final OutboxEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lines = entry.body.objList('items');
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(_memoLabel(l10n, entry), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          UnsentChip(entry: entry),
        ]),
        const SizedBox(height: 2),
        Text(l10n.madeAt(formatDateTime(entry.madeAt)), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        const SizedBox(height: Insets.md),
        KeyValueRow(l10n.customer, _whoLabel(l10n, entry)),
        if (entry.customerPhone case final phone?) KeyValueRow(l10n.phone, phone),
        Divider(height: Insets.xl, color: context.palette.hairline),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: Insets.sm),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(line.str('itemName'), style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  Text(
                    [
                      '${formatQuantity(line.qty('quantity'))}${line.strOrNull('unit') == null ? '' : ' ${line.str('unit')}'} × ${formatMoney(line.money('unitPrice'))}',
                      ?line.strOrNull('serialNo'),
                    ].join(' · '),
                    style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                  ),
                ]),
              ),
              MoneyText(roundMoney(line.qty('quantity') * line.money('unitPrice')), style: context.text.bodyMedium),
            ]),
          ),
        Divider(height: Insets.lg, color: context.palette.hairline),
        KeyValueRow(l10n.subtotal, formatMoney(entry.subtotal)),
        if (entry.discount > 0) KeyValueRow(l10n.discount, '− ${formatMoney(entry.discount)}'),
        KeyValueRow(l10n.total, formatMoney(entry.total), emphasize: true),
        KeyValueRow(l10n.received, formatMoney(entry.received)),
        if (entry.due > 0) KeyValueRow(l10n.due, formatMoney(entry.due)),
      ]),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.entry});
  final OutboxEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(_whoLabel(l10n, entry), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          UnsentChip(entry: entry),
        ]),
        const SizedBox(height: 2),
        Text(l10n.madeAt(formatDateTime(entry.madeAt)), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        const SizedBox(height: Insets.md),
        KeyValueRow(l10n.amount, formatMoney(entry.total), emphasize: true),
        KeyValueRow(l10n.method, paymentMethodLabel(entry.body.strOrNull('paymentMethod'))),
        if (entry.body.strOrNull('description') case final note?) KeyValueRow(l10n.note, note),
      ]),
    );
  }
}
