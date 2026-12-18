import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/chat/chrome/chrome_json.dart';
import 'package:glaze_flutter/shared/theme/app_colors.dart';
import 'package:glaze_flutter/shared/theme/app_theme.dart';
import 'package:glaze_flutter/shared/theme/messenger_palette.dart';
import 'package:glaze_flutter/shared/theme/surface_colors.dart';
import 'package:glaze_flutter/shared/theme/theme_font_provider.dart';
import 'package:glaze_flutter/shared/theme/theme_preset.dart';
import 'package:glaze_flutter/shared/theme/theme_provider.dart';
import 'package:glaze_flutter/shared/theme/ui_scale.dart';
import 'package:glaze_flutter/shared/utils/color_utils.dart';
import 'package:glaze_flutter/shared/widgets/glass_surface.dart';
import 'package:glaze_flutter/shared/widgets/glaze_action_button.dart';
import 'package:glaze_flutter/shared/widgets/menu_group.dart';
import 'package:glaze_flutter/shared/widgets/noise_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _defaultPreset = ThemePreset(id: 'default', name: 'Default');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Glaze uses the bundled Neue Montreal faces and editorial type scale',
    () async {
      final manifest =
          jsonDecode(await rootBundle.loadString('FontManifest.json'))
              as List<dynamic>;
      final families = manifest.cast<Map<String, dynamic>>();
      expect(
        families.map((entry) => entry['family']),
        contains(kInterFontFamily),
      );
      final glaze = families.singleWhere(
        (entry) => entry['family'] == kNeueMontrealFontFamily,
      );
      final faces = (glaze['fonts'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(faces, hasLength(8));
      for (final weight in [300, 400, 500, 700]) {
        for (final style in ['normal', 'italic']) {
          final face = faces.singleWhere(
            (entry) =>
                entry['weight'] == weight &&
                (entry['style'] ?? 'normal') == style,
          );
          final bytes = await rootBundle.load(face['asset'] as String);
          expect(bytes.getUint32(0), 0x4F54544F, reason: '$weight $style OTF');
        }
      }

      final text = AppTheme.dark(_defaultPreset).textTheme;
      expect(text.bodyMedium!.fontFamily, kNeueMontrealFontFamily);
      expect(text.bodyMedium!.fontFamilyFallback, [kInterFontFamily]);
      expect(text.displayLarge!.color, Colors.white);
      expect(
        text.displayLarge!.letterSpacing,
        closeTo(text.displayLarge!.fontSize! * -0.035, 0.001),
      );
      expect(
        text.titleMedium!.letterSpacing,
        closeTo(text.titleMedium!.fontSize! * -0.025, 0.001),
      );
      expect(text.labelSmall!.fontSize, 10);
      expect(text.labelSmall!.letterSpacing, 1.2);
      expect(text.labelSmall!.fontWeight, FontWeight.w700);
      final system = AppTheme.light(
        _defaultPreset.copyWith(uiFontMode: 'system'),
      );
      expect(
        system.textTheme.bodyMedium!.fontFamily,
        isNot(kNeueMontrealFontFamily),
      );
    },
  );

  test(
    'fresh UI uses system type and saved Neue Montreal honors the override',
    () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(uiFontFamilyProvider).value, isNull);
      final notifier = container.read(themeProvider.notifier);
      await notifier.flushPersistence();
      await notifier.updatePreset(_defaultPreset);
      expect(
        container.read(uiFontFamilyProvider).value,
        kNeueMontrealFontFamily,
      );
      container.read(themeProvider.notifier).setIgnoreCustomFont(true);
      expect(container.read(uiFontFamilyProvider).value, isNull);
    },
  );

  test(
    'chat follows an embedded UI font but honors an independent message face',
    () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(themeProvider.notifier);
      await notifier.flushPersistence();
      final bytes = await rootBundle.load('assets/fonts/InterVariable.ttf');
      final data =
          'data:font/ttf;base64,${base64Encode(bytes.buffer.asUint8List())}';
      final preset = kGlazeDefault.copyWith(
        uiFontMode: 'custom',
        customFont: data,
        customFontName: 'SavedUI',
        chatFontMode: 'ui',
        chatFont: data,
        chatFontName: 'SavedChat',
      );
      Future<String?> resolved(Provider<AsyncValue<String?>> provider) async {
        final ready = Completer<String?>();
        final listener = container.listen(provider, (_, next) {
          if (ready.isCompleted || next.isLoading) return;
          if (next.hasError) {
            ready.completeError(next.error!);
          } else {
            ready.complete(next.value);
          }
        }, fireImmediately: true);
        try {
          return await ready.future.timeout(const Duration(seconds: 5));
        } finally {
          listener.close();
        }
      }

      await notifier.updatePreset(preset);
      await notifier.reload();
      expect(await resolved(uiFontFamilyProvider), 'SavedUI');
      expect(await resolved(chatFontFamilyProvider), 'SavedUI');
      await notifier.updatePreset(preset.copyWith(chatFontMode: 'custom'));
      await notifier.reload();
      expect(await resolved(uiFontFamilyProvider), 'SavedUI');
      expect(await resolved(chatFontFamilyProvider), 'SavedChat');
    },
  );

  test('Glaze resolves its own material roles and accessible fills', () {
    final black = AppTheme.dark(kGlazeDefault);
    final cs = black.colorScheme;
    expect(cs.surface, Colors.black);
    expect(cs.surfaceContainer, const Color(0xFF0D0C0A));
    expect(cs.surfaceContainerLow, const Color(0xFF191612));
    expect(cs.onSurface, const Color(0xFFF2EDE8));
    expect(cs.onSurfaceVariant, const Color(0xFFBDB6AC));
    expect(cs.outlineVariant, const Color(0xFF262320));
    expect(cs.primaryContainer, const Color(0xFF603D0D));
    expect(cs.primary, const Color(0xFFF2B544));
    final cta = black.extension<GlazeSurfaceColors>()!;
    expect(cta.ctaPrimaryBg, cs.primary);
    expect(cta.ctaPrimaryFg, const Color(0xFF1A1300));
    expect(black.textTheme.labelSmall!.fontSize, greaterThan(10));
    expect(black.textTheme.titleMedium!.fontWeight, FontWeight.w500);
    final charcoal = kGlazeDefault.copyWith(pureBlack: false);
    final off = AppTheme.dark(charcoal).colorScheme;
    expect(off.surface, const Color(0xFF151311));
    expect(off.surfaceContainer, const Color(0xFF211E1A));
    expect(
      AppTheme.light(charcoal).colorScheme,
      AppTheme.light(kGlazeDefault).colorScheme,
    );
    for (final scheme in [cs, off, AppTheme.light(kGlazeDefault).colorScheme]) {
      for (final fill in [
        scheme.surface,
        scheme.surfaceContainer,
        scheme.surfaceContainerLow,
      ]) {
        for (final ink in [
          scheme.primary,
          scheme.onSurface,
          scheme.onSurfaceVariant,
          scheme.error,
        ]) {
          expect(contrastRatio(ink, fill), greaterThanOrEqualTo(4.5));
        }
      }
      expect(
        contrastRatio(scheme.onPrimary, scheme.primary),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('v2 surface colors and radii resolve in both modes', () {
    final dark = AppTheme.dark(_defaultPreset);
    final colors = dark.extension<GlazeSurfaceColors>()!;
    expect(colors.canvas, const Color(0xFF040607));
    expect(colors.elevatedSurface, const Color(0xFF0B0E11));
    expect(dark.colorScheme.surfaceContainer, const Color(0xFF111519));
    expect(dark.colorScheme.onSurface, const Color(0xFFF4F4F5));
    expect(dark.colorScheme.onSurfaceVariant, const Color(0xFF98A2B3));
    expect(colors.glassPillBg, const Color(0xFF0F1214));
    expect(colors.hairlineBorder.a, closeTo(0.10, 0.001));
    expect(colors.activeHairlineBorder.a, closeTo(0.20, 0.001));
    expect(colors.quietHairlineBorder.a, closeTo(0.07, 0.001));
    expect(colors.specularHighlight.a, closeTo(0.12, 0.001));
    expect(colors.ctaPrimaryBg, Colors.white);
    expect(colors.ctaPrimaryFg, const Color(0xFF09090B));

    final light = AppTheme.light(
      _defaultPreset,
    ).extension<GlazeSurfaceColors>()!;
    expect(light.canvas.computeLuminance(), greaterThan(0.9));
    expect(light.glassPillBg.a, 1);
    for (final surfaces in [colors, light]) {
      expect(
        contrastRatio(surfaces.ctaPrimaryFg, surfaces.ctaPrimaryBg),
        greaterThanOrEqualTo(4.5),
      );
    }
    final imported = _defaultPreset.copyWith(id: 'glass', elementOpacity: 0.6);
    final glass = AppTheme.dark(imported).extension<GlazeSurfaceColors>()!;
    expect(glass.glassPillBg, colors.glassPillBg.withValues(alpha: 0.6));
    expect(
      colors.lerp(light, 0.5).canvas,
      Color.lerp(colors.canvas, light.canvas, 0.5),
    );

    final scale = dark.extension<GlazeUiScale>()!;
    expect(scale.radius(kGlazeControlRadius), 10);
    expect(scale.radius(kGlazeCardRadius), 16);
    expect(scale.radius(kGlazeSheetRadius), 22);
    expect(scale.radius(kGlazePillRadius), 999);
    expect(scale.copyWith(cornerScale: 0).radius(kGlazePillRadius), 0);
    expect(scale.copyWith(avatarRoundness: 0.5).avatarRadius(40), 10);
  });

  test('the accent picker offers the six starters, true to their color', () {
    expect(kStarterAccents.keys, [
      kGlazeAmberHex,
      '#4CC3BD',
      '#FF8FAB',
      '#A9CB86',
      '#EE5A43',
      '#FFFFFF',
    ]);
    for (final hex in kStarterAccents.keys) {
      for (final dark in [true, false]) {
        final preset = kGlazeDefault.copyWith(accentColor: hex);
        final scheme = AppTheme.colorSchemeFor(preset, isDark: dark);
        // White would vanish on light surfaces, so Mono turns to ink there.
        final fill = hex == '#FFFFFF' && !dark
            ? const Color(0xFF191A1E)
            : preset.accent;
        expect(scheme.primaryFixed, fill, reason: '$hex dark=$dark');
        expect(
          contrastRatio(scheme.onPrimaryFixed, fill),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });

  test('Material You is the Default theme in the system accent', () {
    const material = ThemePreset(
      id: kMaterialYouPresetId,
      name: 'Material You',
    );
    final system = ColorScheme.fromSeed(
      seedColor: Colors.teal,
      brightness: Brightness.dark,
    );
    final theme = AppTheme.dark(material, dynamicScheme: system);
    final own = AppTheme.dark(kGlazeDefault);
    final surfaces = theme.extension<GlazeSurfaceColors>()!;
    expect(theme.colorScheme.primary, system.primary);
    for (final pick in <Color Function(ColorScheme)>[
      (s) => s.surface,
      (s) => s.surfaceContainer,
      (s) => s.surfaceContainerHighest,
      (s) => s.onSurface,
      (s) => s.onSurfaceVariant,
      (s) => s.outlineVariant,
    ]) {
      expect(pick(theme.colorScheme), pick(own.colorScheme));
    }
    expect(surfaces.usesGlazePalette, isTrue);
    expect(surfaces.ctaPrimaryBg, theme.colorScheme.primaryFixed);
  });

  test('Light and Dark keep text legible across selectable accents', () {
    for (final dark in [false, true]) {
      for (final accent in [
        ...kStarterAccents.keys,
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
    final surface = tester.widget<GlassSurface>(find.byType(GlassSurface));
    expect(surface.borderRadius, BorderRadius.circular(999));
    expect(surface.style, GlassSurfaceStyle.primaryPill);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == Colors.white,
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.text('Apply')).style!.color,
      const Color(0xFF09090B),
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Apply')));
    await tester.pumpAndSettle();
    final hover = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(GlassSurface),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect(hover.curve, const Cubic(0.16, 1, 0.3, 1));
    expect(
      (hover.decoration! as BoxDecoration).color,
      theme.extension<GlazeSurfaceColors>()!.accentHover.withValues(
        alpha: 0.14,
      ),
    );
    await tester.tap(find.text('Apply'));
    expect(taps, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 2);
  });

  testWidgets(
    'quiet groups draw no rules and icon pills no backdrop filters',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final theme = AppTheme.dark(_defaultPreset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Column(
                children: [
                  GlazeActionButton.iconOnly(
                    icon: Icons.add,
                    label: 'Add',
                    onTap: () {},
                  ),
                  const MenuGroup(
                    style: MenuGroupStyle.quiet,
                    items: [Text('First'), Text('Second')],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final pill = find.byType(GlassSurface);
      expect(tester.getSize(pill), const Size(40, 40));
      expect(tester.widget<GlassSurface>(pill).style, GlassSurfaceStyle.pill);
      expect(find.byTooltip('Add'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);

      expect(
        find.descendant(
          of: find.byType(MenuGroup),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).border != null,
          ),
        ),
        findsNothing,
      );
    },
  );
}
