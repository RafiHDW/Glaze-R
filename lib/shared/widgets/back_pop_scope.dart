import 'dart:async';

import 'package:flutter/widgets.dart';

/// A [PopScope] whose [onBack] cannot trap the app in a loop.
///
/// While [canPop] is false the route refuses to pop and hands the press to
/// [onBack]. An [onBack] that answers with `Navigator.maybePop()` asks the same
/// route again, which refuses again and calls [onBack] again, from one
/// microtask to the next: the event loop never turns and the app freezes until
/// Android kills it. Asking twice for one press can only mean "close this
/// page", so the second ask pops the route.
class BackPopScope extends StatefulWidget {
  const BackPopScope({
    super.key,
    required this.canPop,
    required this.onBack,
    required this.child,
  });

  final bool canPop;

  /// Runs when a pop was refused. Not called for a pop that went through.
  final VoidCallback onBack;
  final Widget child;

  @override
  State<BackPopScope> createState() => _BackPopScopeState();
}

class _BackPopScopeState extends State<BackPopScope> {
  /// Runs once the press has been dealt with: a timer waits for the microtasks
  /// to drain, which is exactly what a loop never lets happen.
  Timer? _press;

  @override
  void dispose() {
    _press?.cancel();
    super.dispose();
  }

  void _onRefused() {
    if (_press?.isActive ?? false) {
      final navigator = Navigator.of(context);
      if (navigator.canPop()) navigator.pop();
      return;
    }
    _press = Timer(Duration.zero, () {});
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: widget.canPop,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _onRefused();
    },
    child: widget.child,
  );
}
