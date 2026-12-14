import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../shared/widgets/glaze_tab_bar.dart';
import '../library_tabs_provider.dart';

/// The library's tabs: All, Favorites, the user's folders, Our Picks. Shared by
/// the Characters screen and the character picker.
class LibraryTabBar extends StatelessWidget {
  final List<LibraryTab> tabs;
  final int activeIndex;
  final ValueChanged<LibraryTab> onSelected;

  /// Long press, or right-click, on a tab.
  final ValueChanged<LibraryTab>? onMenu;

  const LibraryTabBar({
    super.key,
    required this.tabs,
    required this.activeIndex,
    required this.onSelected,
    this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final onMenu = this.onMenu;
    return GlazeTabBar(
      style: GlazeTabBarStyle.underline,
      scrollable: true,
      tabs: [for (final tab in tabs) GlazeTabItem(label: libraryTabLabel(tab))],
      activeIndex: activeIndex,
      onChanged: (index) => onSelected(tabs[index]),
      onTabMenu: onMenu == null ? null : (index) => onMenu(tabs[index]),
    );
  }
}

String libraryTabLabel(LibraryTab tab) {
  if (tab.isAll) return 'library_all'.tr();
  if (tab.isFavorites) return 'folder_favorites'.tr();
  if (tab.isPicks) return 'library_our_picks'.tr();
  return tab.folder?.name ?? '';
}
