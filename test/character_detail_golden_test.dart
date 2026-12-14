import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/models/character.dart';
import 'package:glaze_flutter/core/models/gallery_entry.dart';
import 'package:glaze_flutter/core/state/db_provider.dart';
import 'package:glaze_flutter/features/character_list/character_detail_screen.dart';
import 'package:glaze_flutter/features/character_list/widgets/character_card.dart';
import 'package:glaze_flutter/features/character_list/widgets/detail_top_bar.dart';

import 'helpers/character_library_fixture.dart';
import 'helpers/pump_glaze_app.dart';

/// Renders character profiles with made-up characters, on a phone and in the
/// desktop window, to PNG for design review.
///
/// Run with:
///   GLAZE_GOLDENS=1 flutter test --update-goldens \
///     test/character_detail_golden_test.dart
final bool _runGoldens = Platform.environment['GLAZE_GOLDENS'] == '1';

Future<ByteData> _font(String path) async =>
    ByteData.view(Uint8List.fromList(File(path).readAsBytesSync()).buffer);

/// The system fonts the default theme falls to on Android and Windows, both
/// drawn with the Roboto that ships with Flutter.
Future<void> _loadFonts() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter'}'
      '/bin/cache/artifacts/material_fonts';
  await (FontLoader(
    'MaterialIcons',
  )..addFont(_font('$fonts/MaterialIcons-Regular.otf'))).load();
  for (final family in const ['Roboto', 'Segoe UI', 'monospace']) {
    final loader = FontLoader(family);
    for (final weight in const ['Regular', 'Medium', 'Bold']) {
      loader.addFont(_font('$fonts/Roboto-$weight.ttf'));
    }
    await loader.load();
  }
}

const _notes =
    'A harbour city blown from sea glass, and the woman who keeps its last '
    'lighthouse burning. Mirelle trades in **small favours** and large '
    'secrets, and she has been waiting for someone who can read the old '
    'charts.\n\n'
    'Slow burn, mystery and a great deal of weather. She remembers what you '
    'promise her, so promise carefully.\n\n'
    '- Three openings: the pier, the archive, the storm\n'
    '- Best with a persona who has somewhere to be';

const _longName =
    'The Lantern Keeper Who Never Once Forgot a Traveller’s Name, Nor the '
    'Debt They Left Unpaid at the Door of the Winter Inn';

/// Minutes before now, so the goldens do not age.
int _ago(int minutes) =>
    DateTime.now().millisecondsSinceEpoch - minutes * 60 * 1000 - 5000;

Future<LibraryFixture> _library(WidgetTester tester, Directory art) async {
  final l = LibraryFixture.create(tester);
  await tester.runAsync(() async {
    for (var i = 0; i < 6; i++) {
      final file = File('${art.path}/$i.png');
      if (!file.existsSync()) await paintPortrait(file, i + 1);
    }
    final repo = l.container.read(characterRepoProvider);
    await repo.put(
      Character(
        id: 'mirelle',
        name: 'Mirelle of the Glass Harbour',
        creator: 'saltwick',
        creatorNotes: _notes,
        avatarPath: '${art.path}/0.png',
        fav: true,
        createdAt: 30,
        variantGroupId: 'mirelle',
        description: 'Keeper of the last lighthouse. Dry, patient, observant.',
        personality: 'Wry and careful. Warms slowly.',
        firstMes: 'The lamp gutters as you come in from the rain.',
        alternateGreetings: const ['“You are late,” she says.'],
        tags: const [
          'Fantasy',
          'Slow burn',
          'Mystery',
          'Female',
          'Original',
          'SFW',
        ],
        gallery: [
          for (var i = 1; i < 6; i++)
            GalleryEntry(
              id: 'g$i',
              characterId: 'mirelle',
              imagePath: '${art.path}/$i.png',
            ),
        ],
      ),
    );
    await l.character(
      'mirelle-2',
      name: 'Mirelle of the Glass Harbour',
      groupId: 'mirelle',
      variantOrder: 1,
      variantName: 'After the storm',
    );
    await l.session(
      'mirelle',
      0,
      at: _ago(60 * 24 * 12),
      name: 'First light',
      message: 'She sets two cups on the sill and does not say who it is for.',
      messages: 148,
    );
    await l.session(
      'mirelle',
      1,
      at: _ago(60 * 5),
      name: 'The archive below the tide line',
      message: 'The chart is older than the harbour. Look at the coastline.',
      messages: 36,
    );
    await l.session('mirelle', 2, at: _ago(60 * 24 * 3), messages: 4);
    await repo.put(
      const Character(
        id: 'keeper',
        name: _longName,
        creator: 'a_creator_with_quite_a_long_handle',
        createdAt: 20,
        variantGroupId: 'keeper',
      ),
    );
  });
  return l;
}

Future<void> _shoot(LibraryFixture library, String name) async {
  // Files are read and decoded outside the test clock, a few steps at a time.
  for (var i = 0; i < 4; i++) {
    await library.settle();
  }
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/character_detail_$name.png'),
  );
}

void main() {
  late Directory art;

  setUpAll(() async {
    await initLocalizationOnce();
    if (!_runGoldens) return;
    await _loadFonts();
    art = Directory.systemTemp.createTempSync('glaze_detail_art');
  });

  tearDownAll(() {
    if (_runGoldens) art.deleteSync(recursive: true);
  });

  /// Scrolls the open profile.
  Future<void> scroll(WidgetTester tester, double dy) async {
    await tester.drag(
      find
          .descendant(
            of: find.byType(CharacterDetailScreen),
            matching: find.byType(SingleChildScrollView),
          )
          .first,
      Offset(0, -dy),
      warnIfMissed: false,
    );
  }

  testWidgets('phone', (tester) async {
    final l = await _library(tester, art);
    await l.open(
      size: const Size(360, 780),
      pixelRatio: 2,
      location: '/characters?open=mirelle',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _shoot(l, 'phone');
    await l.tap(find.byIcon(Icons.keyboard_arrow_down_rounded).first);
    await _shoot(l, 'phone_expanded');
    await l.tap(find.byIcon(Icons.keyboard_arrow_up_rounded).first);
    await scroll(tester, 900);
    await _shoot(l, 'phone_sessions');
    await l.tap(
      find.descendant(
        of: find.byType(DetailTopBar),
        matching: find.byIcon(Icons.more_vert_rounded),
      ),
    );
    await _shoot(l, 'phone_menu');
    await l.finish();
  }, skip: !_runGoldens);

  testWidgets('phone, long name, no art, no chats', (tester) async {
    final l = await _library(tester, art);
    await l.open(size: const Size(360, 780), pixelRatio: 2);
    await l.tap(find.byType(CharacterCard).at(1));
    await _shoot(l, 'phone_bare');
    await l.finish();
  }, skip: !_runGoldens);

  testWidgets(
    'desktop',
    (tester) async {
      final l = await _library(tester, art);
      await l.open(
        size: const Size(1440, 900),
        desktop: true,
        location: '/characters?open=mirelle',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await _shoot(l, 'desktop');
      await l.finish();
    },
    skip: !_runGoldens,
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
