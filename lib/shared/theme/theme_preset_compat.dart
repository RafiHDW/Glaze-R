import 'dart:convert';

import 'theme_preset.dart';

/// Pre-Glaze writers omit pureBlack. Only a matching saved ID supplies it.
/// An explicit value, including null for legacy surfaces, wins.
class ThemePresetCompat {
  final Map<String, bool> _choices;

  ThemePresetCompat(Iterable<ThemePreset> presets)
    : _choices = {
        for (final preset in presets)
          if (preset.pureBlack case final bool choice) preset.id: choice,
      };

  Map<String, dynamic> merge(Map<String, dynamic> incoming) {
    final choice = _choices[incoming['id']];
    if (choice == null || incoming.containsKey('pureBlack')) return incoming;
    return {...incoming, 'pureBlack': choice};
  }

  ThemePreset decode(Map<String, dynamic> incoming) =>
      themePresetFromStoredJson(merge(incoming));

  // Preserve unknown backup fields and leave damaged rows to the normal
  // recovery path. Decoding the entire list as models would lose both.
  String restore(String raw) {
    if (_choices.isEmpty) return raw;
    final rows = jsonDecode(raw);
    if (rows is! List) return raw;
    return jsonEncode([
      for (final row in rows)
        if (row is Map<String, dynamic>) merge(row) else row,
    ]);
  }
}
