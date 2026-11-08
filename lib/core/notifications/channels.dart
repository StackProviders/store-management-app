import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Android notification channels.
///
/// A channel is the unit Android gives the *user* control over: once created,
/// its importance, sound and vibration are theirs to change in system
/// settings, and the app cannot take that back. So the split matters — one
/// channel for everything would mean silencing a sales report also silences
/// "a customer owes you money today".
///
/// The ids match the server's `kindProfile().channelId`
/// (`../store-management/lib/notifications/kinds.ts`), which is what it puts
/// in `android.notification.channelId`. A kind this build has not been taught
/// falls back to [fallbackChannel], so a server deploy that adds a kind never
/// needs a matching app release.
class AppNotificationChannel {
  const AppNotificationChannel({
    required this.id,
    required this.name,
    required this.description,
    required this.importance,
  });

  final String id;
  final String name;
  final String description;
  final Importance importance;

  AndroidNotificationChannel toAndroid() => AndroidNotificationChannel(
        id,
        name,
        description: description,
        importance: importance,
      );
}

/// Shown when the server names a channel this build does not know.
const fallbackChannel = AppNotificationChannel(
  id: 'general',
  name: 'General',
  description: 'Notices from your store.',
  importance: Importance.defaultImportance,
);

/// Every channel the app creates on first launch.
///
/// The wording is what the user reads in Android's own settings screen, so it
/// says what the channel is for rather than naming our internals.
const appNotificationChannels = <AppNotificationChannel>[
  AppNotificationChannel(
    id: 'payments',
    name: 'Money and dues',
    description: 'A customer owes you money, promised to pay today, or has just paid.',
    // The one that is worth interrupting someone for: it is money, and it is
    // time-bound.
    importance: Importance.high,
  ),
  AppNotificationChannel(
    id: 'orders',
    name: 'Online orders',
    description: 'A new order from your online store, or one that moved.',
    importance: Importance.high,
  ),
  AppNotificationChannel(
    id: 'stock',
    name: 'Stock alerts',
    description: 'An item has reached its reorder level.',
    importance: Importance.defaultImportance,
  ),
  AppNotificationChannel(
    id: 'warranty',
    name: 'Warranty and service',
    description: 'A claim is waiting, has a part in, or is ready to hand over.',
    importance: Importance.defaultImportance,
  ),
  AppNotificationChannel(
    id: 'reports',
    name: 'Daily and weekly summaries',
    description: 'Your takings, collections and expenses, in one message.',
    // Deliberately quiet: a summary is for reading, not for interrupting.
    importance: Importance.low,
  ),
  AppNotificationChannel(
    id: 'account',
    name: 'Account and subscription',
    description: 'Your subscription and anything else about this account.',
    importance: Importance.high,
  ),
  fallbackChannel,
];

AppNotificationChannel channelById(String? id) {
  for (final channel in appNotificationChannels) {
    if (channel.id == id) return channel;
  }
  return fallbackChannel;
}

/// The channel a notification kind belongs to, mirroring the server's map.
///
/// Used for the notification the app shows **itself** while in the
/// foreground, where there is no `android.notification` block to read a
/// channel from — only the data payload's `kind`.
const _kindChannels = <String, String>{
  'payment_reminder': 'payments',
  'payment_received': 'payments',
  'order_status': 'orders',
  'low_stock': 'stock',
  'subscription_expiry': 'account',
  'daily_report': 'reports',
  'weekly_report': 'reports',
  'monthly_report': 'reports',
  'warranty': 'warranty',
  'broadcast': 'general',
  'custom': 'general',
  'system': 'general',
};

AppNotificationChannel channelForKind(String kind) => channelById(_kindChannels[kind] ?? 'general');
