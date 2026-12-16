import 'package:shared_preferences/shared_preferences.dart';

/// A restore replaces local data, not the cloud versions this installation
/// has acknowledged. Reusing either history can authorize a silent overwrite.
abstract final class BackupSyncHistory {
  static const _history = {
    'gz_sync_manifest_v2',
    'gz_sync_deleted_entries',
    'gz_sync_pending_pull_manifest',
    'gz_sync_own_publication_paths',
    'gz_sync_last',
    'gz_sync_folder_scopes_v1',
    'gz_sync_theme_folders_v1',
    'gz_sync_theme_folders_v1_mirror',
  };

  static bool deviceLocal(String key) =>
      key == 'gz_sync_device_id' || _history.contains(key);

  // Run before the first database change so a partial restore is safe too.
  // Retain this installation's ID and the separate credential policy.
  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in _history) {
      if (prefs.containsKey(key) && !await prefs.remove(key)) {
        throw StateError('Could not reset sync history before restore');
      }
    }
  }
}
