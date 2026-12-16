import 'dart:math';

import '../sync_models.dart';
import 'sync_serialization.dart';

/// Write-ahead notice of one push: what it is about to change in the cloud.
///
/// A push uploads entry files first and the manifest last. If it stops in
/// between, the files hold versions the manifest does not list, and a device
/// that trusts the manifest would replace, delete or unlist them unseen. So a
/// push first uploads this notice (one small file per push under
/// [folder]), then the files, then the manifest, and removes the notice last.
///
/// Every device reads the notices left behind and checks each announced file
/// against its fingerprint ([SyncPublicationView.reconcile]). A file that
/// matches is what the notice says, whatever the manifest lists; a file that
/// does not was never replaced (or was replaced again since), so the listed
/// entry stands. No device needs a record of its own for this, and the
/// device that stopped never has to come back.
///
/// Older builds neither write nor read notices.
class SyncPublication {
  static const folder = '$cloudBase/pending';
  static const version = 1;

  /// After a push publishes its manifest (which lists every verified change
  /// it read), notices of other devices older than this are removed. Younger
  /// ones may belong to a push still uploading and stay.
  static const abandonAfter = Duration(hours: 1);

  final String deviceId;
  final int createdAt;
  final Map<String, SyncPublicationChange> changes;

  const SyncPublication({
    required this.deviceId,
    required this.createdAt,
    required this.changes,
  });

  /// One file per push: a copied app data folder shares the device ID, and
  /// its notices must not replace each other.
  static String pathFor(String deviceId, int createdAt) {
    final random = Random.secure();
    final nonce = List.generate(4, (_) => random.nextInt(1 << 30)).join('-');
    return '$folder/$deviceId-$createdAt-$nonce.json';
  }

  /// Fingerprint of a payload as uploaded. The uploaded JSON and the same
  /// file decoded give the same value.
  static String fingerprint(Map<String, dynamic> payload) =>
      SyncSerialization.computeSyncHash(payload).substring(0, 32);

  Map<String, dynamic> toJson() {
    final encoded = {for (final c in changes.entries) c.key: c.value.toJson()};
    return {
      'version': version,
      'deviceId': deviceId,
      'createdAt': createdAt,
      'changes': encoded,
      'changesHash': SyncSerialization.computeSyncHash(encoded),
    };
  }

  /// Null for anything this build cannot read.
  static SyncPublication? tryParse(Object? json) {
    if (json is! Map) return null;
    final changes = json['changes'];
    final deviceId = json['deviceId'];
    final createdAt = json['createdAt'];
    if (json['version'] != version ||
        changes is! Map ||
        changes.isEmpty ||
        deviceId is! String ||
        deviceId.isEmpty ||
        createdAt is! int ||
        createdAt <= 0) {
      return null;
    }
    // Earlier notices have no checksum. New ones also detect partial loss
    // of entries or a damaged fingerprint that still looks like a hash.
    if (json.containsKey('changesHash') &&
        json['changesHash'] != SyncSerialization.computeSyncHash(changes)) {
      return null;
    }
    final parsed = <String, SyncPublicationChange>{};
    for (final e in changes.entries) {
      final change = SyncPublicationChange.tryParse(e.value);
      if (change == null ||
          e.key != change.entry.key ||
          change.entry.path != cloudPath(change.entry.type, change.entry.id)) {
        return null;
      }
      parsed[e.key as String] = change;
    }
    return SyncPublication(
      deviceId: deviceId,
      createdAt: createdAt,
      changes: parsed,
    );
  }
}

/// One announced change: the manifest entry the push will publish and, for
/// an upload, the fingerprint of the file it uploads. A deletion has none.
class SyncPublicationChange {
  final SyncManifestEntry entry;
  final String? fingerprint;

  final bool? apiKeysIncluded;

  const SyncPublicationChange(
    this.entry,
    this.fingerprint, {
    this.apiKeysIncluded,
  });

  Map<String, dynamic> toJson() => {
    'entry': entry.toJson(),
    'fingerprint': ?fingerprint,
    'apiKeysIncluded': ?apiKeysIncluded,
  };

