import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../catalog.dart';
import '../network/api_exception.dart';
import '../providers.dart';
import '../utils/json.dart';

/// Server change scope (lib/sync/scopes.ts) → the app's change resources
/// ([changesProvider]) whose screens show that data.
const syncScopeResources = <String, List<String>>{
  'items': ['items'],
  'parties': ['parties'],
  'sales': ['sales'],
  'purchases': ['purchases'],
  'returns': ['returns'],
  'warranty': ['warranty'],
  'payments': ['payments'],
  'expenses': ['expenses'],
  'loans': ['loans'],
  'staff': ['staff'],
  'onlineOrders': ['onlineOrders'],
  'notifications': ['notifications'],
  'members': ['members', 'staff'],
  'apiKeys': ['apiKeys'],
  'store': ['store'],
  // Labels waiting to be printed, added on another phone (NEXT_TASKS ৫৮).
  'labels': ['labels'],
};

/// Scopes whose counters differ between two `/sync` snapshots. A changed
/// epoch (counters reset on the server) means everything may have changed.
Set<String> changedSyncScopes(Json? previous, Json next) {
  if (previous == null) return const {};
  final before = previous.obj('versions');
  final after = next.obj('versions');
  if (previous.strOrNull('epoch') != next.strOrNull('epoch')) return {...after.keys, ...before.keys};
  return {
    for (final scope in {...after.keys, ...before.keys})
      if (before[scope] != after[scope]) scope,
  };
}

class LiveSyncState {
  const LiveSyncState({this.connected = false, this.lastChangeAt});

  /// The last poll reached the server.
  final bool connected;

  /// When another device's (or the web's) change last arrived.
  final DateTime? lastChangeAt;
}

/// Keeps every open screen current without polling each one (docs/ARCHITECTURE.md §6).
///
/// While the app is in the foreground with a store selected, it long-polls
/// `GET /sync`: the server answers the moment anything in the store changes
/// (a sale on another phone, an edit on the web) with per-scope counters. Only
/// the screens whose scopes moved reload, and those reloads are conditional
/// GETs: unchanged data comes back as `304` from the cache.
class LiveSyncController extends Notifier<LiveSyncState> {
  int _generation = 0;
  CancelToken? _cancel;
  bool _foreground = true;
  Completer<void>? _resumed;
  Completer<void>? _wake;
  int _longPollSeconds = 20;
  int _pollIntervalSeconds = 30;

  /// No two polls start closer than this, whatever the server answers.
  static const minPollSpacing = Duration(seconds: 2);

  @override
  LiveSyncState build() {
    final storeId = ref.watch(activeStoreIdProvider);
    final ready = ref.watch(sessionProvider.select((s) => s.status == SessionStatus.ready));
    final lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    ref.onDispose(() {
      lifecycle.dispose();
      _stop();
    });
    if (storeId != null && ready) {
      final generation = ++_generation;
      unawaited(Future<void>(() => _run(storeId, generation)));
    }
    return const LiveSyncState();
  }

  String _prefsKey(String storeId) => 'cache.sync.$storeId';

  void _onLifecycle(AppLifecycleState lifecycle) {
    final foreground = lifecycle == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    _foreground = foreground;
    if (foreground) {
      // Catch up right away: a long-poll can't run while the app is suspended.
      _resumed?.complete();
      _resumed = null;
    } else {
      _cancel?.cancel('background');
    }
  }

  /// Checks for changes now (pull-to-refresh, after reconnecting).
  void nudge() {
    _wake?.complete();
    _wake = null;
  }

  void _stop() {
    _generation++;
    _cancel?.cancel('stopped');
    _resumed?.complete();
    _resumed = null;
    _wake?.complete();
    _wake = null;
  }

  Future<void> _sleep(Duration duration) {
    final wake = _wake = Completer<void>();
    return Future.any([Future<void>.delayed(duration), wake.future]);
  }

  Future<void> _run(String storeId, int generation) async {
    final prefs = ref.read(preferencesProvider);
    final api = ref.read(apiClientProvider);
    Json? known;
    try {
      final saved = prefs.getString(_prefsKey(storeId));
      if (saved != null) known = Map<String, dynamic>.from(jsonDecode(saved) as Map);
    } catch (_) {}
    var token = known?.strOrNull('token');
    var failures = 0;

    DateTime? lastStart;
    while (generation == _generation) {
      if (!_foreground) {
        await (_resumed ??= Completer<void>()).future;
        continue;
      }
      // Hard floor between polls: no response pattern can turn this into a busy loop.
      if (lastStart != null) {
        final since = DateTime.now().difference(lastStart);
        if (since < minPollSpacing) await Future<void>.delayed(minPollSpacing - since);
        if (generation != _generation) return;
      }
      lastStart = DateTime.now();
      final cancel = _cancel = CancelToken();
      try {
        // First call after (re)start: no wait, so changes made while the app
        // was away apply immediately.
        final wait = token == null || failures > 0 ? 0 : _longPollSeconds;
        final next = await api.pollSync(token: token, wait: wait, cancelToken: cancel);
        if (generation != _generation || !ref.mounted) return;
        failures = 0;
        if (!state.connected) state = LiveSyncState(connected: true, lastChangeAt: state.lastChangeAt);
        if (next != null) {
          _longPollSeconds = next.integer('longPollSeconds', 20);
          _pollIntervalSeconds = max(5, next.integer('pollIntervalSeconds', 30));
          _apply(known, next);
          known = next;
          token = next.strOrNull('token');
          unawaited(prefs.setString(_prefsKey(storeId), jsonEncode(next)));
        }
        if (_longPollSeconds == 0) await _sleep(Duration(seconds: _pollIntervalSeconds));
      } catch (error) {
        if (generation != _generation || !ref.mounted) return;
        if (cancel.isCancelled) continue; // backgrounded or stopped
        failures++;
        if (state.connected) state = LiveSyncState(lastChangeAt: state.lastChangeAt);
        final apiError = ApiException.from(error);
        // A server without /sync: stay quiet until the store or session changes.
        if (apiError.isNotFound) return;
        // Auth/permission problems are handled by the API client; back off hard.
        final seconds = apiError.isNetwork ? min(60, 2 << min(failures, 5)) : 60;
        await _sleep(Duration(seconds: seconds));
      }
    }
  }

  void _apply(Json? previous, Json next) {
    final scopes = changedSyncScopes(previous, next);
    if (scopes.isEmpty) return;
    final resources = <String>{for (final scope in scopes) ...?syncScopeResources[scope]};
    if (resources.isNotEmpty) ref.read(changesProvider.notifier).bump(resources);
    if (scopes.contains('items') || scopes.contains('store')) unawaited(ref.read(catalogProvider.notifier).sync());
    if (scopes.contains('store') || scopes.contains('members')) {
      unawaited(ref.read(storeContextProvider.notifier).reload().catchError((Object _) {}));
    }
    state = LiveSyncState(connected: true, lastChangeAt: DateTime.now());
  }
}

final liveSyncProvider = NotifierProvider<LiveSyncController, LiveSyncState>(LiveSyncController.new);

/// When the screen is showing saved data because the server couldn't be
/// reached (null = everything is live). Drives the offline banner.
class OfflineDataController extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    final api = ref.read(apiClientProvider);
    api.onOfflineData = (savedAt) {
      if (ref.mounted && state == null) state = savedAt;
    };
    api.onServerReached = () {
      if (ref.mounted && state != null) state = null;
    };
    return null;
  }
}

final offlineDataProvider = NotifierProvider<OfflineDataController, DateTime?>(OfflineDataController.new);
