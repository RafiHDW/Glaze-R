import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/pump_glaze_app.dart';
import 'helpers/setup_fixture.dart';

/// Fields in Setup's API list were rebuilt as the list scrolled back to them
/// and restored the list's own vertical offset as their sideways text offset:
/// the text started far to the right and sprang back.
void main() {
  setUpAll(initLocalizationOnce);

  testWidgets('API fields come back into view with their text at rest', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      final app = setupApp(tester, FakeTransport());
      await app.connections(const [harbour, quill]);
      await app.open(location: '/setup?section=api');
      final list = find.byKey(const PageStorageKey('api-llm'));
      await tester.drag(list, const Offset(0, -2500));
      await app.settle();
      await tester.fling(list, const Offset(0, 1200), 8000);
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        for (final field in find.byType(EditableText).evaluate()) {
          final inner = find.descendant(
            of: find.byWidget(field.widget),
            matching: find.byType(Scrollable),
          );
          if (inner.evaluate().isEmpty) continue;
          final text = (field.widget as EditableText).controller.text;
          expect(
            tester.state<ScrollableState>(inner.first).position.pixels,
            0,
            reason: '"$text" slid sideways on frame $frame',
          );
        }
      }
      await app.finish();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
