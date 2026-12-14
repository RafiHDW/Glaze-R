import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/navigation/router.dart';
import 'package:glaze_flutter/features/character_list/character_detail_launcher.dart';
import 'package:glaze_flutter/features/chat/chat_screen.dart';
import 'package:glaze_flutter/features/settings/app_settings_provider.dart';
import 'package:glaze_flutter/shared/theme/theme_provider.dart';

import 'helpers/character_library_fixture.dart';
import 'helpers/live_chat_fixture.dart';
import 'helpers/pump_glaze_app.dart';

/// "Character colors" on and off, in the chat and the profile. The messages
/// are drawn by a web page, so the images show a caption in their place.
///
///   GLAZE_GOLDENS=1 flutter test --update-goldens \
///     test/character_colors_golden_test.dart
final bool _runGoldens = Platform.environment['GLAZE_GOLDENS'] == '1';

void main() {
  late Directory art;
  setUpAll(() async {
    await initLocalizationOnce();
    if (!_runGoldens) return;
    await loadGoldenFonts();
    art = Directory.systemTemp.createTempSync('glaze_colors_art');
    await paintPortrait(File('${art.path}/0.png'), 4);
  });
  tearDownAll(() {
    if (_runGoldens) art.deleteSync(recursive: true);
  });

  for (final (name, size) in const [
    ('phone', Size(360, 780)),
    ('windows', Size(1440, 900)),
  ]) {
    final desktop = name == 'windows';
    testWidgets(
      'character colors on $name',
      (t) async {
        final f = await LiveChatFixture.create(
          t,
          avatarPath: '${art.path}/0.png',
        );
        final library = f.library;
        // Without a chat: how long ago one was would date the image.
        await t.runAsync(
          () => library.character(
            'profile',
            name: 'Mirelle Vale',
            avatarPath: '${art.path}/0.png',
          ),
        );
        Future<void> shoot(String shot) async {
          for (var i = 0; i < 3; i++) {
            await library.settle();
          }
          expect(t.takeException(), isNull);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/character_colors_${name}_$shot.png'),
          );
        }

        Future<void> shootProfile(String shot) async {
          showCharacterDetailSheet(
            t.element(find.byType(ChatScreen)),
            'profile',
          ).ignore();
          await shoot(shot);
          await library.back();
        }

        await f.open(size: size, desktop: desktop);
        await t.enterText(f.field.last, 'See you at dawn.');
        await shoot('chat_off');
        await shootProfile('profile_off');

        final settings = library.container.read(appSettingsProvider.notifier);
        await t.runAsync(
          () => settings.save(
            library.container
                .read(appSettingsProvider)
                .value!
                .copyWith(characterColors: true),
          ),
        );
        await shoot('chat_on');
        await shootProfile('profile_on');
        if (!desktop) {
          await library.tap(find.byIcon(Icons.auto_awesome).last);
          await shoot('drawer_on');
          await library.back();
        }
        await t.runAsync(
          () => library.container
              .read(themeProvider.notifier)
              .setThemeMode('light'),
        );
        await shoot('chat_light_on');
        library.container.read(routerProvider).go('/settings/appearance');
        await t.runAsync(
          () => library.container
              .read(themeProvider.notifier)
              .setThemeMode('dark'),
        );
        await shoot('switch');
        await library.finish();
      },
      skip: !_runGoldens,
      variant: TargetPlatformVariant.only(
        desktop ? TargetPlatform.windows : TargetPlatform.android,
      ),
    );
  }
}
