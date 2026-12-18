import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:glaze_flutter/shared/theme/theme_preset.dart';
import 'package:glaze_flutter/shared/theme/theme_preset_storage.dart';
import 'package:glaze_flutter/shared/theme/theme_provider.dart';

void main() {
  const initial = ThemePreset(id: 'custom', name: 'Initial');

  late _FakeThemePresetStore store;
  late _ControlledDelay delay;
  late ThemeNotifier notifier;

  setUp(() async {
    store = _FakeThemePresetStore([initial]);
    delay = _ControlledDelay();
    notifier = ThemeNotifier(storage: store, delay: delay.call);
    await notifier.flushPersistence();
  });

  tearDown(() {
    notifier.dispose();
  });

  Future<ThemeNotifier> open(Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final n = ThemeNotifier(
      storage: await ThemePresetStorage.create(),
      platformBrightness: Brightness.dark,
      delay: delay.call,
    );
    addTearDown(n.dispose);
    await n.flushPersistence();
    return n;
  }

  test('missing preset list keeps legacy JS backup settings', () async {
    final n = await open({
      'theme_accent': '7996CE',
      'theme_mode': 0,
      'chatLayout': 'bubble',
    });
    expect(n.state.activePreset.accentColor, '#7996CE');
    expect(n.state.activePreset.pureBlack, isNull);
    expect(n.state.isDark, isFalse);
    expect(n.state.activePreset.chatLayout, 'bubble');
    await n.resetToDefault();
    await n.reload();
    expect(n.state.isDark, isTrue);
    expect(n.state.activePreset.chatLayout, 'default');
    expect(n.state.activePreset.accentColor, kGlazeAmberHex);
  });

  test('a selection made during reset survives reload', () async {
    final n = await open({});
    final material = n.state.presets.firstWhere((p) => p.isMaterialYou);
    await Future.wait([n.resetToDefault(), n.applyPreset(material)]);
    await n.reload();
    expect(n.state.activePreset, material);
  });

  test(
    'Material You shares every setting with Default but the accent',
    () async {
      // Saved by an older build, with fonts and a layout of its own.
      final n = await open({
        'theme_presets': jsonEncode([
          kGlazeDefault.copyWith(pureBlack: false).toJson(),
          const ThemePreset(
            id: kMaterialYouPresetId,
            name: 'Material You',
            themeMode: kThemeModeLight,
            chatLayout: 'bubble',
          ).toJson(),
        ]),
        'theme_active_preset': kMaterialYouPresetId,
      });
      ThemePreset byId(String id) =>
          n.state.presets.firstWhere((p) => p.id == id);
      final active = n.state.activePreset;
      expect(active.isMaterialYou, isTrue);
      expect(active.themeMode, kThemeModeLight);
      expect(active.chatLayout, 'bubble');
      expect(active.uiFontMode, kGlazeDefault.uiFontMode);
      expect(active.chatFontMode, kGlazeDefault.chatFontMode);
      expect(active.pureBlack, isFalse);

      await n.setPureBlack(true);
      await n.setThemeMode(kThemeModeDark);
      expect(n.state.activePreset.isMaterialYou, isTrue);
      expect(byId('default').pureBlack, isTrue);
      expect(byId('default').themeMode, kThemeModeDark);
      expect(byId('default').accentColor, kGlazeAmberHex);
      expect(byId('default').name, kGlazeDefault.name);
    },
  );

  test('fresh Glaze, charcoal and Material You survive reload', () async {
    final n = await open({});
    expect(n.state.activePreset, kGlazeDefault);
    expect(n.state.isDark, isTrue);
    expect(n.state.activePreset.uiFontMode, 'system');
    expect(n.state.activePreset.chatFontMode, 'glaze');
    await n.setPureBlack(false);
    await n.setThemeMode(kThemeModeSystem);
    await n.reload();
    expect(n.state.activePreset.pureBlack, isFalse);
    n.setPlatformBrightness(Brightness.light);
    expect(n.state.isDark, isFalse);
    await n.applyPreset(n.state.presets.firstWhere((p) => p.isMaterialYou));
    await n.reload();
    expect(n.state.activePreset.isMaterialYou, isTrue);
    await n.applyPreset(n.state.presets.first);
    expect(n.state.activePreset.accentColor, kGlazeAmberHex);
    expect(n.state.activePreset.pureBlack, isFalse);
  });

  test(
    'legacy red and fonts survive an upgrade and pending edits cannot undo reset',
    () async {
      const old = ThemePreset(
        id: 'default',
        name: 'Default',
        uiFontMode: 'google',
        googleFontName: 'Lato',
        chatFontMode: 'custom',
        chatFontName: 'Saved',
        chatFont: 'data:font/ttf;base64,AA==',
        bgImage: 'wallpaper',
        layoutCss: '.example { color: red; }',
        chatLayout: 'bubble',
      );
      final n = await open({
        'theme_presets': jsonEncode([old.toJson(), initial.toJson()]),
      });
      expect(n.state.activePreset, old);
      expect(n.state.activePreset.pureBlack, isNull);
      await n.setAccentHex('#7996CE');
      await n.resetToDefault();
      delay.elapseAll();
      await pumpEventQueue();
      await n.reload();
      expect(
        n.state.activePreset,
        old.copyWith(
          accentColor: kGlazeAmberHex,
          pureBlack: true,
          chatLayout: 'default',
        ),
      );
      expect(n.state.presets, contains(initial));
    },
  );

  test(
    'a damaged sibling does not displace a saved theme or a valid slot',
    () async {
      final n = await open({
        'theme_presets': jsonEncode([
          {'name': 'invalid'},
          initial.toJson(),
          {'id': 'default', 'name': 'Default'},
        ]),
        'theme_active_preset': initial.id,
        'theme_follow_system': true,
        'theme_light_preset': initial.id,
        'theme_dark_preset': 'default',
      });
      expect(n.state.activePreset.accentColor, '#C42A4A');
      expect(n.state.activePreset.uiFontMode, 'glaze');
      await n.selectStarterAccent(kGlazeAmberHex);
      await n.setPureBlack(false);
      await n.reload();
      expect(n.state.followSystem, isTrue);
      expect(n.state.activePreset.pureBlack, isFalse);
      expect(n.state.activePreset.uiFontMode, 'glaze');
      n.setPlatformBrightness(Brightness.light);
      expect(n.state.activePreset, initial);
      await n.deletePreset(initial.id);
      await n.reload();
      expect(n.state.activePreset.id, 'default');
      expect(n.state.lightPresetId, 'default');
    },
  );

  test('preset preview updates state immediately', () {
    final updated = initial.copyWith(name: 'Preview');

    unawaited(notifier.updatePreset(updated));

    expect(notifier.state.activePreset, updated);
    expect(notifier.state.presets, [updated]);
    expect(store.saveCalls, isEmpty);
  });

  test('rapid preset updates coalesce into one persistence write', () async {
    final first = initial.copyWith(name: 'First');
    final second = initial.copyWith(name: 'Second');
    final latest = initial.copyWith(name: 'Latest');

    unawaited(notifier.updatePreset(first));
    unawaited(notifier.updatePreset(second));
    unawaited(notifier.updatePreset(latest));
    delay.elapseAll();
    await pumpEventQueue();
    await notifier.flushPersistence();

    expect(store.saveCalls, [latest]);
    expect(store.durable, [latest]);
  });

  test('a slow first write cannot overwrite a newer preset', () async {
    final first = initial.copyWith(name: 'First');
    final latest = initial.copyWith(name: 'Latest');
    final firstGate = store.gateNextSave();

    unawaited(notifier.updatePreset(first));
    delay.elapseNext();
    await pumpEventQueue();
    expect(store.saveCalls, [first]);

    unawaited(notifier.updatePreset(latest));
    delay.elapseNext();
    await pumpEventQueue();
    expect(store.saveCalls, [
      first,
    ], reason: 'new write must wait for the old one');

    firstGate.complete();
    await notifier.flushPersistence();

    expect(store.saveCalls, [first, latest]);
    expect(store.durable, [latest]);
  });

  test('flush bypasses debounce and waits for durable persistence', () async {
    final latest = initial.copyWith(name: 'Latest');
    final gate = store.gateNextSave();

    unawaited(notifier.updatePreset(latest));
    var flushed = false;
    final flush = notifier.flushPersistence().then((_) => flushed = true);
    await pumpEventQueue();

    expect(store.saveCalls, [latest]);
    expect(flushed, isFalse);
    gate.complete();
    await flush;

    expect(flushed, isTrue);
    expect(store.durable, [latest]);
  });
}

