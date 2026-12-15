import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/db/repositories/folder_repo.dart';
import 'package:glaze_flutter/core/db/repositories/preset_folder_repo.dart';
import 'package:glaze_flutter/core/models/folder.dart';
import 'package:glaze_flutter/features/cloud_sync/adapters/folder_sync_store.dart';
import 'package:glaze_flutter/core/application/sync_repo_interfaces.dart';
import 'package:glaze_flutter/features/cloud_sync/adapters/theme_folder_sync_journal.dart';
import 'package:glaze_flutter/features/cloud_sync/adapters/theme_folder_sync_store.dart';
import 'package:glaze_flutter/features/cloud_sync/services/theme_folder_state.dart';

/// The journal's two slots in memory. [value] is the primary slot.
class MemoryStateStorage implements ThemeFolderSyncStateStorage {
  final Map<String, String> slots = {};

  /// Called before each write; may throw to simulate a failed write.
  void Function(String slot, String value)? beforeWrite;

  /// Async work run (once) before the next write, e.g. a concurrent edit.
  Future<void> Function()? hook;

  String? get value => slots[ThemeFolderJournal.primary];
  set value(String? v) => v == null
      ? slots.remove(ThemeFolderJournal.primary)
      : slots[ThemeFolderJournal.primary] = v;

  @override
  Future<String?> read(String slot) async => slots[slot];

  @override
  Future<void> write(String slot, String v) async {
    final pending = hook;
    hook = null;
    await pending?.call();
    beforeWrite?.call(slot, v);
    slots[slot] = v;
  }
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
    // The app always passes the lookups; no lorebooks exist here.
    store = ThemeFolderSyncStore(
      db,
      storage: storage,
      now: clock.call,
      lorebookIds: () async => <String>{},
    );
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

  group('repair of bounced folders', () {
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

    test('moves bounced folders back on every merge, nothing else', () async {
      await insertFolder('bounced', 'lorebook', 'Dark themes');
      await insertMember('bounced', 't1');
      await insertMember('bounced', 't2');
      await insertFolder('mixed', 'lorebook', 'Mixed');
      await insertMember('mixed', 't1');
      await insertMember('mixed', 'book-1');
      await insertFolder('empty', 'lorebook', 'Empty');
      await insertFolder('real', 'lorebook', 'Worlds');
      await insertMember('real', 'book-1');
      await insertFolder('orphan', 'lorebook', 'Orphans');
      await insertMember('orphan', 'gone-book');
      await insertFolder('people', 'persona', 'People');
      await insertMember('people', 't1');

      await repairing.merge();

      expect((await repo.getFolders(FolderDomain.theme)).single.id, 'bounced');
      expect(
        (await repo.getFolders(FolderDomain.lorebook)).map((f) => f.id).toSet(),
        {'mixed', 'empty', 'real', 'orphan'},
      );
      expect((await repo.getFolders(FolderDomain.persona)).single.id, 'people');

      // A folder bounced later (its ID never known here) is repaired too:
      // the repair does not depend on a one-time flag.
      await insertFolder('later', 'lorebook', 'Later');
      await insertMember('later', 't1');
      await repairing.merge();
      expect(
        (await repo.getFolders(FolderDomain.theme)).map((f) => f.id).toSet(),
        {'bounced', 'later'},
      );
    });

    test('a failing lookup skips the repair without failing', () async {
      final failing = ThemeFolderSyncStore(
        db,
        storage: storage,
        now: clock.call,
        themeIds: () async => {'t1'},
        lorebookIds: () async => throw StateError('not loaded'),
      );
      await insertFolder('bounced', 'lorebook', 'Dark themes');
      await insertMember('bounced', 't1');
      await failing.merge();
      expect(await repo.getFolders(FolderDomain.theme), isEmpty);
      // Once the lookup works, the repair runs.
      await repairing.merge();
      expect((await repo.getFolders(FolderDomain.theme)).single.id, 'bounced');
    });
  });

  Map<String, dynamic> cloudWith(
    List<ThemeFolderRecord> folders, [
    List<ThemeFolderMemberRecord> members = const [],
  ]) => ThemeFolderState(
    folders: {for (final f in folders) f.id: f},
    members: {for (final m in members) m.key: m},
  ).toJson();