  static SyncPublicationChange? tryParse(Object? json) {
    if (json is! Map) return null;
    final entry = json['entry'];
    final fingerprint = json['fingerprint'];
    if (entry is! Map || (fingerprint != null && fingerprint is! String)) {
      return null;
    }
    try {
      final parsed = SyncManifestEntry.fromJson(entry.cast<String, dynamic>());
      if (parsed.deleted != (fingerprint == null)) return null;
      if (fingerprint is String &&
          !RegExp(r'^[a-f0-9]{32}$').hasMatch(fingerprint)) {
        return null;
      }
      if (!parsed.deleted && !RegExp(r'^[a-f0-9]{64}$').hasMatch(parsed.hash)) {
        return null;
      }
      return SyncPublicationChange(
        parsed,
        fingerprint as String?,
        apiKeysIncluded: json['apiKeysIncluded'] as bool?,
      );
    } on Object {
      return null;
    }
  }
}

/// What the cloud really holds: the manifest with every interrupted push's
/// verified changes applied.
class SyncPublicationView {
  final SyncManifest? manifest;

  /// Notices read, by cloud path.
  final Map<String, SyncPublication> notices;

  /// Entries taken from a notice instead of the listed manifest, with the
  /// exact notice path, even when two devices share an ID and clock.
  final Map<String, String> promotedBy;

  /// False when the notices could not be listed: [manifest] is the listed
  /// one, unverified, and nothing may be changed on its strength.
  final bool complete;

  const SyncPublicationView(
    this.manifest,
    this.notices, [
    this.promotedBy = const {},
    this.complete = true,
  ]);

  /// Applies [notices] (oldest first) to [listed]. [fileFingerprint] reads
  /// the fingerprint of the file at a path, or null when it is absent.
  ///
  /// An upload whose file matches its fingerprint is what the cloud holds:
  /// its entry replaces the listed one. A deletion whose file is gone is
  /// applied the way a published deletion is (the entry is unlisted). Any
  /// other change did not happen, or was overwritten since; the listed entry
  /// stands.
  static Future<SyncPublicationView> reconcile(
    SyncManifest? listed,
    Map<String, SyncPublication> notices,
    Future<String?> Function(String path) fileFingerprint, {
    ({bool hasKeys, String hash}) Function()? apiPayload,
  }) async {
    if (notices.isEmpty) return SyncPublicationView(listed, const {});
    final entries = <String, SyncManifestEntry>{...?listed?.entries};
    final ordered = notices.entries.toList()
      ..sort((a, b) => a.value.createdAt.compareTo(b.value.createdAt));
    final fingerprints = <String, String?>{};
    final promotedBy = <String, String>{};
    var apiKeysIncluded = listed?.apiKeysIncluded ?? false;
    Future<String?> fingerprintAt(String path) async =>
        fingerprints.containsKey(path)
        ? fingerprints[path]
        : fingerprints[path] = await fileFingerprint(path);

    for (final n in ordered) {
      for (final c in n.value.changes.entries) {
        final change = c.value;
        final actual = await fingerprintAt(change.entry.path);
        if (change.entry.deleted) {
          if (actual == null) {
            entries[c.key] = change.entry;
            promotedBy[c.key] = n.key;
            if (change.entry.type == 'api_presets') apiKeysIncluded = false;
          }
        } else if (actual == change.fingerprint) {
          entries[c.key] = change.entry;
          promotedBy[c.key] = n.key;
          if (change.entry.type == 'api_presets') {
            // Older notices lack the mode and can carry an accepted hash
            // for the stripped copy. Use only the verified file's metadata.
            final payload = apiPayload?.call();
            apiKeysIncluded =
                payload?.hasKeys == true || change.apiKeysIncluded == true;
            if (payload != null) {
              entries[c.key] = change.entry.copyWith(hash: payload.hash);
            }
          }
        }
      }
    }
    final manifest = listed == null && entries.isEmpty
        ? null
        : (listed ?? const SyncManifest(deviceId: '', createdAt: 0)).copyWith(
            entries: entries,
            apiKeysIncluded: apiKeysIncluded,
          );
    return SyncPublicationView(manifest, notices, promotedBy);
  }
}
