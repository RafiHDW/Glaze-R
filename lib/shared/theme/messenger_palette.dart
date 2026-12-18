import 'package:flutter/material.dart';

import '../utils/color_utils.dart';

const glazeDarkCanvas = Color(0xFF040607);
const glazeDarkElevated = Color(0xFF0B0E11);
const glazeDarkCard = Color(0xFF111519);
const glazeDarkInset = Color(0xFF0F1214);
const glazeDarkInk = Color(0xFFF4F4F5);
const glazeDarkMutedInk = Color(0xFF98A2B3);
const glazeDarkHairline = Color.from(alpha: 0.10, red: 1, green: 1, blue: 1);
const glazeLightHairline = Color.from(alpha: 0.10, red: 0, green: 0, blue: 0);

/// Gokko brand colours: Yamabuki for fills, a deeper shade for thin accents
/// on light surfaces, dark ink for text drawn on Yamabuki, and the ink tile of
/// the app icon and launch splash.
const gokkoYamabuki = Color(0xFFF2B544);
const gokkoYamabukiDeep = Color(0xFFA8700A);
const gokkoOnYamabuki = Color(0xFF1A1300);
const gokkoInk = Color(0xFF141218);

/// Ink standing in for the white Mono accent on light surfaces.
const _monoInk = Color(0xFF191A1E);

/// The starter accents, in picker order, with the translation key of each
/// name. Appearance and onboarding offer exactly these, plus a custom colour.
const kStarterAccents = <String, String>{
  '#F2B544': 'theme_accent_yamabuki',
  '#4CC3BD': 'theme_accent_asagi',
  '#FF8FAB': 'theme_accent_sakura',
  '#A9CB86': 'theme_accent_matcha',
  '#EE5A43': 'theme_accent_shu',
  '#FFFFFF': 'theme_accent_mono',
};

bool _isStarter(Color seed) => kStarterAccents.containsKey(
  '#${seed.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
);

Color glazeBrightAccent(Color seed) => switch (seed.toARGB32()) {
  0xFF3B82F6 => const Color(0xFF60A5FA),
  0xFFF59E0B => const Color(0xFFFBBF24),
  0xFF10B981 => const Color(0xFF34D399),
  _ => seed,
};

/// Solid, neutral surfaces for the built-in appearance modes.
ColorScheme messengerColorScheme({
  required Brightness brightness,
  required Color accent,
  ColorScheme? systemScheme,
  bool? pureBlack,
}) {
  final dark = brightness == Brightness.dark;
  final warm = dark && pureBlack != null;
  final (surface, card, elevated) = switch ((dark, pureBlack)) {
    (false, _) => const (Color(0xFFF7F8FA), Colors.white, Color(0xFFF0F2F5)),
    (true, null) => const (glazeDarkCanvas, glazeDarkCard, glazeDarkElevated),
    (true, true) => const (Colors.black, Color(0xFF0D0C0A), Color(0xFF191612)),
    (true, false) => const (
      Color(0xFF151311),
      Color(0xFF211E1A),
      Color(0xFF2C2823),
    ),
  };
  final inset = !dark
      ? const Color(0xFFEBEEF2)
      : warm
      ? card
      : glazeDarkInset;
  final onSurface = warm
      ? const Color(0xFFF2EDE8)
      : dark
      ? glazeDarkInk
      : const Color(0xFF191A1E);
  final onSurfaceVariant = warm
      ? const Color(0xFFBDB6AC)
      : dark
      ? glazeDarkMutedInk
      : const Color(0xFF525967);
  final contrastSurface = warm
      ? elevated
      : dark
      ? card
      : inset;
  // Clearing 4.5:1 here keeps accent text legible across the neutral surfaces.
  final seed = accent.withValues(alpha: 1);
  final yamabuki = seed.toARGB32() == gokkoYamabuki.toARGB32();
  final mono = seed.toARGB32() == 0xFFFFFFFF;
  final ink = mono && !dark ? _monoInk : seed;
  // Thin accents (icons, active tab, links, dots) on light surfaces start from
  // the deeper Yamabuki; big fills (`primaryFixed`) keep the bright one.
  final primary = ensureContrast(
    yamabuki && !dark ? gokkoYamabukiDeep : ink,
    contrastSurface,
  );
  final onPrimary = yamabuki && dark
      ? gokkoOnYamabuki
      : highContrastForeground(primary);
  final fill = _isStarter(seed) ? ink : primary;
  final onFill = yamabuki ? gokkoOnYamabuki : highContrastForeground(fill);
  final primaryContainer =
      warm && (seed.toARGB32() == 0xFFFFB347 || yamabuki)
      ? const Color(0xFF603D0D)
      : Color.alphaBlend(primary.withValues(alpha: 0.12), card);

  return (systemScheme ??
          ColorScheme.fromSeed(
            seedColor: seed,
            brightness: brightness,
            dynamicSchemeVariant: mono
                ? DynamicSchemeVariant.monochrome
                : DynamicSchemeVariant.tonalSpot,
          ))
      .copyWith(
        surface: surface,
        surfaceDim: dark ? surface : inset,
        surfaceBright: card,
        surfaceContainerLowest: dark ? surface : card,
        surfaceContainerLow: elevated,
        surfaceContainer: card,
        surfaceContainerHigh: elevated,
        surfaceContainerHighest: inset,
        onSurface: onSurface,
        onSurfaceVariant: onSurfaceVariant,
        surfaceTint: Colors.transparent,
        outline: dark ? const Color(0xFF858B97) : const Color(0xFF767D8A),
        outlineVariant: warm
            ? (pureBlack ? const Color(0xFF262320) : const Color(0xFF403B34))
            : dark
            ? glazeDarkHairline
            : glazeLightHairline,
        inverseSurface: dark ? glazeDarkInk : glazeDarkCard,
        onInverseSurface: dark ? glazeDarkCard : glazeDarkInk,
        primary: primary,
        onPrimary: onPrimary,
        // Large accent fills (primary buttons, FAB, user bubble). Equal to
        // [primary] except for the starter accents, which keep their own color.
        primaryFixed: fill,
        onPrimaryFixed: onFill,
        primaryContainer: primaryContainer,
        onPrimaryContainer: onSurface,
        inversePrimary: ensureContrast(
          seed,
          dark ? glazeDarkInk : glazeDarkCard,
        ),
        error: dark ? const Color(0xFFFFB4AB) : const Color(0xFF9E2926),
        onError: dark ? const Color(0xFF520806) : Colors.white,
      );
}
