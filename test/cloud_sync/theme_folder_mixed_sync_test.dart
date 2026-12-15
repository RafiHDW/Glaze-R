// Theme folders across devices on one mocked cloud account, including builds
// that predate the `theme_folders` singleton. All data is synthetic.
import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/db/repositories/folder_repo.dart';
import 'package:glaze_flutter/core/db/repositories/preset_folder_repo.dart';
import 'package:glaze_flutter/core/models/folder.dart';
import 'package:glaze_flutter/features/cloud_sync/adapters/folder_sync_store.dart';
import 'package:glaze_flutter/features/cloud_sync/adapters/theme_folder_sync_store.dart';
import 'package:glaze_flutter/features/cloud_sync/services/sync_engine.dart';
import 'package:glaze_flutter/features/cloud_sync/services/sync_manifest.dart';
import 'package:glaze_flutter/features/cloud_sync/sync_models.dart';
import 'package:glaze_flutter/features/cloud_sync/sync_repo_interfaces.dart';

import '../sync_lifecycle_test.dart'
    show
        FakeApiConfigStore,
        FakeCharacterDeletionStore,
        FakeCharacterStore,
        FakeChatStore,
        FakeCloudAdapter,
        FakeEmbeddingStore,
        FakeImageStore,
        FakeLorebookStore,
        FakeMemoryBookStore,
        FakePersonaStore,
        FakePresetStore,
        FakeSessionDeletionStore,
        FakeStudioConfigStore,
        FakeStudioPresetStore,
        FakeThemePresetStore,
        FakeTrackerSnapshotStore,
        FakeTrackerValueStore;
import 'theme_folder_sync_store_test.dart' show Clock, MemoryStateStorage;

/// The build that shipped before theme folders: `FolderDomain` had no
/// `theme`, so `fromWireName` turned it into `lorebook` on the way out.
class PreK8FolderSyncStore extends _WholesaleFolderSyncStore {
  PreK8FolderSyncStore(super.db);
  static const _known = {'lorebook', 'persona', 'imageStyle', 'regex'};
  @override
  String outgoingDomain(String domain) =>
      _known.contains(domain) ? domain : 'lorebook';
}

/// K8 as merged (`7f02712e`): knows `theme`, still replaces every folder.
class UnfixedK8FolderSyncStore extends _WholesaleFolderSyncStore {
  UnfixedK8FolderSyncStore(super.db);
  @override
  String outgoingDomain(String domain) =>
      FolderDomain.fromWireName(domain).wireName;
}

abstract class _WholesaleFolderSyncStore implements SyncFolderStore {
  final AppDatabase db;
  _WholesaleFolderSyncStore(this.db);

  String outgoingDomain(String domain);

  @override
  Future<Map<String, dynamic>> getAll() async {
    final repo = FolderRepo(db);
    final rows =
        await (db.select(db.folders)..orderBy([
              (t) => OrderingTerm.asc(t.domain),
              (t) => OrderingTerm.asc(t.sortOrder),
              (t) => OrderingTerm.asc(t.createdAt),
            ]))
            .get();
    return {
      '__folders': true,
      'genericFolders': [
        for (final f in rows)
          {
            'folderId': f.folderId,
            'domain': outgoingDomain(f.domain),
            'name': f.name,
            'color': f.color,
            'sortOrder': f.sortOrder,
            'createdAt': f.createdAt,
            'updatedAt': f.updatedAt,
          },
      ],
      'genericMembers': [
        for (final m in await repo.getAllMembers())
          {
            'folderId': m.folderId,
            'memberId': m.memberId,
            'addedAt': m.addedAt,
          },
      ],
      'presetFolders': const <Object>[],
      'presetMembers': const <Object>[],
    };
  }

  @override
  Future<void> applyAll(Map<String, dynamic> data) async {
    final repo = FolderRepo(db);
    await db.transaction(() async {
      await repo.deleteAllFoldersAndMembers();
      for (final json
          in (data['genericFolders'] as List).cast<Map<String, dynamic>>()) {
        await repo.upsertFolderRaw(
          FolderRow(
            folderId: json['folderId'] as String,
            domain: json['domain'] as String,
            name: json['name'] as String? ?? '',
            color: json['color'] as String?,
            sortOrder: json['sortOrder'] as int? ?? 0,
            createdAt: json['createdAt'] as int? ?? 0,
            updatedAt: json['updatedAt'] as int? ?? 0,
          ),
        );
      }
      for (final json
          in (data['genericMembers'] as List).cast<Map<String, dynamic>>()) {
        await repo.upsertMemberRaw(
          FolderMemberRow(
            folderId: json['folderId'] as String,
            memberId: json['memberId'] as String,
            addedAt: json['addedAt'] as int? ?? 0,
          ),
        );
      }
    });
  }
}

