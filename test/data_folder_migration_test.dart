import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/constants/build_channel.dart';
import 'package:glaze_flutter/core/services/data_folder_migration.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('gokko_migration_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  File write(String path, String content) => File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  test('the dev build uses the Gokko names, and keeps the old one for sync', () {
    // Tests run without BUILD_CHANNEL, so this is the dev channel.
    expect(glazeDataFolderName, 'Gokko-dev');
    expect(legacyDataFolderName, 'Glaze-R-nightly');
  });

  group('data folder', () {
    test('moves the Glaze-R folder to the Gokko name once', () async {
      write(p.join(tmp.path, 'Glaze-R', 'glaze.db'), 'chats');
      expect(
        await moveLegacyDataFolder(tmp.path, from: 'Glaze-R', to: 'Gokko'),
        isTrue,
      );
      expect(
        File(p.join(tmp.path, 'Gokko', 'glaze.db')).readAsStringSync(),
        'chats',
      );
      expect(Directory(p.join(tmp.path, 'Glaze-R')).existsSync(), isFalse);
      expect(
        await moveLegacyDataFolder(tmp.path, from: 'Glaze-R', to: 'Gokko'),
        isFalse,
      );
    });

    test('never merges into a Gokko folder that already exists', () async {
      write(p.join(tmp.path, 'Glaze-R', 'glaze.db'), 'old');
      write(p.join(tmp.path, 'Gokko', 'glaze.db'), 'new');
      expect(
        await moveLegacyDataFolder(tmp.path, from: 'Glaze-R', to: 'Gokko'),
        isFalse,
      );
      expect(
        File(p.join(tmp.path, 'Gokko', 'glaze.db')).readAsStringSync(),
        'new',
      );
      expect(
        File(p.join(tmp.path, 'Glaze-R', 'glaze.db')).readAsStringSync(),
        'old',
      );
    });

    test('a fresh machine has nothing to move', () async {
      expect(
        await moveLegacyDataFolder(tmp.path, from: 'Glaze-R', to: 'Gokko'),
        isFalse,
      );
      expect(Directory(p.join(tmp.path, 'Gokko')).existsSync(), isFalse);
    });
  });

  group('Windows preferences', () {
    test('are copied once from the Glaze-R support folder', () async {
      final legacy = p.join(tmp.path, 'com.glazer', 'Glaze-R');
      final support = p.join(tmp.path, 'com.glazer', 'Gokko');
      write(p.join(legacy, 'shared_preferences.json'), '{"theme":"mine"}');
      // Defaults a build since the rename wrote before this ran.
      write(p.join(support, 'shared_preferences.json'), '{}');

      expect(await copyLegacyPreferences(support), isTrue);
      expect(
        File(p.join(support, 'shared_preferences.json')).readAsStringSync(),
        '{"theme":"mine"}',
      );
      // The source stays for a channel not yet updated.
      expect(File(p.join(legacy, 'shared_preferences.json')).existsSync(), isTrue);

      // Later settings are never overwritten again.
      write(p.join(support, 'shared_preferences.json'), '{"theme":"later"}');
      expect(await copyLegacyPreferences(support), isFalse);
      expect(
        File(p.join(support, 'shared_preferences.json')).readAsStringSync(),
        '{"theme":"later"}',
      );
    });

    test('a fresh machine only marks the check as done', () async {
      final support = p.join(tmp.path, 'com.glazer', 'Gokko');
      expect(await copyLegacyPreferences(support), isFalse);
      expect(
        File(p.join(support, 'shared_preferences.json')).existsSync(),
        isFalse,
      );
      write(
        p.join(tmp.path, 'com.glazer', 'Glaze-R', 'shared_preferences.json'),
        '{"late":true}',
      );
      expect(await copyLegacyPreferences(support), isFalse);
    });
  });

  group('WebView2 profile', () {
    test('a portable copy keeps its logins under the new exe', () async {
      write(p.join(tmp.path, 'Glaze-R.exe.WebView2', 'Cookies'), 'logins');
      expect(
        await renameLegacyWebViewProfile(tmp.path, exeName: 'Gokko.exe'),
        isTrue,
      );
      expect(
        File(
          p.join(tmp.path, 'Gokko.exe.WebView2', 'Cookies'),
        ).readAsStringSync(),
        'logins',
      );
    });

    test('an existing profile is never replaced', () async {
      write(p.join(tmp.path, 'Glaze-R.exe.WebView2', 'Cookies'), 'old');
      write(p.join(tmp.path, 'Gokko.exe.WebView2', 'Cookies'), 'new');
      expect(
        await renameLegacyWebViewProfile(tmp.path, exeName: 'Gokko.exe'),
        isFalse,
      );
      expect(
        File(
          p.join(tmp.path, 'Gokko.exe.WebView2', 'Cookies'),
        ).readAsStringSync(),
        'new',
      );
    });
  });
}
