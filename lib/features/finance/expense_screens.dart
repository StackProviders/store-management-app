import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../l10n/l10n.dart';

const expenseCategories = [
  'rent',
  'utilities',
  'salaries',
  'transportation',
  'supplies',
  'marketing',
  'maintenance',
  'insurance',
  'taxes',
  'tea_and_cigarette',
  'installment',
  'other',
];

IconData expenseIcon(String category) => switch (category) {
      'rent' => Icons.home_work_outlined,
      'utilities' => Icons.bolt_outlined,
      'salaries' => Icons.badge_outlined,
      'transportation' => Icons.local_taxi_outlined,
      'supplies' => Icons.inventory_outlined,
      'marketing' => Icons.campaign_outlined,
      'maintenance' => Icons.build_outlined,
      'insurance' => Icons.shield_outlined,
      'taxes' => Icons.account_balance_outlined,
      'tea_and_cigarette' => Icons.local_cafe_outlined,
      'installment' => Icons.event_repeat_outlined,
      _ => Icons.receipt_outlined,
    };

String expenseLabel(String category) {
  final l10n = currentL10n;
  return switch (category) {
    'rent' => l10n.catRent,
    'utilities' => l10n.catUtilities,
    'salaries' => l10n.catSalaries,
    'transportation' => l10n.catTransportation,
    'supplies' => l10n.catSupplies,
    'marketing' => l10n.catMarketing,
    'maintenance' => l10n.catMaintenance,
    'insurance' => l10n.catInsurance,
    'taxes' => l10n.catTaxes,
    'tea_and_cigarette' => l10n.catTeaCigarette,
    'installment' => l10n.catInstallment,
    'other' => l10n.catOther,
    _ => humanize(category),
  };
}

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  DateRangeValue _range = DateRangeValue.thisMonth();
  String? _category;
  int _total = 0;

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final store = ref.watch(storeProvider);
    final reload = Object.hash(_range.key, _category, ref.changes(['expenses', 'loans', 'staff']));
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.expenses),
        actions: [IconButton(tooltip: context.l10n.loans, icon: const Icon(Icons.account_balance_outlined), onPressed: () => context.push('/loans'))],
      ),
      floatingActionButton: (store?.can('expenses', 'create') ?? false)
          ? FloatingActionButton.extended(
              heroTag: 'new-expense',
              onPressed: () => context.push('/expenses/new'),
              icon: const Icon(Icons.add_rounded),
              label: Text(context.l10n.qaAddExpense),
            )
          : null,
      body: Column(
        children: [
          FilterBar(children: [
            DateRangeChip(value: _range, onChanged: (v) => setState(() => _range = v)),
            OptionFilterChip<String>(
              label: context.l10n.category,
              value: _category,
              options: expenseCategories,
              optionLabel: expenseLabel,
              onChanged: (v) => setState(() => _category = v),
            ),
          ]),
          Expanded(
            child: PagedListView<Expense>(
              reloadKey: reload,
              pageSize: 50,
              fetch: (offset, limit) async {
                final page = await api.getPage('/expenses', Expense.fromJson, query: {
                  'category': _category,
                  ..._range.toQuery(),
                  'offset': offset,
                  'limit': limit,
                });
                if (offset == 0 && mounted) {
                  final sum = page.items.fold<int>(0, (s, e) => s + e.amount);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _total = page.hasMore ? -sum : sum);
                  });
                }
                return page;
              },
              empty: EmptyState(icon: Icons.receipt_outlined, title: context.l10n.noExpensesInPeriod),
              itemBuilder: (context, e, _) => ListTile(
                leading: CircleAvatar(
                  backgroundColor: context.status.danger.withValues(alpha: 0.1),
                  child: Icon(expenseIcon(e.category), color: context.status.danger, size: 20),
                ),
                title: Text(e.description ?? expenseLabel(e.category), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${expenseLabel(e.category)} · ${formatDate(e.expenseDate)}${e.vendorName == null ? '' : ' · ${e.vendorName}'}'),
                trailing: MoneyText(e.amount, style: context.text.bodyLarge),
                onTap: () => context.push('/expenses/${e.id}'),
              ),
            ),
          ),
          if (_total != 0)
            Material(
              color: context.colors.surfaceContainerHighest,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.sm),
                  child: Row(children: [
                    Expanded(child: Text(_total < 0 ? context.l10n.firstPageTotal : context.l10n.totalForRange(_range.label))),
                    MoneyText(_total.abs()),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

final _expenseProvider = FutureProvider.autoDispose.family<Expense, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => c['expenses'] ?? 0));
  return Expense.fromJson(await ref.read(apiClientProvider).getJson('/expenses/$id'));
});

