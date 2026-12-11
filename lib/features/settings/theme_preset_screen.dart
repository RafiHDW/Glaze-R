import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/shell/nav_height_provider.dart';
import '../../shared/shell/shell_header_provider.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/messenger_palette.dart';
import '../../shared/theme/surface_colors.dart';
import '../../shared/theme/theme_preset.dart';
import '../../shared/theme/theme_provider.dart';
import '../../shared/widgets/accent_swatch.dart';
import '../../shared/widgets/glaze_scaffold.dart';
import '../../shared/widgets/menu_group.dart';
import 'widgets/settings_content.dart';
import 'widgets/theme_color_picker.dart';

export '../../shared/widgets/accent_swatch.dart' show kAccentSwatches;

const _appearanceAccents = {
  glazeBlueHex: 'theme_accent_blue',
  glazeAmberHex: 'theme_accent_amber',
  glazeEmeraldHex: 'theme_accent_emerald',
};

/// Appearance controls for color mode, accent, and chat layout.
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
      title: 'section_appearance'.tr(),
      useShellHeader: true,
      headerBranchIndex: 3,
      extendBodyBehindHeader: true,
      onBack: () => Navigator.of(context).maybePop(),
      showBackground: false,
      body: SettingsContent(
        child: ListView(
          padding: EdgeInsets.fromLTRB(0, topPad + 8, 0, bottomPad),
          children: [
            _buildModeGroup(ref, effectiveMode),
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
      ),
    );
  }

  Widget _buildModeGroup(WidgetRef ref, String effectiveMode) {
    return MenuGroup(
      header: 'theme_title'.tr(),
      headerIcon: Icons.brightness_6_outlined,
      items: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: LayoutBuilder(
            builder: (context, constraints) => SegmentedButton<String>(
              expandedInsets: EdgeInsets.zero,
              showSelectedIcon: false,
              direction:
                  constraints.maxWidth <
                      MediaQuery.textScalerOf(context).scale(240)
                  ? Axis.vertical
                  : Axis.horizontal,
              segments: [
                ButtonSegment(
                  value: kThemeModeDark,
                  label: Text('theme_dark'.tr()),
                ),
                ButtonSegment(
                  value: kThemeModeLight,
                  label: Text('theme_light'.tr()),
                ),
                ButtonSegment(
                  value: kThemeModeSystem,
                  label: Text('theme_system'.tr()),
                ),
              ],
              selected: {effectiveMode},
              onSelectionChanged: (modes) =>
                  ref.read(themeProvider.notifier).setThemeMode(modes.single),
              style: SegmentedButton.styleFrom(
                side: BorderSide(color: context.surfaces.hairlineBorder),
                backgroundColor: context.surfaces.elevatedSurface,
                foregroundColor: context.cs.onSurfaceVariant,
                selectedBackgroundColor: context.cs.primary.withValues(
                  alpha: 0.13,
                ),
                selectedForegroundColor: context.cs.onSurface,
              ),
            ),
          ),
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
        !isMaterialYou && !_appearanceAccents.containsKey(currentHex);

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
              for (final MapEntry(key: hex, value: key)
                  in _appearanceAccents.entries)
                AccentSwatch(
                  color: parseHexColor(hex),
                  label: '${key.tr()} · $hex',
                  selected: !isMaterialYou && currentHex == hex,
                  onTap: () => notifier.setAccentHex(hex),
                ),
              AccentSwatch(
                label: 'theme_accent_custom'.tr(),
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
        onTap: () => ref.read(themeProvider.notifier).setChatLayout(layout),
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
      palette: _appearanceAccents.keys.toList(),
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
