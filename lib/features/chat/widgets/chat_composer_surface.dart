import 'package:flutter/material.dart';

import '../../../shared/theme/surface_colors.dart';
import '../../../shared/widgets/glass_surface.dart';
import 'chat_blur_region_tracker.dart';

class ChatComposerSurface extends StatelessWidget {
  const ChatComposerSurface({
    super.key,
    required this.child,
    required this.blurViaWebView,
    this.focused = false,
    this.backdropKey,
  });

  final Widget child;
  final bool blurViaWebView;
  final bool focused;
  final BackdropKey? backdropKey;

  @override
  Widget build(BuildContext context) {
    const radius = 20.0;
    final colors = context.surfaces;
    final pill = GlassSurface(
      borderRadius: BorderRadius.circular(radius),
      style: GlassSurfaceStyle.pill,
      blurViaWebView: blurViaWebView,
      backdropKey: backdropKey,
      border: Border.all(
        color: focused ? colors.activeHairlineBorder : colors.hairlineBorder,
      ),
      borderOnTop: true,
      child: child,
    );
    return blurViaWebView
        ? BlurRegionTracker(id: 'input-pill', radius: radius, child: pill)
        : pill;
  }
}
