import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/shared/theme/theme_preset.dart';
import 'package:glaze_flutter/shared/theme/theme_preset_compat.dart';

import 'stale_sync_harness.dart';

void main() {
  for (final choice in [false, true]) {
    test('pre-K1 push keeps $choice while applying theme edits', () async {
      final cloud = SharedFakeCloud();
      final a = await seededDevice(cloud);
      final custom = kGlazeDefault.copyWith(id: 'mine', pureBlack: !choice);
      a.themes.data = [kGlazeDefault.copyWith(pureBlack: choice), custom];
      await a.push();
      final old = await syncedPeer('old', cloud);
      old.themes.data = [
        custom.copyWith(pureBlack: null, name: 'Edited'),
        kGlazeDefault.copyWith(pureBlack: null, accentColor: '#123456'),
        const ThemePreset(id: 'new', name: 'Imported'),
      ];
      await old.push();
      expect(await a.pull(), isEmpty);
      expect(a.themes.data.first.name, 'Edited');
      expect(a.themes.data.first.pureBlack, !choice);
      final current = a.themes.data[1];
      expect(current.pureBlack, choice);
      expect(current.usesGlazePalette, isTrue);
      expect(current.accentColor, '#123456');
      expect(a.themes.data.last.pureBlack, isNull);
      expect(await a.fullSync(), isEmpty);
      expect(a.themes.data[1].pureBlack, choice);

      old.themes.data[1] = current.copyWith(pureBlack: !choice);
      await old.push();
      expect(await a.pull(), isEmpty);
      expect(a.themes.data[1].pureBlack, !choice);
    });
  }

  test('explicit null selects legacy surfaces', () {
    final compat = ThemePresetCompat([kGlazeDefault]);
    expect(
      compat.decode({...kGlazeDefault.toJson(), 'pureBlack': null}).pureBlack,
      isNull,
    );
  });
}
