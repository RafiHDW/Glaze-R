import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:glaze_flutter/shared/widgets/hold_reorder_list.dart';

void main() {
  late List<int> held;
  late List<(int, int)> moved;

  Future<void> pump(WidgetTester tester, {bool enabled = true}) async {
    held = [];
    moved = [];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              HoldReorderSliver(
                itemCount: 4,
                itemKey: ValueKey.new,
                enabled: enabled,
                onHold: held.add,
                onReorder: (from, to) => moved.add((from, to)),
                itemBuilder: (_, i) =>
                    SizedBox(height: 60, child: Text('row $i')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> hold(WidgetTester tester, {List<Offset> path = const []}) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('row 0')),
    );
    await tester.pump(const Duration(milliseconds: 600));
    for (final step in path) {
      await gesture.moveBy(step);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('holding a row without moving selects it', (tester) async {
    await pump(tester);
    await hold(tester);
    expect(held, [0]);
    expect(moved, isEmpty);
  });

  testWidgets('holding and moving drags it', (tester) async {
    await pump(tester);
    await hold(tester, path: const [Offset(0, 70), Offset(0, 60)]);
    expect(held, isEmpty);
    expect(moved, hasLength(1));
    expect(moved.single.$1, 0);
    expect(moved.single.$2, greaterThan(0));
  });

  testWidgets('dragging away and back does neither', (tester) async {
    await pump(tester);
    await hold(tester, path: const [Offset(0, 80), Offset(0, -80)]);
    expect(held, isEmpty);
    expect(moved, isEmpty);
  });

  testWidgets('a disabled list leaves the hold alone', (tester) async {
    await pump(tester, enabled: false);
    await hold(tester, path: const [Offset(0, 80)]);
    expect(held, isEmpty);
    expect(moved, isEmpty);
  });
}
