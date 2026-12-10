import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/models/preset.dart';
import 'package:glaze_flutter/features/presets/preset_entry.dart';
import 'package:glaze_flutter/features/presets/preset_sort.dart';

PresetItem _plain(String id, String name, int createdAt) =>
    PresetItem(preset: Preset(id: id, name: name, createdAt: createdAt));

List<String> _ids(List<PresetItem> items) => [for (final e in items) e.id];

void main() {
  group('sortPresetItems', () {
    final items = <PresetItem>[
      _plain('b', 'beta', 30),
      _plain('c', 'Alpha', 10),
      _plain('g', 'gamma', 20),
    ];

    test('alphabetical ignores case', () {
      final sorted = sortPresetItems(
        items,
        const PresetSortState(mode: PresetSortMode.alphabetical),
      );
      expect(_ids(sorted), ['c', 'b', 'g']);
    });

    test('date added is newest first', () {
      final sorted = sortPresetItems(
        items,
        const PresetSortState(mode: PresetSortMode.dateAdded),
      );
      expect(_ids(sorted), ['b', 'g', 'c']);
    });

    test('manual follows the stored order, unknown presets keep theirs', () {
      final sorted = sortPresetItems(
        items,
        const PresetSortState(
          mode: PresetSortMode.manual,
          manualOrder: ['normal:g'],
        ),
      );
      // The listed one leads; 'b' and 'c' stay in the order they came in.
      expect(_ids(sorted), ['g', 'b', 'c']);
    });

    test('an empty manual order leaves the incoming order untouched', () {
      final sorted = sortPresetItems(items, const PresetSortState());
      expect(_ids(sorted), ['b', 'c', 'g']);
    });

    test('a stale manual order ignores presets that no longer exist', () {
      final sorted = sortPresetItems(
        items,
        const PresetSortState(
          mode: PresetSortMode.manual,
          manualOrder: ['normal:gone', 'normal:c', 'normal:b'],
        ),
      );
      expect(_ids(sorted), ['c', 'b', 'g']);
    });
  });
}
