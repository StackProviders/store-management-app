import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';

/// "এক মণ = ৪০ কেজি": a paddy shop's own maund (API_CONTRACT 3.7), under its
/// type in More features. Only the owner changes it.
class PaddyMaundRow extends ConsumerWidget {
  const PaddyMaundRow({super.key, required this.store, required this.canChange});

  final StoreContext store;
  final bool canChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs),
      child: SettingsRow(
        icon: AppIcons.scales,
        title: '${l10n.paddyMaundSetting} = ${l10n.paddyKgOnly(formatQuantity(store.maundKg))}',
        subtitle: l10n.paddyMaundSettingHelp,
        onTap: canChange ? () => _change(context, ref) : null,
      ),
    );
  }

  Future<void> _change(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final controller = TextEditingController(text: quantityInputText(store.maundKg));
    final picked = await showAppSheet<double>(
      context,
      title: l10n.paddyMaundSetting,
      subtitle: l10n.paddyMaundSettingHelp,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            QtyField(key: const Key('paddy-maund-kg'), controller: controller, label: l10n.paddyMaundSetting, suffixText: l10n.paddyKg),
            const SizedBox(height: Insets.lg),
            FilledButton(
              onPressed: () {
                final value = parseQuantity(controller.text) ?? 0;
                if (value < 1 || value > 100) return showInfo(sheetContext, l10n.paddyMaundInvalid);
                Navigator.of(sheetContext).pop(value);
              },
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
    if (picked == null || picked == store.maundKg || !context.mounted) return;
    await runTask(context, () async {
      await ref.read(apiClientProvider).put('/paddy/settings', body: {'maundKg': jsonQty(picked)});
      await ref.read(storeContextProvider.notifier).reload();
      // The varieties' maund moved with it.
      await ref.read(catalogProvider.notifier).sync();
    }, success: l10n.paddyMaundSaved);
  }
}