class _ControlledDelay {
  final List<Completer<void>> _pending = [];

  Future<void> call(Duration _) {
    final completer = Completer<void>();
    _pending.add(completer);
    return completer.future;
  }

  void elapseNext() => _pending.removeAt(0).complete();

  void elapseAll() {
    for (final completer in _pending.toList()) {
      completer.complete();
    }
    _pending.clear();
  }
}

class _FakeThemePresetStore implements ThemePresetStore {
  _FakeThemePresetStore(this.durable);

  List<ThemePreset> durable;
  final List<ThemePreset> saveCalls = [];
  final List<Completer<void>> _saveGates = [];

  Completer<void> gateNextSave() {
    final gate = Completer<void>();
    _saveGates.add(gate);
    return gate;
  }

  @override
  Future<void> saveAll(List<ThemePreset> presets) async {
    final snapshot = List<ThemePreset>.of(presets);
    saveCalls.add(snapshot.single);
    if (_saveGates.isNotEmpty) await _saveGates.removeAt(0).future;
    durable = snapshot;
  }

  @override
  Future<List<ThemePreset>> loadAll() async => List<ThemePreset>.of(durable);

  @override
  Future<String> loadActiveId() async => durable.first.id;

  @override
  Future<void> addPreset(ThemePreset preset) async =>
      durable = [...durable, preset];

  @override
  Future<void> removePreset(String id) async =>
      durable = durable.where((preset) => preset.id != id).toList();

  @override
  Future<void> setActive(String id) async {}

  @override
  Future<ThemeSlots?> loadSlots() async => null;

  @override
  Future<void> saveSlots(ThemeSlots slots) async {}

  @override
  Future<ThemePreset> importFromFile(String path) => throw UnimplementedError();
}
