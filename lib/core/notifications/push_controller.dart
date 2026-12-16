import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../providers.dart';
import 'notification_service.dart';

/// Push, as the rest of the app sees it.
///
/// Starts when a signed-in session with a store appears, stops being relevant
/// when it goes, refreshes the bell when a notification arrives on screen, and
/// turns a tap into a route — switching store first when the notification
/// belongs to the shop the app is not currently in, which is what makes a deep
/// link work for someone who runs two.
///
/// Permission is asked for **once**, on the first ready session. After that
/// the only thing that asks again is the user pressing the button in settings:
/// a prompt on every launch is how an app gets its notifications turned off
/// for good.
class PushController extends Notifier<PushStatus> {
  NotificationService get _service => ref.read(notificationServiceProvider);

  @override
  PushStatus build() {
    final service = _service;

    service.onForegroundMessage = (payload) {
      if (!ref.mounted) return;
      // The bell and its badge, without a round trip of their own.
      ref.read(changesProvider.notifier).bump(['notifications']);
    };

    service.onOpenRoute = (route, storeId) {
      if (!ref.mounted) return;
      unawaited(_open(route, storeId));
    };

    // A supplier with no store of their own is told of requests too.
    ref.listen(
      sessionProvider.select((session) => session.status == SessionStatus.needsStore && session.supplierShops.isNotEmpty ? SessionStatus.ready : session.status),
      (previous, next) {
        if (next == SessionStatus.ready && previous != SessionStatus.ready) {
          unawaited(_start(askPermission: previous == null));
        }
      },
      fireImmediately: true,
    );

    return service.status;
  }

  Future<void> _start({required bool askPermission}) async {
    final status = await _service.start(requestPermission: askPermission);
    if (!ref.mounted) return;
    state = status;
    // A tap that opened the app from cold arrives before the router exists.
    _service.flushPending();
  }

  /// The "Turn on notifications" button. Shows the OS prompt, or does nothing
  /// visible when the user has already refused — the screen says what to do
  /// then, rather than this re-prompting into a wall.
  Future<PushStatus> enable() async {
    final status = await _service.requestPermission();
    if (ref.mounted) state = status;
    return status;
  }

  /// Re-read the permission after the user may have changed it in system
  /// settings (called when the app comes back to the foreground).
  Future<void> refresh() async {
    final session = ref.read(sessionProvider);
    if (session.status != SessionStatus.ready && session.supplierShops.isEmpty) return;
    final status = await _service.refreshPermission();
    if (ref.mounted) state = status;
  }

  /// Navigate to where a tapped notification points.
  ///
  /// Switches store first when the notification is about another shop this
  /// user is a member of. A notification naming a store they are **not** in is
  /// shown in the list rather than followed: the deep link would 403 anyway,
  /// and silently switching someone's store on a message they cannot read is
  /// worse than doing nothing.
  Future<void> _open(String route, String? storeId) async {
    final session = ref.read(sessionProvider);
    if (storeId != null && storeId != session.activeStoreId) {
      final known = session.stores.any((store) => store.id == storeId);
      if (!known) {
        await ref.read(routerProvider).push('/notifications');
        return;
      }
      await ref.read(sessionProvider.notifier).selectStore(storeId);
    }
    await ref.read(routerProvider).push(route);
  }
}

final pushProvider = NotifierProvider<PushController, PushStatus>(PushController.new);
