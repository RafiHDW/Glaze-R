import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/models/api_config.dart';
import 'package:glaze_flutter/core/models/persona.dart';
import 'package:glaze_flutter/core/models/preset.dart';
import 'package:glaze_flutter/core/state/active_selection_provider.dart';
import 'package:glaze_flutter/core/state/db_provider.dart';
import 'package:glaze_flutter/features/chat/chat_provider.dart';
import 'package:glaze_flutter/features/chat/chat_state.dart';
import 'package:glaze_flutter/features/chat/widgets/chat_input_bar.dart';

import 'character_library_fixture.dart';
import 'fake_chat_page.dart';

/// One made-up chat with the character `c0`, opened in the whole app over a
/// [FakeChatPage].
class LiveChatFixture {
  LiveChatFixture._(this.library, this.page);

  final LibraryFixture library;
  final FakeChatPage page;

  WidgetTester get tester => library.tester;

  static Future<LiveChatFixture> create(
    WidgetTester tester, {
    String name = 'Mirelle Vale',
    String session = 'The glass harbour',
    int messages = 7,
    String? avatarPath,
    int connections = 1,
    LibraryFixture? library,
    // An address nothing answers: no test may reach a real model.
    String endpoint = 'http://127.0.0.1:9',
  }) async {
    final page = FakeChatPage.install();
    final f = library ?? LibraryFixture.create(tester);
    await tester.runAsync(() async {
      await f.character('c0', name: name, avatarPath: avatarPath);
      await f.session(
        'c0',
        0,
        at: DateTime(2025, 12, 12, 16).millisecondsSinceEpoch,
        name: session,
        message: 'The harbour lights are on.',
        messages: messages,
      );
      final configs = f.container.read(apiConfigRepoProvider);
      for (final (id, name, model) in const [
        ('api', 'Local model', 'fixture'),
        ('api2', 'Second model', 'fixture-2'),
      ].take(connections)) {
        await configs.put(
          ApiConfig(
            id: id,
            name: name,
            endpoint: endpoint,
            apiKey: 'fixture',
            model: model,
            stream: true,
          ),
        );
      }
      await f.container
          .read(personaRepoProvider)
          .put(const Persona(id: 'reader', name: 'Reader'));
      for (final name in const ['Quiet prose', 'Vivid prose']) {
        await f.container
            .read(presetRepoProvider)
            .put(Preset(id: name, name: name));
      }
    });
    return LiveChatFixture._(f, page);
  }

  Future<void> open({
    Size size = const Size(360, 780),
    bool desktop = false,
    Map<String, Object> prefs = const {},
  }) async {
    await library.open(
      location: '/chat/c0?session=0',
      size: size,
      desktop: desktop,
      prefs: prefs,
    );
    library.container.read(activePersonaIdProvider.notifier).state = 'reader';
    await library.settle();
  }

  ChatNotifier get notifier =>
      library.container.read(chatProvider('c0').notifier);

  ChatState get state => library.container.read(chatProvider('c0')).value!;

  /// Shows [change] applied to the chat's state, without a request behind it.
  Future<void> show(ChatState Function(ChatState) change) async {
    // ignore: invalid_use_of_protected_member
    notifier.state = AsyncData(change(state));
    await library.settle();
  }

  Finder get field => find.descendant(
    of: find.byType(ChatInputBar),
    matching: find.byType(TextField),
  );

  /// Attaches [image] the way an Android keyboard hands over a picture.
  Future<void> attach(Uint8List image) async {
    tester
        .widget<TextField>(field.last)
        .contentInsertionConfiguration!
        .onContentInserted(
          KeyboardInsertedContent(
            mimeType: 'image/png',
            uri: 'content://fixture/image.png',
            data: image,
          ),
        );
    await library.settle();
  }
}

/// A small made-up picture: a moon over the sea.
Future<Uint8List> paintAttachment() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 320, 240),
    Paint()..color = const Color(0xFF24435C),
  );
  canvas.drawCircle(
    const Offset(220, 80),
    34,
    Paint()..color = const Color(0xFFF2E6C0),
  );
  canvas.drawRect(
    const Rect.fromLTWH(0, 160, 320, 80),
    Paint()..color = const Color(0xFF12283A),
  );
  final image = await recorder.endRecording().toImage(320, 240);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<ByteData> _font(String path) async =>
    ByteData.view(Uint8List.fromList(File(path).readAsBytesSync()).buffer);

/// The system fonts the default theme falls to on Android and Windows, both
/// drawn with the Roboto that ships with Flutter.
Future<void> loadGoldenFonts() async {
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
