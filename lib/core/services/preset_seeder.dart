import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/presets/preset_list_provider.dart';
import '../application/sync_repo_interfaces.dart';
import '../state/active_selection_provider.dart';
import '../state/db_provider.dart';
import '../state/shared_prefs_provider.dart';

/// IDs of the built-in presets that upstream Glaze used to auto-seed on first
/// run (Shino, Fawnie v3, MicroCot, Renri, NoriMyn).
const legacyBuiltInPresetIds = <String>{
  'default_shino',
  'default_fawnie',
  'default_microcot',
  'default_renri',
  'default_norimyn',
};

const _clearedKey = 'builtInPresetsCleared_v1';
const _presetOrderKey = 'presetOrder';

/// One-time cleanup that removes any legacy built-in presets left in the local
/// database from earlier runs, without touching user-created or imported
/// presets. Fresh installs start with an empty preset library.
Future<void> clearLegacyBuiltInPresets(WidgetRef ref) async {
  final prefs = await ref.read(sharedPreferencesProvider.future);
  var wrote = false;
  try {
    await purgeLegacyBuiltInPresets(
      prefs: prefs,
      repo: ref.read(presetRepoProvider),
      onWrite: () => wrote = true,
    );
    final activeId = ref.read(activePresetIdProvider);
    if (activeId != null && legacyBuiltInPresetIds.contains(activeId)) {
      ref.read(activePresetIdProvider.notifier).state = null;
    }
  } finally {
    if (wrote) ref.invalidate(presetListProvider);
  }
}

/// The body of [clearLegacyBuiltInPresets], without Riverpod.
@visibleForTesting
Future<void> purgeLegacyBuiltInPresets({
  required SharedPreferences prefs,
  required SyncPresetStore repo,
  void Function()? onWrite,
}) async {
  if (prefs.getBool(_clearedKey) == true) return;

  for (final id in legacyBuiltInPresetIds) {
    final existing = await repo.getById(id);
    if (existing != null) {
      await repo.delete(id);
      onWrite?.call();
    }
  }

  final activeId = prefs.getString('activePresetId');
  if (activeId != null && legacyBuiltInPresetIds.contains(activeId)) {
    await prefs.remove('activePresetId');
  }

  final rawOrder = prefs.getString(_presetOrderKey);
  if (rawOrder != null) {
    try {
      final order = (jsonDecode(rawOrder) as List).cast<String>();
      final filtered = order
          .where((id) => !legacyBuiltInPresetIds.contains(id))
          .toList();
      if (filtered.length != order.length) {
        await prefs.setString(_presetOrderKey, jsonEncode(filtered));
      }
    } catch (_) {
      // Leave unreadable order alone.
    }
  }

  await prefs.setBool(_clearedKey, true);
}
