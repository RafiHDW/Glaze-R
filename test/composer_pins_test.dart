import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/features/chat/composer_pins_provider.dart';

void main() {
  ComposerPin pinOf(ComposerAction action) => ComposerPin.action(action);

  group('ComposerPin encoding', () {
    test('round-trips every kind', () {
      for (final pin in [
        ComposerPin.action(ComposerAction.attach),
        ComposerPin.reply('qr-1700000000'),
        ComposerPin.tool('char-card'),
      ]) {
        expect(ComposerPin.decode(pin.encode()), pin);
      }
    });

    test('reads a bare action id as the legacy action pin it was', () {
      expect(ComposerPin.decode('guidance'), pinOf(ComposerAction.guidance));
    });

    test('rejects an unknown kind, an unknown action and an empty ref', () {
      expect(ComposerPin.decode('widget:thing'), isNull);
      expect(ComposerPin.decode('action:teleport'), isNull);
      expect(ComposerPin.decode('tool:'), isNull);
      expect(ComposerPin.decode('gone'), isNull);
    });

    test('keeps a ref id that contains a dash', () {
      final pin = ComposerPin.decode('tool:image-gen');
      expect(pin, ComposerPin.tool('image-gen'));
    });
  });

  group('drag payloads', () {
    // Edit mode puts the send button and a drawer grid on screen at once, and
    // a DragTarget accepts by payload type alone. Both grids carry the same
    // ComposerPin — that is what lets a card be dropped on the send button —
    // so each grid must guard its own drops by kind.
    test('both drawer grids drag a ComposerPin', () {
      String source(String path) => File(path).readAsStringSync();

      expect(
        File(
          'lib/features/chat/widgets/chat_input_bar.dart',
        ).readAsStringSync(),
        contains('DragTarget<ComposerPin>('),
      );
      for (final path in const [
        'lib/features/chat/widgets/magic_drawer.dart',
        'lib/features/chat/widgets/quick_replies_panel.dart',
      ]) {
        expect(
          source(path),
          allOf(
            contains('DragTarget<ComposerPin>('),
            contains('Draggable<ComposerPin>('),
          ),
          reason: path,
        );
      }
    });

    test('each grid guards its drops by pin kind', () {
      String source(String path) => File(path).readAsStringSync();

      expect(
        source('lib/features/chat/widgets/magic_drawer.dart'),
        contains('incoming.kind != ComposerPinKind.tool'),
      );
      expect(
        source('lib/features/chat/widgets/quick_replies_panel.dart'),
        contains('incoming.kind != ComposerPinKind.reply'),
      );
    });
  });

  group('insert actions', () {
    test('are the two pair buttons', () {
      expect(ComposerAction.values.where((a) => a.isInsert), [
        ComposerAction.asterisk,
        ComposerAction.quote,
      ]);
    });

    test('carry their delimiter and only they can be hidden', () {
      expect(ComposerAction.asterisk.insertToken, '*');
      expect(ComposerAction.quote.insertToken, '"');
      expect(ComposerAction.attach.insertToken, isNull);
      expect(ComposerAction.attach.isInsert, isFalse);
    });

    test('the asterisk button wears the fullscreen editor token', () {
      // Same mark as the format bar, not a star icon that names the wrong
      // character; the quote button keeps its icon.
      expect(ComposerAction.asterisk.glyph, '**');
      expect(ComposerAction.quote.glyph, isNull);
      expect(ComposerAction.attach.glyph, isNull);
    });
  });

  group('ComposerActionBridge', () {
    test('runs through the registered handler and stops after unregister', () {
      final bridge = ComposerActionBridge();
      final ran = <ComposerAction>[];
      void handler(ComposerAction action) => ran.add(action);

      expect(bridge.isAvailable, isFalse);
      bridge.register(handler);
      expect(bridge.isAvailable, isTrue);
      bridge.run(ComposerAction.attach);

      bridge.unregister(handler);
      bridge.run(ComposerAction.guidance);

      expect(ran, [ComposerAction.attach]);
      expect(bridge.isAvailable, isFalse);
    });

    test('a stale unregister cannot unseat the current handler', () {
      // A session switch re-keys ChatInputBar; the replacement can register
      // before the outgoing State's dispose runs.
      final bridge = ComposerActionBridge();
      final ran = <ComposerAction>[];
      void outgoing(ComposerAction action) {}
      void incoming(ComposerAction action) => ran.add(action);

      bridge.register(outgoing);
      bridge.register(incoming);
      bridge.unregister(outgoing);
      bridge.run(ComposerAction.guidance);

      expect(ran, [ComposerAction.guidance]);
    });
  });
}
