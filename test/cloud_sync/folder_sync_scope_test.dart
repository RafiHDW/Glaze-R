import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/cloud_sync/services/folder_sync_scope.dart';
import 'package:glaze_flutter/features/cloud_sync/sync_repo_interfaces.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> payload({
  List<Map<String, dynamic>> folders = const [],
  List<Map<String, dynamic>> members = const [],
}) => {
  '__folders': true,
  'genericFolders': folders,
  'genericMembers': members,
  'presetFolders': const <Object>[],
  'presetMembers': const <Object>[],
};

Map<String, dynamic> folder(String id, String domain, {String name = 'n'}) => {
  'folderId': id,
  'domain': domain,
  'name': name,
  'color': null,
  'sortOrder': 0,
  'createdAt': 1,
  'updatedAt': 1,
};

Map<String, dynamic> member(String folderId, String memberId) => {
  'folderId': folderId,
  'memberId': memberId,
  'addedAt': 1,
};

void main() {
  const none = ThemeFolderOwnership({}, <String>{});
  const knowsX = ThemeFolderOwnership({'x'}, <String>{'book'});

  test('theme rows and their members do not change the scope', () {
    final plain = payload(folders: [folder('l', 'lorebook')]);
    final withTheme = payload(
      folders: [
        folder('l', 'lorebook'),
        folder('t', 'theme', name: 'Dark'),
      ],
      members: [member('t', 'preset-1')],
    );
    expect(
      FolderSyncScope.hash(withTheme, none),
      FolderSyncScope.hash(plain, none),
    );
  });

  test('a bounced copy of a known theme folder is out of scope, a real '
      'lorebook folder with that ID is in', () {
    final base = payload();
    final bounced = payload(
      folders: [folder('x', 'lorebook')],
      members: [member('x', 'preset-1')],
    );
    final real = payload(
      folders: [folder('x', 'lorebook')],
      members: [member('x', 'book')],
    );
    expect(
      FolderSyncScope.hash(bounced, knowsX),
      FolderSyncScope.hash(base, knowsX),
    );
    expect(
      FolderSyncScope.hash(real, knowsX),
      isNot(FolderSyncScope.hash(base, knowsX)),
    );
  });

  test('lorebook, persona and preset changes change the scope', () {
    final base = FolderSyncScope.hash(payload(), none);
    expect(
      FolderSyncScope.hash(payload(folders: [folder('l', 'lorebook')]), none),
      isNot(base),
    );
    expect(
      FolderSyncScope.hash(payload(folders: [folder('p', 'persona')]), none),
      isNot(base),
    );
    expect(
      FolderSyncScope.hash({
        ...payload(),
        'presetFolders': [
          {'folderId': 'pf'},
        ],
      }, none),
      isNot(base),
    );
  });

  test('row order does not change the scope', () {
    final a = payload(
      folders: [folder('a', 'lorebook'), folder('b', 'lorebook')],
      members: [member('a', '1'), member('b', '2')],
    );
    final b = payload(
      folders: [folder('b', 'lorebook'), folder('a', 'lorebook')],
      members: [member('b', '2'), member('a', '1')],
    );
    expect(FolderSyncScope.hash(a, none), FolderSyncScope.hash(b, none));
  });

  test('the memo recalls, replaces and stays bounded', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(FolderSyncScope.recall(prefs, 'h'), isNull);
    await FolderSyncScope.remember(prefs, 'h', 's1');
    await FolderSyncScope.remember(prefs, 'h', 's2');
    expect(FolderSyncScope.recall(prefs, 'h'), 's2');
    for (var i = 0; i < 40; i++) {
      await FolderSyncScope.remember(prefs, 'k$i', 'v$i');
    }
    expect(FolderSyncScope.recall(prefs, 'h'), isNull);
    expect(FolderSyncScope.recall(prefs, 'k39'), 'v39');
  });

  test('a damaged memo reads as empty', () async {
    SharedPreferences.setMockInitialValues({
      FolderSyncScope.prefsKey: 'not json',
    });
    final prefs = await SharedPreferences.getInstance();
    expect(FolderSyncScope.recall(prefs, 'h'), isNull);
    await FolderSyncScope.remember(prefs, 'h', 's');
    expect(FolderSyncScope.recall(prefs, 'h'), 's');
  });
}
