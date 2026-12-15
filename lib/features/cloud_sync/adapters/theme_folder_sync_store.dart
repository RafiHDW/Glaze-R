import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/application/sync_repo_interfaces.dart';
import '../../../core/db/app_db.dart';
import '../../../core/utils/time_helpers.dart';
import '../../../shared/application/sync_theme_store.dart';
import '../services/theme_folder_state.dart';
import 'theme_folder_rows.dart';
import 'theme_folder_sync_journal.dart';

export 'theme_folder_sync_journal.dart'
    show PrefsThemeFolderSyncStateStorage, ThemeFolderSyncStateStorage;

/// Cloud-sync adapter for theme folders (see [SyncThemeFolderStore]).
///
/// The device keeps the last merged state in a journal. Comparing it with the
/// database shows what changed here since: a folder or membership that is gone
/// becomes a tombstone, an edited one gets a newer version. The database rows
/// stay the source of truth for the UI; the journal only adds history.
///
/// A merge is planned from one snapshot of the rows and written only if the
/// rows still match it, so an edit made meanwhile is never overwritten; the
/// merge then starts again from the new rows. The state being written is
/// journaled first, so an interrupted merge is recognised on the next run.
class ThemeFolderSyncStore implements SyncThemeFolderStore {
  /// Tombstones older than this are dropped.
  static const tombstoneLifetimeSeconds = 365 * 24 * 60 * 60;

  /// Merge attempts before giving up on rows that keep changing.
  static const maxMergeAttempts = 5;

  final ThemeFolderRows _rows;
  final ThemeFolderJournal _journal;
  final Future<Set<String>> Function()? _themeIds;
  final Future<Set<String>> Function()? _lorebookIds;
  final int Function() _now;
  Future<void> _tail = Future.value();

  ThemeFolderSyncStore(
    AppDatabase db, {
    ThemeFolderSyncStateStorage storage =
        const PrefsThemeFolderSyncStateStorage(),
    this._themeIds,
    this._lorebookIds,
    this._now = currentTimestampSeconds,
  }) : _rows = ThemeFolderRows(db),
       _journal = ThemeFolderJournal(storage);

  /// The store the app uses: the repair looks up theme presets and
  /// lorebooks in their own stores.
  ThemeFolderSyncStore.forLibraries(
    AppDatabase db, {
    required SyncThemePresetStore themes,
    required SyncLorebookStore lorebooks,
    ThemeFolderSyncStateStorage storage =
        const PrefsThemeFolderSyncStateStorage(),
    int Function() now = currentTimestampSeconds,
  }) : this(
         db,
         storage: storage,
         now: now,
         themeIds: () async => {for (final t in await themes.getAll()) t.id},
         lorebookIds: () async => {
           for (final l in await lorebooks.getAll()) l.id,
         },
       );

  @override
  Future<Map<String, dynamic>> payload() =>
      _serial(() async => (await _observe(null)).state.toJson());

  @override
  Future<ThemeFolderOwnership> ownership() async {
    final entry = await _journal.load();
    final snapshot = await _rows.read();
    return ThemeFolderOwnership({
      ...entry.state.folders.keys,
      ...?entry.pending?.folders.keys,
      ...snapshot.theme.keys,
    }, (await _inventory()).lorebookIds);
  }

  @override
  Future<void> merge({
    Map<String, dynamic>? cloud,
    Map<String, dynamic>? foldersMirror,
  }) => _serial(() async {
    // A newer format is not ours to read or replace.
    if (ThemeFolderState.isNewerFormat(cloud)) {
      throw ThemeFolderUpdateRequiredException();
    }
    // A damaged file must not pass for one with fewer deletions.
    final fromCloud = cloud == null
        ? ThemeFolderState.empty
        : ThemeFolderState.tryParse(cloud);
    if (fromCloud == null) {
      throw ThemeFolderSyncStateException(
        'The cloud copy of theme folders is damaged, so it was not used.',
      );
    }
    final incoming = fromCloud.merge(
      ThemeFolderState.fromFoldersMirror(foldersMirror),
    );
    for (var attempt = 0; attempt < maxMergeAttempts; attempt++) {
      final inventory = await _inventory();
      final themeIds = inventory.themeIds;
      final lorebookIds = inventory.lorebookIds;
      if (themeIds != null && lorebookIds != null) {
        await _rows.repairBounced(themeIds, lorebookIds);
      }
      final local = await _observe(lorebookIds);
      final merged = local.state
          .merge(incoming)
          .pruneTombstones(_now() - tombstoneLifetimeSeconds);
      if (local.snapshot.shows(merged, lorebookIds)) {
        if (_encode(merged) != _encode(local.state)) {
          await _journal.save(merged);
        }
        return;
      }
      await _journal.save(local.state, pending: merged);
      final written = await _rows.write(
        merged,
        {...local.state.folders.keys, ...merged.folders.keys},
        local.snapshot.fingerprint,
        lorebookIds,
      );
      if (written) {
        await _journal.save(merged);
        return;
      }
      // Edited meanwhile: nothing was written. Plan again from the new rows.
      await _journal.save(local.state);
    }
    throw ThemeFolderSyncStateException(
      'Theme folders kept changing during sync. Sync again.',
    );
  });

  // ── Local state ────────────────────────────────────────────────────────

