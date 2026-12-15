import '../../../core/application/sync_repo_interfaces.dart';
import '../../../core/db/app_db.dart';
import '../../../core/db/repositories/folder_repo.dart';
import '../../../core/db/repositories/preset_folder_repo.dart';
import '../../../core/models/folder.dart';

/// Cloud-sync / backup adapter for the generic folder tables and the preset
/// folders. One singleton payload covers every folder domain; each collection
/// is replaced wholesale on apply, the same contract character folders use.
///
/// Theme folders are the exception. They travel in their own merge-only
/// `theme_folders` singleton ([SyncThemeFolderStore]), because builds before
/// them read a `theme` row here as a lorebook folder and push it back that
/// way. This payload still carries the theme rows, raw, so builds that only
/// know this payload keep seeing them; applying it never writes a theme row,
/// nor a row that [ThemeFolderOwnership] gives to theme folder sync. Rows of
/// other domains are always applied, even with a theme folder's ID.
class FolderSyncStore implements SyncFolderStore {
  static final _theme = FolderDomain.theme.wireName;

  final AppDatabase _db;
  final FolderRepo _genericRepo;
  final PresetFolderRepo _presetRepo;
  final SyncThemeFolderStore? _themeFolders;

  FolderSyncStore(
    this._db,
    this._genericRepo,
    this._presetRepo, [
    this._themeFolders,
  ]);

  @override
  Future<Map<String, dynamic>> getAll() async {
    // Raw rows: a domain this build does not know must leave as it came.
    final genericFolders = await _genericRepo.getAllFolderRows();
    final genericMembers = await _genericRepo.getAllMembers();
    final presetFolders = await _presetRepo.getFolders();
    final presetMembers = await _presetRepo.getAllMembers();
    return {
      '__folders': true,
      'genericFolders': [
        for (final f in genericFolders)
          {
            'folderId': f.folderId,
            'domain': f.domain,
            'name': f.name,
            'color': f.color,
            'sortOrder': f.sortOrder,
            'createdAt': f.createdAt,
            'updatedAt': f.updatedAt,
          },
      ],
      'genericMembers': [
        for (final m in genericMembers)
          {
            'folderId': m.folderId,
            'memberId': m.memberId,
            'addedAt': m.addedAt,
          },
      ],
      'presetFolders': [
        for (final f in presetFolders)
          {
            'folderId': f.id,
            'name': f.name,
            'color': f.color,
            'sortOrder': f.sortOrder,
            'createdAt': f.createdAt,
            'updatedAt': f.updatedAt,
          },
      ],
      'presetMembers': [
        for (final m in presetMembers)
          {
            'folderId': m.folderId,
            'presetId': m.presetId,
            'kind': m.kind,
            'addedAt': m.addedAt,
          },
      ],
    };
  }

  @override
  Future<void> applyAll(Map<String, dynamic> data) async {
    await _db.transaction(() async {
      // Theme rows here, and whatever [ThemeFolderOwnership] gives to theme
      // folder sync, stay as they are; every other folder is replaced.
      final localTheme = {
        for (final row in await _genericRepo.getAllFolderRows())
          if (row.domain == _theme) row.folderId,
      };
      final ownership =
          await _themeFolders?.ownership() ??
          ThemeFolderOwnership(localTheme, null);
      final folders = _maps(data['genericFolders']).toList();
      final members = _maps(data['genericMembers']).toList();
      final memberIdsOf = <String, List<String>>{};
      for (final json in members) {
        final folderId = json['folderId'];
        final memberId = json['memberId'];
        if (folderId is String && memberId is String) {
          (memberIdsOf[folderId] ??= []).add(memberId);
        }
      }
      await _genericRepo.deleteFoldersOutsideDomain(FolderDomain.theme);
      await _presetRepo.deleteAllFoldersAndMembers();

      final written = <String>{};
      for (final json in folders) {
        final folderId = json['folderId'] as String? ?? '';
        final domain = json['domain'] as String? ?? '';
        if (localTheme.contains(folderId) ||
            ownership.owns(folderId, domain, memberIdsOf[folderId] ?? [])) {
          continue;
        }
        await _genericRepo.upsertFolderRaw(
          FolderRow(
            folderId: folderId,
            domain: domain,
            name: json['name'] as String? ?? '',
            color: json['color'] as String?,
            sortOrder: json['sortOrder'] as int? ?? 0,
            createdAt: json['createdAt'] as int? ?? 0,
            updatedAt: json['updatedAt'] as int? ?? 0,
          ),
        );
        written.add(folderId);
      }
      for (final json in members) {
        final folderId = json['folderId'] as String? ?? '';
        final themeOwned =
            localTheme.contains(folderId) ||
            ownership.themeFolderIds.contains(folderId) ||
            folders.any(
              (f) => f['folderId'] == folderId && f['domain'] == _theme,
            );
        if (themeOwned && !written.contains(folderId)) continue;
        await _genericRepo.upsertMemberRaw(
          FolderMemberRow(
            folderId: folderId,
            memberId: json['memberId'] as String? ?? '',
            addedAt: json['addedAt'] as int? ?? 0,
          ),
        );
      }
      for (final json in _maps(data['presetFolders'])) {
        await _presetRepo.upsertFolderRaw(
          PresetFolderRow(
            folderId: json['folderId'] as String? ?? '',
            name: json['name'] as String? ?? '',
            color: json['color'] as String?,
            sortOrder: json['sortOrder'] as int? ?? 0,
            createdAt: json['createdAt'] as int? ?? 0,
            updatedAt: json['updatedAt'] as int? ?? 0,
          ),
        );
      }
      for (final json in _maps(data['presetMembers'])) {
        await _presetRepo.upsertMemberRaw(
          PresetFolderMemberRow(
            folderId: json['folderId'] as String? ?? '',
            presetId: json['presetId'] as String? ?? '',
            kind: json['kind'] as String? ?? 'normal',
            addedAt: json['addedAt'] as int? ?? 0,
          ),
        );
      }
    });
  }

  static List<Map<String, dynamic>> _maps(Object? raw) =>
      (raw as List?)
          ?.whereType<Map<dynamic, dynamic>>()
          .map((m) => m.cast<String, dynamic>())
          .toList() ??
      const [];
}
