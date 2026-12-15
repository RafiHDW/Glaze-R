import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/db/repositories/folder_repo.dart';
import 'package:glaze_flutter/core/db/repositories/preset_folder_repo.dart';
import 'package:glaze_flutter/core/models/folder.dart';
import 'package:glaze_flutter/features/cloud_sync/adapters/folder_sync_store.dart';
import 'package:glaze_flutter/features/cloud_sync/adapters/theme_folder_sync_store.dart';
import 'package:glaze_flutter/features/cloud_sync/services/theme_folder_state.dart';

class MemoryStateStorage implements ThemeFolderSyncStateStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
}

class Clock {
  int now = 1000;
  int call() => now;
}

void main() {
  late AppDatabase db;
  late FolderRepo repo;
  late MemoryStateStorage storage;
  late Clock clock;
  late ThemeFolderSyncStore store;

  Future<void> insertFolder(
    String id,
    String domain,
    String name, {
    int updatedAt = 100,
    int sortOrder = 0,
  }) => repo.upsertFolderRaw(
    FolderRow(
      folderId: id,
      domain: domain,
      name: name,
      sortOrder: sortOrder,
      createdAt: 50,
      updatedAt: updatedAt,
    ),
  );

  Future<void> insertMember(String folderId, String memberId, {int at = 100}) =>
      repo.upsertMemberRaw(
        FolderMemberRow(folderId: folderId, memberId: memberId, addedAt: at),
      );

  Future<ThemeFolderState> payload() async =>
      ThemeFolderState.fromJson(await store.payload());

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = FolderRepo(db);
    storage = MemoryStateStorage();
    clock = Clock();
    store = ThemeFolderSyncStore(db, storage: storage, now: clock.call);
  });

  tearDown(() => db.close());

  group('local changes', () {
    test(
      'existing K8 theme folders become the first state as they are',
      () async {
        await insertFolder('f1', 'theme', 'Dark', updatedAt: 70, sortOrder: 3);
        await insertMember('f1', 't1', at: 80);

        final state = await payload();
        final f1 = state.folders['f1']!;
        expect(f1.name, 'Dark');
        expect(f1.version, 70);
        expect(f1.sortOrder, 3);
        expect(state.liveMembers.single.version, 80);
      },
    );

    test('payload is stable between calls', () async {
      await insertFolder('f1', 'theme', 'Dark');
      await store.payload();
      await repo.delete('f1');
      clock.now = 2000;
      final first = jsonEncode(await store.payload());
      clock.now = 3000;
      expect(jsonEncode(await store.payload()), first);
    });

    test(
      'a deleted folder becomes a tombstone stamped when first seen',
      () async {
        await insertFolder('f1', 'theme', 'Dark');
        await insertMember('f1', 't1');
        await store.payload();

        clock.now = 2000;
        await repo.delete('f1');
        final state = await payload();
        expect(state.folders['f1']!.deleted, isTrue);
        expect(state.folders['f1']!.version, 2000);
        // Memberships keep their record; they are not live without the folder.
        expect(state.members.values.single.deleted, isFalse);
        expect(state.liveMembers, isEmpty);
      },
    );

    test('a removed membership becomes a tombstone', () async {
      await insertFolder('f1', 'theme', 'Dark');
      await insertMember('f1', 't1');
      await store.payload();

      clock.now = 2000;
      await repo.removeMember('f1', 't1');
      final m = (await payload()).members.values.single;
      expect(m.deleted, isTrue);
      expect(m.version, 2000);
    });

    test('an edit without a newer clock still gets a newer version', () async {
      await insertFolder('f1', 'theme', 'Dark', updatedAt: 500);
      await store.payload();
      // Same updatedAt, different content (e.g. a restore wrote the row).
      await insertFolder('f1', 'theme', 'Darker', updatedAt: 500);
      final f1 = (await payload()).folders['f1']!;
      expect(f1.name, 'Darker');
      expect(f1.version, 1000);
    });

    test('other domains never enter the state', () async {
      await insertFolder('l1', 'lorebook', 'Worlds');
      await insertFolder('x1', 'someFutureDomain', 'Future');
      expect((await payload()).folders, isEmpty);
    });
  });

  group('merge', () {
    test('applies cloud folders and keeps unrelated domains', () async {
      await insertFolder('l1', 'lorebook', 'Worlds');
      await insertMember('l1', 'book-1');
      final cloud = ThemeFolderState(
        folders: {
          'f1': const ThemeFolderRecord(
            id: 'f1',
            name: 'Dark',
            sortOrder: 4,
            createdAt: 3,
            version: 90,
          ),
        },
        members: {
          ThemeFolderMemberRecord.memberKey(
            'f1',
            't1',
          ): const ThemeFolderMemberRecord(
            folderId: 'f1',
            memberId: 't1',
            version: 90,
          ),
        },
      ).toJson();

      await store.merge(cloud: cloud);

      final themes = await repo.getFolders(FolderDomain.theme);
      expect(themes.single.name, 'Dark');
      expect(themes.single.sortOrder, 4);
      expect(
        (await repo.getFolders(FolderDomain.lorebook)).single.name,
        'Worlds',
      );
      final members = await repo.getAllMembers();
      expect(members.map((m) => '${m.folderId}/${m.memberId}').toSet(), {
        'l1/book-1',
        'f1/t1',
      });
    });

    test('a cloud tombstone deletes the local folder', () async {
      await insertFolder('f1', 'theme', 'Dark', updatedAt: 100);
      await store.merge(
        cloud: ThemeFolderState(
          folders: {'f1': const ThemeFolderRecord.tombstone('f1', 200)},
        ).toJson(),
      );
      expect(await repo.getFolders(FolderDomain.theme), isEmpty);
      expect((await payload()).folders['f1']!.deleted, isTrue);
    });

    test('a theme folder ID held by a lorebook row moves back', () async {
      // What an unfixed K8 device holds after pulling a bounced payload.
      await insertFolder('f1', 'lorebook', 'Dark');
      await insertMember('f1', 't1');
      await store.merge(
        cloud: ThemeFolderState(
          folders: {
            'f1': const ThemeFolderRecord(id: 'f1', name: 'Dark', version: 90),
          },
          members: {
            ThemeFolderMemberRecord.memberKey(
              'f1',
              't1',
            ): const ThemeFolderMemberRecord(
              folderId: 'f1',
              memberId: 't1',
              version: 90,
            ),
          },
        ).toJson(),
      );
      expect(await repo.getFolders(FolderDomain.lorebook), isEmpty);
      expect((await repo.getFolders(FolderDomain.theme)).single.id, 'f1');
      expect((await repo.getAllMembers()).single.memberId, 't1');
    });

    test('merging the same cloud copy twice changes nothing', () async {
      await insertFolder('f1', 'theme', 'Dark');
      final cloud = (await store.payload());
      await store.merge(cloud: cloud);
      final once = jsonEncode(await store.payload());
      await store.merge(cloud: cloud);
      expect(jsonEncode(await store.payload()), once);
    });
  });

  group('one-time repair', () {
    late ThemeFolderSyncStore repairing;

    setUp(() {
      repairing = ThemeFolderSyncStore(
        db,
        storage: storage,
        now: clock.call,
        themeIds: () async => {'default', 't1', 't2'},
        lorebookIds: () async => {'book-1'},
      );
    });

    test('moves bounced folders back, only once', () async {
      await insertFolder('bounced', 'lorebook', 'Dark themes');
      await insertMember('bounced', 't1');
      await insertMember('bounced', 't2');
      await insertFolder('mixed', 'lorebook', 'Mixed');
      await insertMember('mixed', 't1');
      await insertMember('mixed', 'book-1');
      await insertFolder('empty', 'lorebook', 'Empty');
      await insertFolder('real', 'lorebook', 'Worlds');
      await insertMember('real', 'book-1');

      await repairing.merge();

      expect((await repo.getFolders(FolderDomain.theme)).single.id, 'bounced');
      expect(
        (await repo.getFolders(FolderDomain.lorebook)).map((f) => f.id).toSet(),
        {'mixed', 'empty', 'real'},
      );

      // A later folder of the same shape is left alone.
      await insertFolder('later', 'lorebook', 'Later');
      await insertMember('later', 't1');
      await repairing.merge();
      expect(
        (await repo.getFolders(FolderDomain.lorebook)).map((f) => f.id),
        contains('later'),
      );
    });
  });

  group('FolderSyncStore with theme folders', () {
    late FolderSyncStore folders;

    setUp(() {
      folders = FolderSyncStore(db, repo, PresetFolderRepo(db), store);
    });

    test('getAll keeps unknown domains and theme rows raw', () async {
      await insertFolder('x1', 'someFutureDomain', 'Future');
      await insertFolder('f1', 'theme', 'Dark');
      final domains = {
        for (final f in (await folders.getAll())['genericFolders'] as List)
          (f as Map)['folderId']: f['domain'],
      };
      expect(domains, {'x1': 'someFutureDomain', 'f1': 'theme'});
    });

    test('applyAll keeps local theme folders, ordering and members', () async {
      await insertFolder('f1', 'theme', 'Dark', sortOrder: 9);
      await insertMember('f1', 't1');
      await insertFolder('l-old', 'lorebook', 'Old');

      await folders.applyAll({
        'genericFolders': [
          {'folderId': 'l-new', 'domain': 'lorebook', 'name': 'New'},
        ],
        'genericMembers': [
          {'folderId': 'l-new', 'memberId': 'book-1', 'addedAt': 1},
        ],
      });

      final theme = (await repo.getFolders(FolderDomain.theme)).single;
      expect(theme.sortOrder, 9);
      expect((await repo.getFolders(FolderDomain.lorebook)).map((f) => f.id), [
        'l-new',
      ]);
      expect((await repo.getAllMembers()).map((m) => m.memberId).toSet(), {
        't1',
        'book-1',
      });
    });

    test('applyAll drops a lorebook copy of a known theme folder', () async {
      await insertFolder('f1', 'theme', 'Dark');
      await store.payload();
      await repo.delete('f1'); // known through its tombstone
      await store.payload();

      await folders.applyAll({
        'genericFolders': [
          {'folderId': 'f1', 'domain': 'lorebook', 'name': 'Dark'},
          {'folderId': 'f2', 'domain': 'theme', 'name': 'Light'},
        ],
        'genericMembers': [
          {'folderId': 'f1', 'memberId': 't1', 'addedAt': 1},
          {'folderId': 'f2', 'memberId': 't2', 'addedAt': 1},
        ],
      });

      expect(await repo.getFolders(FolderDomain.lorebook), isEmpty);
      // Theme rows in this payload are the theme store's to apply.
      expect(await repo.getFolders(FolderDomain.theme), isEmpty);
      expect(await repo.getAllMembers(), isEmpty);
    });
  });
}
