import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/app_db.dart';
import '../../../core/models/folder.dart';
import '../services/theme_folder_state.dart';

final _theme = FolderDomain.theme.wireName;
final _lorebook = FolderDomain.lorebook.wireName;

/// The folder rows that theme folder sync reads or may write, read in one
/// transaction.
class ThemeFolderSnapshot {
  /// Theme folders by ID.
  final Map<String, FolderRow> theme;

  /// Folders of every other domain by ID.
  final Map<String, FolderRow> others;

  /// Memberships of theme and lorebook folders, by folder ID.
  final Map<String, List<FolderMemberRow>> members;

  /// Changes whenever anything above changes.
  final String fingerprint;

  ThemeFolderSnapshot._(this.theme, this.others, this.members)
    : fingerprint = jsonEncode([
        for (final r in [...theme.values, ...others.values]) r.toJson(),
        for (final list in members.values)
          for (final m in list) m.toJson(),
      ]);

  List<FolderMemberRow> membersOf(String folderId) =>
      members[folderId] ?? const [];

  /// Whether theme folder sync may write the folder [id].
  ///
  /// Free IDs and theme rows, yes. A lorebook row with a theme folder's ID is
  /// what an older build makes of a theme folder, so it may be moved back or
  /// removed, unless it holds a known lorebook ([lorebookIds]): then it is a
  /// real lorebook folder. Rows of any other domain are never touched.
  bool claimable(String id, Set<String>? lorebookIds) {
    final other = others[id];
    if (other == null) return true;
    if (other.domain != _lorebook) return false;
    if (lorebookIds == null) return true;
    return !membersOf(id).any((m) => lorebookIds.contains(m.memberId));
  }

  /// Whether the rows already show [state] for every folder it may write.
  bool shows(ThemeFolderState state, Set<String>? lorebookIds) {
    for (final record in state.folders.values) {
      final id = record.id;
      if (!claimable(id, lorebookIds)) continue;
      if (others.containsKey(id)) return false;
      final row = theme[id];
      if (record.deleted) {
        if (row != null) return false;
        continue;
      }
      if (row == null || !_rowShows(row, record)) return false;
      final expected = {
        for (final m in state.liveMembers)
          if (m.folderId == id) '${m.memberId}@${m.version}',
      };
      final actual = {
        for (final m in membersOf(id)) '${m.memberId}@${m.addedAt}',
      };
      if (expected.length != actual.length || !expected.containsAll(actual)) {
        return false;
      }
    }
    return true;
  }

  static bool _rowShows(FolderRow row, ThemeFolderRecord record) =>
      !record.deleted &&
      row.name == record.name &&
      row.color == record.color &&
      row.sortOrder == record.sortOrder &&
      row.createdAt == record.createdAt &&
      row.updatedAt == record.version;

  /// Whether the rows match [record] (null: not in that state).
  bool folderMatches(String id, ThemeFolderRecord? record) {
    final row = theme[id];
    if (record == null || record.deleted) return row == null;
    return row != null && _rowShows(row, record);
  }

  /// Whether the rows match the membership [key] as [state] has it.
  bool memberMatches(String key, ThemeFolderState state) {
    final record = state.members[key];
    final live =
        record != null &&
        !record.deleted &&
        state.folders[record.folderId]?.deleted == false;
    final ids = jsonDecode(key) as List;
    final folderId = ids[0] as String;
    final memberId = ids[1] as String;
    final row = theme.containsKey(folderId)
        ? membersOf(folderId).where((m) => m.memberId == memberId).firstOrNull
        : null;
    return live ? row?.addedAt == record.version : row == null;
  }
}

/// Database access for theme folder sync. Every write checks, inside its
/// transaction, that the rows still match the snapshot it was planned from.
class ThemeFolderRows {
  final AppDatabase _db;

  ThemeFolderRows(this._db);

  Future<ThemeFolderSnapshot> read() => _db.transaction(_read);

  Future<ThemeFolderSnapshot> _read() async {
    final rows = await _db.select(_db.folders).get();
    final watched = _db.selectOnly(_db.folders)
      ..addColumns([_db.folders.folderId])
      ..where(_db.folders.domain.isIn([_theme, _lorebook]));
    final memberRows = await (_db.select(
      _db.folderMembers,
    )..where((t) => t.folderId.isInQuery(watched))).get();
    final members = <String, List<FolderMemberRow>>{};
    for (final m in memberRows) {
      (members[m.folderId] ??= []).add(m);
    }
    for (final list in members.values) {
      list.sort((a, b) => a.memberId.compareTo(b.memberId));
    }
    rows.sort((a, b) => a.folderId.compareTo(b.folderId));
    return ThemeFolderSnapshot._(
      {
        for (final r in rows)
          if (r.domain == _theme) r.folderId: r,
      },
      {
        for (final r in rows)
          if (r.domain != _theme) r.folderId: r,
      },
      Map.fromEntries(
        members.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
      ),
    );
  }

  /// Rewrites the folders in [ids] that sync may write so they show [state].
  /// Returns false, having written nothing, when the rows changed since
  /// [plannedFrom] was read.
  Future<bool> write(
    ThemeFolderState state,
    Set<String> ids,
    String plannedFrom,
    Set<String>? lorebookIds,
  ) => _db.transaction(() async {
    final current = await _read();
    if (current.fingerprint != plannedFrom) return false;
    final writable = [
      for (final id in ids)
        if (current.claimable(id, lorebookIds)) id,
    ];
    for (var i = 0; i < writable.length; i += 500) {
      final chunk = writable.sublist(
        i,
        i + 500 > writable.length ? writable.length : i + 500,
      );
      await (_db.delete(
        _db.folderMembers,
      )..where((t) => t.folderId.isIn(chunk))).go();
      await (_db.delete(
        _db.folders,
      )..where((t) => t.folderId.isIn(chunk))).go();
    }
    final written = writable.toSet();
    for (final f in state.liveFolders) {
      if (!written.contains(f.id)) continue;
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
      if (!written.contains(m.folderId)) continue;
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
    return true;
  });

  /// Moves lorebook folders whose members are all themes, and none a
  /// lorebook, to the theme domain: theme folders that went through an older
  /// build before this device knew their IDs. Empty folders and folders with
  /// any other member are left alone.
  Future<void> repairBounced(Set<String> themeIds, Set<String> lorebookIds) =>
      _db.transaction(() async {
        final snapshot = await _read();
        final moved = [
          for (final row in snapshot.others.values)
            if (row.domain == _lorebook &&
                _looksBounced(
                  snapshot.membersOf(row.folderId),
                  themeIds,
                  lorebookIds,
                ))
              row.folderId,
        ];
        if (moved.isEmpty) return;
        await (_db.update(_db.folders)..where((t) => t.folderId.isIn(moved)))
            .write(FoldersCompanion(domain: Value(_theme)));
      });

  static bool _looksBounced(
    List<FolderMemberRow> members,
    Set<String> themeIds,
    Set<String> lorebookIds,
  ) =>
      members.isNotEmpty &&
      members.every((m) => themeIds.contains(m.memberId)) &&
      !members.any((m) => lorebookIds.contains(m.memberId));
}
