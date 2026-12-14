import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../features/chat/chat_provider.dart';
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
    final uri = GoRouterState.of(context).uri;
    final charId = uri.pathSegments[1];
    // Follow drawer switches too. Only the open chat is observed, and the
    // URL identifies the requested session while that chat is loading.
    final session = ref.watch(
      chatProvider(charId).select((s) => s.value?.session?.id),
    );
    final index = int.tryParse(uri.queryParameters['session'] ?? '');
    final activeId = session ?? (index == null ? null : '${charId}_$index');
    return DesktopSidebarSurface(
      width: width,
      edge: SidebarEdge.left,
      animate: !controller.dragging && !MediaQuery.disableAnimationsOf(context),
      child: Stack(
        children: [
          Positioned.fill(
            child: ChatHistoryScreen(embedded: true, activeId: activeId),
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
