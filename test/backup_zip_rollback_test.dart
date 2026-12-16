import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/services/backup/backup_cancel.dart';
import 'package:glaze_flutter/core/services/backup/flutter_backup_importer.dart';
import 'package:glaze_flutter/core/services/image_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A ZIP restore that stops part-way through its tables must leave the
/// library as it was, not with some tables replaced and others not.
void main() {
  late Directory dir;
  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('glz_rollback_');
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customStatement('PRAGMA foreign_keys = ON');
    await db.customStatement(
      "INSERT INTO characters (char_id, name) VALUES ('old', 'Original')",
    );
    await db.customStatement(
      'INSERT INTO chat_sessions '
      '(session_id, character_id, session_index, messages_json) '
      "VALUES ('s1', 'old', 1, '[]')",
    );
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  /// A backup whose characters table is fine and whose chat_sessions table
  /// holds [sessions].
  File backup(String sessions) {
    final archive = Archive();
    void add(String name, String text) =>
        archive.addFile(ArchiveFile.bytes(name, utf8.encode(text)));
    add('manifest.json', jsonEncode({'schemaVersion': 3}));
    add('tables/characters.jsonl', '{"char_id":"new","name":"Incoming"}');
    add('tables/chat_sessions.jsonl', sessions);
    return File('${dir.path}/test.glz')
      ..writeAsBytesSync(ZipEncoder().encode(archive));
  }

  Future<void> expectUntouched() async {
    expect((await db.select(db.characters).getSingle()).charId, 'old');
    expect((await db.select(db.chatSessions).getSingle()).characterId, 'old');
    final fk = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(fk.data.values.single, 1);
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  }

  test('a cancel between tables rolls back the tables already done', () async {
    var cancelled = false;
    final importer = FlutterBackupImporter(
      db,
      ImageStorageService(dir.path),
      ImportCancellationToken.wrap(
        isCancelled: () => cancelled,
        check: () {
          if (cancelled) throw const ImportCancelledException();
        },
      ),
    );
    await expectLater(
      importer.importFromZipFile(
        backup('').path,
        onProgress: (stage) {
          if (stage == 'Importing chat_sessions...') cancelled = true;
        },
      ),
      throwsA(isA<ImportCancelledException>()),
    );
    await expectUntouched();
  });

  test('a rejected row rolls back the tables already done', () async {
    final importer = FlutterBackupImporter(db, ImageStorageService(dir.path));
    await expectLater(
      importer.importFromZipFile(
        backup('{"session_id":"missing-required-fields"}').path,
      ),
      throwsA(isA<Exception>()),
    );
    await expectUntouched();
  });

  test('a complete restore still replaces every table', () async {
    final importer = FlutterBackupImporter(db, ImageStorageService(dir.path));
    await importer.importFromZipFile(
      backup(
        '{"session_id":"s2","character_id":"new","session_index":1,'
        '"messages_json":"[]"}',
      ).path,
    );
    expect((await db.select(db.characters).getSingle()).charId, 'new');
    expect((await db.select(db.chatSessions).getSingle()).sessionId, 's2');
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
  });
}