  Future<Map<String, String>> themeNames() async => {
    for (final f in await repo.getFolders(FolderDomain.theme)) f.id: f.name,
  };

  group('other domains', () {
    test('a cloud record never deletes or takes over another domain', () async {
      await insertFolder('x', 'persona', 'People');
      await insertMember('x', 'p');
      await store.merge(
        cloud: cloudWith([const ThemeFolderRecord.tombstone('x', 200)]),
      );
      expect((await repo.getFolders(FolderDomain.persona)).single.id, 'x');
      expect((await repo.getAllMembers()).single.memberId, 'p');

      await store.merge(
        cloud: cloudWith([
          const ThemeFolderRecord(id: 'x', name: 'Dark', version: 300),
        ]),
      );
      expect((await repo.getFolders(FolderDomain.persona)).single.id, 'x');
      expect(await themeNames(), isEmpty);
      // The record is kept, not taken for a local deletion.
      expect((await payload()).folders['x']!.deleted, isFalse);
    });

    test(
      'a lorebook folder holding a lorebook is not a theme folder',
      () async {
        final guarded = ThemeFolderSyncStore(
          db,
          storage: storage,
          now: clock.call,
          themeIds: () async => {'t1'},
          lorebookIds: () async => {'book-1'},
        );
        await insertFolder('x', 'lorebook', 'Worlds');
        await insertMember('x', 'book-1');
        await guarded.merge(
          cloud: cloudWith([const ThemeFolderRecord.tombstone('x', 200)]),
        );
        expect((await repo.getFolders(FolderDomain.lorebook)).single.id, 'x');
        expect((await repo.getAllMembers()).single.memberId, 'book-1');
      },
    );
  });

  group('edits made while a merge runs', () {
    final unrelated = [
      const ThemeFolderRecord(id: 'y', name: 'Other', version: 150),
    ];

    test('a rename is not overwritten', () async {
      await insertFolder('x', 'theme', 'Original');
      storage.hook = () => repo.rename('x', 'Edited');
      await store.merge(cloud: cloudWith(unrelated));
      expect(await themeNames(), {'x': 'Edited', 'y': 'Other'});
    });

    test('a membership change is not overwritten', () async {
      await insertFolder('x', 'theme', 'Dark');
      await insertMember('x', 't1');
      await store.payload();
      storage.hook = () async {
        await repo.removeMember('x', 't1');
        await insertMember('x', 't2', at: 900);
      };
      await store.merge(cloud: cloudWith(unrelated));
      expect((await repo.getAllMembers()).map((m) => m.memberId).toSet(), {
        't2',
      });
      final members = (await payload()).members;
      expect(
        members[ThemeFolderMemberRecord.memberKey('x', 't1')]!.deleted,
        isTrue,
      );
    });

    test('a deletion is not undone', () async {
      await insertFolder('x', 'theme', 'Dark');
      await insertFolder('z', 'theme', 'Gone');
      await store.payload();
      storage.hook = () => repo.delete('z');
      await store.merge(cloud: cloudWith(unrelated));
      expect(await themeNames(), {'x': 'Dark', 'y': 'Other'});
      expect((await payload()).folders['z']!.deleted, isTrue);
    });

    test(
      'rows that keep changing end in an error, never an overwrite',
      () async {
        await insertFolder('x', 'theme', 'Original');
        var n = 0;
        Future<void> edit() async {
          n++;
          await repo.rename('x', 'Edit $n');
          storage.hook = edit;
        }

        storage.hook = edit;
        await expectLater(
          store.merge(cloud: cloudWith(unrelated)),
          throwsA(isA<ThemeFolderSyncStateException>()),
        );
        storage.hook = null;
        expect(await themeNames(), {'x': 'Edit $n'});
      },
    );
  });

