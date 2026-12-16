import 'dart:convert';

import 'package:glaze_flutter/core/models/chat_message.dart';
import 'package:glaze_flutter/core/services/backup/backup_sync_history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/cloud_sync/sync_models.dart';

import 'stale_sync_harness.dart';

void main() {
  late SharedFakeCloud cloud;
  late Device a;
  late Device b;

  setUp(() async {
    cloud = SharedFakeCloud();
    a = await seededDevice(cloud);
    b = await syncedPeer('B', cloud);
  });

  Future<void> conflictingChat() async {
    a.chats.data['S'] = const ChatSession(
      id: 'S',
      characterId: 'X',
      sessionIndex: 1,
      updatedAt: 100,
    );
    await a.push();
    await b.pull();
    b.chats.data['S'] = b.chats.data['S']!.copyWith(
      updatedAt: 200,
      draft: 'offline edit',
    );
    await a.deleteChat('S');
    await a.deleteCharacter('X');
    await a.push();
    expect(keys(await b.pull()), unorderedEquals(['character:X', 'chat:S']));
  }

  for (final order in [
    ['character:X', 'chat:S'],
    ['chat:S', 'character:X'],
  ]) {
    test('keep chat and delete character is rejected: $order', () async {
      await conflictingChat();
      await expectLater(
        b.resolveMixed(order, {'character:X'}),
        throwsStateError,
      );
      expect(b.characters.data, contains('X'));
      expect(b.chats.data['S']?.draft, 'offline edit');
      expect(keys(await b.pull()), contains('character:X'));
      await b.resolveAll('local');
      expect(cloud.read('chat', 'S')?['draft'], 'offline edit');
    });
  }

  test('retained tracker edit prevents deleting its chat', () async {
    a.chats.data['S'] = const ChatSession(
      id: 'S',
      characterId: 'X',
      sessionIndex: 1,
    );
    await a.push();
    await b.pull();
    await b.trackerValues.insertRaw({'sessionId': 'S', 'value': 'offline'});
    await a.deleteChat('S');
    await a.push();
    expect(
      keys(await b.pull()),
      unorderedEquals(['chat:S', 'tracker_value:S']),
    );
    await expectLater(
      b.resolveMixed(['chat:S', 'tracker_value:S'], {'chat:S'}),
      throwsStateError,
    );
    expect(b.chats.data, contains('S'));
    expect(b.trackerValues.data['S']!.single['value'], 'offline');
  });

  test('keeping the character and deleting the chat is valid', () async {
    await conflictingChat();
    await b.resolveMixed(['character:X', 'chat:S'], {'chat:S'});
    expect(b.characterIds, ['X']);
    expect(b.chats.data, isEmpty);
    expect(cloud.read('character', 'X'), isNotNull);
  });

  test('choosing both deletions applies the cascade', () async {
    await conflictingChat();
    await b.resolveEach('cloud');
    expect(b.characterIds, isEmpty);
    expect(b.chats.data, isEmpty);
  });

  test('a new offline chat blocks automatic character cascade', () async {
    b.chats.data['new'] = const ChatSession(
      id: 'new',
      characterId: 'X',
      sessionIndex: 1,
    );
    await a.deleteCharacter('X');
    await a.push();
    expect(keys(await b.pull()), ['character:X']);
    expect(b.characterIds, ['X']);
    await b.resolveAll('local');
    expect(cloud.read('character', 'X'), isNotNull);
  });

  test('an accepted marker survives an older writer omitting it', () async {
    await a.deleteCharacter('X');
    await a.push();
    final legacy = cloud.manifest!;
    legacy.entries.remove('character:X');
    cloud.files[cloudPath('manifest', 'manifest')] = jsonEncode(
      legacy.toJson(),
    );
    await a.pull();
    await a.push();
    expect(cloud.manifest!.entries['character:X']!.deleted, isTrue);
    await b.fullSync();
    expect(b.characterIds, isEmpty);
  });

  test(
    'a failed conflict download cannot authorize deleting the edit',
    () async {
      await b.deleteCharacter('X');
      a.characters.data['X'] = character('X', name: 'changed');
      await a.push();
      expect(keys(await b.pull()), ['character:X']);
      cloud.downloadFailures.add(cloudPath('character', 'X'));
      await expectLater(b.resolveEach('cloud'), throwsA(anything));
      cloud.downloadFailures.clear();
      expect((await b.push()).needsPull, greaterThan(0));
      expect(cloud.read('character', 'X')?['name'], 'changed');
    },
  );

  test('restoring an old copy asks before applying a newer deletion', () async {
    await a.deleteCharacter('X');
    await a.push();
    await b.run(BackupSyncHistory.reset);
    expect(keys(await b.fullSync()), ['character:X']);
    expect(b.characterIds, ['X']);
    expect(cloud.manifest!.entries['character:X']!.deleted, isTrue);
  });

  test('pull before push preserves the queued deletion', () async {
    await a.deleteCharacter('X');
    expect(await a.pull(), isEmpty);
    expect(a.characterIds, isEmpty);
    await a.push();
    await b.pull();
    expect(b.characterIds, isEmpty);
  });

  test(
    'a fresh writer preserves deletion through repeated stale pushes',
    () async {
      await a.deleteCharacter('X');
      await a.push();
      await Device('fresh', cloud).push();
      for (var i = 0; i < 2; i++) {
        expect((await b.push()).needsPull, greaterThan(0));
        expect(cloud.read('character', 'X'), isNull);
      }
      expect(await b.pull(), isEmpty);
      expect(b.characterIds, isEmpty);
    },
  );

  test('a stopped publication protects the deletion before retry', () async {
    final path = cloudPath('manifest', 'manifest');
    cloud.uploadFailures.add(path);
    await a.deleteCharacter('X');
    await expectLater(a.push(), throwsA(anything));
    cloud.uploadFailures.clear();
    expect((await b.push()).needsPull, greaterThan(0));
    await a.push();
    await b.pull();
    expect(b.characterIds, isEmpty);
    expect(cloud.manifest!.entries['character:X']!.deleted, isTrue);
  });

  for (final choice in ['local', 'cloud']) {
    test('offline edit versus deletion, keep $choice', () async {
      b.characters.data['X'] = character('X', name: 'offline');
      await a.deleteCharacter('X');
      await a.push();
      expect(keys(await b.fullSync()), ['character:X']);
      await b.resolveEach(choice);
      expect(await b.fullSync(), isEmpty);
      expect(await a.pull(), isEmpty);
      expect(
        a.characters.data['X']?.name,
        choice == 'local' ? 'offline' : null,
      );
    });
  }

  test('keep a pending deletion over a concurrent edit', () async {
    await b.deleteCharacter('X');
    a.characters.data['X'] = character('X', name: 'edited');
    await a.push();
    expect(keys(await b.fullSync()), ['character:X']);
    await b.resolveAll('local');
    await a.pull();
    expect(a.characterIds, isEmpty);
  });

  test(
    'restore after accepting deletion survives a pull before upload',
    () async {
      await a.deleteCharacter('X');
      await a.push();
      await b.pull();
      await b.push();
      b.characters.data['X'] = character('X', name: 'restored');
      expect(await b.pull(), isEmpty);
      await b.push();
      expect(await a.pull(), isEmpty);
      expect(a.characters.data['X']?.name, 'restored');
    },
  );
}
