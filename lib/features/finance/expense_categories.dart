import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/tile_grid.dart';
import '../../l10n/l10n.dart';

/// The shop's ready-made kinds of expense, the everyday ones first (server
/// `lib/expenses.ts`). A shop writes its own beside them: a kind of its own
/// lives on the expenses that use it, so there is no list to keep.
const expenseCategories = [
  'tea_and_cigarette',
  'transportation',
  'utilities',
  'rent',
  'salaries',
  'supplies',
  'maintenance',
  'marketing',
  'taxes',
  'insurance',
  loanExpenseCategory,
  'other',
];

/// Ready-made kinds for what the owner spends on themselves.
const personalExpenseCategories = [
  'household',
  'home_bills',
  'education',
  'medical',
  'transportation',
  'owner_cash',
  'other',
];

/// What a loan paid back is written under; it does not lower the profit.
const loanExpenseCategory = 'installment';

IconData expenseIcon(String category) => switch (category) {
      'rent' => AppIcons.store,
      'utilities' => AppIcons.bolt,
      'salaries' => AppIcons.badge,
      'transportation' => AppIcons.transport,
      'supplies' => AppIcons.basket,
      'marketing' => AppIcons.campaign,
      'maintenance' => AppIcons.build,
      'insurance' => AppIcons.shield,
      'taxes' => AppIcons.document,
      'tea_and_cigarette' => AppIcons.food,
      loanExpenseCategory => AppIcons.bank,
      'household' => AppIcons.cart,
      'home_bills' => AppIcons.home,
      'education' => AppIcons.education,
      'medical' => AppIcons.pill,
      'owner_cash' => AppIcons.wallet,
      'other' => AppIcons.moreHoriz,
      // The shop's own.
      _ => AppIcons.expense,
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
    loanExpenseCategory => l10n.catInstallment,
    'household' => l10n.catHousehold,
    'home_bills' => l10n.catHomeBills,
    'education' => l10n.catEducation,
    'medical' => l10n.catMedical,
    'owner_cash' => l10n.catOwnerCash,
    'other' => l10n.catOther,
    _ => humanize(category),
  };
}

/// A kind typed by hand, as it is stored: the ready-made one of that name if
/// there is one, else the words as the website writes them ("Generator oil" →
/// `generator_oil`). Null for nothing typed.
String? expenseCategoryFor(String typed, {required bool personal}) {
  final words = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (words.isEmpty) return null;
  final name = words.toLowerCase();
  for (final key in personal ? personalExpenseCategories : expenseCategories) {
    if (expenseLabel(key).toLowerCase() == name) return key;
  }
  return name.replaceAll(' ', '_');
}

/// The kinds this shop has written, most used first.
final expenseCategoriesProvider = FutureProvider.autoDispose<List<({String category, bool personal})>>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['expenses'] ?? 0));
  final rows = await ref.read(apiClientProvider).getList('/expenses/categories');
  return [for (final row in rows) (category: row.str('category', 'other'), personal: row.boolean('personal'))];
});

/// Every kind to offer, the ones this shop writes most first, then the
/// ready-made ones it has not used yet.
List<String> expenseChoices(List<({String category, bool personal})> used, {required bool personal}) => {
      for (final row in used)
        // Loans write their own installments, so being used often says nothing.
        if (row.personal == personal && row.category != 'other' && (personal || row.category != loanExpenseCategory)) row.category,
      ...personal ? personalExpenseCategories : expenseCategories,
    }.toList();

/// One tap per kind: the first eight, then "More" with all of them and a box
/// to write a new one.
class ExpenseCategoryGrid extends ConsumerWidget {
  const ExpenseCategoryGrid({super.key, required this.personal, required this.selected, required this.onSelected});

  final bool personal;
  final String? selected;
  final ValueChanged<String> onSelected;

  static const _shown = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choices = expenseChoices(ref.watch(expenseCategoriesProvider).value ?? const [], personal: personal);
    var shown = choices.take(_shown).toList();
    // One picked from "More", or just written, takes the last place.
    if (selected != null && !shown.contains(selected)) shown = [...shown.take(_shown - 1), selected!];
    final labels = [for (final key in shown) expenseLabel(key), context.l10n.moreCategories];
    return TileGrid(
      phoneColumns: 3,
      animate: false,
      labels: labels,
      tiles: [
        for (final key in shown)
          _CategoryTile(icon: expenseIcon(key), label: expenseLabel(key), selected: key == selected, onTap: () => onSelected(key)),
        _CategoryTile(
          icon: AppIcons.moreGrid,
          label: context.l10n.moreCategories,
          selected: false,
          onTap: () async {
            final picked = await showAppSheet<String>(
              context,
              title: context.l10n.whatKindOfExpense,
              builder: (_) => _AllCategories(choices: choices, personal: personal, selected: selected),
            );
            if (picked != null) onSelected(picked);
          },
        ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.colors.primary : context.palette.muted;
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        onTap: onTap,
        haptic: true,
        scale: 0.96,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: MenuTile.sidePadding, vertical: Insets.md),
          decoration: BoxDecoration(
            color: selected ? context.colors.primaryContainer : context.palette.card,
            borderRadius: BorderRadius.circular(Radii.lg),
            border: Border.all(color: selected ? context.colors.primary : context.palette.hairline, width: selected ? 1.6 : 1),
          ),
          child: Column(
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: Insets.sm),
              TileCell.of(context)?.label.text(label) ?? WordFitText(label, style: MenuTile.labelStyle(context)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllCategories extends StatefulWidget {
  const _AllCategories({required this.choices, required this.personal, required this.selected});
  final List<String> choices;
  final bool personal;
  final String? selected;

  @override
  State<_AllCategories> createState() => _AllCategoriesState();
}

class _AllCategoriesState extends State<_AllCategories> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _add() {
    final key = expenseCategoryFor(_name.text, personal: widget.personal);
    if (key != null) Navigator.pop(context, key);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ChoiceChips<String>(
            options: widget.choices,
            selected: widget.selected,
            label: expenseLabel,
            icon: expenseIcon,
            onSelected: (key) => Navigator.pop(context, key),
          ),
          const SizedBox(height: Insets.xl),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: AppTextField(
                  controller: _name,
                  label: l10n.writeNewCategory,
                  hint: widget.personal ? l10n.newPersonalCategoryHint : l10n.newCategoryHint,
                  inputFormatters: [LengthLimitingTextInputFormatter(40)],
                  textInputAction: TextInputAction.done,
                ),
              ),
              const SizedBox(width: Insets.sm),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: FilledButton.tonal(onPressed: _add, child: Text(l10n.add)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
