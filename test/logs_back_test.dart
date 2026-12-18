import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/core/navigation/router.dart';
import 'package:glaze_flutter/features/diagnostics/logs_screen.dart';
import 'package:glaze_flutter/features/menu/about_screen.dart';
import 'package:glaze_flutter/features/menu/menu_screen.dart';
import 'package:glaze_flutter/shared/shell/shell_header_pills.dart';

import 'helpers/character_library_fixture.dart';
import 'helpers/pump_glaze_app.dart';

void main() {
  setUpAll(initLocalizationOnce);

  testWidgets('Logs goes back to the screen it was opened from', (
    tester,
  ) async {
    final app = LibraryFixture.create(tester);
    await app.open(location: '/settings');
    final router = app.container.read(routerProvider);

    unawaited(router.push('/settings/about/logs'));
    await app.settle();
    expect(find.byType(LogsScreen), findsOneWidget);
    // The header's own button, which is what used to lead to About.
    await app.tap(
      find
          .descendant(
            of: find.byType(ShellHeaderPills),
            matching: find.byType(IconButton),
          )
          .first,
    );
    expect(find.byType(LogsScreen), findsNothing);
    expect(find.byType(MenuScreen), findsOneWidget);
    expect(find.byType(AboutScreen), findsNothing);
    await app.finish();
  });
}