class ExpenseDetailScreen extends ConsumerWidget {
  const ExpenseDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expense = ref.watch(_expenseProvider(id));
    final store = ref.watch(storeProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.expense),
        actions: [
          if (expense.hasValue && !expense.value!.linked && (store?.can('expenses', 'update') ?? false))
            IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => context.push('/expenses/$id/edit')),
          if (expense.hasValue && (store?.can('expenses', 'delete') ?? false))
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                final ok = await confirmAction(context, title: context.l10n.deleteExpenseTitle, confirmLabel: context.l10n.delete, destructive: true);
                if (!ok || !context.mounted) return;
                if (await runTask(context, () => ref.read(apiClientProvider).delete('/expenses/$id'), success: context.l10n.expenseDeleted)) {
                  ref.notifyChanged(['expenses', 'loans', 'staff']);
                  if (context.mounted) context.pop();
                }
              },
            ),
        ],
      ),
      body: AsyncValueView<Expense>(
        value: expense,
        onRetry: () => ref.invalidate(_expenseProvider(id)),
        data: (e) => ListView(
          padding: const EdgeInsets.all(Insets.lg),
          children: [
            SectionCard(
              child: Column(children: [
                Icon(expenseIcon(e.category), size: 36, color: context.status.danger),
                const SizedBox(height: Insets.sm),
                MoneyText(e.amount, style: context.text.headlineMedium, weight: FontWeight.w800),
                Text(expenseLabel(e.category)),
              ]),
            ),
            const SizedBox(height: Insets.md),
            SectionCard(
              child: Column(children: [
                KeyValueRow(context.l10n.date, formatDate(e.expenseDate)),
                KeyValueRow(context.l10n.method, paymentMethodLabel(e.paymentMethod)),
                if (e.description != null) KeyValueRow(context.l10n.description, e.description),
                if (e.vendorName != null) KeyValueRow(context.l10n.paidToLabel, e.vendorName),
                if (e.partyName != null) KeyValueRow(context.l10n.party, e.partyName),
                if (e.referenceNumber != null) KeyValueRow(context.l10n.reference, e.referenceNumber),
                if (e.notes != null) KeyValueRow(context.l10n.notes, e.notes),
              ]),
            ),
            for (final url in e.attachments) ...[
              const SizedBox(height: Insets.md),
              ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(url, height: 240, fit: BoxFit.cover)),
            ],
          ],
        ),
      ),
    );
  }
}

class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({super.key, this.editId});
  final String? editId;

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> with UnsavedChangesGuard {
  final _amount = TextEditingController();
  final _description = TextEditingController();
  final _vendor = TextEditingController();
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  String _category = 'other';
  String _method = 'cash';
  DateTime _date = DateTime.now();
  Party? _party;
  List<String> _attachments = [];
  bool _loading = false;
  final _key = IdempotencyKey();

  bool get _isEdit => widget.editId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => rememberPristine());
    }
  }

  @override
  Object? formFingerprint() => _body();

  Map<String, dynamic> _body() {
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    return {
      'category': _category,
      'amount': parseMoney(_amount.text),
      'description': text(_description),
      'expenseDate': _date.toUtc().toIso8601String(),
      'paymentMethod': _method,
      'referenceNumber': text(_reference),
      'vendorName': text(_vendor),
      'partyId': _party?.id,
      'attachments': _attachments,
      'notes': text(_notes),
    };
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final e = Expense.fromJson(await ref.read(apiClientProvider).getJson('/expenses/${widget.editId}'));
      _amount.text = '${e.amount}';
      _description.text = e.description ?? '';
      _vendor.text = e.vendorName ?? '';
      _reference.text = e.referenceNumber ?? '';
      _notes.text = e.notes ?? '';
      _category = e.category;
      _method = e.paymentMethod ?? 'cash';
      _date = e.expenseDate ?? DateTime.now();
      _attachments = [...e.attachments];
      if (e.partyId != null) _party = Party(id: e.partyId!, type: 'supplier', name: e.partyName ?? 'Party');
      rememberPristine();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (parseMoney(_amount.text) <= 0) {
      showInfo(context, context.l10n.enterAmount);
      return;
    }
    final body = _body();
    final api = ref.read(apiClientProvider);
    final ok = await runTask(context, () async {
      if (_isEdit) {
        await api.patch('/expenses/${widget.editId}', body: body);
      } else {
        await api.create('/expenses', body, idempotencyKey: _key.forBody(body));
      }
    }, success: context.l10n.expenseSaved);
    if (!ok || !mounted) return;
    markSaved();
    ref.notifyChanged(['expenses']);
    context.pop();
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? context.l10n.editExpense : context.l10n.qaAddExpense)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          MoneyField(controller: _amount, label: context.l10n.amount, autofocus: !_isEdit),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _description, label: context.l10n.whatWasItFor),
          SectionLabel(context.l10n.category, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
          ChoiceChips<String>(options: expenseCategories, selected: _category, label: expenseLabel, icon: expenseIcon, onSelected: (v) => setState(() => _category = v)),
          SectionLabel(context.l10n.paidWith, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
          ChoiceChips<String>(options: paymentMethods, selected: _method, label: paymentMethodLabel, icon: paymentMethodIcon, onSelected: (v) => setState(() => _method = v)),
          const SizedBox(height: Insets.lg),
          DateField(label: context.l10n.date, value: _date, onChanged: (d) => setState(() => _date = d ?? _date), lastDate: DateTime.now()),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _vendor, label: context.l10n.paidToOptional),
          const SizedBox(height: Insets.md),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline_rounded),
              title: Text(_party?.name ?? context.l10n.linkPartyOptional),
              trailing: _party == null ? const Icon(Icons.chevron_right_rounded) : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _party = null)),
              onTap: () async {
                final party = await pickParty(context);
                if (party != null) setState(() => _party = party);
              },
            ),
          ),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _reference, label: context.l10n.referenceBillOptional),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _notes, label: context.l10n.notes, maxLines: 2),
          const SizedBox(height: Insets.md),
          PhotoPickerField(urls: _attachments, purpose: 'expenses', maxPhotos: 4, label: context.l10n.receipts, onChanged: (v) => setState(() => _attachments = v)),
        ],
      ),
      bottomNavigationBar: BottomActionBar(child: FilledButton(onPressed: _save, child: Text(context.l10n.saveExpense))),
    );
  }
}
