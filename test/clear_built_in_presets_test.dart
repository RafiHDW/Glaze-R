import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/application/sync_repo_interfaces.dart';
import 'package:glaze_flutter/core/models/preset.dart';
import 'package:glaze_flutter/core/services/preset_seeder.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryPresetStore implements SyncPresetStore {
  final Map<String, Preset> data = {};

  @override
  Future<List<Preset>> getAll() async => data.values.toList();

  @override
  Future<Preset?> getById(String id) async => data[id];

  @override
  Future<void> put(Preset preset) async {
    data[preset.id] = preset;
  }

  @override
  Future<void> delete(String id) async {
    data.remove(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SharedPreferences> prefsWith(Map<String, Object> seed) async {
    SharedPreferences.setMockInitialValues(seed);
    return SharedPreferences.getInstance();
  }

  group('purgeLegacyBuiltInPresets', () {
    test('deletes all 5 legacy built-in presets and keeps user presets', () async {
      final prefs = await prefsWith({});
      final store = _InMemoryPresetStore();
      for (final id in legacyBuiltInPresetIds) {
        store.data[id] = Preset(id: id, name: id);
      }
      store.data['user_preset_1'] = const Preset(
        id: 'user_preset_1',
        name: 'My Preset',
      );

      var writes = 0;
      await purgeLegacyBuiltInPresets(
        prefs: prefs,
        repo: store,
        onWrite: () => writes++,
      );

      expect(writes, legacyBuiltInPresetIds.length);
      expect(store.data.keys, ['user_preset_1']);
      expect(prefs.getBool('builtInPresetsCleared_v1'), isTrue);
    });

    test('clears activePresetId when it pointed to a legacy built-in preset', () async {
      final prefs = await prefsWith({'activePresetId': 'default_shino'});
      final store = _InMemoryPresetStore();

      await purgeLegacyBuiltInPresets(prefs: prefs, repo: store);

      expect(prefs.getString('activePresetId'), isNull);
    });

    test('preserves activePresetId when it points to a user preset', () async {
      final prefs = await prefsWith({'activePresetId': 'user_preset_1'});
      final store = _InMemoryPresetStore();

      await purgeLegacyBuiltInPresets(prefs: prefs, repo: store);

      expect(prefs.getString('activePresetId'), 'user_preset_1');
    });

    test('filters legacy built-in IDs out of presetOrder', () async {
      final prefs = await prefsWith({
        'presetOrder': jsonEncode([
          'default_shino',
          'user_a',
          'default_renri',
          'user_b',
        ]),
      });
      final store = _InMemoryPresetStore();

      await purgeLegacyBuiltInPresets(prefs: prefs, repo: store);

      expect(
        jsonDecode(prefs.getString('presetOrder')!),
        ['user_a', 'user_b'],
      );
    });

    test('is idempotent once builtInPresetsCleared_v1 is set', () async {
      final prefs = await prefsWith({
        'builtInPresetsCleared_v1': true,
        'activePresetId': 'default_shino',
      });
      final store = _InMemoryPresetStore();
      store.data['default_shino'] = const Preset(
        id: 'default_shino',
        name: 'Shino',
      );

      var writes = 0;
      await purgeLegacyBuiltInPresets(
        prefs: prefs,
        repo: store,
        onWrite: () => writes++,
      );

      expect(writes, 0);
      expect(store.data.containsKey('default_shino'), isTrue);
      expect(prefs.getString('activePresetId'), 'default_shino');
    });
  });
}
