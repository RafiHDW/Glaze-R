import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'sync_serialization.dart';

/// Fingerprints of the cloud files this device last synced, per entry.
///
/// A push uploads the entry files first and the manifest last. If the
/// manifest upload fails, the cloud holds a file the manifest does not
/// describe: the listed hash still names the old version. A device whose
/// base is that old version would see "cloud unchanged" and replace the new
/// file unseen. So before an upload or a pull replaces a cloud file the
/// manifest calls unchanged, the engine compares the file with the
/// fingerprint of the version it synced, and treats a different file as a
/// change made elsewhere.
///
/// A fingerprint belongs to one manifest hash: it is used only while the
/// base still has that hash, so a stale record never decides anything.
/// Entries without a record (synced by an older build) cannot be checked
/// and behave as before. Local state only: nothing here is uploaded.
abstract final class SyncPayloadDigests {
  static const prefsKey = 'gz_sync_payload_digests_v1';

  /// Prefix lengths kept per record: enough to tell versions of one entry
  /// apart, small enough for a large library.
  static const _hashChars = 16;
  static const _digestChars = 32;

  /// Fingerprint of a decoded payload. Both sides of a comparison go
  /// through the same JSON encoding, so the uploaded map and the same file
  /// read back give the same value.
  static String of(Map<String, dynamic> payload) =>
      SyncSerialization.computeSyncHash(payload).substring(0, _digestChars);

  /// The fingerprint of the file for [key] while the manifest listed
  /// [manifestHash], if this device recorded it.
  static String? recall(
    SharedPreferences prefs,
    String key,
    String manifestHash,
  ) {
    final record = _read(prefs)[key];
    if (record == null || record.length != 2) return null;
    return record[0] == _short(manifestHash) ? record[1] : null;
  }

  /// Stores [records] (entry key → manifest hash and fingerprint), drops
  /// [forget], and keeps only the keys in [retain] when given.
  static Future<void> update(
    SharedPreferences prefs, {
    Map<String, ({String hash, String digest})> records = const {},
    Iterable<String> forget = const [],
    Set<String>? retain,
  }) async {
    if (records.isEmpty && forget.isEmpty && retain == null) return;
    final memo = _read(prefs);
    for (final key in forget) {
      memo.remove(key);
    }
    for (final r in records.entries) {
      memo[r.key] = [_short(r.value.hash), r.value.digest];
    }
    if (retain != null) memo.removeWhere((key, _) => !retain.contains(key));
    await prefs.setString(prefsKey, jsonEncode(memo));
  }

  static String _short(String hash) =>
      hash.length <= _hashChars ? hash : hash.substring(0, _hashChars);

  static Map<String, List<String>> _read(SharedPreferences prefs) {
    final raw = prefs.getString(prefsKey);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return {
        for (final e in decoded.entries)
          if (e.key is String && e.value is List)
            e.key as String: [
              for (final v in e.value as List)
                if (v is String) v,
            ],
      };
    } on FormatException {
      return {};
    }
  }
}
