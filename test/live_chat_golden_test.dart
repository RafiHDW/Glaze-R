import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/features/chat/widgets/chat_input_bar.dart';
import 'package:glaze_flutter/shared/theme/theme_preset.dart';
import 'package:glaze_flutter/shared/theme/theme_provider.dart';

import 'helpers/character_library_fixture.dart';
import 'helpers/live_chat_fixture.dart';
import 'helpers/pump_glaze_app.dart';

/// The whole live chat screen. The messages are drawn by a web page, which a
/// widget test cannot run, so every image shows a caption in their place.
///
///   GLAZE_GOLDENS=1 flutter test --update-goldens test/live_chat_golden_test.dart
final bool _runGoldens = Platform.environment['GLAZE_GOLDENS'] == '1';

const _draft =
    '"Wait for me by the old ferry," I call out over the wind.\n'
    '*I pull the hood up and run along the pier, one hand on the rail, '
    'counting the lanterns as they go out one by one.*\n'
    'Did you bring the map?';

void main() {
  late Directory art;
  late Uint8List attachment;
  setUpAll(() async {
    await initLocalizationOnce();
    if (!_runGoldens) return;
    await loadGoldenFonts();
    art = Directory.systemTemp.createTempSync('glaze_live_chat_art');
    await paintPortrait(File('${art.path}/0.png'), 1);
    attachment = await paintAttachment();
  });
  tearDownAll(() {
    if (_runGoldens) art.deleteSync(recursive: true);
  });

  Future<void> shoot(LiveChatFixture f, String name) async {
    for (var i = 0; i < 3; i++) {
      await f.library.settle();
    }
    expect(f.tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/live_chat_$name.png'),
    );
  }

  for (final (name, size) in const [
    ('phone', Size(360, 780)),
    ('windows', Size(1440, 900)),
    ('windows_narrow', Size(800, 620)),
  ]) {
    final desktop = name != 'phone';
    final variant = TargetPlatformVariant.only(
      desktop ? TargetPlatform.windows : TargetPlatform.android,
    );
    testWidgets(
      'live chat on $name',
      (t) async {
        final f = await LiveChatFixture.create(
          t,
          avatarPath: '${art.path}/0.png',
        );
        await f.open(size: size, desktop: desktop);
        await shoot(f, name);

        if (name == 'windows_narrow') return f.library.finish();

        await f.show((s) => s.copyWith(isGenerating: true));
        await shoot(f, '${name}_streaming');
        await f.show((s) => s.copyWith(isGenerating: false));

        await f.library.tap(find.byIcon(Icons.search_rounded).last);
        await t.enterText(
          find.byWidgetPredicate(
            (w) =>
                w is EditableText &&
                w.focusNode.hasFocus &&
                find
                    .descendant(
                      of: find.byType(ChatInputBar),
                      matching: find.byWidget(w),
                    )
                    .evaluate()
                    .isEmpty,
          ),
          'harbour',
        );
        await shoot(f, '${name}_search');
        await f.library.tap(find.byIcon(Icons.close_rounded).last);

        if (!desktop) {
          await f.library.tap(find.byIcon(Icons.auto_awesome).last);
          await shoot(f, '${name}_drawer');
          await f.library.tap(find.byIcon(Icons.edit_outlined));
          await shoot(f, '${name}_drawer_editing');
          await f.library.back();
        }

        await f.page.emit('onMessageContext', [
          jsonEncode({'id': 'm6', 'isUser': false, 'content': 'Lights'}),
        ]);
        await shoot(f, '${name}_actions');
        await f.library.back();
        await f.library.tap(find.byIcon(Icons.cloud_outlined).first);
        await shoot(f, '${name}_connections');
        await f.library.back();

        await t.enterText(f.field.last, _draft);
        await f.attach(attachment);
        await t.runAsync(
          () => precacheImage(
            t.widgetList<Image>(find.byType(Image)).last.image,
            t.element(find.byType(ChatInputBar)),
          ),
        );
        await shoot(f, '${name}_draft');
        await f.library.finish();
      },
      skip: !_runGoldens,
      variant: variant,
    );
  }

  testWidgets(
    'an imported theme keeps its floating chat',
    (t) async {
      final f = await LiveChatFixture.create(
        t,
        avatarPath: '${art.path}/0.png',
      );
      await f.open();
      final theme = f.library.container.read(themeProvider.notifier);
      const imported = ThemePreset(
        id: 'imported',
        name: 'Harbour dusk',
        uiFontMode: 'system',
        chatFontMode: 'system',
        accentColor: '#7FB4FF',
        chatBgMode: 'color',
        chatBgColor: '#1C3A4A',
      );
      await t.runAsync(() async {
        await theme.importPreset(imported);
        await theme.applyPreset(imported);
      });
      await f.library.settle();
      await shoot(f, 'phone_imported');
      await f.library.finish();
    },
    skip: !_runGoldens,
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'live chat in the light theme, and at 320px with doubled text',
    (t) async {
      final f = await LiveChatFixture.create(
        t,
        name: 'The Lantern Keeper Who Never Forgot a Traveller',
        session: 'A very long conversation about a tiny boat',
        avatarPath: '${art.path}/0.png',
      );
      await f.open();
      final theme = f.library.container.read(themeProvider.notifier);
      await t.runAsync(() => theme.setThemeMode('light'));
      await t.enterText(f.field.last, 'See you at dawn.');
      await shoot(f, 'phone_light');
      await f.library.tap(find.byIcon(Icons.auto_awesome).last);
      await shoot(f, 'phone_light_drawer');
      await f.library.back();
      await t.runAsync(() => theme.setThemeMode('dark'));
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      t.view.physicalSize = const Size(320, 780);
      await shoot(f, 'phone_small_large_text');
      await f.library.tap(find.byIcon(Icons.auto_awesome).last);
      await shoot(f, 'phone_small_large_text_drawer');
      await f.library.finish();
    },
    skip: !_runGoldens,
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