enum Build { fixed, unfixedK8, preK8 }

class DeviceManifestProvider implements SyncManifestProvider {
  final SyncManifestBuilder builder;
  String? stored;
  DeviceManifestProvider(this.builder);

  Future<void> _expose() async {
    final prefs = await SharedPreferences.getInstance();
    if (stored == null) {
      await prefs.remove('gz_sync_manifest_v2');
    } else {
      await prefs.setString('gz_sync_manifest_v2', stored!);
    }
  }

  @override
  Future<SyncManifest> buildLocalManifest({
    SyncManifest? cloudManifest,
    bool applyAcceptedHashes = true,
  }) async {
    await _expose();
    return builder.buildLocalManifest(
      cloudManifest: cloudManifest,
      applyAcceptedHashes: applyAcceptedHashes,
    );
  }

  @override
  Future<SyncManifest> readLocalManifest() async => stored == null
      ? const SyncManifest(deviceId: '', createdAt: 0)
      : SyncManifest.fromJson(jsonDecode(stored!) as Map<String, dynamic>);

  @override
  Future<void> writeLocalManifest(SyncManifest manifest) async =>
      stored = jsonEncode(manifest.toJson());

  @override
  Future<void> clearLocalManifest() async => stored = null;

  @override
  Future<void> clearDeleted() async {}

  @override
  Future<bool> isDeleted(String type, String id) async => false;

  @override
  Future<String> getDeviceId() async => 'device';
}

/// One installation: its own database, manifest and theme folder state.
class Device {
  final Build build;
  final FakeCloudAdapter cloud;
  final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
  final MemoryStateStorage state;
  final Clock clock;
  late final FolderRepo folders = FolderRepo(db);
  late final ThemeFolderSyncStore? themeStore;
  late final SyncFolderStore folderStore;
  late final SyncEngine engine;
  late final DeviceManifestProvider manifest;

  Device(this.build, this.cloud, this.clock, {MemoryStateStorage? state})
    : state = state ?? MemoryStateStorage() {
    themeStore = build == Build.fixed
        ? ThemeFolderSyncStore(db, storage: this.state, now: clock.call)
        : null;
    folderStore = switch (build) {
      Build.fixed => FolderSyncStore(
        db,
        folders,
        PresetFolderRepo(db),
        themeStore,
      ),
      Build.unfixedK8 => UnfixedK8FolderSyncStore(db),
      Build.preK8 => PreK8FolderSyncStore(db),
    };
    final characters = FakeCharacterStore();
    final chats = FakeChatStore();
    final personas = FakePersonaStore();
    final presets = FakePresetStore();
    final apiConfigs = FakeApiConfigStore();
    final memoryBooks = FakeMemoryBookStore();
    final lorebooks = FakeLorebookStore();
    final uiThemes = FakeThemePresetStore();
    final studioConfigs = FakeStudioConfigStore();
    final studioPresets = FakeStudioPresetStore();
    final trackerSnapshots = FakeTrackerSnapshotStore();
    final trackerValues = FakeTrackerValueStore();
    manifest = DeviceManifestProvider(
      SyncManifestBuilder(
        characterRepo: characters,
        chatRepo: chats,
        personaRepo: personas,
        presetRepo: presets,
        apiRepo: apiConfigs,
        memoryBookRepo: memoryBooks,
        lorebookRepo: lorebooks,
        themePresetRepo: uiThemes,
        trackerSnapshotStore: trackerSnapshots,
        trackerValueStore: trackerValues,
        studioConfigStore: studioConfigs,
        studioPresetStore: studioPresets,
        folderStore: folderStore,
        themeFolderStore: themeStore,
      ),
    );
    engine = SyncEngine(
      cloud,
      manifest,
      characters,
      chats,
      personas,
      presets,
      apiConfigs,
      memoryBooks,
      lorebooks,
      FakeEmbeddingStore(),
      FakeImageStore(),
      uiThemes,
      trackerSnapshots,
      trackerValues,
      studioConfigs,
      studioPresets,
      null,
      null,
      folderStore,
      null,
      null,
      FakeSessionDeletionStore(chats),
      FakeCharacterDeletionStore(characters),
      (_) async {},
      null,
      null,
      null,
      0,
      Duration.zero,
      null,
      themeStore,
    );
  }

