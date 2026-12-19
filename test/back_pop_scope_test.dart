import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/shared/widgets/back_pop_scope.dart';

void main() {
  late BuildContext page;

  Future<void> open(WidgetTester t, VoidCallback onBack) async {
    final navigator = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Text('home')),
    );
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => BackPopScope(
            canPop: false,
            onBack: onBack,
            child: Builder(
              builder: (context) {
                page = context;
                return const Text('page');
              },
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('an onBack that asks the route to pop again closes it', (
    t,
  ) async {
    // Without the guard this never returns: each ask is refused and asks again.
    await open(t, () => Navigator.of(page).maybePop());
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('page'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('an onBack with a level of its own gets every press', (t) async {
    var backs = 0;
    await open(t, () => backs++);
    for (var i = 1; i <= 3; i++) {
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(backs, i);
    }
    expect(find.text('page'), findsOneWidget);
  });
}
