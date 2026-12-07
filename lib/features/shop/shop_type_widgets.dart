import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/shop_types.dart';
import '../../core/widgets/premium.dart';
import '../../l10n/l10n.dart';

/// Picks or changes the store's type, or switches one module
/// (`PUT /stores/current/shop-profile`, API_CONTRACT 3.3), then reloads the
/// store so every screen shows what is on now.
Future<void> saveShopType(WidgetRef ref, ShopTypeId type) async {
  await ref.read(apiClientProvider).put('/stores/current/shop-profile', body: {'type': type.name});
  await ref.read(storeContextProvider.notifier).reload();
}

Future<void> saveModule(WidgetRef ref, String module, bool on) async {
  await ref.read(apiClientProvider).put('/stores/current/shop-profile', body: {
    'module': {'id': module, 'on': on},
  });
  await ref.read(storeContextProvider.notifier).reload();
}

/// The six kinds of shop as big cards, two to a row: what a shopkeeper
/// recognises at a glance (icon, name, what it sells).
class ShopTypeGrid extends StatelessWidget {
  const ShopTypeGrid({super.key, required this.onPick, this.selected});

  final ValueChanged<ShopTypeId> onPick;
  final ShopTypeId? selected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      // Two columns on a phone, three when there is room; never so narrow
      // that "ইলেকট্রনিক্স ও মোবাইল" breaks into three lines.
      final columns = constraints.maxWidth >= 600 ? 3 : 2;
      final width = (constraints.maxWidth - Insets.md * (columns - 1)) / columns;
      return Wrap(
        spacing: Insets.md,
        runSpacing: Insets.md,
        children: [
          for (final (i, type) in ShopCatalog.types.indexed)
            SizedBox(
              width: width,
              child: FadeSlideIn(
                index: i,
                child: ShopTypeCard(type: type, selected: type.id == selected, onTap: () => onPick(type.id)),
              ),
            ),
        ],
      );
    });
  }
}

class ShopTypeCard extends StatelessWidget {
  const ShopTypeCard({super.key, required this.type, required this.onTap, this.selected = false});

  final ShopTypeDef type;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = type.name(l10n);
    return Semantics(
      button: true,
      selected: selected,
      label: '$name. ${type.examples(l10n)}',
      child: ExcludeSemantics(
        child: Pressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: Motion.fast,
            constraints: BoxConstraints(minHeight: context.scaled(132)),
            padding: const EdgeInsets.all(Insets.md),
            decoration: BoxDecoration(
              color: selected ? type.tint.withValues(alpha: 0.10) : context.colors.surfaceContainerLowest,
              borderRadius: Radii.card,
              border: Border.all(
                color: selected ? type.tint : context.colors.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconTile(type.icon, color: type.tint, size: 48, iconSize: 26),
                const SizedBox(height: Insets.md),
                Text(name, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.2)),
                const SizedBox(height: Insets.xs),
                Text(type.examples(l10n), style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
