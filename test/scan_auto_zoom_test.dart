import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/core/app_prefs.dart';
import 'package:store_management_app/core/providers.dart';

Future<ProviderContainer> _container([Map<String, Object> seed = const {}]) async {
  SharedPreferences.setMockInitialValues(seed);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [preferencesProvider.overrideWithValue(prefs)]);
  addTearDown(container.dispose);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('scanner auto zoom', () {
    test('is off until someone turns it on', () async {
      final container = await _container();
      expect(container.read(appPrefsProvider).scanAutoZoom, isFalse);
    });

    test('stays on once turned on, and survives a restart', () async {
      final container = await _container();
      await container.read(appPrefsProvider.notifier).setScanAutoZoom(true);
      expect(container.read(appPrefsProvider).scanAutoZoom, isTrue);

      // A fresh container reads what was written, the way a relaunch does.
      final prefs = await SharedPreferences.getInstance();
      final restarted = ProviderContainer(overrides: [preferencesProvider.overrideWithValue(prefs)]);
      addTearDown(restarted.dispose);
      expect(restarted.read(appPrefsProvider).scanAutoZoom, isTrue);
    });

    test('turning it back off is remembered, not treated as unset', () async {
      final container = await _container({'pref.scanAutoZoom': true});
      expect(container.read(appPrefsProvider).scanAutoZoom, isTrue);

      await container.read(appPrefsProvider.notifier).setScanAutoZoom(false);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('pref.scanAutoZoom'), isFalse);
    });

    test('the other scan settings keep their own defaults', () async {
      final container = await _container();
      final p = container.read(appPrefsProvider);
      expect(p.scanSound, isTrue);
      expect(p.scanVibrate, isTrue);
    });
  });
}
