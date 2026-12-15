import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/application/sync_repo_interfaces.dart';
import '../../../core/db/app_db.dart';
import '../../../core/models/folder.dart';
import '../../../core/utils/time_helpers.dart';
import '../services/theme_folder_state.dart';

/// Device-local storage for the last merged theme folder state.
abstract class ThemeFolderSyncStateStorage {
  Future<String?> read();
  Future<void> write(String value);
}

class PrefsThemeFolderSyncStateStorage implements ThemeFolderSyncStateStorage {
  static const key = 'gz_sync_theme_folders_v1';

  const PrefsThemeFolderSyncStateStorage();

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String value) async =>
      (await SharedPreferences.getInstance()).setString(key, value);
}

/// Cloud-sync adapter for theme folders (see [SyncThemeFolderStore]).
///
/// The device keeps the last merged state. Comparing it with the database
/// shows what changed here since: a folder or membership that is gone becomes
/// a tombstone, an edited one gets a newer version. The database rows stay
/// the source of truth for the UI; this state only adds history.
class ThemeFolderSyncStore implements SyncThemeFolderStore {
  /// Tombstones older than this are dropped.
  static const tombstoneLifetimeSeconds = 365 * 24 * 60 * 60;

  static final _theme = FolderDomain.theme.wireName;
  static final _lorebook = FolderDomain.lorebook.wireName;

  final AppDatabase _db;
  final ThemeFolderSyncStateStorage _storage;
  final Future<Set<String>> Function()? _themeIds;
  final Future<Set<String>> Function()? _lorebookIds;
  final int Function() _now;

  ThemeFolderSyncStore(
    this._db, {
    this._storage = const PrefsThemeFolderSyncStateStorage(),
    this._themeIds,
    this._lorebookIds,
    this._now = currentTimestampSeconds,
  });

  @override
  Future<Map<String, dynamic>> payload() async => (await _observe()).toJson();

  @override
  Future<Set<String>> knownFolderIds() async {
    final saved = await _load();
    final rows = await _themeFolderRows();
    return {...saved.state.folders.keys, for (final r in rows) r.folderId};
  }

  @override
  Future<void> merge({
    Map<String, dynamic>? cloud,
    Map<String, dynamic>? foldersMirror,
  }) async {
    await _repairBouncedFolders();
    final local = await _observe();
    final merged = local
        .merge(ThemeFolderState.fromJson(cloud))
        .merge(ThemeFolderState.fromFoldersMirror(foldersMirror))
        .pruneTombstones(_now() - tombstoneLifetimeSeconds);
    if (jsonEncode(merged.toJson()) != jsonEncode(local.toJson())) {
      await _writeRows(merged, {...local.folders.keys, ...merged.folders.keys});
    }
    final saved = await _load();
    await _save(_Saved(merged, repaired: saved.repaired));
  }

  // ── Local state ────────────────────────────────────────────────────────

