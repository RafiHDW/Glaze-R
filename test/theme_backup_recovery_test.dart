import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/services/backup/flutter_backup_importer.dart';
import 'package:glaze_flutter/core/services/image_storage_service.dart';
import 'package:glaze_flutter/shared/theme/theme_preset.dart';
import 'package:glaze_flutter/shared/theme/theme_preset_storage.dart';
import 'package:glaze_flutter/shared/theme/theme_provider.dart';

void main() {
  group('ThemePresetStorage selection recovery', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('falls back to default for a missing active preset', () async {
      SharedPreferences.setMockInitialValues({
        'theme_active_preset': 'imported_1796742782749',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = ThemePresetStorage(prefs);

      expect(await storage.loadActiveId(), 'default');
      expect(prefs.getString('theme_active_preset'), 'default');
    });

    test('preserves built-in active preset ids across loads', () async {
      SharedPreferences.setMockInitialValues({
        'theme_active_preset': kMaterialYouPresetId,
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = ThemePresetStorage(prefs);

      expect(await storage.loadActiveId(), kMaterialYouPresetId);
    });

    test('repairs missing slot ids', () async {
      SharedPreferences.setMockInitialValues({
        'theme_follow_system': true,
        'theme_light_preset': 'imported_light',
        'theme_dark_preset': 'custom_dark',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = ThemePresetStorage(prefs);

      final slots = await storage.loadSlots();
      expect(
        slots,
        const ThemeSlots(
          followSystem: true,
          lightPresetId: 'default',
          darkPresetId: 'default',
        ),
      );
      expect(prefs.getString('theme_light_preset'), 'default');
      expect(prefs.getString('theme_dark_preset'), 'default');
    });

    test('backup keeps valid custom theme and the original Default', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final tmpDir = Directory.systemTemp.createTempSync('glaze_theme_backup_');
      addTearDown(() async {
        await db.close();
        if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
      });

      final archive = Archive()
        ..addFile(
          ArchiveFile.bytes(
            'manifest.json',
            utf8.encode(jsonEncode({'schemaVersion': 15})),
          ),
        )
        ..addFile(
          ArchiveFile.bytes(
            'preferences.json',
            utf8.encode(
              jsonEncode({
                'theme_active_preset': 'imported_1796742782749',
                'theme_follow_system': false,
                'theme_light_preset': 'default',
                'theme_dark_preset': 'default',
                'theme_presets': jsonEncode([
                  const ThemePreset(
                    id: 'default',
                    name: 'Default',
                    themeMode: kThemeModeLight,
                    accentColor: '#007AFF',
                    chatLayout: 'bubble',
                  ).toJson(),
                  const ThemePreset(
                    id: 'imported_1796742782749',
                    name: 'Moonlit Echoes · Glimmer',
                    themeMode: kThemeModeDark,
                    accentColor: '#E0555D',
                    uiColor: '#1E1E1E',
                    bgColor: '#121212',
                    layoutMessage: '<div>custom</div>',
                  ).toJson(),
                ]),
              }),
            ),
          ),
        );

      final zipPath = '${tmpDir.path}/backup.glz';
      File(zipPath).writeAsBytesSync(ZipEncoder().encode(archive));

      await FlutterBackupImporter(
        db,
        _TestImageStorage(tmpDir.path),
      ).importFromZipFile(zipPath);

      final notifier = ThemeNotifier(
        storageFactory: ThemePresetStorage.create,
        persistenceDebounce: Duration.zero,
      );
      addTearDown(notifier.dispose);
      await notifier.flushPersistence();

      expect(notifier.state.activePreset.id, 'imported_1796742782749');
      expect(notifier.state.activePreset.layoutMessage, '<div>custom</div>');
      expect(notifier.state.activePreset.bgColor, '#121212');
      await notifier.applyPreset(notifier.state.presets.first);
      await notifier.reload();
      expect(notifier.state.activePreset.id, 'default');
      expect(notifier.state.activePreset.usesSolidSurfaces, isTrue);
      expect(notifier.state.activePreset.themeMode, kThemeModeLight);
      expect(notifier.state.activePreset.accentColor, '#007AFF');
      expect(notifier.state.activePreset.chatLayout, 'bubble');
    });
  });

  group('ThemeNotifier appearance settings exit non-built-in presets', () {
    const defaultPreset = ThemePreset(id: 'default', name: 'Default');
    const materialYou = ThemePreset(
      id: kMaterialYouPresetId,
      name: 'Material You',
    );
    const importedPreset = ThemePreset(
      id: 'imported_1796742782749',
      name: 'Moonlit Echoes · Glimmer',
      uiColor: '#1E1E1E',
      bgColor: '#121212',
      layoutMessage: '<div>custom</div>',
    );

    test('setThemeMode switches non-built-in preset back to default', () async {
      final store = _MemoryStore(
        [defaultPreset, importedPreset],
        activeId: importedPreset.id,
      );
      final n = await _notifier(store);

      await n.setThemeMode(kThemeModeLight);
      await n.flushPersistence();

      expect(n.state.activePreset.id, 'default');
      expect(n.state.activePreset.themeMode, kThemeModeLight);
      expect(n.state.isDark, isFalse);
      expect(n.state.activePreset.usesSolidSurfaces, isTrue);
      expect(store.activeId, 'default');
      expect(store.slots?.followSystem, isFalse);
    });

    test('setAccentHex switches non-built-in preset back to default', () async {
      final store = _MemoryStore(
        [defaultPreset, importedPreset],
        activeId: importedPreset.id,
        slots: const ThemeSlots(
          followSystem: true,
          lightPresetId: 'imported_1796742782749',
          darkPresetId: 'imported_1796742782749',
        ),
      );
      final n = await _notifier(store);

      await n.setAccentHex('#007AFF');
      await n.flushPersistence();

      expect(n.state.activePreset.id, 'default');
      expect(n.state.activePreset.accentColor, '#007AFF');
      expect(n.state.followSystem, isTrue);
      expect(store.activeId, 'default');
      expect(store.slots?.followSystem, isTrue);
      final other = n.state.isDark ? Brightness.light : Brightness.dark;
      expect(n.state.slotPresetId(other), importedPreset.id);
    });

    test('setChatLayout switches non-built-in preset back to default', () async {
      final store = _MemoryStore(
        [defaultPreset, importedPreset],
        activeId: importedPreset.id,
      );
      final n = await _notifier(store);

      await n.setChatLayout('bubble');
      await n.flushPersistence();

      expect(n.state.activePreset.id, 'default');
      expect(n.state.activePreset.chatLayout, 'bubble');
      expect(store.activeId, 'default');
    });

    test('setThemeMode and setChatLayout preserve Material You', () async {
      final store = _MemoryStore(
        [defaultPreset, materialYou],
        activeId: kMaterialYouPresetId,
      );
      final n = await _notifier(store);

      await n.setThemeMode(kThemeModeLight);
      await n.setChatLayout('bubble');
      await n.flushPersistence();

      expect(n.state.activePreset.id, kMaterialYouPresetId);
      expect(n.state.activePreset.themeMode, kThemeModeLight);
      expect(n.state.activePreset.chatLayout, 'bubble');
      expect(store.activeId, kMaterialYouPresetId);
    });
  });
}

Future<ThemeNotifier> _notifier(_MemoryStore store) async {
  final n = ThemeNotifier(
    storage: store,
    platformBrightness: Brightness.light,
    persistenceDebounce: Duration.zero,
  );
  addTearDown(n.dispose);
  await n.flushPersistence();
  return n;
}

class _TestImageStorage extends ImageStorageService {
  _TestImageStorage(super.baseDir);

  @override
  Future<String> saveAvatar(String characterId, Uint8List imageBytes) async =>
      '/fake/avatars/$characterId.png';
}

class _MemoryStore implements ThemePresetStore {
  _MemoryStore(this.presets, {this.activeId = 'default', this.slots});

  List<ThemePreset> presets;
  String activeId;
  ThemeSlots? slots;

  @override
  Future<List<ThemePreset>> loadAll() async => List.of(presets);

  @override
  Future<String> loadActiveId() async => activeId;

  @override
  Future<void> saveAll(List<ThemePreset> presets) async =>
      this.presets = List.of(presets);

  @override
  Future<void> addPreset(ThemePreset preset) async =>
      presets = [...presets.where((p) => p.id != preset.id), preset];

  @override
  Future<void> removePreset(String id) async =>
      presets = presets.where((p) => p.id != id).toList();

  @override
  Future<void> setActive(String id) async => activeId = id;

  @override
  Future<ThemeSlots?> loadSlots() async => slots;

  @override
  Future<void> saveSlots(ThemeSlots slots) async => this.slots = slots;

  @override
  Future<ThemePreset> importFromFile(String path) => throw UnimplementedError();
}
