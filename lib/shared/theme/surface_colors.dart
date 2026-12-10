import 'package:flutter/material.dart';

import 'messenger_palette.dart';

/// Paint tokens for the shared card, pill, and editorial row styles.
@immutable
class GlazeSurfaceColors extends ThemeExtension<GlazeSurfaceColors> {
  final Color canvas;
  final Color elevatedSurface;
  final Color glassPillBg;
  final Color hairlineBorder;
  final Color activeHairlineBorder;
  final Color quietHairlineBorder;
  final Color specularHighlight;
  final Color ctaPrimaryBg;
  final Color ctaPrimaryFg;
  final Color accentHover;

  const GlazeSurfaceColors({
    required this.canvas,
    required this.elevatedSurface,
    required this.glassPillBg,
    required this.hairlineBorder,
    required this.activeHairlineBorder,
    required this.quietHairlineBorder,
    required this.specularHighlight,
    required this.ctaPrimaryBg,
    required this.ctaPrimaryFg,
    required this.accentHover,
  });

  factory GlazeSurfaceColors.fromScheme(
    ColorScheme scheme, {
    double? glassOpacity,
  }) {
    final dark = scheme.brightness == Brightness.dark;
    final edge = dark ? Colors.white : Colors.black;
    const darkCtaInk = Color(0xFF09090B);
    return GlazeSurfaceColors(
      canvas: scheme.surface,
      elevatedSurface: scheme.surfaceContainerLow,
      glassPillBg: (dark ? glazeDarkInset : scheme.surfaceContainerHighest)
          .withValues(alpha: glassOpacity?.clamp(0.58, 0.76) ?? 1),
      hairlineBorder: dark ? glazeDarkHairline : glazeLightHairline,
      activeHairlineBorder: edge.withValues(alpha: 0.20),
      quietHairlineBorder: edge.withValues(alpha: 0.07),
      specularHighlight: dark
          ? Colors.white.withValues(alpha: 0.12)
          : Colors.white.withValues(alpha: 0.85),
      ctaPrimaryBg: dark ? Colors.white : darkCtaInk,
      ctaPrimaryFg: dark ? darkCtaInk : Colors.white,
      accentHover: dark ? glazeBrightAccent(scheme.primary) : scheme.primary,
    );
  }

  @override
  GlazeSurfaceColors copyWith({
    Color? canvas,
    Color? elevatedSurface,
    Color? glassPillBg,
    Color? hairlineBorder,
    Color? activeHairlineBorder,
    Color? quietHairlineBorder,
    Color? specularHighlight,
    Color? ctaPrimaryBg,
    Color? ctaPrimaryFg,
    Color? accentHover,
  }) => GlazeSurfaceColors(
    canvas: canvas ?? this.canvas,
    elevatedSurface: elevatedSurface ?? this.elevatedSurface,
    glassPillBg: glassPillBg ?? this.glassPillBg,
    hairlineBorder: hairlineBorder ?? this.hairlineBorder,
    activeHairlineBorder: activeHairlineBorder ?? this.activeHairlineBorder,
    quietHairlineBorder: quietHairlineBorder ?? this.quietHairlineBorder,
    specularHighlight: specularHighlight ?? this.specularHighlight,
    ctaPrimaryBg: ctaPrimaryBg ?? this.ctaPrimaryBg,
    ctaPrimaryFg: ctaPrimaryFg ?? this.ctaPrimaryFg,
    accentHover: accentHover ?? this.accentHover,
  );

  @override
  GlazeSurfaceColors lerp(covariant GlazeSurfaceColors? other, double t) {
    if (other == null) return this;
    return GlazeSurfaceColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      glassPillBg: Color.lerp(glassPillBg, other.glassPillBg, t)!,
      hairlineBorder: Color.lerp(hairlineBorder, other.hairlineBorder, t)!,
      activeHairlineBorder: Color.lerp(
        activeHairlineBorder,
        other.activeHairlineBorder,
        t,
      )!,
      quietHairlineBorder: Color.lerp(
        quietHairlineBorder,
        other.quietHairlineBorder,
        t,
      )!,
      specularHighlight: Color.lerp(
        specularHighlight,
        other.specularHighlight,
        t,
      )!,
      ctaPrimaryBg: Color.lerp(ctaPrimaryBg, other.ctaPrimaryBg, t)!,
      ctaPrimaryFg: Color.lerp(ctaPrimaryFg, other.ctaPrimaryFg, t)!,
      accentHover: Color.lerp(accentHover, other.accentHover, t)!,
    );
  }
}

extension GlazeSurfaceColorsContext on BuildContext {
  GlazeSurfaceColors get surfaces {
    final theme = Theme.of(this);
    return theme.extension<GlazeSurfaceColors>() ??
        GlazeSurfaceColors.fromScheme(theme.colorScheme);
  }
}
