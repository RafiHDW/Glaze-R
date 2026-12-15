import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/features/cloud_sync/services/theme_folder_state.dart';

ThemeFolderState _state({
  List<ThemeFolderRecord> folders = const [],
  List<ThemeFolderMemberRecord> members = const [],
}) => ThemeFolderState(
  folders: {for (final f in folders) f.id: f},
  members: {for (final m in members) m.key: m},
);

ThemeFolderRecord _folder(String id, String name, int version) =>
    ThemeFolderRecord(id: id, name: name, sortOrder: 10, version: version);

ThemeFolderMemberRecord _member(
  String folderId,
  String memberId,
  int version, {
  bool deleted = false,
}) => ThemeFolderMemberRecord(
  folderId: folderId,
  memberId: memberId,
  version: version,
  deleted: deleted,
);

String _encode(ThemeFolderState s) => jsonEncode(s.toJson());

void main() {
  test('newer version wins for folders and memberships', () {
    final a = _state(
      folders: [_folder('f1', 'Old', 10)],
      members: [_member('f1', 't1', 10)],
    );
    final b = _state(
      folders: [_folder('f1', 'New', 20)],
      members: [_member('f1', 't1', 20, deleted: true)],
    );
    final merged = a.merge(b);
    expect(merged.folders['f1']!.name, 'New');
    expect(merged.liveMembers, isEmpty);
  });

  test('a later deletion beats an older rename and vice versa', () {
    final renamed = _state(folders: [_folder('f1', 'Renamed', 30)]);
    final deletedEarlier = _state(
      folders: [const ThemeFolderRecord.tombstone('f1', 20)],
    );
    final deletedLater = _state(
      folders: [const ThemeFolderRecord.tombstone('f1', 40)],
    );
    expect(renamed.merge(deletedEarlier).folders['f1']!.deleted, isFalse);
    expect(renamed.merge(deletedLater).folders['f1']!.deleted, isTrue);
  });

  test('merge is order independent, ties included', () {
    final a = _state(
      folders: [_folder('f1', 'A', 10), _folder('f2', 'Two', 5)],
      members: [_member('f1', 't1', 10), _member('f2', 't2', 5)],
    );
    final b = _state(
      folders: [
        _folder('f1', 'B', 10),
        const ThemeFolderRecord.tombstone('f2', 5),
      ],
      members: [_member('f1', 't1', 10, deleted: true)],
    );
    final c = _state(folders: [_folder('f3', 'Three', 1)]);
    final abc = a.merge(b).merge(c);
    expect(_encode(abc), _encode(c.merge(b).merge(a)));
    expect(_encode(abc), _encode(b.merge(a).merge(c)));
    // Tie on version: the tombstone wins.
    expect(abc.folders['f2']!.deleted, isTrue);
    expect(
      abc.members[ThemeFolderMemberRecord.memberKey('f1', 't1')]!.deleted,
      isTrue,
    );
  });

  test('payload round-trips and is canonical', () {
    final s = _state(
      folders: [
        _folder('b', 'B', 2),
        const ThemeFolderRecord.tombstone('a', 3),
      ],
      members: [_member('b', 'y', 2), _member('b', 'x', 2)],
    );
    final json = s.toJson();
    expect((json['folders'] as List).map((f) => (f as Map)['folderId']), [
      'a',
      'b',
    ]);
    expect(_encode(ThemeFolderState.fromJson(json)), _encode(s));
  });

  test('foldersMirror reads only theme rows and their members', () {
    final mirror = ThemeFolderState.fromFoldersMirror({
      'genericFolders': [
        {
          'folderId': 'f1',
          'domain': 'theme',
          'name': 'Dark',
          'sortOrder': 7,
          'createdAt': 1,
          'updatedAt': 9,
        },
        {'folderId': 'l1', 'domain': 'lorebook', 'name': 'Worlds'},
      ],
      'genericMembers': [
        {'folderId': 'f1', 'memberId': 't1', 'addedAt': 4},
        {'folderId': 'l1', 'memberId': 'b1', 'addedAt': 4},
      ],
    });
    expect(mirror.folders.keys, ['f1']);
    expect(mirror.folders['f1']!.version, 9);
    expect(mirror.folders['f1']!.sortOrder, 7);
    expect(mirror.members.values.single.memberId, 't1');
  });

  test('pruning drops only old tombstones', () {
    final s = _state(
      folders: [
        const ThemeFolderRecord.tombstone('old', 10),
        const ThemeFolderRecord.tombstone('new', 100),
        _folder('live', 'Live', 1),
      ],
    );
    expect(s.pruneTombstones(50).folders.keys.toSet(), {'new', 'live'});
  });

  test('memberships of a deleted folder are not live', () {
    final s = _state(
      folders: [const ThemeFolderRecord.tombstone('f1', 5)],
      members: [_member('f1', 't1', 1)],
    );
    expect(s.liveMembers, isEmpty);
  });

  test('malformed records are skipped', () {
    final s = ThemeFolderState.fromJson({
      'folders': [
        {'folderId': ''},
        'junk',
        {'folderId': 'ok', 'name': 'Ok', 'version': 1.0},
      ],
      'members': [
        {'folderId': 'ok'},
      ],
    });
    expect(s.folders.keys, ['ok']);
    expect(s.folders['ok']!.version, 1);
    expect(s.members, isEmpty);
  });

  group('tryParse', () {
    test('accepts its own payload and unknown extra fields', () {
      final s = ThemeFolderState(
        folders: {
          'a': const ThemeFolderRecord(id: 'a', name: 'A', version: 2),
          'b': const ThemeFolderRecord.tombstone('b', 3),
        },
        members: {
          ThemeFolderMemberRecord.memberKey(
            'a',
            't',
          ): const ThemeFolderMemberRecord(
            folderId: 'a',
            memberId: 't',
            version: 2,
          ),
        },
      );
      final json = s.toJson();
      expect(_encode(ThemeFolderState.tryParse(json)!), _encode(s));
      expect(ThemeFolderState.tryParse({...json, 'later': true}), isNotNull);
    });

    test('rejects anything that is not a well-formed payload', () {
      Map<String, dynamic> with_(
        List<Object?> folders, [
        List<Object?> members = const [],
      ]) => {'__themeFolders': 1, 'folders': folders, 'members': members};
      const live = {
        'folderId': 'a',
        'name': 'A',
        'color': null,
        'sortOrder': 0,
        'createdAt': 0,
        'version': 1,
      };
      for (final bad in <Object?>[
        null,
        <Object>[],
        <String, dynamic>{},
        {'__themeFolders': 2, 'folders': <Object>[], 'members': <Object>[]},
        {'__themeFolders': 1, 'folders': <Object>[]},
        {
          '__themeFolders': 1,
          'folders': <String, dynamic>{},
          'members': <Object>[],
        },
        with_([1]),
        with_([
          {...live, 'folderId': ''},
        ]),
        with_([
          {...live, 'version': '1'},
        ]),
        with_([
          {...live, 'name': 123},
        ]),
        with_([
          {...live, 'color': 7},
        ]),
        with_([
          {...live, 'deleted': 'yes'},
        ]),
        with_([
          {'folderId': 'a', 'version': 1.5, 'deleted': true},
        ]),
        with_([], [
          {'folderId': 'a', 'memberId': 7, 'version': 1},
        ]),
        with_([], [
          {'folderId': 'a', 'memberId': 't'},
        ]),
      ]) {
        expect(ThemeFolderState.tryParse(bad), isNull, reason: '$bad');
      }
    });

    test('a newer format marker is told apart from damage', () {
      final newer = {
        '__themeFolders': 2,
        'folders': <Object>[],
        'members': <Object>[],
      };
      expect(ThemeFolderState.tryParse(newer), isNull);
      expect(ThemeFolderState.isNewerFormat(newer), isTrue);
      expect(ThemeFolderState.isNewerFormat({'__themeFolders': 7}), isTrue);
      for (final other in <Object?>[
        null,
        <String, dynamic>{},
        {'__themeFolders': 1},
        {'__themeFolders': 0},
        {'__themeFolders': '2'},
        {'__themeFolders': 2.0},
        [2],
      ]) {
        expect(
          ThemeFolderState.isNewerFormat(other),
          isFalse,
          reason: '$other',
        );
      }
    });
  });
}
