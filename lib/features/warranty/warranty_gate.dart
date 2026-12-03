import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/icons.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../l10n/l10n.dart';

/// Stands in front of every warranty page (checker, claims, warranty stock).
/// While the store has warranty turned off (Item settings → Enable warranty)
/// the page is not shown, however it was reached: a saved link, a
/// notification, the back stack. It says warranty is off instead, with the way
/// to turn it on for someone who may. The claims and units stay on the server
/// and the page comes back as soon as warranty is turned on again.
///
/// Not a router redirect: a link opened cold arrives before the store has
/// loaded, and must not be thrown away for a store that does give warranties.
class WarrantyGate extends ConsumerWidget {
  const WarrantyGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeContext = ref.watch(storeContextProvider);
    final store = storeContext.value;
    if (store == null) {
      // Still loading: wait. Failed: let the page show its own error.
      return storeContext.hasError ? child : Scaffold(appBar: AppBar(), body: const SkeletonList());
    }
    if (store.itemSettings.warrantyEnabled) return child;

    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        // A link opened cold (a web address) has nothing to go back to.
        leading: context.canPop()
            ? null
            : IconButton(tooltip: l10n.navHome, icon: const Icon(AppIcons.homeTab), onPressed: () => context.go('/home')),
      ),
      body: EmptyState(
        icon: AppIcons.warranty,
        title: l10n.warrantyOff,
        message: l10n.warrantyOffHelp,
        action: store.can('items', 'update')
            ? FilledButton.tonal(onPressed: () => context.push('/item-settings'), child: Text(l10n.itemSettings))
            : null,
      ),
    );
  }
}
