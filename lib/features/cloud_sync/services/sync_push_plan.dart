import '../sync_models.dart';
import 'sync_conflict.dart';

/// Three-way sync decisions for one manifest entry.
///
/// The base is the entry this device last agreed on with the cloud: its
/// previous manifest entry. It is written only when a push uploaded the entry
/// or found it equal, or when a pull applied or accepted it, so "local
/// changed" and "cloud changed" are both measured against a version both
/// sides really held. Timestamps decide nothing while a base exists.
///
/// The local entry must already have `acceptedLocalHashes` applied (the
/// manifest builder does this), so a payload that only re-encoded on pull
/// does not count as a local edit.
///
/// Merge-only types (usage statistics, theme folders) and reconciliation
/// state never come here: the engine folds the cloud copy in before the
/// manifest is built and keeps its own rules for them.
abstract final class SyncPushPlan {
  /// What a push does with a live local entry.
  static SyncPushAction push({
    required SyncManifestEntry local,
    required SyncManifestEntry? cloud,
    required SyncManifestEntry? base,
  }) {
    // Absent or deleted in the cloud: upload, as before. This also
    // re-announces entries that an older build dropped from the manifest.
    if (cloud == null || cloud.deleted) return SyncPushAction.upload;
    if (cloud.hash == local.hash) return SyncPushAction.equal;
    final known = _usable(base);
    // Never synced here, and the cloud has something else: this device has
    // not seen that version, so it must pull before it may replace it.
    if (known == null) return SyncPushAction.skipNoBase;
    final cloudChanged = cloud.hash != known.hash;
    final localChanged = local.hash != known.hash;
    if (!cloudChanged) return SyncPushAction.upload;
    if (!localChanged) return SyncPushAction.skipCloudNewer;
    return SyncPushAction.skipDiverged;
  }

  /// What a push does with an entry this device deleted (a local tombstone).
  static SyncDeleteAction delete({
    required SyncManifestEntry? cloud,
    required SyncManifestEntry? base,
  }) {
    if (cloud == null || cloud.deleted) return SyncDeleteAction.nothing;
    final known = _usable(base);
    // Only a version this device synced may be deleted. Never synced here
    // (a local copy made elsewhere, or a device that never pulled it), or
    // edited elsewhere since: the cloud copy stays and comes back on the
    // next pull instead of being deleted unseen.
    if (known == null || cloud.hash != known.hash) {
      return SyncDeleteAction.keepCloud;
    }
    return SyncDeleteAction.deleteCloud;
  }

  /// Whether the uploaded manifest drops a cloud entry this device does not
  /// have at all. Only when this device synced that exact version and it is
  /// gone here since: the same outcome as before for local removals without
  /// a tombstone. Anything else (never seen here, or changed elsewhere since)
  /// stays listed for the devices that have it.
  static bool dropAbsent({
    required SyncManifestEntry cloud,
    required SyncManifestEntry? base,
  }) {
    if (cloud.deleted) return true;
    final known = _usable(base);
    return known != null && known.hash == cloud.hash;
  }

  /// What a pull does with a cloud entry.
  ///
  /// With a base the decision is three-way. Without one (never synced here)
  /// nothing tells which side is newer: timestamps cannot, so a local copy
  /// that holds data ([localHoldsData]) is never replaced unasked. Only an
  /// empty one (a fresh install's empty collections) takes the cloud copy.
  static SyncPullAction pull({
    required SyncManifestEntry? local,
    required SyncManifestEntry cloud,
    required SyncManifestEntry? base,
    required bool localHoldsData,
  }) {
    if (local == null) return SyncPullAction.pull;
    // A local deletion not pushed yet is overridden by the cloud copy, as
    // before (durable deletions are a later change).
    if (local.deleted) return SyncPullAction.pull;
    if (local.hash == cloud.hash && !cloud.deleted) {
      return SyncPullAction.current;
    }
    final known = _usable(base);
    if (known == null) {
      return localHoldsData ? SyncPullAction.conflict : SyncPullAction.pull;
    }
    final cloudChanged = cloud.deleted || cloud.hash != known.hash;
    final localChanged = local.hash != known.hash;
    if (!cloudChanged) return SyncPullAction.keepLocal;
    if (!localChanged) {
      // Only the cloud moved. Older builds recorded the local copy as the
      // base for unresolved conflicts and "keep local" choices, so such a
      // base can hide an edit never uploaded; its timestamp still says it is
      // newer than the cloud's. Ask rather than overwrite. This only ever
      // turns a pull into a conflict, never the reverse.
      return SyncConflictDetector.needsConflict(local, cloud)
          ? SyncPullAction.conflict
          : SyncPullAction.pull;
    }
    return SyncPullAction.conflict;
  }

  /// Push decision on scope hashes (see `FolderSyncScope`) for an entry the
  /// whole-payload decision would skip. Null when the base scope is unknown:
  /// the whole-payload decision stands.
  static SyncPushAction? pushScoped({
    required String local,
    required String cloud,
    required String? base,
  }) {
    // Only rows owned elsewhere differ; this device's copy holds them merged.
    if (local == cloud) return SyncPushAction.upload;
    if (base == null) return null;
    if (cloud == base) return SyncPushAction.upload;
    if (local == base) return SyncPushAction.skipCloudNewer;
    return SyncPushAction.skipDiverged;
  }

  /// Pull decision on scope hashes for an entry the whole-payload decision
  /// would apply or ask about. Null when the base scope is unknown.
  static SyncPullAction? pullScoped({
    required String local,
    required String cloud,
    required String? base,
  }) {
    if (local == cloud) return SyncPullAction.adoptCloudBase;
    if (base == null) return null;
    if (cloud == base) return SyncPullAction.keepLocal;
    if (local == base) return SyncPullAction.pull;
    return SyncPullAction.conflict;
  }

  static SyncManifestEntry? _usable(SyncManifestEntry? base) =>
      base == null || base.deleted ? null : base;
}

enum SyncPushAction {
  /// Upload: new here, or changed here while the cloud did not move.
  upload,

  /// Already the same in the cloud; nothing to upload.
  equal,

  /// The cloud moved and this device did not: a stale copy. Left for pull.
  skipCloudNewer,

  /// Both moved differently. Left alone; the next pull raises a conflict.
  skipDiverged,

  /// Never synced here and the cloud holds something else. Left for pull.
  skipNoBase;

  /// Not uploaded because the cloud holds a version this device has not
  /// pulled yet.
  bool get needsPull =>
      this == skipCloudNewer || this == skipDiverged || this == skipNoBase;
}

enum SyncDeleteAction { deleteCloud, keepCloud, nothing }

enum SyncPullAction {
  /// Local and cloud are the same.
  current,

  /// Apply the cloud copy.
  pull,

  /// Only this device changed it since the base: keep it for the next push.
  keepLocal,

  /// Both changed differently: ask the user.
  conflict,

  /// Nothing to apply (the scopes match), but the cloud version becomes the
  /// base, so the next push sends the rows that differ outside the scope.
  adoptCloudBase,
}

/// What a push did, for the sync sheet.
class SyncPushResult {
  /// Entries uploaded (or deleted in the cloud).
  final int uploaded;

  /// Entries left alone because the cloud has a newer or different version
  /// this device must pull first.
  final int needsPull;

  const SyncPushResult({this.uploaded = 0, this.needsPull = 0});
}
