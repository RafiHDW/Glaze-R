import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/chat_history/chat_history_list.dart';
import '../../../features/chat_history/chat_history_screen.dart';
import '../../theme/app_colors.dart';
import '../../widgets/nav_tab_button.dart';
import '../shell_navigation_provider.dart';
import 'desktop_sidebar_surface.dart';
import 'sidebar_drag_handle.dart';
import 'sidebar_resizer.dart';

class DesktopLeftSidebar extends ConsumerWidget {
  const DesktopLeftSidebar({super.key, required this.currentIndex});

  static const double width = 88;

  final int? currentIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.cs.surfaceContainer,
          border: Border(right: BorderSide(color: context.cs.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          right: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(6, 12, 7, 12),
            children: [
              for (var i = 0; i < kNavTabItems.length; i++)
                NavTabButton(
                  item: kNavTabItems[i],
                  isActive: i == currentIndex,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  onTap: () => handleNavTabTap(
                    ref,
                    index: i,
                    currentIndex: currentIndex,
                    onTap: (index) => goShellBranch(
                      context,
                      ref,
                      index,
                      fallbackLocation: kNavTabItems[index].location,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keeps recent conversations within reach while reading a desktop chat.
class DesktopRecentChats extends ConsumerWidget {
  const DesktopRecentChats({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(leftSidebarControllerProvider);
    return DesktopSidebarSurface(
      width: width,
      edge: SidebarEdge.left,
      animate: !controller.dragging && !MediaQuery.disableAnimationsOf(context),
      child: Stack(
        children: [
          Positioned.fill(
            child: width < kSidebarCollapseThreshold
                ? const ChatHistoryList(collapsed: true)
                : const ChatHistoryScreen(embedded: true),
          ),
          Positioned(
            top: 0,
            bottom: 0,
            right: -SidebarDragHandle.width / 2,
            child: SidebarDragHandle.left(leftController: controller),
          ),
        ],
      ),
    );
  }
}
