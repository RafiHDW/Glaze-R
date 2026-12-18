import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/settings/chat_customize_screen.dart';
import 'package:glaze_flutter/features/settings/widgets/chat_layout_picker.dart';
import 'package:glaze_flutter/shared/theme/theme_provider.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('background and layout are kept in the theme in use', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ChatCustomizeScreen())),
    );
    await t.pumpAndSettle();
    final container = ProviderScope.containerOf(
      t.element(find.byType(ChatCustomizeScreen)),
    );
    preset() => container.read(themeProvider).activePreset;

    // Nothing to blur or dim without a picture.
    expect(find.text('chat_bg_blur'), findsNothing);

    await t.tap(find.text('theme_chat_bg_color').first);
    await t.pumpAndSettle();
    expect(preset().chatBgMode, 'color');
    expect(preset().chatBgColor, isNotNull);
    expect(find.text('chat_bg_blur'), findsNothing);

    await t.tap(find.text('chat_bg_character'));
    await t.pumpAndSettle();
    expect(preset().chatBgMode, 'avatar');
    expect(find.text('chat_bg_blur'), findsOneWidget);
    expect(find.text('chat_bg_dim'), findsOneWidget);

    for (final layout in kChatLayouts.reversed) {
      final card = find.text('layout_$layout');
      await t.ensureVisible(card);
      await t.tap(card);
      await t.pumpAndSettle();
      expect(preset().chatLayout, layout);
    }
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 1));
  });

  test('a background photo is shrunk, and a broken one refused', () {
    final photo = img.encodePng(img.Image(width: 3000, height: 1500));
    final stored = encodeChatBackground(photo)!;
    expect(stored, startsWith('data:image/jpeg;base64,'));
    final back = img.decodeJpg(base64Decode(stored.split(',').last))!;
    expect((back.width, back.height), (1920, 960));
    expect(encodeChatBackground(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
