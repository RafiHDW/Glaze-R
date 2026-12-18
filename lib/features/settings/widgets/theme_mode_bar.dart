import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/theme_preset.dart';
import '../../../shared/theme/theme_provider.dart';
import '../../../shared/widgets/glaze_tab_bar.dart';

/// Light, dark or same as the device. Shared by onboarding and Appearance.
class ThemeModeBar extends ConsumerWidget {
  const ThemeModeBar({super.key});

  static const _modes = [
    (kThemeModeLight, 'theme_light', Icons.light_mode_outlined),
    (kThemeModeDark, 'theme_dark', Icons.dark_mode_outlined),
    (kThemeModeSystem, 'theme_system', Icons.brightness_auto_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeProvider.select((s) => s.effectiveThemeMode));
    return GlazeTabBar(
      tabs: [
        for (final (_, label, icon) in _modes)
          GlazeTabItem(label: label.tr(), icon: icon),
      ],
      activeIndex: _modes.indexWhere((m) => m.$1 == mode).clamp(0, 2),
      onChanged: (index) => unawaited(
        ref.read(themeProvider.notifier).setThemeMode(_modes[index].$1),
      ),
    );
  }
}
