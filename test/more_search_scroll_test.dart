import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/pump_glaze_app.dart';
import 'helpers/setup_fixture.dart';

void main() {
  setUpAll(initLocalizationOnce);

  testWidgets('the More search scrolls with the list and keeps its focus', (
    tester,
  ) async {
    final app = setupApp(tester, FakeTransport());
    await app.open(location: '/settings');
    await app.settle();

    final field = find.byType(TextField);
    final top = tester.getTopLeft(field).dy;
    await app.tap(field);
    // One letter at a time through the same connection: the field must not be
    // rebuilt when the results take the list's place.
    await tester.enterText(field, 'b');
    await app.settle();
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('backups');
    await app.settle();
    expect(find.text('Backups'), findsWidgets);
    expect(find.text('Plugins').hitTestable(), findsNothing);
    expect(tester.getTopLeft(field).dy, moreOrLessEquals(top, epsilon: 1));

    await app.tap(find.byIcon(Icons.close_rounded));
    await app.settle();
    expect(find.text('Plugins').hitTestable(), findsOneWidget);

    await tester.dragFrom(const Offset(200, 600), const Offset(0, -250));
    await app.settle();
    expect(tester.getTopLeft(field).dy, lessThan(top - 100));
    await app.finish();
  });
}