  /// The database as a versioned state, relative to the last saved one.
  /// Saved again when it differs, so a deletion keeps its first timestamp and
  /// the payload hash stays stable between calls.
  Future<ThemeFolderState> _observe() async {
    final saved = await _load();
    final base = saved.state;
    final now = _now();
    final rows = await _themeFolderRows();
    final memberRows = await _themeMemberRows();

    final folders = <String, ThemeFolderRecord>{};
    for (final row in rows) {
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
      folders[previous.id] = previous.deleted
          ? previous
          : ThemeFolderRecord.tombstone(
              previous.id,
              _after(previous.version, now),
            );
    }

    final liveFolderIds = {for (final r in rows) r.folderId};
    final members = <String, ThemeFolderMemberRecord>{};
    for (final row in memberRows) {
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
          !previous.deleted && liveFolderIds.contains(previous.folderId);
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
    if (jsonEncode(state.toJson()) != jsonEncode(base.toJson())) {
      await _save(_Saved(state, repaired: saved.repaired));
    }
    return state;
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

  // ── Database ───────────────────────────────────────────────────────────

  Future<List<FolderRow>> _themeFolderRows() =>
      (_db.select(_db.folders)..where((t) => t.domain.equals(_theme))).get();

  Future<List<FolderMemberRow>> _themeMemberRows() {
    final themeIds = _db.selectOnly(_db.folders)
      ..addColumns([_db.folders.folderId])
      ..where(_db.folders.domain.equals(_theme));
    return (_db.select(
      _db.folderMembers,
    )..where((t) => t.folderId.isInQuery(themeIds))).get();
  }

  /// Replaces the rows of every folder in [ids], whatever their domain: a
  /// theme folder that an older build turned into a lorebook folder keeps its
  /// ID, so this also moves it back.
  Future<void> _writeRows(ThemeFolderState state, Set<String> ids) async {
    if (ids.isEmpty) return;
    final idList = ids.toList();
    await _db.transaction(() async {
      for (var i = 0; i < idList.length; i += 500) {
        final chunk = idList.sublist(
          i,
          i + 500 > idList.length ? idList.length : i + 500,
        );
        await (_db.delete(
          _db.folderMembers,
        )..where((t) => t.folderId.isIn(chunk))).go();
        await (_db.delete(
          _db.folders,
        )..where((t) => t.folderId.isIn(chunk))).go();
      }
      for (final f in state.liveFolders) {
        await _db
            .into(_db.folders)
            .insert(
              FolderRow(
                folderId: f.id,
                domain: _theme,
                name: f.name,
                color: f.color,
                sortOrder: f.sortOrder,
                createdAt: f.createdAt,
                updatedAt: f.version,
              ),
            );
      }
      for (final m in state.liveMembers) {
        await _db
            .into(_db.folderMembers)
            .insertOnConflictUpdate(
              FolderMemberRow(
                folderId: m.folderId,
                memberId: m.memberId,
                addedAt: m.version,
              ),
            );
      }
    });
  }

  /// Once per device: a lorebook folder whose members are all themes and no
  /// lorebook was a theme folder bounced through an older build before its ID
  /// was known here. Move it back. Empty folders cannot be told apart.
  Future<void> _repairBouncedFolders() async {
    final saved = await _load();
    if (saved.repaired) return;
    final themeIdsOf = _themeIds;
    final lorebookIdsOf = _lorebookIds;
    if (themeIdsOf == null || lorebookIdsOf == null) return;
    final themeIds = await themeIdsOf();
    final lorebookIds = await lorebookIdsOf();

    final candidates = await (_db.select(
      _db.folders,
    )..where((t) => t.domain.equals(_lorebook))).get();
    final moved = <String>[];
    for (final folder in candidates) {
      final memberIds =
          (await (_db.select(
            _db.folderMembers,
          )..where((t) => t.folderId.equals(folder.folderId))).get()).map(
            (m) => m.memberId,
          );
      if (memberIds.isEmpty) continue;
      if (memberIds.every(themeIds.contains) &&
          !memberIds.any(lorebookIds.contains)) {
        moved.add(folder.folderId);
      }
    }
    if (moved.isNotEmpty) {
      await (_db.update(_db.folders)..where((t) => t.folderId.isIn(moved)))
          .write(FoldersCompanion(domain: Value(_theme)));
    }
    await _save(_Saved(saved.state, repaired: true));
  }

  // ── Saved state ────────────────────────────────────────────────────────

  Future<_Saved> _load() async {
    final raw = await _storage.read();
    if (raw == null || raw.isEmpty) return const _Saved(ThemeFolderState.empty);
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return _Saved(
        ThemeFolderState.fromJson(json['state'] as Map<String, dynamic>?),
        repaired: json['repaired'] == true,
      );
    } catch (_) {
      // A broken record only costs history: start again from the database.
      return const _Saved(ThemeFolderState.empty);
    }
  }

  Future<void> _save(_Saved saved) => _storage.write(
    jsonEncode({'state': saved.state.toJson(), 'repaired': saved.repaired}),
  );
}

class _Saved {
  final ThemeFolderState state;
  final bool repaired;
  const _Saved(this.state, {this.repaired = false});
}
