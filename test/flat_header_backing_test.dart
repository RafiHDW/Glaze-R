import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/shared/shell/shell_header_pills.dart';
import 'package:glaze_flutter/shared/theme/surface_colors.dart';
import 'package:glaze_flutter/shared/widgets/glaze_scaffold.dart';

import 'helpers/pump_glaze_app.dart';
import 'helpers/setup_fixture.dart';

/// The page colour fills the header, so rows scrolling under it stay hidden.
void _expectBacked(WidgetTester tester, Finder header) {
  final canvas = tester.element(header).surfaces.canvas;
  expect(canvas.a, 1);
  final row = tester.getRect(header);
  final backings = find.byWidgetPredicate(
    (w) => w is ColoredBox && w.color == canvas,
  );
  expect(
    backings.evaluate().map((e) => tester.getRect(find.byWidget(e.widget))),
    contains(
      predicate<Rect>(
        (r) => r.top == 0 && r.bottom == row.bottom && r.width >= row.width,
      ),
    ),
  );
}

void main() {
  setUpAll(initLocalizationOnce);

  testWidgets('the shell header hides what scrolls under it', (tester) async {
    final app = setupApp(tester, FakeTransport());
    await app.open(location: '/settings/app');
    await app.settle();
    _expectBacked(tester, find.byType(ShellHeaderPills));
    await app.finish();
  });

  testWidgets('so does a screen that draws its own', (tester) async {
    final app = setupApp(tester, FakeTransport());
    await app.open(location: '/settings');
    unawaited(
      Navigator.of(
        tester.element(find.byType(ShellHeaderPills)),
        rootNavigator: true,
      ).push(
        MaterialPageRoute<void>(
          builder: (_) => const GlazeScaffold(
            title: 'Own header',
            extendBodyBehindHeader: true,
            body: SizedBox.expand(),
          ),
        ),
      ),
    );
    await app.settle();
    await app.settle();
    _expectBacked(
      tester,
      find.ancestor(
        of: find.text('Own header'),
        matching: find.byType(GlazeAppBar),
      ),
    );
    await app.finish();
  });
}
