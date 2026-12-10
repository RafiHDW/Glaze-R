import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/chat/chrome/chrome_json.dart';
import 'package:glaze_flutter/features/settings/theme_preset_screen.dart';
import 'package:glaze_flutter/shared/theme/app_colors.dart';
import 'package:glaze_flutter/shared/theme/app_theme.dart';
import 'package:glaze_flutter/shared/theme/theme_preset.dart';
import 'package:glaze_flutter/shared/utils/color_utils.dart';
import 'package:glaze_flutter/shared/widgets/glass_surface.dart';
import 'package:glaze_flutter/shared/widgets/glaze_action_button.dart';
import 'package:glaze_flutter/shared/widgets/noise_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _defaultPreset = ThemePreset(id: 'default', name: 'Default');

void main() {
  test('Light and Dark keep text legible across selectable accents', () {
    for (final dark in [false, true]) {
      for (final accent in [
        ...kAccentSwatches,
        '#000000',
        '#FFFFFF',
        '#777777',
        '#0018FF',
        '#FF00FF',
        '#FFFF00',
        '#01020304',
      ]) {
        final preset = _defaultPreset.copyWith(accentColor: accent);
        final theme = dark ? AppTheme.dark(preset) : AppTheme.light(preset);
        final scheme = theme.colorScheme;
        final chat = theme.extension<GlazeColors>()!;
        final pairs = <(Color, Color)>[
          for (final fill in [
            scheme.surface,
            scheme.surfaceContainer,
            scheme.surfaceContainerHighest,
          ]) ...[
            (scheme.onSurface, fill),
            (scheme.onSurfaceVariant, fill),
            (scheme.primary, fill),
            (scheme.error, fill),
            (theme.textTheme.bodyMedium!.color!, fill),
          ],
          (scheme.onPrimary, scheme.primary),
          (scheme.onPrimaryContainer, scheme.primaryContainer),
          (scheme.onError, scheme.error),
          (chat.userText!, chat.userBubble),
          (chat.charText!, chat.charBubble),
          (chat.charQuote!, chat.charBubble),
          (chat.charItalic!, chat.charBubble),
        ];
        for (final (foreground, background) in pairs) {
          expect(
            contrastRatio(foreground, background),
            greaterThanOrEqualTo(4.5),
            reason: '$accent, ${scheme.brightness}: $foreground on $background',
          );
        }
        expect(scheme.primary.a, 1);
        expect(preset.accentColor, accent);
        expect(scheme, AppTheme.colorSchemeFor(preset, isDark: dark));
      }
    }
  });

  test('Material You keeps the system accent on solid surfaces', () {
    const preset = ThemePreset(id: kMaterialYouPresetId, name: 'Material You');
    final system = ColorScheme.fromSeed(seedColor: Colors.teal);
    final scheme = AppTheme.light(preset, dynamicScheme: system).colorScheme;
    expect(scheme.primary, system.primary);
    expect(scheme.secondary, system.secondary);
    expect(scheme.surface, isNot(scheme.surfaceContainer));
    expect(
      contrastRatio(scheme.primary, scheme.surfaceContainerHighest),
      greaterThanOrEqualTo(4.5),
    );
    expect(preset.surfaceOpacity, 1);
    expect(preset.surfaceBlur, 0);
    expect(preset.backgroundNoiseOpacity, 0);
  });

  testWidgets('shared cards and WebView chrome draw a solid preset', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    late Map<String, Object?> chrome;
    var taps = 0;
    final theme = AppTheme.dark(_defaultPreset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (context) {
                chrome = chromeTheme(
                  context,
                  _defaultPreset,
                  batterySaver: false,
                  desktop: false,
                );
                return Center(
                  child: GlazeActionButton(
                    icon: Icons.check,
                    label: 'Apply',
                    tone: GlazeActionTone.primary,
                    onTap: () => taps++,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(NoiseOverlay), findsNothing);
    expect(chrome['blur'], false);
    expect(chrome['noiseOpacity'], 0);
    expect((chrome['fillHeader']! as List<num>).last, 1);
    expect((chrome['fillSurface']! as List<num>).last, 1);
    expect(
      tester.getSize(find.byType(GlassSurface)).height,
      greaterThanOrEqualTo(48),
    );
    final fill = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(GlassSurface),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect((fill.decoration as BoxDecoration).color, theme.colorScheme.primary);
    await tester.tap(find.text('Apply'));
    expect(taps, 1);
  });
}