  /// The database as a versioned state, relative to the journal. Saved again
  /// when it differs, so a deletion keeps its first timestamp and the payload
  /// hash stays stable between calls.
  Future<_Observed> _observe(Set<String>? lorebookIds) async {
    final entry = await _journal.load();
    final snapshot = await _rows.read();
    final base = entry.pending == null
        ? entry.state
        : _resolve(entry.state, entry.pending!, snapshot, lorebookIds);
    final now = _now();

    final folders = <String, ThemeFolderRecord>{};
    for (final row in snapshot.theme.values) {
      final current = ThemeFolderRecord(
        id: row.folderId,
        name: row.name,
        color: row.color,
        sortOrder: row.sortOrder,
        createdAt: row.createdAt,
        version: row.updatedAt,
      );
      folders[row.folderId] = _versioned(
        current,
        base.folders[row.folderId],
        now,
      );
    }
    for (final previous in base.folders.values) {
      if (folders.containsKey(previous.id)) continue;
      // An ID held by another domain is not a deletion here: either an older
      // build turned the folder into a lorebook folder, which the next merge
      // moves back, or the ID belongs to a folder sync never touches.
      final held = snapshot.others.containsKey(previous.id);
      folders[previous.id] = previous.deleted || held
          ? previous
          : ThemeFolderRecord.tombstone(
              previous.id,
              _after(previous.version, now),
            );
    }

    final members = <String, ThemeFolderMemberRecord>{};
    for (final row in snapshot.theme.keys.expand(snapshot.membersOf)) {
      final key = ThemeFolderMemberRecord.memberKey(row.folderId, row.memberId);
      final previous = base.members[key];
      members[key] = previous != null && !previous.deleted
          ? previous
          : ThemeFolderMemberRecord(
              folderId: row.folderId,
              memberId: row.memberId,
              version: previous == null || row.addedAt > previous.version
                  ? row.addedAt
                  : _after(previous.version, now),
            );
    }
    for (final previous in base.members.values) {
      if (members.containsKey(previous.key)) continue;
      // A deleted folder takes its rows with it. Keep the memberships as they
      // were, so a folder that comes back keeps its contents.
      final removed =
          !previous.deleted && snapshot.theme.containsKey(previous.folderId);
      members[previous.key] = removed
          ? ThemeFolderMemberRecord(
              folderId: previous.folderId,
              memberId: previous.memberId,
              version: _after(previous.version, now),
              deleted: true,
            )
          : previous;
    }

    final state = ThemeFolderState(folders: folders, members: members);
    if (entry.pending != null || _encode(state) != _encode(entry.state)) {
      await _journal.save(state);
    }
    return _Observed(state, snapshot);
  }

  /// The base for a merge that may or may not have reached the database.
  ///
  /// Per folder and per membership: the pending record if the rows match it,
  /// the earlier record if they match that, otherwise (edited since) the
  /// pending one. A row that a merge wrote is therefore never taken for a
  /// local edit, and a write that never landed is not taken as one either.
  static ThemeFolderState _resolve(
    ThemeFolderState saved,
    ThemeFolderState pending,
    ThemeFolderSnapshot rows,
    Set<String>? lorebookIds,
  ) {
    T? pick<T>(T? p, T? s, bool matchesP, bool matchesS) =>
        matchesP ? p : (matchesS ? s : (p ?? s));

    final folders = <String, ThemeFolderRecord>{};
    for (final id in {...saved.folders.keys, ...pending.folders.keys}) {
      final p = pending.folders[id];
      final s = saved.folders[id];
      final held = !rows.claimable(id, lorebookIds);
      final record = held
          ? p ?? s
          : pick(p, s, rows.folderMatches(id, p), rows.folderMatches(id, s));
      if (record != null) folders[id] = record;
    }
    final members = <String, ThemeFolderMemberRecord>{};
    for (final key in {...saved.members.keys, ...pending.members.keys}) {
      final record = pick(
        pending.members[key],
        saved.members[key],
        rows.memberMatches(key, pending),
        rows.memberMatches(key, saved),
      );
      if (record != null) members[key] = record;
    }
    return ThemeFolderState(folders: folders, members: members);
  }

  ThemeFolderRecord _versioned(
    ThemeFolderRecord current,
    ThemeFolderRecord? previous,
    int now,
  ) {
    if (previous == null) return current;
    if (!previous.deleted && previous.sameContent(current)) return previous;
    // Changed (or back after a deletion). Only a newer clock may win.
    if (current.version > previous.version) return current;
    return ThemeFolderRecord(
      id: current.id,
      name: current.name,
      color: current.color,
      sortOrder: current.sortOrder,
      createdAt: current.createdAt,
      version: _after(previous.version, now),
    );
  }

  static int _after(int version, int now) => now > version ? now : version + 1;

  static String _encode(ThemeFolderState state) => jsonEncode(state.toJson());

  /// Theme and lorebook IDs, each null when its lookup is missing or fails.
  /// The repair needs both. Without the lorebook IDs no lorebook row is
  /// claimed ([ThemeFolderOwnership]): it may be a real lorebook folder, so
  /// it is kept until a sync can tell.
  Future<({Set<String>? themeIds, Set<String>? lorebookIds})>
  _inventory() async => (
    themeIds: await _lookup(_themeIds),
    lorebookIds: await _lookup(_lorebookIds),
  );

  static Future<Set<String>?> _lookup(
    Future<Set<String>> Function()? lookup,
  ) async {
    if (lookup == null) return null;
    try {
      return await lookup();
    } catch (e) {
      debugPrint('[sync] theme folder lookup failed, folders kept: $e');
      return null;
    }
  }

  /// Runs one operation at a time, so two callers never plan from the same
  /// journal entry.
  Future<T> _serial<T>(Future<T> Function() body) {
    final result = _tail.then((_) => body());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }
}

class _Observed {
  final ThemeFolderState state;
  final ThemeFolderSnapshot snapshot;
  const _Observed(this.state, this.snapshot);
}