  group('interrupted persistence', () {
    final tombstone = [const ThemeFolderRecord.tombstone('x', 200)];
    final rename = [
      const ThemeFolderRecord(id: 'x', name: 'New', version: 300),
    ];

    test(
      'a merge stopped after the database commit keeps its result',
      () async {
        await insertFolder('x', 'theme', 'Original', updatedAt: 100);
        await store.payload();
        // The save after the commit fails: the journal still says "pending".
        var sawPending = false;
        storage.beforeWrite = (slot, value) {
          if (value.contains('"pending"')) {
            sawPending = true;
          } else if (sawPending) {
            throw Exception('disk full');
          }
        };
        await expectLater(
          store.merge(cloud: cloudWith(tombstone)),
          throwsA(anything),
        );
        expect(await themeNames(), isEmpty, reason: 'the commit landed');

        // Restart much later; the cloud now holds a newer rename.
        storage.beforeWrite = null;
        clock.now = 1000;
        final restarted = ThemeFolderSyncStore(
          db,
          storage: storage,
          now: clock.call,
        );
        await restarted.merge(cloud: cloudWith(rename));
        expect(await themeNames(), {'x': 'New'});
        expect(
          ThemeFolderState.fromJson(
            await restarted.payload(),
          ).folders['x']!.version,
          300,
        );
      },
    );

    test('an older primary slot loses to the newer mirror', () async {
      await insertFolder('x', 'theme', 'Original', updatedAt: 100);
      await store.payload();
      final prior = storage.value;
      await store.merge(cloud: cloudWith(tombstone));
      storage.value = prior;
      await store.merge(cloud: cloudWith(rename));
      expect(await themeNames(), {'x': 'New'});
    });

    test('a failed save before the commit leaves the rows alone', () async {
      await insertFolder('x', 'theme', 'Dark');
      await store.payload();
      storage.beforeWrite = (slot, value) {
        if (value.contains('"pending"')) throw Exception('disk full');
      };
      await expectLater(
        store.merge(
          cloud: cloudWith([
            const ThemeFolderRecord(id: 'y', name: 'Other', version: 150),
          ]),
        ),
        throwsA(anything),
      );
      expect(await themeNames(), {'x': 'Dark'});
      storage.beforeWrite = null;
      await store.merge(
        cloud: cloudWith([
          const ThemeFolderRecord(id: 'y', name: 'Other', version: 150),
        ]),
      );
      expect(await themeNames(), {'x': 'Dark', 'y': 'Other'});
    });

    test('a damaged primary slot falls back to the mirror', () async {
      await insertFolder('x', 'theme', 'Dark');
      final synced = await store.payload();
      await repo.delete('x'); // not yet seen by sync
      storage.value = '{bad';
      await store.merge(cloud: synced);
      expect(await themeNames(), isEmpty);
      expect((await payload()).folders['x']!.deleted, isTrue);
    });

    test(
      'both slots damaged: reported once, kept aside, then a fresh start',
      () async {
        await insertFolder('x', 'theme', 'Dark');
        storage.slots[ThemeFolderJournal.primary] = '{bad';
        storage.slots[ThemeFolderJournal.mirror] = '[1]';
        await expectLater(
          store.merge(),
          throwsA(isA<ThemeFolderSyncStateException>()),
        );
        expect(storage.slots[ThemeFolderJournal.quarantine], contains('{bad'));
        await store.merge();
        expect((await payload()).folders.keys, ['x']);
      },
    );
  });

