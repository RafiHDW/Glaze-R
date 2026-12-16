import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/services/backup/backup_sync_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Desktop channels share one preferences file but not a database or a cloud
/// folder, so one channel's sync history must never reach another's sync.
void main() {
  const history = {
    'gz_sync_manifest_v2': '{"characters/a.json":1}',
    'gz_sync_deleted_entries': '["characters/b.json"]',
    'gz_sync_last': 42,
  };
  const deviceId = {'gz_sync_device_id': 'device-1'};

  Future<SharedPreferences> start(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  void expectHistory(SharedPreferences prefs, {required bool kept}) {
    for (final key in history.keys) {
      expect(prefs.containsKey(key), kept, reason: key);
    }
    expect(prefs.getString('gz_sync_device_id'), 'device-1');
  }

  test('history the same channel wrote is kept', () async {
    final prefs = await start({
      ...history,
      ...deviceId,
      BackupSyncHistory.ownerKey: 'Glaze-R-nightly',
    });
    await BackupSyncHistory.claimForChannel(
      owner: 'Glaze-R-nightly',
      stable: false,
      sharedAcrossChannels: true,
    );
    expectHistory(prefs, kept: true);
  });

  test('history another channel wrote is dropped and the owner moves', () async {
    final prefs = await start({
      ...history,
      ...deviceId,
      BackupSyncHistory.ownerKey: 'Glaze-R-nightly',
    });
    await BackupSyncHistory.claimForChannel(
      owner: 'Glaze-R',
      stable: true,
      sharedAcrossChannels: true,
    );
    expectHistory(prefs, kept: false);
    expect(prefs.getString(BackupSyncHistory.ownerKey), 'Glaze-R');
  });

  test('stable keeps unowned history it has always used', () async {
    final prefs = await start({...history, ...deviceId});
    await BackupSyncHistory.claimForChannel(
      owner: 'Glaze-R',
      stable: true,
      sharedAcrossChannels: true,
    );
    expectHistory(prefs, kept: true);
    expect(prefs.getString(BackupSyncHistory.ownerKey), 'Glaze-R');
  });

  test('nightly on desktop drops unowned history it cannot place', () async {
    final prefs = await start({...history, ...deviceId});
    await BackupSyncHistory.claimForChannel(
      owner: 'Glaze-R-nightly',
      stable: false,
      sharedAcrossChannels: true,
    );
    expectHistory(prefs, kept: false);
    expect(prefs.getString(BackupSyncHistory.ownerKey), 'Glaze-R-nightly');
  });

  test('nightly on a phone keeps its own sandboxed history', () async {
    final prefs = await start({...history, ...deviceId});
    await BackupSyncHistory.claimForChannel(
      owner: 'Glaze-R-nightly',
      stable: false,
      sharedAcrossChannels: false,
    );
    expectHistory(prefs, kept: true);
  });

  test('the owner stays on the device, out of backups and restores', () {
    expect(BackupSyncHistory.deviceLocal(BackupSyncHistory.ownerKey), isTrue);
  });
}
