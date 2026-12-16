import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../shared/widgets/glaze_tab_bar.dart';
import '../library_tabs_provider.dart';

/// The library's tabs: All, Favorites and the user's folders, optionally
/// followed by a "+" tab that creates a folder. Shared by the Characters
/// screen and the character picker.
class LibraryTabBar extends StatelessWidget {
  final List<LibraryTab> tabs;
  final int activeIndex;
  final ValueChanged<LibraryTab> onSelected;

  /// Long press, or right-click, on a tab.
  final ValueChanged<LibraryTab>? onMenu;

  /// Shows a trailing "+" tab that calls this instead of switching tabs.
  final VoidCallback? onNewFolder;

  const LibraryTabBar({
    super.key,
    required this.tabs,
    required this.activeIndex,
    required this.onSelected,
    this.onMenu,
    this.onNewFolder,
  });

  @override
  Widget build(BuildContext context) {
    final onMenu = this.onMenu;
    final onNewFolder = this.onNewFolder;
    bool isAdd(int index) => index >= tabs.length;
    return GlazeTabBar(
      style: GlazeTabBarStyle.underline,
      scrollable: true,
      tabs: [
        for (final tab in tabs) GlazeTabItem(label: libraryTabLabel(tab)),
        if (onNewFolder != null)
          GlazeTabItem(label: 'folder_new'.tr(), icon: Icons.add_rounded),
      ],
      activeIndex: activeIndex,
      onChanged: (index) =>
          isAdd(index) ? onNewFolder?.call() : onSelected(tabs[index]),
      onTabMenu: onMenu == null
          ? null
          : (index) {
              if (!isAdd(index)) onMenu(tabs[index]);
            },
    );
  }
}

String libraryTabLabel(LibraryTab tab) {
  if (tab.isAll) return 'library_all'.tr();
  if (tab.isFavorites) return 'folder_favorites'.tr();
  return tab.folder?.name ?? '';
}
