import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/state/preset_sort.dart';
import '../../shared/theme/theme_preset.dart';

/// Save ordering separately from chat and API presets.
final themePresetSortProvider =
    AsyncNotifierProvider<PresetSortNotifier, PresetSortState>(
      () => PresetSortNotifier(
        modeKey: 'themePresetListSortMode',
        orderKey: 'themePresetListManualOrder',
      ),
    );

/// Text a theme is sorted by.
String themePresetSortName(ThemePreset preset) => preset.name;

/// Both imports and local copies carry a creation timestamp. Older and
/// built-in presets retain their original order when no timestamp exists.
int themePresetCreatedAt(ThemePreset preset) {
  final id = preset.id;
  if (!id.startsWith('custom_') && !id.startsWith('imported_')) return 0;
  return int.tryParse(id.substring(id.indexOf('_') + 1)) ?? 0;
}

List<ThemePreset> sortThemePresets(
  List<ThemePreset> presets,
  PresetSortState state,
) => sortPresetItems(
  presets,
  state,
  idOf: (p) => p.id,
  nameOf: themePresetSortName,
  createdAtOf: themePresetCreatedAt,
);
