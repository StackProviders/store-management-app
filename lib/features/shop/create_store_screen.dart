import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/shop_types.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/premium.dart';
import '../../core/widgets/readable_width.dart';
import '../../l10n/l10n.dart';
import '../home/getting_started.dart' show simpleModeProvider;
import 'shop_type_widgets.dart';

/// Opening a shop in three steps (plan step 1): its name and phone, what kind
/// of shop it is, then what that switched on. The store is created when the
/// type is picked, so the last step shows what the server actually turned on;
/// picking another type there changes the new store's type.
class CreateStoreScreen extends ConsumerStatefulWidget {
  const CreateStoreScreen({super.key});

  @override
  ConsumerState<CreateStoreScreen> createState() => _CreateStoreScreenState();
}

class _CreateStoreScreenState extends ConsumerState<CreateStoreScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _pages = PageController();
  final _key = IdempotencyKey();
  int _step = 0;
  ShopTypeId? _type;

  /// The store, once created at step 2.
  String? _storeId;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    _pages.animateToPage(step, duration: Motion.base, curve: Motion.easeOut);
  }

  void _back() {
    // Once the store exists its name step is behind it: back from picking
    // another type returns to what is on, and back from there goes in.
    if (_storeId != null) return _step == 1 ? _goTo(2) : context.go('/home');
    if (_step > 0) return _goTo(_step - 1);
    if (context.canPop()) context.pop();
  }

  void _nextFromDetails() {
    if (_form.currentState!.validate()) _goTo(1);
  }

  Future<void> _pickType(ShopTypeId type) async {
    setState(() => _type = type);
    final ok = await runTask(context, () async {
      if (_storeId == null) {
        final phone = normalizeBdMobile(_phone.text);
        final body = {
          'name': _name.text.trim(),
          'shopType': type.name,
          'phone': ?phone,
        };
        final result = await ref.read(apiClientProvider).create('/stores', body, idempotencyKey: _key.forBody(body), noStore: true);
        final created = StoreSummary.fromJson(Json.from(result as Map));
        _storeId = created.id;
        final stores = [...ref.read(sessionProvider).stores, created];
        await ref.read(sessionProvider.notifier).setStores(stores, select: created.id);
        // A shop opened on this phone starts in simple mode (plan step 6, ড৪).
        await ref.read(simpleModeProvider.notifier).set(true);
      } else {
        // Back from the last step with another type: the store is there.
        await saveShopType(ref, type);
      }
    });
    if (!mounted) return;
    if (ok) {
      _goTo(2);
    } else {
      setState(() => _type = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0 && _storeId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: ReadableWidth(
            child: Column(
              children: [
                _StepHeader(step: _step, onBack: _step == 2 ? null : _back),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _DetailsStep(form: _form, name: _name, phone: _phone, onNext: _nextFromDetails),
                      _TypeStep(selected: _type, onPick: _pickType),
                      _ReadyStep(onChangeType: () => _goTo(1), onStart: () => context.go('/home'), onPresets: () => context.go('/items/presets')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.step, required this.onBack});

  final int step;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xs, Insets.sm, Insets.lg, Insets.sm),
      child: Row(
        children: [
          if (onBack != null)
            IconButton(onPressed: onBack, tooltip: MaterialLocalizations.of(context).backButtonTooltip, icon: const Icon(AppIcons.arrowBack))
          else
            const SizedBox(width: 48),
          Expanded(
            child: Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: Insets.xs),
                  Expanded(
                    child: AnimatedContainer(
                      duration: Motion.base,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= step ? context.colors.primary : context.colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: Insets.md),
          Text(context.l10n.setupStepOf(step + 1, 3), style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _DetailsStep extends StatelessWidget {
  const _DetailsStep({required this.form, required this.name, required this.phone, required this.onNext});

  final GlobalKey<FormState> form;
  final TextEditingController name;
  final TextEditingController phone;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.lg, Insets.xl, Insets.xl),
        children: [
          Text(l10n.setupNameTitle, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: Insets.xs),
          Text(l10n.setupNameHelp, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
          const SizedBox(height: Insets.xl),
          AppTextField(
            controller: name,
            label: l10n.shopName,
            autofocus: true,
            isRequired: true,
            prefixIcon: AppIcons.store,
            validator: (v) => (v == null || v.trim().length < 2) ? l10n.atLeastTwoChars : null,
          ),
          const SizedBox(height: Insets.lg),
          AppTextField(
            controller: phone,
            label: l10n.shopPhone,
            helperText: l10n.shopPhoneHelp,
            prefixIcon: AppIcons.phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9০-৯+\- ]'))],
            validator: (v) => (v == null || v.trim().isEmpty || normalizeBdMobile(v) != null) ? null : l10n.invalidBdMobile,
          ),
          const SizedBox(height: Insets.xxl),
          FilledButton(
            onPressed: onNext,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            child: Text(l10n.nextStep),
          ),
        ],
      ),
    );
  }
}

class _TypeStep extends StatelessWidget {
  const _TypeStep({required this.selected, required this.onPick});

  final ShopTypeId? selected;
  final ValueChanged<ShopTypeId> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.lg, Insets.xl, Insets.xl),
      children: [
        Text(l10n.setupTypeTitle, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: Insets.xs),
        Text(l10n.setupTypeHelp, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: Insets.xl),
        ShopTypeGrid(selected: selected, onPick: onPick),
      ],
    );
  }
}

/// What the new shop has on, as the server set it up.
class _ReadyStep extends ConsumerWidget {
  const _ReadyStep({required this.onChangeType, required this.onStart, required this.onPresets});

  final VoidCallback onChangeType;
  final VoidCallback onStart;
  final VoidCallback onPresets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final profile = store?.shopProfile;
    if (store == null || profile == null) return const Center(child: CircularProgressIndicator());
    final type = profile.def;
    final on = [
      for (final m in ShopCatalog.modulesFor(profile.type))
        if (store.isOn(m.id)) m,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.lg, Insets.xl, Insets.xl),
      children: [
        Center(child: IconTile(type.icon, color: type.tint, size: 72, iconSize: 38)),
        const SizedBox(height: Insets.lg),
        Text(store.name, textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        Text(type.name(l10n), textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: type.tint)),
        const SizedBox(height: Insets.xl),
        Text(l10n.setupReadyModules, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: Insets.sm),
        if (on.isEmpty)
          Text(l10n.setupReadyNone, style: context.text.bodyMedium)
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.xs),
            child: Column(children: [
              for (final m in on)
                ListTile(
                  leading: Icon(m.icon, color: type.tint),
                  title: Text(m.name(l10n), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(m.description(l10n)),
                ),
            ]),
          ),
        const SizedBox(height: Insets.md),
        Text(l10n.setupLaterHint, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: Insets.xxl),
        // The type's ready-made product list (plan step 6, ড১).
        FilledButton.icon(
          onPressed: onPresets,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          icon: const Icon(AppIcons.addItem),
          label: Text(l10n.presetFromList),
        ),
        const SizedBox(height: Insets.sm),
        OutlinedButton.icon(
          onPressed: onStart,
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(AppIcons.check),
          label: Text(l10n.openShop),
        ),
        const SizedBox(height: Insets.sm),
        TextButton(onPressed: onChangeType, child: Text(l10n.changeShopTypeLink)),
      ],
    );
  }
}
