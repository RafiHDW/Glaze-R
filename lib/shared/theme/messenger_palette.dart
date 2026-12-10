import 'package:flutter/material.dart';

import '../utils/color_utils.dart';

/// Solid, neutral surfaces for the built-in appearance modes.
ColorScheme messengerColorScheme({
  required Brightness brightness,
  required Color accent,
  ColorScheme? systemScheme,
}) {
  final dark = brightness == Brightness.dark;
  final surface = dark ? const Color(0xFF151619) : const Color(0xFFF5F5F7);
  final card = dark ? const Color(0xFF22242A) : Colors.white;
  final inset = dark ? const Color(0xFF2C2F36) : const Color(0xFFE8E9ED);
  final onSurface = dark ? const Color(0xFFF3F4F6) : const Color(0xFF191A1E);
  final onSurfaceVariant = dark
      ? const Color(0xFFBAC0CA)
      : const Color(0xFF525967);
  // Inset is the lightest neutral in Dark mode and darkest in Light mode.
  // Clearing 4.5:1 here keeps accent text legible across the neutral surfaces.
  final seed = accent.withValues(alpha: 1);
  final primary = ensureContrast(seed, inset);
  final primaryContainer = Color.alphaBlend(
    primary.withValues(alpha: 0.12),
    card,
  );

  return (systemScheme ??
          ColorScheme.fromSeed(seedColor: seed, brightness: brightness))
      .copyWith(
        surface: surface,
        surfaceDim: dark ? surface : inset,
        surfaceBright: dark ? inset : card,
        surfaceContainerLowest: dark ? const Color(0xFF101114) : card,
        surfaceContainerLow: surface,
        surfaceContainer: card,
        surfaceContainerHigh: card,
        surfaceContainerHighest: inset,
        onSurface: onSurface,
        onSurfaceVariant: onSurfaceVariant,
        surfaceTint: Colors.transparent,
        outline: dark ? const Color(0xFF858B97) : const Color(0xFF767D8A),
        outlineVariant: dark
            ? const Color(0xFF373A42)
            : const Color(0xFFD6D9E1),
        inverseSurface: dark
            ? const Color(0xFFF3F4F6)
            : const Color(0xFF22242A),
        onInverseSurface: dark
            ? const Color(0xFF191A1E)
            : const Color(0xFFF3F4F6),
        primary: primary,
        onPrimary: highContrastForeground(primary),
        primaryContainer: primaryContainer,
        onPrimaryContainer: onSurface,
        inversePrimary: ensureContrast(
          seed,
          dark ? const Color(0xFFF3F4F6) : const Color(0xFF22242A),
        ),
        error: dark ? const Color(0xFFFFB4AB) : const Color(0xFF9E2926),
        onError: dark ? const Color(0xFF520806) : Colors.white,
      );
}
