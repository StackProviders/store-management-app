import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../l10n/l10n.dart';
import '../catalog.dart';
import '../models/models.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../providers.dart';
import '../utils/item_names.dart';
import '../utils/json.dart';
import 'feedback.dart';
import 'premium.dart';

/// What to do when the shop already has an item by the name being saved
/// (NEXT_TASKS ৫, owner's answer: offer it, but let a real new item through).
enum SameItemChoice { useIt, createAnyway }

Future<SameItemChoice?> askSameItem(BuildContext context, String existingName) {
  return showAppSheet<SameItemChoice>(
    context,
    title: context.l10n.sameItemTitle,
    builder: (sheetContext) {
      final l10n = sheetContext.l10n;
      return Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: IconTile(AppIcons.items, color: sheetContext.colors.primary),
            title: Text(existingName, style: sheetContext.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            subtitle: Text(l10n.sameItemHelp),
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(onPressed: () => Navigator.pop(sheetContext, SameItemChoice.useIt), child: Text(l10n.useThisItem)),
          const SizedBox(height: Insets.sm),
          TextButton(onPressed: () => Navigator.pop(sheetContext, SameItemChoice.createAnyway), child: Text(l10n.createAnyway)),
        ]),
      );
    },
  );
}

/// The item the shop already has by [name], by the same rule the server
/// keeps (word order, script, ৫/5, "15W"/"15 ওয়াট").
Item? sameNamedItem(CatalogState catalog, String name, {String? exceptId}) =>
    findSameName<Item>(catalog.items, name, (item) => item.name, except: exceptId == null ? null : (item) => item.id == exceptId);

/// Creates the item in [body], asking first when the shop already has one by
/// that name, on this phone's catalog or (if that is behind) on the server's
/// `409 SIMILAR_ITEM`. Returns the id of the item to use: the one created,
/// the one already there, or null when the person backed out or it failed.
Future<String?> createItemAsking(BuildContext context, WidgetRef ref, Json body, IdempotencyKey key) async {
  final name = body['name']?.toString() ?? '';
  if (body['allowDuplicate'] != true) {
    if (sameNamedItem(ref.read(catalogProvider), name) case final same?) {
      final choice = await askSameItem(context, same.name);
      if (choice == null || !context.mounted) return null;
      if (choice == SameItemChoice.useIt) return same.id;
      body['allowDuplicate'] = true;
    }
  }
  final api = ref.read(apiClientProvider);
  final result = await runWithProgress<({String? id, Json? similar})>(context, () async {
    try {
      final created = Json.from(await api.create('/items', body, idempotencyKey: key.forBody(body)) as Map);
      return (id: created['id']?.toString(), similar: null);
    } catch (error) {
      final apiError = ApiException.from(error);
      if (apiError.code != 'SIMILAR_ITEM') rethrow;
      return (id: null, similar: Json.from(apiError.details));
    }
  });
  if (result == null || !context.mounted) return null;
  final similar = result.similar;
  if (similar == null) return result.id;
  final choice = await askSameItem(context, similar['name']?.toString() ?? name);
  if (choice == null || !context.mounted) return null;
  if (choice == SameItemChoice.useIt) return similar['id']?.toString();
  return createItemAsking(context, ref, {...body, 'allowDuplicate': true}, key);
}