  /// Pull, then push. With [pushFirst], the order of the app's "full" sync.
  /// Conflicts on other entries are left pending, as the app leaves them.
  Future<void> sync({bool pushFirst = false}) async {
    Future<void> push() =>
        engine.pushEntities(onProgress: (_) {}, includeApiKeys: false);
    Future<void> pull() =>
        engine.pullEntities(onProgress: (_) {}, onConflict: (_) {});
    if (pushFirst) {
      await push();
      await pull();
    } else {
      await pull();
      await push();
    }
  }

  Future<void> putFolder(
    String id,
    String name, {
    String domain = 'theme',
    int updatedAt = 100,
    int sortOrder = 0,
  }) => folders.upsertFolderRaw(
    FolderRow(
      folderId: id,
      domain: domain,
      name: name,
      sortOrder: sortOrder,
      createdAt: 10,
      updatedAt: updatedAt,
    ),
  );

  Future<void> addMember(String folderId, String memberId, {int at = 100}) =>
      folders.upsertMemberRaw(
        FolderMemberRow(folderId: folderId, memberId: memberId, addedAt: at),
      );

  Future<Map<String, String>> themeFolders() async => {
    for (final f in await folders.getFolders(FolderDomain.theme)) f.id: f.name,
  };

  Future<Set<String>> lorebookFolderIds() async => {
    for (final f in await folders.getFolders(FolderDomain.lorebook)) f.id,
  };

  Future<Set<String>> members(String folderId) async => {
    for (final m in await folders.getAllMembers())
      if (m.folderId == folderId) m.memberId,
  };

  Future<void> close() => db.close();
}

