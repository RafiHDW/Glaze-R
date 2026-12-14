import 'package:flutter/material.dart';

import 'glaze_tab_bar_strips.dart';

class GlazeTabItem {
  final String label;

  /// Null only where the label says it all, as in a strip of folder names.
  final IconData? icon;

  const GlazeTabItem({required this.label, this.icon});
}

/// How a [GlazeTabBar] draws itself.
enum GlazeTabBarStyle {
  /// Equal-width tabs in a bordered track, the active one filled with the
  /// accent. The app default: it reads as a control at a glance, which is what
  /// a strip sitting inside a busy sheet or screen header needs.
  pill,

  /// No container at all — labels with an accent rule under the active one.
  /// For a strip that heads a surface it does not own, where a filled pill
  /// would outweigh the content it introduces.
  underline,
}

/// The Glaze segmented control. Tap, swipe-on-the-strip and (for [pill]) a
/// scrolling track once there are more tabs than fit.
class GlazeTabBar extends StatelessWidget {
  final List<GlazeTabItem> tabs;
  final int activeIndex;
  final ValueChanged<int> onChanged;
  final GlazeTabBarStyle style;

  /// Lets an [GlazeTabBarStyle.underline] strip scroll instead of squeezing
  /// its labels, for a list of tabs the user can grow. The pill strip scrolls
  /// on its own.
  final bool scrollable;

  /// Long press, or right-click, on a tab of a [scrollable] strip.
  final ValueChanged<int>? onTabMenu;

  const GlazeTabBar({
    super.key,
    required this.tabs,
    required this.activeIndex,
    required this.onChanged,
    this.style = GlazeTabBarStyle.pill,
    this.scrollable = false,
    this.onTabMenu,
  });

  @override
  Widget build(BuildContext context) {
    return switch (style) {
      GlazeTabBarStyle.pill => PillTabStrip(
        tabs: tabs,
        activeIndex: activeIndex,
        onChanged: onChanged,
      ),
      GlazeTabBarStyle.underline when scrollable => ScrollingUnderlineTabStrip(
        tabs: tabs,
        activeIndex: activeIndex,
        onChanged: onChanged,
        onTabMenu: onTabMenu,
      ),
      GlazeTabBarStyle.underline => UnderlineTabStrip(
        tabs: tabs,
        activeIndex: activeIndex,
        onChanged: onChanged,
      ),
    };
  }
}
