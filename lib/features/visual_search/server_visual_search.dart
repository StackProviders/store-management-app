import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/device_caps.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';

/// Photo search the way it has always worked: the photo goes to
/// `POST /items/visual-search`, the server embeds it and ranks the catalog
/// (FEATURES.md §4, API_CONTRACT `/items/visual-search`).
///
/// Unchanged behaviour, moved here from `core/widgets/pickers.dart` so both
/// halves of the feature live together. It stays reachable whatever happens to
/// the on-device model: when no model is configured it *is* photo search, and
/// when one is installed it is the fallback offered beside "no match" and every
/// on-device failure. Needs a connection; the on-device path does not.
Future<Item?> findItemByPhotoOnServer(BuildContext context, WidgetRef ref) async {
  final sources = DeviceCaps.photoSources;
  final source = sources.length == 1
      ? sources.single
      : await pickOption<ImageSource>(
          context,
          title: context.l10n.findByPhoto,
          options: sources,
          label: (s) => s == ImageSource.camera ? context.l10n.takePhoto : context.l10n.chooseFromGallery,
          icon: (s) => s == ImageSource.camera ? AppIcons.camera : AppIcons.gallery,
        );
  if (source == null || !context.mounted) return null;
  final photo = await ImagePicker().pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 80);
  if (photo == null || !context.mounted) return null;
  final matches = await runWithProgress(context, () => ref.read(apiClientProvider).visualSearch(photo));
  if (matches == null || !context.mounted) return null;
  final catalog = ref.read(catalogProvider);
  final results = [
    for (final match in matches)
      if (match.objOrNull('item') case final Json itemJson)
        (item: catalog.byId(itemJson.str('id')) ?? Item.fromJson(itemJson), score: match.dbl('score')),
  ];
  if (results.isEmpty) {
    showInfo(context, context.l10n.noSimilarItems);
    return null;
  }
  final showCost = ref.read(showCostProvider);
  return showAppModal<Item>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
            child: Text(sheetContext.l10n.similarItems, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final result in results)
                  ListTile(
                    leading: AppAvatar(imageUrl: result.item.image, label: result.item.name, square: true, size: 48),
                    title: Text(result.item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text([
                      sheetContext.l10n.percentMatch((result.score.clamp(0, 1) * 100).round()),
                      if (result.item.itemCode != null) result.item.itemCode!,
                      if (result.item.tracksStock) sheetContext.l10n.stockQuantity(stockAmount(result.item, result.item.currentStock)),
                      if (showCost && result.item.purchasePrice != null) sheetContext.l10n.costAmount(formatItemPrice(result.item, result.item.purchasePrice!)),
                    ].join(' · ')),
                    trailing: ItemPrice(result.item, style: sheetContext.text.bodyLarge),
                    onTap: () => Navigator.pop(sheetContext, result.item),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Insets.md),
        ],
      ),
    ),
  );
}