void main() {
  late FakeCloudAdapter cloud;
  late Clock clock;
  final devices = <Device>[];

  Device device(Build build, {MemoryStateStorage? state}) {
    final d = Device(build, cloud, clock, state: state);
    devices.add(d);
    return d;
  }

  /// Domain of [folderId] in the cloud `folders` payload.
  String? cloudDomainOf(String folderId) {
    final raw = cloud.files[cloudPath('folders', 'folders')];
    if (raw == null) return null;
    for (final f in (jsonDecode(raw) as Map)['genericFolders'] as List) {
      if ((f as Map)['folderId'] == folderId) return f['domain'] as String?;
    }
    return null;
  }

  bool manifestLists(String type) {
    final raw = cloud.files[cloudPath('manifest', 'manifest')];
    if (raw == null) return false;
    final entries =
        (jsonDecode(raw) as Map<String, dynamic>)['entries'] as Map? ?? {};
    return entries.containsKey(entryKey(type, type));
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    cloud = FakeCloudAdapter();
    clock = Clock();
  });

  tearDown(() async {
    for (final d in devices) {
      await d.close();
    }
    devices.clear();
  });

  test(
    'upgrade keeps K8 theme folders, members, order and other domains',
    () async {
      // A K8 device synced theme folders through the generic payload only.
      final k8 = device(Build.unfixedK8);
      await k8.putFolder('f1', 'Dark', sortOrder: 5);
      await k8.putFolder('f2', 'Light', sortOrder: 2);
      await k8.addMember('f1', 't1');
      await k8.addMember('f1', 't2');
      await k8.putFolder('l1', 'Worlds', domain: 'lorebook');
      await k8.addMember('l1', 'book-1');
      await k8.sync();
      expect(
        cloud.files.containsKey(cloudPath(themeFoldersType, themeFoldersType)),
        isFalse,
      );

      // The same profile after the update, and a second, fresh device.
      final same = device(Build.fixed);
      for (final f in await k8.folders.getAllFolderRows()) {
        await same.folders.upsertFolderRaw(f);
      }
      for (final m in await k8.folders.getAllMembers()) {
        await same.folders.upsertMemberRaw(m);
      }
      same.manifest.stored = k8.manifest.stored;
      await same.sync();
      final fresh = device(Build.fixed);
      await fresh.sync();

      for (final d in [same, fresh]) {
        expect(await d.themeFolders(), {'f1': 'Dark', 'f2': 'Light'});
        final ordered = await d.folders.getFolders(FolderDomain.theme);
        expect(ordered.map((f) => f.id), ['f2', 'f1']);
        expect(await d.members('f1'), {'t1', 't2'});
        expect(await d.lorebookFolderIds(), {'l1'});
        expect(await d.members('l1'), {'book-1'});
      }
      expect(manifestLists(themeFoldersType), isTrue);
    },
  );

  test('three devices: an old build in between overwrites nothing', () async {
    final a = device(Build.fixed);
    final old = device(Build.preK8);
    final c = device(Build.fixed);

    await a.putFolder('x', 'Dark', updatedAt: 100);
    await a.addMember('x', 't1');
    await a.putFolder('l1', 'Worlds', domain: 'lorebook');
    await a.sync();
    await c.sync();
    await old.sync();
    expect(await c.themeFolders(), {'x': 'Dark'});

    // A edits, then the old build syncs and drops the entry from the manifest.
    clock.now = 2000;
    await a.putFolder('x', 'Dark (A)', updatedAt: 2000);
    await a.addMember('x', 't2', at: 2000);
    await a.sync();
    await old.sync();
    expect(
      manifestLists(themeFoldersType),
      isFalse,
      reason: 'the old build rewrites the manifest without the entry',
    );

    // C edits without having seen A's edit, then syncs.
    clock.now = 3000;
    await c.putFolder('y', 'Light', updatedAt: 3000);
    await c.sync();
    await a.sync();

    for (final d in [a, c]) {
      expect(await d.themeFolders(), {'x': 'Dark (A)', 'y': 'Light'});
      expect(await d.members('x'), {'t1', 't2'});
      expect(await d.lorebookFolderIds(), {
        'l1',
      }, reason: 'no lorebook copy of a theme folder');
    }
    expect(manifestLists(themeFoldersType), isTrue);
  });

  test(
    'three devices, push-first ("full") order: theme folders converge',
    () async {
      final a = device(Build.fixed);
      final old = device(Build.preK8);
      final c = device(Build.fixed);
      await a.putFolder('x', 'Dark');
      await a.sync(pushFirst: true);
      await c.sync(pushFirst: true);
      await old.sync(pushFirst: true);

      clock.now = 2000;
      await a.putFolder('x', 'Dark (A)', updatedAt: 2000);
      await a.sync(pushFirst: true);
      await old.sync(pushFirst: true);
      clock.now = 3000;
      await c.putFolder('y', 'Light', updatedAt: 3000);
      await c.sync(pushFirst: true);
      await a.sync(pushFirst: true);

      for (final d in [a, c]) {
        expect(await d.themeFolders(), {'x': 'Dark (A)', 'y': 'Light'});
        expect(await d.lorebookFolderIds(), isEmpty);
      }
    },
  );

  test(
    'a deletion propagates and the old build cannot bring it back',
    () async {
      final a = device(Build.fixed);
      final old = device(Build.preK8);
      final c = device(Build.fixed);
      await a.putFolder('x', 'Dark');
      await a.addMember('x', 't1');
      await a.sync();
      await old.sync();
      // Any folder edit on the old build uploads its rewritten payload.
      await old.putFolder('o1', 'Old notes', domain: 'lorebook');
      await old.sync();
      expect(cloudDomainOf('x'), 'lorebook');
      await c.sync();
      expect(await c.themeFolders(), {'x': 'Dark'});
      expect(await c.lorebookFolderIds(), {'o1'});

      clock.now = 2000;
      await a.folders.delete('x');
      await a.sync();
      await old.sync();
      await c.sync();
      await a.sync();

      for (final d in [a, c]) {
        expect(await d.themeFolders(), isEmpty);
        expect(await d.lorebookFolderIds(), {'o1'});
      }
    },
  );

  test('a removed membership propagates', () async {
    final a = device(Build.fixed);
    final c = device(Build.fixed);
    await a.putFolder('x', 'Dark');
    await a.addMember('x', 't1');
    await a.addMember('x', 't2');
    await a.sync();
    await c.sync();

    clock.now = 2000;
    await c.folders.removeMember('x', 't1');
    await c.sync();
    await a.sync();
    expect(await a.members('x'), {'t2'});
  });

  test('conflicting edits: the later one wins on every device', () async {
    final a = device(Build.fixed);
    final c = device(Build.fixed);
    await a.putFolder('x', 'Dark');
    await a.putFolder('z', 'Gone soon');
    await a.sync();
    await c.sync();

    // Concurrent: A renames x later than C; C deletes z after A renamed it.
    await a.putFolder('x', 'A wins', updatedAt: 3000);
    await c.putFolder('x', 'C loses', updatedAt: 2000);
    await a.putFolder('z', 'Renamed', updatedAt: 2500);
    clock.now = 4000;
    await c.folders.delete('z');

    await c.sync();
    await a.sync();
    await c.sync();
    for (final d in [a, c]) {
      expect(await d.themeFolders(), {'x': 'A wins'});
    }
  });

  test('missing file and missing manifest entry keep local folders', () async {
    final a = device(Build.fixed);
    await a.putFolder('x', 'Dark');
    await a.sync();

    cloud.files.remove(cloudPath(themeFoldersType, themeFoldersType));
    final manifestPath = cloudPath('manifest', 'manifest');
    final manifest =
        jsonDecode(cloud.files[manifestPath]!) as Map<String, dynamic>;
    (manifest['entries'] as Map).remove(
      entryKey(themeFoldersType, themeFoldersType),
    );
    cloud.files[manifestPath] = jsonEncode(manifest);

    await a.sync();
    expect(await a.themeFolders(), {'x': 'Dark'});
    expect(
      cloud.files.containsKey(cloudPath(themeFoldersType, themeFoldersType)),
      isTrue,
    );
    expect(manifestLists(themeFoldersType), isTrue);
  });

  test(
    'an explicit tombstone entry for the singleton deletes nothing',
    () async {
      final a = device(Build.fixed);
      await a.putFolder('x', 'Dark');
      await a.sync();

      final manifestPath = cloudPath('manifest', 'manifest');
      final manifest =
          jsonDecode(cloud.files[manifestPath]!) as Map<String, dynamic>;
      final key = entryKey(themeFoldersType, themeFoldersType);
      final entries = manifest['entries'] as Map<String, dynamic>;
      entries[key] = {
        ...(entries[key] as Map<String, dynamic>),
        'deleted': true,
        'updatedAt': 999999999,
      };
      cloud.files[manifestPath] = jsonEncode(manifest);

      final c = device(Build.fixed);
      await c.putFolder('y', 'Mine');
      await c.sync();
      await a.sync();
      for (final d in [a, c]) {
        expect(await d.themeFolders(), {'x': 'Dark', 'y': 'Mine'});
      }
    },
  );

  test('an unfixed K8 device keeps seeing and editing theme folders', () async {
    final a = device(Build.fixed);
    final k8 = device(Build.unfixedK8);
    await a.putFolder('x', 'Dark');
    await a.sync();
    await k8.sync();
    expect(await k8.themeFolders(), {'x': 'Dark'});

    clock.now = 2000;
    await k8.addMember('x', 't9', at: 2000);
    await k8.putFolder('k', 'From K8', updatedAt: 2000);
    await k8.sync();
    await a.sync();
    expect(await a.themeFolders(), {'x': 'Dark', 'k': 'From K8'});
    expect(await a.members('x'), {'t9'});
  });

  test('a device already damaged by an old build is repaired', () async {
    // Fixed device knows x; an unfixed K8 device pulled the bounced copy.
    final a = device(Build.fixed);
    final old = device(Build.preK8);
    await a.putFolder('x', 'Dark');
    await a.addMember('x', 't1');
    await a.sync();
    await old.sync();
    await old.putFolder('o1', 'Old notes', domain: 'lorebook');
    await old.sync();
    expect(cloudDomainOf('x'), 'lorebook');

    final damaged = device(Build.unfixedK8);
    await damaged.sync();
    expect(await damaged.lorebookFolderIds(), {'x', 'o1'});

    // That profile updates.
    final repaired = device(Build.fixed);
    for (final f in await damaged.folders.getAllFolderRows()) {
      await repaired.folders.upsertFolderRaw(f);
    }
    for (final m in await damaged.folders.getAllMembers()) {
      await repaired.folders.upsertMemberRaw(m);
    }
    repaired.manifest.stored = damaged.manifest.stored;
    await repaired.sync();

    expect(await repaired.themeFolders(), {'x': 'Dark'});
    expect(await repaired.lorebookFolderIds(), {'o1'});
    expect(await repaired.members('x'), {'t1'});
  });
}
