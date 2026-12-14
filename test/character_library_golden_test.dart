import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/features/character_list/widgets/character_card.dart';

import 'helpers/character_library_fixture.dart';
import 'helpers/pump_glaze_app.dart';

/// Renders the Characters library with made-up characters, on a phone and in
/// the desktop window, to PNG for design review.
///
/// Run with:
///   GLAZE_GOLDENS=1 flutter test --update-goldens \
///     test/character_library_golden_test.dart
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

const _names = [
  'Mirelle of the Glass Harbour',
  'Oswin Thatch',
  'Captain Juno Ferrow',
  'Sable',
  'The Lantern Keeper Who Never Once Forgot a Traveller’s Name',
  'Ilya Wren',
  'Doctor Petra Quill',
  'Hana & Kaoru',
  'Bram Ashdown',
  'Nerys',
  'Tomas Vale, Night Courier',
  'Echo-9',
  'Lady Corvane',
  'Pim',
  'Sister Amaranth',
  'Dario Lux',
];

Future<LibraryFixture> _library(WidgetTester tester, Directory art) async {
  final library = LibraryFixture.create(tester);
  await tester.runAsync(() async {
    for (var i = 0; i < _names.length; i++) {
      final file = File('${art.path}/$i.png');
      if (!file.existsSync()) await paintPortrait(file, i + 1);
      await library.character(
        'c$i',
        name: _names[i],
        fav: i == 2 || i == 5,
        createdAt: 1000 - i,
        avatarPath: i == 3 || i == 9 ? null : file.path,
        color: i == 9 ? '#2F5D62' : null,
      );
    }
    for (final (id, order) in [('c0', 1), ('c0', 2), ('c4', 1), ('c8', 1)]) {
      await library.character(
        '$id-v$order',
        name: 'Variation',
        groupId: id,
        variantOrder: order,
        variantName: 'Variation ${order + 1}',
      );
    }
    await library.folder('Fantasy', ['c0', 'c4', 'c7']);
    await library.folder('Slice of life', ['c1']);
    await library.folder('To read', ['c2', 'c6']);
  });
  return library;
}

Future<void> _shoot(LibraryFixture library, String name) async {
  // Files are read and decoded outside the test clock, a few steps at a time.
  for (var i = 0; i < 4; i++) {
    await library.settle();
  }
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/character_library_$name.png'),
  );
}

void main() {
  late Directory art;

  setUpAll(() async {
    await initLocalizationOnce();
    if (!_runGoldens) return;
    await _loadFonts();
    art = Directory.systemTemp.createTempSync('glaze_library_art');
  });

  tearDownAll(() {
    if (_runGoldens) art.deleteSync(recursive: true);
  });

  testWidgets('phone', (tester) async {
    final library = await _library(tester, art);
    await library.open(size: const Size(360, 780), pixelRatio: 2);
    await _shoot(library, 'phone');

    await tester.longPress(find.byType(CharacterCard).first);
    await library.settle();
    await library.tap(find.byType(CharacterCard).at(3));
    await _shoot(library, 'phone_selecting');
    await library.tap(find.byIcon(Icons.more_horiz_rounded).last);
    await _shoot(library, 'phone_selection_actions');
    await library.back();
    await library.back();

    await library.tap(find.byIcon(Icons.filter_list_rounded));
    await _shoot(library, 'phone_sort');
    await library.back();

    await library.tap(find.byIcon(Icons.search_rounded).first);
    await tester.enterText(find.byType(TextField).first, 'zzz');
    await library.settle();
    await _shoot(library, 'phone_search_empty');
    await library.back();
    await library.tap(find.byIcon(Icons.more_vert_rounded).first);
    await _shoot(library, 'phone_menu');
    await library.finish();
  }, skip: !_runGoldens);

  testWidgets(
    'desktop',
    (tester) async {
      final library = await _library(tester, art);
      await library.open(size: const Size(1440, 900), desktop: true);
      await _shoot(library, 'desktop');
      await tester.tap(
        find.byType(CharacterCard).at(1),
        buttons: kSecondaryButton,
      );
      await library.settle();
      await _shoot(library, 'desktop_selecting');
      await library.finish();
    },
    skip: !_runGoldens,
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
