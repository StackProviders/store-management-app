import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/digit_input.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../core/widgets/pickers.dart';
import '../../l10n/l10n.dart';
import 'expense_categories.dart';

/// Writing an expense (NEXT_TASKS ৪৯): how much, and one tap for what. It is
/// today's and paid in cash unless said otherwise, and everything else is
/// folded away under "More details".
class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({super.key, this.editId, this.personal = false});
  final String? editId;

  /// Opens on the owner's own spending (from that part of the month's page).
  final bool personal;

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> with UnsavedChangesGuard {
  final _amount = TextEditingController();
  final _amountFocus = FocusNode();
  final _description = TextEditingController();
  final _vendor = TextEditingController();
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  late bool _personal = widget.personal;
  String? _category;
  String _method = 'cash';

  /// Null is now: the moment of saving, not of opening the page.
  DateTime? _date;
  Party? _party;
  List<String> _attachments = [];
  bool _more = false;
  bool _loading = false;
  final _key = IdempotencyKey();

  /// What the last press sent and when, so pressing again after a lost answer
  /// repeats that very expense rather than making a second one.
  (String, DateTime)? _attempt;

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
  void dispose() {
    for (final c in [_amount, _description, _vendor, _reference, _notes]) {
      c.dispose();
    }
    _amountFocus.dispose();
    super.dispose();
  }

  // The kind alone is no work lost, so switching it does not ask on leaving.
  @override
  Object? formFingerprint() => {..._fields(), 'expenseDate': _date?.toIso8601String()}..remove('personal');

  Map<String, dynamic> _fields() {
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    return {
      'category': _category,
      'amount': jsonNumber(parseMoney(_amount.text)),
      'description': text(_description),
      'paymentMethod': _method,
      'referenceNumber': text(_reference),
      'vendorName': text(_vendor),
      'partyId': _party?.id,
      'attachments': _attachments,
      'notes': text(_notes),
      // Said only by whoever may say it: the server refuses it from the rest.
      if (_mayBePersonal) 'personal': _personal,
    };
  }

  /// The owner's own spending is for whoever keeps the shop's money, like loans.
  bool get _mayBePersonal => ref.read(storeProvider)?.can('expenses', 'update') ?? false;

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final e = Expense.fromJson(await ref.read(apiClientProvider).getJson('/expenses/${widget.editId}'));
      _amount.text = moneyInputText(e.amount);
      _description.text = e.description ?? '';
      _vendor.text = e.vendorName ?? '';
      _reference.text = e.referenceNumber ?? '';
      _notes.text = e.notes ?? '';
      _category = e.category;
      _personal = e.personal;
      _method = normalizePaymentMethod(e.paymentMethod ?? 'cash');
      _date = e.expenseDate ?? DateTime.now();
      _attachments = [...e.attachments];
      if (e.partyId != null) _party = Party(id: e.partyId!, type: 'supplier', name: e.partyName ?? 'Party');
      // What was written there is never hidden.
      _more = [e.vendorName, e.referenceNumber, e.notes, e.partyId].any((v) => v != null) || _attachments.isNotEmpty;
      rememberPristine();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save({bool another = false}) async {
    if (parseMoney(_amount.text) <= 0) {
      showInfo(context, context.l10n.enterAmount);
      _amountFocus.requestFocus();
      return;
    }
    if (_category == null) {
      FocusScope.of(context).unfocus();
      showInfo(context, context.l10n.pickExpenseKind);
      return;
    }
    final fields = _fields();
    final fingerprint = jsonEncode(fields);
    if (_attempt?.$1 != fingerprint) _attempt = (fingerprint, DateTime.now());
    final body = {...fields, 'expenseDate': (_date ?? _attempt!.$2).toUtc().toIso8601String()};
    final api = ref.read(apiClientProvider);
    final saved = '${context.l10n.expenseSaved} · ${formatMoney(parseMoney(_amount.text))}';
    final ok = await runTask(context, () async {
      if (_isEdit) {
        await api.patch('/expenses/${widget.editId}', body: body);
      } else {
        await api.create('/expenses', body, idempotencyKey: _key.forBody(body));
      }
    }, success: saved);
    if (!ok || !mounted) return;
    ref.notifyChanged(['expenses']);
    if (!another) {
      markSaved();
      context.pop();
      return;
    }
    // The next one is a new expense even if it looks the same: two teas.
    _key.reset();
    _attempt = null;
    setState(() {
      for (final c in [_amount, _description, _vendor, _reference, _notes]) {
        c.clear();
      }
      _category = null;
      _party = null;
      _attachments = [];
      _more = false;
    });
    rememberPristine();
    _amountFocus.requestFocus();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    final now = DateTime.now();
    setState(() => _date = DateUtils.isSameDay(picked, now) ? null : picked);
  }

  Future<void> _pickMethod() async {
    final picked = await pickOption<String>(
      context,
      title: context.l10n.paidWith,
      options: paymentMethods,
      label: paymentMethodLabel,
      icon: paymentMethodIcon,
      selected: _method,
    );
    if (picked != null) setState(() => _method = picked);
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    final l10n = context.l10n;
    final mayBePersonal = ref.watch(storeProvider)?.can('expenses', 'update') ?? false;
    final hint = _personal
        ? l10n.personalExpenseHint
        : _category == loanExpenseCategory
            ? l10n.loanExpenseHint
            : null;
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? l10n.editExpense : l10n.qaAddExpense)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
        children: [
          if (mayBePersonal) ...[
            PillSegments<bool>(
              expand: true,
              segments: [(false, l10n.shopExpense), (true, l10n.personalExpense)],
              selected: _personal,
              onChanged: (v) => setState(() {
                _personal = v;
                // The two have kinds of their own.
                final kinds = v ? personalExpenseCategories : expenseCategories;
                if (!kinds.contains(_category)) _category = null;
              }),
            ),
            const SizedBox(height: Insets.md),
          ],
          _AmountInput(controller: _amount, focusNode: _amountFocus, autofocus: !_isEdit),
          const SizedBox(height: Insets.lg),
          ExpenseCategoryGrid(
            personal: _personal,
            selected: _category,
            onSelected: (key) {
              FocusScope.of(context).unfocus();
              setState(() => _category = key);
            },
          ),
          if (hint != null) ...[
            const SizedBox(height: Insets.sm),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(AppIcons.info, size: 16, color: context.palette.muted),
              const SizedBox(width: Insets.xs),
              Expanded(child: Text(hint, style: context.text.bodySmall?.copyWith(color: context.palette.muted))),
            ]),
          ],
          const SizedBox(height: Insets.lg),
          AppTextField(controller: _description, label: l10n.expenseNoteOptional, hint: _personal ? l10n.personalNoteHint : l10n.expenseNoteHint, textInputAction: TextInputAction.done),
          const SizedBox(height: Insets.md),
          Wrap(spacing: Insets.sm, runSpacing: Insets.sm, children: [
            FilterPill(icon: AppIcons.calendar, label: relativeDay(_date ?? DateTime.now()), active: _date != null, onTap: _pickDate),
            FilterPill(icon: paymentMethodIcon(_method), label: paymentMethodLabel(_method), active: _method != 'cash', onTap: _pickMethod),
          ]),
          const SizedBox(height: Insets.md),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.xs),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.moreDetails, style: context.text.titleSmall),
                subtitle: _more ? null : Text(l10n.moreExpenseDetailsHint),
                trailing: Icon(_more ? AppIcons.expandLess : AppIcons.expandMore),
                onTap: () => setState(() => _more = !_more),
              ),
              if (_more) ...[
                PhotoPickerField(urls: _attachments, purpose: 'expenses', maxPhotos: 4, label: l10n.receipts, onChanged: (v) => setState(() => _attachments = v)),
                const SizedBox(height: Insets.md),
                AppTextField(controller: _vendor, label: l10n.paidToOptional),
                const SizedBox(height: Insets.sm),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(AppIcons.person),
                  title: Text(_party?.name ?? l10n.linkPartyOptional),
                  trailing: _party == null ? const Icon(AppIcons.chevronRight) : IconButton(icon: const Icon(AppIcons.close), onPressed: () => setState(() => _party = null)),
                  onTap: () async {
                    final party = await pickParty(context);
                    if (party != null) setState(() => _party = party);
                  },
                ),
                const SizedBox(height: Insets.sm),
                AppTextField(controller: _reference, label: l10n.referenceBillOptional),
                const SizedBox(height: Insets.md),
                AppTextField(controller: _notes, label: l10n.notes, maxLines: 2),
                const SizedBox(height: Insets.md),
              ],
            ]),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(onPressed: _save, child: Text(l10n.saveExpense)),
            if (!_isEdit) TextButton(onPressed: () => _save(another: true), child: Text(l10n.saveAndAddAnother)),
          ],
        ),
      ),
    );
  }
}

/// The one thing that has to be typed, so it is the biggest on the page.
class _AmountInput extends StatelessWidget {
  const _AmountInput({required this.controller, required this.focusNode, required this.autofocus});
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final style = moneyStyle(context.text.displaySmall, weight: FontWeight.w800);
    return Semantics(
      label: context.l10n.howMuchSpent,
      textField: true,
      // Not the card's own onTap: it would light up whole while being typed in.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: focusNode.requestFocus,
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.sm),
          child: Column(children: [
            Text(context.l10n.howMuchSpent, style: context.text.labelLarge?.copyWith(color: context.palette.muted)),
            // As wide as what is typed, so the taka sign keeps beside it.
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('৳', style: style.copyWith(color: context.palette.subtle)),
              const SizedBox(width: Insets.xs),
              Flexible(
                child: IntrinsicWidth(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    autofocus: autofocus,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    inputFormatters: [DigitsInputFormatter.money, LengthLimitingTextInputFormatter(14)],
                    style: style,
                    decoration: InputDecoration(
                      filled: false,
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: Insets.xs),
                      hintText: formatNumber(0),
                      hintStyle: style.copyWith(color: context.palette.subtle),
                    ),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
