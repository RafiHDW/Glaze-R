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
      return DecoratedBox(
        decoration: BoxDecoration(
          color: context.cs.surfaceContainer,
          border: Border(top: BorderSide(color: edge)),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(padding: sideInsets, child: child),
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