  group('memberships and pruning', () {
    test(
      'a folder deleted by the cloud keeps its members for its return',
      () async {
        await insertFolder('x', 'theme', 'Dark');
        await insertMember('x', 't1');
        await store.payload();
        await store.merge(
          cloud: cloudWith([const ThemeFolderRecord.tombstone('x', 200)]),
        );
        expect(await repo.getAllMembers(), isEmpty);
        await store.merge(
          cloud: cloudWith([
            const ThemeFolderRecord(id: 'x', name: 'Back', version: 300),
          ]),
        );
        expect((await repo.getAllMembers()).single.memberId, 't1');
      },
    );

    test('old tombstones leave the payload', () async {
      await insertFolder('x', 'theme', 'Dark');
      await store.payload();
      clock.now = 2000;
      await repo.delete('x');
      expect((await payload()).folders['x']!.deleted, isTrue);
      clock.now = 2001 + ThemeFolderSyncStore.tombstoneLifetimeSeconds;
      await store.merge();
      expect((await payload()).folders, isEmpty);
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

  // Codex re-review of 1c52e81d: five follow-up findings.
  group('second review follow-up', () {
    test('a cloud payload that is not well formed is refused, not read as '
        'empty', () async {
      await insertFolder('x', 'theme', 'Dark');
      await store.payload();
      for (final bad in <Map<String, dynamic>>[
        {},
        {'__themeFolders': 1, 'folders': <Object>[]},
        {
          '__themeFolders': 1,
          'folders': [
            {'folderId': 'x', 'version': '9', 'deleted': true},
          ],
          'members': <Object>[],
        },
      ]) {
        await expectLater(
          store.merge(cloud: bad),
          throwsA(isA<ThemeFolderSyncStateException>()),
        );
      }
      expect(await themeNames(), {'x': 'Dark'});
    });

    test(
      'a newer cloud format asks for an update and changes nothing',
      () async {
        await insertFolder('x', 'theme', 'Dark');
        final before = jsonEncode(await store.payload());
        await expectLater(
          store.merge(
            cloud: {
              '__themeFolders': 2,
              'folders': <Object>[],
              'members': <Object>[],
            },
          ),
          throwsA(isA<ThemeFolderUpdateRequiredException>()),
        );
        expect(await themeNames(), {'x': 'Dark'});
        expect(jsonEncode(await store.payload()), before);
      },
    );

    test('a failed theme lookup keeps a real lorebook folder', () async {
      final store = ThemeFolderSyncStore(
        db,
        storage: storage,
        now: clock.call,
        themeIds: () async => throw StateError('temporarily unavailable'),
        lorebookIds: () async => {'book'},
      );
      await insertFolder('x', 'lorebook', 'Worlds');
      await insertMember('x', 'book');
      await store.merge(
        cloud: cloudWith([const ThemeFolderRecord.tombstone('x', 200)]),
      );
      expect((await repo.getFolders(FolderDomain.lorebook)).single.id, 'x');
      expect((await repo.getAllMembers()).single.memberId, 'book');
    });

    test('a failed or missing lorebook lookup keeps every lorebook row until '
        'it works', () async {
      await insertFolder('x', 'lorebook', 'Dark');
      await insertMember('x', 't1');
      final tombstone = cloudWith([
        const ThemeFolderRecord.tombstone('x', 200),
      ]);
      for (final blind in [
        ThemeFolderSyncStore(db, storage: storage, now: clock.call),
        ThemeFolderSyncStore(
          db,
          storage: storage,
          now: clock.call,
          themeIds: () async => {'t1'},
          lorebookIds: () async => throw StateError('not loaded'),
        ),
      ]) {
        await blind.merge(cloud: tombstone);
        expect((await repo.getFolders(FolderDomain.lorebook)).single.id, 'x');
        // Kept in the history, not taken for a local edit.
        expect((await blind.ownership()).owns('x', 'lorebook', ['t1']), false);
      }
      // The lookup works again: the bounced copy of the deleted theme folder
      // goes.
      await store.merge(cloud: tombstone);
      expect(await repo.getFolders(FolderDomain.lorebook), isEmpty);
      expect((await payload()).folders['x']!.deleted, isTrue);
    });

    test(
      'generic apply keeps a persona folder that the merge protected',
      () async {
        final generic = FolderSyncStore(db, repo, PresetFolderRepo(db), store);
        await insertFolder('x', 'persona', 'People');
        await insertMember('x', 'person');
        await store.merge(
          cloud: cloudWith([const ThemeFolderRecord.tombstone('x', 200)]),
        );
        await generic.applyAll(await generic.getAll());
        expect((await repo.getFolders(FolderDomain.persona)).single.id, 'x');
        expect((await repo.getAllMembers()).single.memberId, 'person');
        // The theme history still has its tombstone.
        expect((await payload()).folders['x']!.deleted, isTrue);
      },
    );

    test('generic apply follows the same rule for every domain', () async {
      final generic = FolderSyncStore(db, repo, PresetFolderRepo(db), store);
      await store.merge(
        cloud: cloudWith([
          for (final id in ['bounced', 'real', 'img', 'rx', 'future'])
            ThemeFolderRecord.tombstone(id, 200),
        ]),
      );
      await generic.applyAll({
        'genericFolders': [
          {'folderId': 'bounced', 'domain': 'lorebook', 'name': 'Dark'},
          {'folderId': 'real', 'domain': 'lorebook', 'name': 'Worlds'},
          {'folderId': 'img', 'domain': 'imageStyle', 'name': 'Styles'},
          {'folderId': 'rx', 'domain': 'regex', 'name': 'Rules'},
          {'folderId': 'future', 'domain': 'someFutureDomain', 'name': 'F'},
        ],
        'genericMembers': [
          {'folderId': 'bounced', 'memberId': 't1', 'addedAt': 1},
          {'folderId': 'real', 'memberId': 'book-1', 'addedAt': 1},
          {'folderId': 'real', 'memberId': 't1', 'addedAt': 1},
          {'folderId': 'img', 'memberId': 's1', 'addedAt': 1},
        ],
      });
      // The lorebook lookup here knows no lorebooks, so book-1 is unknown:
      // a store that knows it keeps "real".
      final known = ThemeFolderSyncStore(
        db,
        storage: storage,
        now: clock.call,
        lorebookIds: () async => {'book-1'},
      );
      final rows = {
        for (final r in await repo.getAllFolderRows()) r.folderId: r.domain,
      };
      expect(rows, {
        'img': 'imageStyle',
        'rx': 'regex',
        'future': 'someFutureDomain',
      });
      await FolderSyncStore(db, repo, PresetFolderRepo(db), known).applyAll({
        'genericFolders': [
          {'folderId': 'bounced', 'domain': 'lorebook', 'name': 'Dark'},
          {'folderId': 'real', 'domain': 'lorebook', 'name': 'Worlds'},
        ],
        'genericMembers': [
          {'folderId': 'bounced', 'memberId': 't1', 'addedAt': 1},
          {'folderId': 'real', 'memberId': 'book-1', 'addedAt': 1},
        ],
      });
      expect((await repo.getFolders(FolderDomain.lorebook)).single.id, 'real');
      expect((await repo.getAllMembers()).single.memberId, 'book-1');
      // A failed lookup keeps both: either could be a real lorebook folder.
      final blind = ThemeFolderSyncStore(
        db,
        storage: storage,
        now: clock.call,
        lorebookIds: () async => throw StateError('not loaded'),
      );
      await FolderSyncStore(db, repo, PresetFolderRepo(db), blind).applyAll({
        'genericFolders': [
          {'folderId': 'bounced', 'domain': 'lorebook', 'name': 'Dark'},
          {'folderId': 'real', 'domain': 'lorebook', 'name': 'Worlds'},
        ],
        'genericMembers': <Object>[],
      });
      expect(
        (await repo.getFolders(FolderDomain.lorebook)).map((f) => f.id).toSet(),
        {'bounced', 'real'},
      );
    });

    test('a bad record in the primary slot falls back to the mirror', () async {
      await insertFolder('x', 'theme', 'Dark');
      final synced = await store.payload();
      await repo.delete('x'); // not yet seen by sync
      final saved = jsonDecode(storage.value!) as Map<String, dynamic>;
      ((saved['state'] as Map)['folders'] as List)[0]['name'] = 123;
      storage.value = jsonEncode(saved);
      await store.merge(cloud: synced);
      expect(await themeNames(), isEmpty);
      expect((await payload()).folders['x']!.deleted, isTrue);
      expect(storage.slots[ThemeFolderJournal.quarantine], isNull);
    });

    test(
      'a newer slot that is not well formed loses to an older good one',
      () async {
        await insertFolder('x', 'theme', 'Dark');
        await store.payload();
        final good = storage.slots[ThemeFolderJournal.mirror]!;
        final seq = (jsonDecode(good) as Map)['seq'] as int;
        for (final bad in [
          {'seq': seq + 5, 'state': <String, dynamic>{}},
          {'seq': seq + 5, 'state': jsonDecode(good)['state'], 'pending': 3},
          {'seq': '${seq + 5}', 'state': jsonDecode(good)['state']},
        ]) {
          storage.value = jsonEncode(bad);
          storage.slots[ThemeFolderJournal.mirror] = good;
          await repo.delete('x');
          await store.merge();
          expect((await payload()).folders['x']!.deleted, isTrue);
          await insertFolder('x', 'theme', 'Dark', updatedAt: 1000 + seq);
          await store.payload();
        }
        expect(storage.slots[ThemeFolderJournal.quarantine], isNull);
      },
    );
  });
}
