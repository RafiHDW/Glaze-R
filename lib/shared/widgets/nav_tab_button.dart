import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/haptics.dart';
import '../shell/nav_retap_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart' show kNeueMontrealFontFamily;

class NavTabItem {
  final String location;
  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;

  const NavTabItem(this.location, this.labelKey, this.icon, this.selectedIcon);
}

/// In the same order as the stateful router branches.
const kNavTabItems = [
  NavTabItem('/', 'tab_dialogs', Icons.chat_bubble_outline, Icons.chat_bubble),
  NavTabItem(
    '/characters',
    'tab_characters',
    Icons.people_outline,
    Icons.people,
  ),
  NavTabItem('/tools', 'tab_tools', Icons.build_outlined, Icons.build),
  NavTabItem(
    '/settings',
    'section_settings',
    Icons.settings_outlined,
    Icons.settings,
  ),
];

/// Re-selecting a destination asks its root screen to scroll to the top.
void handleNavTabTap(
  WidgetRef ref, {
  required int index,
  required int? currentIndex,
  required ValueChanged<int> onTap,
}) {
  if (index != currentIndex) {
    Haptics.selectionClick();
  } else {
    ref.read(navReTapProvider.notifier).reTap(index);
  }
  onTap(index);
}

class NavTabButton extends StatelessWidget {
  final NavTabItem item;
  final bool isActive;
  final VoidCallback onTap;
  final EdgeInsets padding;
  final bool horizontal;
  final bool showLabel;

  const NavTabButton({
    super.key,
    required this.item,
    required this.isActive,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
    this.horizontal = false,
    this.showLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.cs;
    final label = item.labelKey.tr();
    const radius = BorderRadius.all(Radius.circular(999));
    final foreground = isActive ? colors.onSurface : colors.onSurfaceVariant;
    final accent = colors.primary;
    final icon = Icon(
      isActive ? item.selectedIcon : item.icon,
      size: horizontal ? 16 : 19,
      color: isActive ? accent : foreground,
    );
    final text = Text(
      label,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontFamily: kNeueMontrealFontFamily,
        fontSize: horizontal ? 13 : 11,
        fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
        color: foreground,
      ),
    );
    final selection = BoxDecoration(
      borderRadius: radius,
      color: isActive ? accent.withValues(alpha: 0.14) : null,
      border: isActive
          ? Border.all(color: accent.withValues(alpha: 0.24))
          : null,
      boxShadow: isActive && !horizontal && colors.brightness == Brightness.dark
          ? [
              BoxShadow(
                color: accent.withValues(alpha: 0.12),
                blurRadius: 7,
                offset: const Offset(0, 1),
              ),
            ]
          : null,
    );
    return Semantics(
      container: true,
      button: true,
      selected: isActive,
      label: label,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          excludeFromSemantics: true,
          borderRadius: radius,
          focusColor: colors.primary.withValues(alpha: 0.18),
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: horizontal ? 34 : 48),
              child: Padding(
                padding: padding,
                child: horizontal
                    ? Tooltip(
                        message: label,
                        child: Ink(
                          decoration: selection,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              icon,
                              if (showLabel) ...[
                                const SizedBox(width: 5),
                                text,
                              ],
                            ],
                          ),
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 56,
                            height: 28,
                            decoration: selection,
                            alignment: Alignment.center,
                            child: icon,
                          ),
                          const SizedBox(height: 2),
                          MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.6,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: text,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
