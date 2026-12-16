import '../utils/json.dart';

/// Where a notification takes you (docs/ARCHITECTURE.md §10).
///
/// Notifications carry **web** paths, because the server writes one
/// notification for the dashboard and the app alike. This is the single place
/// that maps them onto app routes, and it lives in `core/` rather than in the
/// notifications feature because the background isolate that handles a tap on
/// a killed app must be able to use it without pulling in a screen.

/// Maps a web path from a notification to the app route that shows it.
///
/// Returns null for a path this build has no screen for, which the callers
/// read as "open the notifications list instead" — better than a dead tap or
/// an error page for a feature the web has and the app does not yet.
/// `yyyy-MM-dd`, or null for anything else.
///
/// The link arrives from the server but travels through FCM, so it is checked
/// rather than trusted: a malformed date would otherwise be handed straight
/// to the report API as a query.
String? _dateKey(String? value) {
  if (value == null) return null;
  return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ? value : null;
}

/// The Items list filtered to what is low or out of stock, among active
/// items: what a low-stock notification counted. The same path as
/// `StockFilter.restock.route`, which `core/` cannot import; a test keeps the
/// two equal.
const lowStockRoute = '/items/stock/restock';

String? appRouteForWebLink(String? link) {
  if (link == null || link.isEmpty) return null;
  final uri = Uri.tryParse(link);
  final path = uri?.path ?? link;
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
    // A count that was short or over (plan step 4গ); the app's own page.
    RegExp(r'^/cash-close/([a-f\d]{24})'): (m) => '/cash-close/${m[1]}',
    // Goods on the way, or arrived short (plan step 5খ); the app's own page.
    RegExp(r'^/transfers/([a-f\d]{24})'): (m) => '/transfers/${m[1]}',
    // A supplier's answer, and what a shop asked this person for (NEXT_TASKS ২০).
    RegExp(r'^/supplier-requests/([a-f\d]{24})'): (m) => '/supplier-requests/${m[1]}',
    RegExp(r'^/supplier/requests/([a-f\d]{24})'): (m) => '/supplier/requests/${m[1]}',
  };
  for (final entry in patterns.entries) {
    final match = entry.key.firstMatch(path);
    if (match != null) return entry.value(match);
  }
  // The bare products list is what every low-stock alert links to when it
  // covers more than one item: the nightly digest and the one sent during a
  // sale, in the current server and in the build before it
  // (`lib/inngest/functions/business.ts`, `queries/sales.ts`). Nothing else
  // links there, so it opens the list of what needs restocking rather than
  // every product the shop has.
  if (RegExp(r'^/items/products/?$').hasMatch(path)) return lowStockRoute;
  if (path.startsWith('/items')) return '/items';
  if (path.startsWith('/billing')) return '/billing';
  if (path.startsWith('/online-orders')) return '/online-orders';
  if (path.startsWith('/expenses/loans')) return '/loans';
  if (path.startsWith('/warranty/claims')) return '/warranty/claims';
  if (path.startsWith('/notifications')) return '/notifications';
  if (path.startsWith('/transfers')) return '/transfers';
  // Today's installments, morning and evening (NEXT_TASKS ১৮); the app's own page.
  if (path.startsWith('/installments')) return '/installments';
  if (path.startsWith('/reports')) {
    // The only route that keeps its query: a report notification names the
    // days it counted, and the screen must open on those days or it shows a
    // different figure from the message that sent you there.
    final from = _dateKey(uri?.queryParameters['from']);
    final to = _dateKey(uri?.queryParameters['to']);
    if (from == null || to == null) return '/reports';
    return Uri(path: '/reports', queryParameters: {'from': from, 'to': to}).toString();
  }
  return null;
}

/// The data a push message carries.
///
/// FCM only moves strings, and the payload travels through Google's servers,
/// so the server puts ids and a route in it and keeps the customer's name in
/// the notification row the app fetches afterwards
/// (`../store-management/lib/notifications/service.ts`).
class PushPayload {
  const PushPayload({
    required this.notificationId,
    required this.storeId,
    required this.kind,
    this.route,
    this.extra = const {},
  });

  /// The `Notification.id` this message is about, or empty when the server
  /// sent a message that has no stored row (the legacy web-push path).
  final String notificationId;

  /// The store it belongs to. A tap switches store first when it is not the
  /// one the app is currently in.
  final String storeId;

  /// `payment_reminder`, `low_stock`, `order_status`… Picks the Android
  /// channel and the icon.
  final String kind;

  /// The web path to open, as the server wrote it.
  final String? route;

  /// Anything else the server attached (`saleId`, `itemId`, `orderId`).
  final Map<String, String> extra;

  /// Reads a `RemoteMessage.data` map, however little of it is there.
  ///
  /// Never throws: a malformed payload must still show the notification and
  /// land the user somewhere sensible, because the alternative is a crash on
  /// a tap that the user cannot avoid repeating.
  factory PushPayload.fromData(Map<String, dynamic> data) {
    String read(String key) {
      final value = data[key];
      return value == null ? '' : value.toString();
    }

    const known = {'notificationId', 'storeId', 'kind', 'route', 'source'};
    return PushPayload(
      notificationId: read('notificationId'),
      storeId: read('storeId'),
      kind: read('kind').isEmpty ? 'custom' : read('kind'),
      route: read('route').isEmpty ? null : read('route'),
      extra: {
        for (final entry in data.entries)
          if (!known.contains(entry.key) && entry.value != null) entry.key: entry.value.toString(),
      },
    );
  }

  /// Whether this message came from this app's server, rather than from a
  /// console test or another project sharing the sender id.
  static bool looksLikeOurs(Map<String, dynamic> data) =>
      data['source'] == 'store-management' || data.containsKey('notificationId');

  /// The app route a tap should open. Falls back to the notifications list.
  String appRoute() {
    final mapped = appRouteForWebLink(route);
    if (mapped != null) return mapped;
    if (notificationId.isNotEmpty) return '/notifications/$notificationId';
    return '/notifications';
  }

  Json toJson() => {
        'notificationId': notificationId,
        'storeId': storeId,
        'kind': kind,
        'route': route,
        ...extra,
      };
}
