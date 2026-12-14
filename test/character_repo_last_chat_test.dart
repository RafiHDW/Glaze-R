import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/db/repositories/character_repo.dart';
import 'package:glaze_flutter/core/db/repositories/chat_repo.dart';
import 'package:glaze_flutter/core/models/character.dart';
import 'package:glaze_flutter/core/models/chat_message.dart';

void main() {
  late AppDatabase db;
  late CharacterRepo characters;
  late ChatRepo chats;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    characters = CharacterRepo(db);
    chats = ChatRepo(db);
    await characters.put(const Character(id: 'a', name: 'A'));
    await characters.put(const Character(id: 'b', name: 'B'));
  });

  tearDown(() => db.close());

  Future<void> chat(String characterId, int updatedAt) => chats.put(
    ChatSession(
      id: 's_$characterId',
      characterId: characterId,
      sessionIndex: 0,
      updatedAt: updatedAt,
    ),
  );

  // The order comes from a table only SQLite triggers write to, so the streams
  // have to be woken by the chat write itself.
  test('a chat reorders the open Last chat page', () async {
    await chat('a', 100);
    final orders = characters
        .watchPage(
          limit: 10,
          offset: 0,
          sort: CharacterSortField.lastChat,
          dir: CharacterSortDir.desc,
        )
        .map((page) => [for (final c in page) c.id].join());
    final reordered = expectLater(
      orders,
      emitsInOrder(['ab', emitsThrough('ba')]),
    );
    await pumpEventQueue();
    await chat('b', 200);
    await reordered;
  });

  test('a chat updates the last chat times', () async {
    await chat('a', 100);
    final updated = expectLater(
      chats.watchLastChatAtByCharacter(),
      emitsInOrder([
        {'a': 100},
        emitsThrough({'a': 100, 'b': 200}),
      ]),
    );
    await pumpEventQueue();
    await chat('b', 200);
    await updated;
  });
}
