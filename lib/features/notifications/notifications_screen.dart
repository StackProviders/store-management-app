import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';

/// Unread badge count; refreshed every 60s while a store is active.
final unreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final storeId = ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['notifications'] ?? 0));
  if (storeId == null) return 0;
  final timer = Timer(const Duration(seconds: 60), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  final json = await ref.read(apiClientProvider).getJson('/notifications/unread-count');
  return json.integer('count');
});

/// The list, shared with the details page so opening one costs no request.
final notificationsProvider = FutureProvider.autoDispose<List<AppNotification>>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['notifications'] ?? 0));
  final json = await ref.read(apiClientProvider).getJson('/notifications', query: {'limit': 50});
  return json.objList('data').map(AppNotification.fromJson).toList();
});

/// One notification by id, for the details page opened cold (a deep link).
/// Null once it has been read and removed, or if it belongs elsewhere.
final notificationProvider = FutureProvider.autoDispose.family<AppNotification?, String>((ref, id) async {
  final list = await ref.watch(notificationsProvider.future);
  for (final notification in list) {
    if (notification.id == id) return notification;
  }
  return null;
});

/// Maps a web path from a notification to the app route (ARCHITECTURE.md §10).
String? appRouteForWebLink(String? link) {
  if (link == null || link.isEmpty) return null;
  final path = Uri.tryParse(link)?.path ?? link;
  final patterns = <RegExp, String Function(Match)>{
    RegExp(r'^/sales/([a-f\d]{24})'): (m) => '/sales/${m[1]}',
    RegExp(r'^/purchase/([a-f\d]{24})'): (m) => '/purchases/${m[1]}',
    RegExp(r'^/parties/([a-f\d]{24})'): (m) => '/parties/${m[1]}',
    RegExp(r'^/items/products/(?:edit/)?([a-f\d]{24})'): (m) => '/items/${m[1]}',
    RegExp(r'^/expenses/loans/([a-f\d]{24})'): (m) => '/loans/${m[1]}',
    RegExp(r'^/online-orders/([a-f\d]{24})'): (m) => '/online-orders/${m[1]}',
    RegExp(r'^/staff/([a-f\d]{24})'): (m) => '/staff/${m[1]}',
    RegExp(r'^/accept-invitation/([A-Za-z0-9_-]+)'): (m) => '/invitations/${m[1]}',
    RegExp(r'^/payment/(?:in|out)/([a-f\d]{24})'): (m) => '/payments/${m[1]}',
    RegExp(r'^/expenses/([a-f\d]{24})'): (m) => '/expenses/${m[1]}',
    RegExp(r'^/warranty/claims/([a-f\d]{24})'): (m) => '/warranty/claims/${m[1]}',
  };
  for (final entry in patterns.entries) {
    final match = entry.key.firstMatch(path);
    if (match != null) return entry.value(match);
  }
  if (path.startsWith('/items')) return '/items';
  if (path.startsWith('/online-orders')) return '/online-orders';
  if (path.startsWith('/expenses/loans')) return '/loans';
  if (path.startsWith('/warranty/claims')) return '/warranty/claims';
  return null;
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _icon(String type) {
    switch (type) {
      case 'success':
        return AppIcons.checkCircle;
      case 'warning':
        return AppIcons.warning;
      case 'error':
        return AppIcons.error;
      default:
        return AppIcons.bell;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.notifications),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await ref.read(apiClientProvider).post('/notifications/read-all');
                ref.invalidate(notificationsProvider);
                ref.notifyChanged(['notifications']);
              } catch (error) {
                if (context.mounted) showError(context, error);
              }
            },
            child: Text(context.l10n.markAllRead),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(notificationsProvider.future),
        child: AsyncValueView(
          value: notifications,
          onRetry: () => ref.invalidate(notificationsProvider),
          data: (list) => list.isEmpty
              ? ListView(children: [
                  const SizedBox(height: 120),
                  EmptyState(icon: AppIcons.bellOff, title: context.l10n.allCaughtUp, message: context.l10n.notificationsEmptyHelp),
                ])
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                  itemBuilder: (context, index) {
                    final n = list[index];
                    final tone = n.type == 'success'
                        ? Tone.success
                        : n.type == 'warning'
                            ? Tone.warning
                            : n.type == 'error'
                                ? Tone.danger
                                : Tone.info;
                    return ListTile(
                      tileColor: n.isRead ? null : context.colors.primary.withValues(alpha: 0.05),
                      leading: CircleAvatar(
                        backgroundColor: toneColor(context, tone).withValues(alpha: 0.12),
                        child: Icon(_icon(n.type), color: toneColor(context, tone)),
                      ),
                      title: Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.message, maxLines: 3, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          Text(timeAgo(n.createdAt), style: context.text.labelSmall),
                        ],
                      ),
                      isThreeLine: true,
                      onTap: () async {
                        if (!n.isRead) {
                          unawaited(ref.read(apiClientProvider).post('/notifications/${n.id}/read').then((_) {
                            ref.notifyChanged(['notifications']);
                          }).catchError((_) {}));
                        }
                        if (context.mounted) await context.push('/notifications/${n.id}', extra: n);
                        ref.invalidate(notificationsProvider);
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }
}
