import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/chat_history/chat_history_list.dart';
import '../../../features/chat_history/chat_history_screen.dart';
import 'desktop_sidebar_surface.dart';
import 'sidebar_drag_handle.dart';
import 'sidebar_resizer.dart';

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
