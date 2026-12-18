import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/platform/haptics.dart';
import '../theme/app_colors.dart';

/// A drag-ordered sliver whose rows also answer a plain long press, so a list
/// needs no mode switch for either: hold and move drags the row, hold and let
/// go runs [onHold] (multi-select).
///
/// The sliver stays mounted while [enabled] is off, so a hold that starts a
/// selection does not tear down the list its row is still settling into.
class HoldReorderSliver extends StatefulWidget {
  final int itemCount;
  final Key Function(int index) itemKey;
  final IndexedWidgetBuilder itemBuilder;

  /// Indices as `onReorderItem` reports them: [ReorderCallback]'s new index is
  /// the row's final one.
  final ReorderCallback onReorder;
  final ValueChanged<int>? onHold;
  final bool enabled;

  const HoldReorderSliver({
    super.key,
    required this.itemCount,
    required this.itemKey,
    required this.itemBuilder,
    required this.onReorder,
    this.onHold,
    this.enabled = true,
  });

  @override
  State<HoldReorderSliver> createState() => _HoldReorderSliverState();
}

class _HoldReorderSliverState extends State<HoldReorderSliver> {
  int? _held;
  Offset _travel = Offset.zero;

  /// Set once the finger has left the spot it lifted the row from: dragging a
  /// row away and back is a change of mind, not a long press.
  bool _moved = false;

  void _track(PointerEvent event) {
    if (event is! PointerMoveEvent) return;
    _travel += event.delta;
    _moved |= _travel.distance > kTouchSlop;
  }

  void _stopTracking() {
    if (_held == null) return;
    _held = null;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_track);
  }

  void _onStart(int index) {
    // A cancelled drag reports no end.
    _stopTracking();
    _held = index;
    _travel = Offset.zero;
    _moved = false;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_track);
    Haptics.mediumImpact();
  }

  void _onEnd(int _) {
    final held = _held;
    _stopTracking();
    if (held != null && !_moved) widget.onHold?.call(held);
  }

  @override
  void dispose() {
    _stopTracking();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SliverReorderableList(
      itemCount: widget.itemCount,
      onReorderItem: widget.onReorder,
      onReorderStart: _onStart,
      onReorderEnd: _onEnd,
      // Rows may be transparent; a lifted one needs a fill over the others.
      proxyDecorator: (child, _, _) => Material(
        color: context.cs.surfaceContainerHighest,
        elevation: 6,
        child: child,
      ),
      itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
        key: widget.itemKey(i),
        index: i,
        enabled: widget.enabled,
        child: widget.itemBuilder(context, i),
      ),
    );
  }
}
