import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/features/character_list/character_accent_provider.dart';
import 'package:glaze_flutter/shared/theme/app_theme.dart';
import 'package:glaze_flutter/shared/theme/theme_preset.dart';
import 'package:glaze_flutter/shared/utils/color_utils.dart';

/// A picture of [background] with a square of [detail] in it.
Future<void> paint(File file, Color background, [Color? detail]) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(background, BlendMode.src);
  if (detail != null) {
    canvas.drawRect(
      const Rect.fromLTWH(60, 60, 120, 180),
      Paint()..color = detail,
    );
  }
  final image = await recorder.endRecording().toImage(240, 360);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  await file.writeAsBytes(data!.buffer.asUint8List(), flush: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('glaze_accent'));
  tearDown(() => dir.deleteSync(recursive: true));
  File file(String name) => File('${dir.path}/$name');

  testWidgets('a portrait gives its telling color', (t) async {
    await t.runAsync(() async {
      await paint(file('a.png'), const Color(0xFF202020), Colors.teal);
      final accent = await readPortraitAccent(file('a.png').path);
      expect(
        HSLColor.fromColor(accent!).hue,
        closeTo(HSLColor.fromColor(Colors.teal).hue, 12),
      );
    });
  });

  testWidgets('nothing usable gives no accent', (t) async {
    await t.runAsync(() async {
      for (final (name, color) in const [
        ('grey', Color(0xFF808080)),
        ('black', Color(0xFF000000)),
        ('white', Color(0xFFFFFFFF)),
        ('night', Color(0xFF05050C)),
        ('clear', Color(0x00000000)),
      ]) {
        await paint(file(name), color);
        expect(await readPortraitAccent(file(name).path), isNull, reason: name);
      }
      file('broken').writeAsStringSync('not an image');
      expect(await readPortraitAccent(file('broken').path), isNull);
      file('empty').writeAsStringSync('');
      expect(await readPortraitAccent(file('empty').path), isNull);
      expect(await readPortraitAccent(file('gone').path), isNull);
    });
  });

  testWidgets('a portrait is read once, and again when its file changes', (
    t,
  ) async {
    await t.runAsync(() async {
      var reads = 0;
      final cache = PortraitAccentCache(
        read: (path) {
          reads++;
          return readPortraitAccent(path);
        },
      );
      final path = file('a.png').path;
      await paint(file('a.png'), const Color(0xFF202020), Colors.teal);
      final first = await cache.accentOf(path);
      expect(await cache.accentOf(path), first);
      expect(reads, 1);

      await paint(file('a.png'), const Color(0xFF303030), Colors.deepOrange);
      file('a.png').setLastModifiedSync(DateTime(2030));
      expect(await cache.accentOf(path), isNot(first));
      expect(reads, 2);
      expect(await cache.accentOf(file('gone').path), isNull);
      expect(reads, 2);
    });
  });

  test('any accent stays readable, and only the accent moves', () {
    for (final preset in [
      kGlazeDefault,
      kGlazeDefault.copyWith(pureBlack: false),
      kGlazeDefault.copyWith(pureBlack: null),
      const ThemePreset(id: kMaterialYouPresetId, name: 'Material You'),
    ]) {
      for (final isDark in [true, false]) {
        final own = AppTheme.colorSchemeFor(preset, isDark: isDark);
        for (var hue = 0; hue < 360; hue += 20) {
          for (final lightness in [0.12, 0.35, 0.6, 0.92]) {
            final scheme = AppTheme.colorSchemeFor(
              preset,
              isDark: isDark,
              accent: HSLColor.fromAHSL(
                1,
                hue.toDouble(),
                0.8,
                lightness,
              ).toColor(),
            );
            final reason = '${preset.name} dark=$isDark $hue/$lightness';
            for (final surface in [
              scheme.surface,
              scheme.surfaceContainer,
              scheme.surfaceContainerLow,
            ]) {
              expect(
                contrastRatio(scheme.primary, surface),
                greaterThanOrEqualTo(4.5),
                reason: reason,
              );
            }
            expect(
              contrastRatio(scheme.onPrimary, scheme.primary),
              greaterThanOrEqualTo(4.5),
              reason: reason,
            );
            expect(
              contrastRatio(scheme.onPrimaryContainer, scheme.primaryContainer),
              greaterThanOrEqualTo(4.5),
              reason: reason,
            );
            expect(
              (
                scheme.surface,
                scheme.surfaceContainer,
                scheme.surfaceContainerLow,
                scheme.surfaceContainerHighest,
                scheme.onSurface,
                scheme.onSurfaceVariant,
                scheme.outlineVariant,
                scheme.error,
                scheme.onError,
                scheme.errorContainer,
              ),
              (
                own.surface,
                own.surfaceContainer,
                own.surfaceContainerLow,
                own.surfaceContainerHighest,
                own.onSurface,
                own.onSurfaceVariant,
                own.outlineVariant,
                own.error,
                own.onError,
                own.errorContainer,
              ),
              reason: reason,
            );
          }
        }
      }
    }
  });

  test('an imported theme ignores the accent', () {
    const imported = ThemePreset(id: 'x', name: 'X', accentColor: '#7FB4FF');
    expect(
      AppTheme.colorSchemeFor(imported, isDark: true, accent: Colors.teal),
      AppTheme.colorSchemeFor(imported, isDark: true),
    );
  });
}
