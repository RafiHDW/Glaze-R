import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/shared/widgets/glaze_logo.dart';

typedef _Placement = ({double x, double y, double scale});

_Placement _tilePlacement(String svg) {
  final match = RegExp(
    r'translate\(([\d.]+) ([\d.]+)\) scale\(([\d.]+)\)',
  ).firstMatch(svg)!;
  return (
    x: double.parse(match[1]!),
    y: double.parse(match[2]!),
    scale: double.parse(match[3]!),
  );
}

_Placement _androidPlacement(String xml) {
  double attribute(String name) =>
      double.parse(RegExp('android:$name="([\\d.]+)"').firstMatch(xml)![1]!);
  return (
    x: attribute('translateX'),
    y: attribute('translateY'),
    scale: attribute('scaleX'),
  );
}

void main() {
  final tile = _tilePlacement(
    File('assets/logos/gokko.svg').readAsStringSync(),
  );

  test('the in-app logo is placed like the approved icon tile', () {
    expect(_tilePlacement(glazeFilledLogoSvg), tile);
  });

  for (final layer in ['foreground', 'monochrome']) {
    test('the Android $layer layer keeps the approved centring', () {
      final xml = File(
        'android/app/src/main/res/drawable/ic_launcher_$layer.xml',
      ).readAsStringSync();
      final icon = _androidPlacement(xml);
      final shrink = icon.scale / tile.scale;

      // Same offset from the centre as on the 200-unit tile, only smaller.
      expect(icon.x - 54, closeTo((tile.x - 100) * shrink, 0.01));
      expect(icon.y - 54, closeTo((tile.y - 100) * shrink, 0.01));

      // Launchers may crop the 108dp layer to a circle of 36dp radius.
      var reach = 0.0;
      for (final path in RegExp('pathData="([^"]+)"').allMatches(xml)) {
        final numbers = RegExp(
          r'-?\d+(?:\.\d+)?',
        ).allMatches(path[1]!).map((n) => double.parse(n[0]!)).toList();
        for (var i = 0; i < numbers.length; i += 2) {
          final dx = numbers[i] * icon.scale + icon.x - 54;
          final dy = numbers[i + 1] * icon.scale + icon.y - 54;
          reach = math.max(reach, math.sqrt(dx * dx + dy * dy));
        }
      }
      expect(reach, inInclusiveRange(30, 36));
    });
  }
}
