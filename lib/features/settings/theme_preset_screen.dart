import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shell/nav_height_provider.dart';
import '../../shared/shell/shell_header_provider.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/theme_preset.dart';
import '../../shared/theme/theme_provider.dart';
import '../../shared/utils/color_utils.dart';
import '../../shared/widgets/glaze_scaffold.dart';
import '../../shared/widgets/menu_group.dart';
import 'widgets/theme_color_picker.dart';

/// Curated accent colors shown as quick swatches in the Theme screen.
const List<String> kAccentSwatches = [
  '#C42A4A',
  '#E0555D',
  '#FF2D55',
  '#FFA000',
  '#4BB34B',
  '#00A896',
  '#007AFF',
  '#5856D6',
  '#8858C9',
  '#64748B',
];

/// Simplified Theme & Accent screen: Light/Dark/System mode, customizable
/// accent color swatches + custom picker, and chat layout.
class ThemePresetScreen extends ConsumerWidget {
  const ThemePresetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final activePreset = theme.activePreset;
    final effectiveMode = theme.effectiveThemeMode;
    final currentHex = colorToHex(activePreset.accent).toUpperCase();
    final isMaterialYou = activePreset.isMaterialYou;

    final topPad = DetachedShellHost.of(context)
        ? 0.0
        : MediaQuery.of(context).padding.top + 74.0;
    final bottomPad = ref.watch(navHeightProvider) + 24;

    return GlazeScaffold(
      title: 'theme_title'.tr(),
      useShellHeader: true,
      headerBranchIndex: 3,
      extendBodyBehindHeader: true,
      onBack: () => Navigator.of(context).maybePop(),
      showBackground: false,
      body: ListView(
        padding: EdgeInsets.fromLTRB(0, topPad + 8, 0, bottomPad),
        children: [
          _buildModeGroup(context, ref, effectiveMode),
          _buildAccentGroup(
            context,
            ref,
            currentHex: currentHex,
            isMaterialYou: isMaterialYou,
            theme: theme,
          ),
          _buildLayoutGroup(context, ref, activePreset),
        ],
      ),
    );
  }

  Widget _buildModeGroup(
    BuildContext context,
    WidgetRef ref,
    String effectiveMode,
  ) {
    MenuItem modeItem(String mode, String label, IconData icon) {
      final selected = effectiveMode == mode;
      return MenuItem(
        icon: icon,
        label: label,
        trailing: Icon(
          selected
              ? Icons.radio_button_checked_rounded
              : Icons.radio_button_off_rounded,
          size: 20,
          color: selected ? context.cs.primary : context.cs.onSurfaceVariant,
        ),
        onTap: () => ref.read(themeProvider.notifier).setThemeMode(mode),
      );
    }

    return MenuGroup(
      header: 'theme_title'.tr(),
      headerIcon: Icons.brightness_6_outlined,
      items: [
        modeItem(kThemeModeDark, 'theme_dark'.tr(), Icons.dark_mode_outlined),
        modeItem(
          kThemeModeLight,
          'theme_light'.tr(),
          Icons.light_mode_outlined,
        ),
        modeItem(
          kThemeModeSystem,
          'theme_system'.tr(),
          Icons.brightness_auto_outlined,
        ),
      ],
    );
  }

  Widget _buildAccentGroup(
    BuildContext context,
    WidgetRef ref, {
    required String currentHex,
    required bool isMaterialYou,
    required ThemeSettings theme,
  }) {
    final notifier = ref.read(themeProvider.notifier);
    final showMaterialYou = defaultTargetPlatform == TargetPlatform.android;
    final customSelected =
        !isMaterialYou && !kAccentSwatches.contains(currentHex);

    return MenuGroup(
      header: 'theme_accent_color'.tr(),
      headerIcon: Icons.palette_outlined,
      items: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final hex in kAccentSwatches)
                _AccentSwatch(
                  color: parseHexColor(hex),
                  label: hex,
                  selected: !isMaterialYou && currentHex == hex,
                  onTap: () => notifier.setAccentHex(hex),
                ),
              _AccentSwatch(
                label: 'theme_accent_color'.tr(),
                icon: Icons.colorize_rounded,
                color: customSelected
                    ? parseHexColor(currentHex)
                    : context.cs.surfaceContainerHighest,
                selected: customSelected,
                onTap: () => _openCustomColorPicker(
                  context,
                  ref,
                  currentHex: currentHex,
                ),
              ),
            ],
          ),
        ),
        if (showMaterialYou)
          MenuSwitchItem(
            label: 'Material You',
            value: isMaterialYou,
            onChanged: (enabled) {
              if (enabled) {
                final materialPreset = theme.presets.firstWhere(
                  (p) => p.id == kMaterialYouPresetId,
                  orElse: () => const ThemePreset(
                    id: kMaterialYouPresetId,
                    name: 'Material You',
                  ),
                );
                notifier.applyPreset(materialPreset);
              } else {
                notifier.setAccentHex(currentHex);
              }
            },
          ),
      ],
    );
  }

  Widget _buildLayoutGroup(
    BuildContext context,
    WidgetRef ref,
    ThemePreset activePreset,
  ) {
    MenuItem layoutItem(String layout, String label, IconData icon) {
      final selected = activePreset.chatLayout == layout;
      return MenuItem(
        icon: icon,
        label: label,
        trailing: Icon(
          selected
              ? Icons.radio_button_checked_rounded
              : Icons.radio_button_off_rounded,
          size: 20,
          color: selected ? context.cs.primary : context.cs.onSurfaceVariant,
        ),
        onTap: () => ref
            .read(themeProvider.notifier)
            .updatePreset(activePreset.copyWith(chatLayout: layout)),
      );
    }

    return MenuGroup(
      header: 'menu_chat_layout'.tr(),
      headerIcon: Icons.view_agenda_outlined,
      items: [
        layoutItem(
          'default',
          'layout_default'.tr(),
          Icons.view_stream_outlined,
        ),
        layoutItem(
          'bubble',
          'layout_bubble'.tr(),
          Icons.chat_bubble_outline_rounded,
        ),
      ],
    );
  }

  void _openCustomColorPicker(
    BuildContext context,
    WidgetRef ref, {
    required String currentHex,
  }) {
    showThemeColorPicker(
      context,
      label: 'theme_accent_color'.tr(),
      showPreviewOverlay: false,
      current: currentHex,
      palette: kAccentSwatches,
      allowNull: false,
      nullLabel: 'theme_default_value'.tr(),
      onChanged: (hex) {
        if (hex != null && hex.isNotEmpty) {
          ref.read(themeProvider.notifier).setAccentHex(hex);
        }
      },
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final mark = icon ?? (selected ? Icons.check_rounded : null);
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          highlightShape: BoxShape.circle,
          customBorder: const CircleBorder(),
          focusColor: context.cs.primary.withValues(alpha: 0.20),
          mouseCursor: SystemMouseCursors.click,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Ink(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? context.cs.onSurface : context.cs.outline,
                    width: selected ? 2.5 : 1,
                  ),
                ),
                child: mark == null
                    ? null
                    : Icon(
                        mark,
                        size: 18,
                        color: highContrastForeground(color),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
