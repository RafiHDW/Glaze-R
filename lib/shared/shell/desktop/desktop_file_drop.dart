import 'package:desktop_drop/desktop_drop.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../features/character_list/dropped_files_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/glaze_toast.dart';

/// Lets a foreground drop target claim its own area ahead of card import.
class DesktopLocalFileDrop extends StatelessWidget {
  const DesktopLocalFileDrop({
    super.key,
    required this.owner,
    required this.child,
  });

  final Object owner;
  final Widget child;

  static bool ownsPosition(
    BuildContext context,
    Offset position, {
    Object? owner,
  }) {
    final hit = HitTestResult();
    RendererBinding.instance.hitTestInView(
      hit,
      position,
      View.of(context).viewId,
    );
    return hit.path.any((entry) {
      final target = entry.target;
      if (target is! RenderMetaData) return false;
      final region = target.metaData;
      return region is DesktopLocalFileDrop &&
          (owner == null || identical(region.owner, owner));
    });
  }

  @override
  Widget build(BuildContext context) =>
      MetaData(metaData: this, behavior: HitTestBehavior.opaque, child: child);
}

/// Accepts character cards dropped onto the window from the file manager.
///
/// The Vue app had `DragDropOverlay.vue` for this; the Flutter port had no
/// equivalent, so importing on desktop meant going through the file picker
/// every time. Dropped paths are handed to [CharacterListScreen] through
/// [droppedCharacterFilesProvider], which owns the bulk-import flow.
class DesktopFileDrop extends ConsumerStatefulWidget {
  final Widget child;

  const DesktopFileDrop({super.key, required this.child});

  @override
  ConsumerState<DesktopFileDrop> createState() => _DesktopFileDropState();
}

class _DesktopFileDropState extends ConsumerState<DesktopFileDrop> {
  bool _dragging = false;

  void _onDrop(DropDoneDetails details) {
    setState(() => _dragging = false);
    if (DesktopLocalFileDrop.ownsPosition(context, details.globalPosition)) {
      return;
    }
    final paths = filterImportableCardPaths(details.files.map((f) => f.path));
    if (paths.isEmpty) {
      GlazeToast.show(context, 'import_unsupported_file'.tr());
      return;
    }
    ref.read(droppedCharacterFilesProvider.notifier).state = paths;
    // The importer lives on the characters screen, so make sure it is mounted.
    context.go('/characters');
  }

  void _updateDrag(DropEventDetails details) {
    final dragging = !DesktopLocalFileDrop.ownsPosition(
      context,
      details.globalPosition,
    );
    if (dragging != _dragging) setState(() => _dragging = dragging);
  }

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      onDragEntered: _updateDrag,
      onDragUpdated: _updateDrag,
      onDragExited: (_) => setState(() => _dragging = false),
      onDragDone: _onDrop,
      child: Stack(
        children: [
          widget.child,
          if (_dragging)
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: context.cs.primary.withValues(alpha: 0.12),
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.cs.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: context.cs.primary, width: 2),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 22,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.file_download_outlined,
                              size: 36,
                              color: context.cs.primary,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'action_import'.tr(),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: context.cs.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
