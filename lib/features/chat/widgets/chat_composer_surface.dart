import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/surface_colors.dart';
import '../../../shared/widgets/glass_surface.dart';
import 'chat_blur_region_tracker.dart';

/// What the composer is drawn on: with the built-in themes a [flat] bar along
/// the bottom edge, over an imported theme's wallpaper a floating pill.
class ChatComposerSurface extends StatelessWidget {
  const ChatComposerSurface({
    super.key,
    required this.child,
    required this.blurViaWebView,
    this.flat = false,
    this.sideInsets = EdgeInsets.zero,
    this.focused = false,
    this.backdropKey,
  });

  final Widget child;
  final bool blurViaWebView;
  final bool flat;

  /// Kept free on either side of the [child] of a [flat] bar.
  final EdgeInsets sideInsets;
  final bool focused;
  final BackdropKey? backdropKey;

  @override
  Widget build(BuildContext context) {
    const radius = 20.0;
    final colors = context.surfaces;
    final edge = focused ? colors.activeHairlineBorder : colors.hairlineBorder;
    if (flat) {
      // A solid strip docked under the messages, holding one rounded field.
      return ColoredBox(
        color: context.cs.surface,
        child: Padding(
          padding: sideInsets.add(const EdgeInsets.fromLTRB(10, 6, 10, 8)),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: edge),
            ),
            child: Material(
              type: MaterialType.transparency,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        ),
      );
    }
    final pill = GlassSurface(
      borderRadius: BorderRadius.circular(radius),
      style: GlassSurfaceStyle.pill,
      blurViaWebView: blurViaWebView,
      backdropKey: backdropKey,
      border: Border.all(color: edge),
      borderOnTop: true,
      child: child,
    );
    return blurViaWebView
        ? BlurRegionTracker(id: 'input-pill', radius: radius, child: pill)
        : pill;
  }
}
