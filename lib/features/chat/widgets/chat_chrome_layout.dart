import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The native overlay follows the animation. The WebView reserves the target
/// once, then receives the final keyboard height when the IME settles.
class ChatBottomInsets {
  ChatBottomInsets({
    required double composerHeight,
    required double keyboard,
    required double targetKeyboard,
    required double drawer,
    required double targetDrawer,
    required double safeBottom,
    required bool followComposerResize,
  }) : overlayBottom = math.max(safeBottom, math.max(keyboard, drawer)),
       messageBottom =
           composerHeight +
           math.max(safeBottom, math.max(targetKeyboard, targetDrawer)),
       nonScrolling = followComposerResize ? 0 : composerHeight;

  final double overlayBottom;
  final double messageBottom;
  final double nonScrolling;
}

/// Reports the first layout and later size changes outside the layout phase.
class ChatChromeSize extends SingleChildRenderObjectWidget {
  const ChatChromeSize({super.key, required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderChatChromeSize createRenderObject(BuildContext context) =>
      RenderChatChromeSize(onSize);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderChatChromeSize renderObject,
  ) {
    renderObject.onSize = onSize;
  }
}

class RenderChatChromeSize extends RenderProxyBox {
  RenderChatChromeSize(this.onSize);

  ValueChanged<Size> onSize;
  Size? _reported;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _reported) return;
    final measured = size;
    _reported = measured;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached && _reported == measured) onSize(measured);
    });
  }
}
