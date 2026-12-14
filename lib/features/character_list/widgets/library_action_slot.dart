import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../shared/widgets/glaze_fab.dart';
import '../../../shared/widgets/selection_bar.dart';

/// Room the last covers need to scroll clear of the slot.
const kLibraryActionSlotClearance = 88.0;

/// The bottom slot the Add button and the selection bar take turns in.
class LibraryActionSlot extends StatelessWidget {
  final bool selecting;
  final int selectedCount;
  final bool allSelected;
  final VoidCallback onCancel;
  final VoidCallback onSelectAll;
  final VoidCallback onMore;

  /// Null where the Add button lives elsewhere (desktop) or has no use.
  final VoidCallback? onAdd;

  const LibraryActionSlot({
    super.key,
    required this.selecting,
    required this.selectedCount,
    required this.allSelected,
    required this.onCancel,
    required this.onSelectAll,
    required this.onMore,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.25),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: selecting
          ? Center(
              key: const ValueKey('selection_bar'),
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: GlazeSelectionBar(
                  count: selectedCount,
                  allSelected: allSelected,
                  onCancel: onCancel,
                  onSelectAll: onSelectAll,
                  onMore: onMore,
                ),
              ),
            )
          : onAdd == null
          ? const SizedBox.shrink(key: ValueKey('empty'))
          : Align(
              key: const ValueKey('add_button'),
              alignment: AlignmentDirectional.centerEnd,
              heightFactor: 1,
              child: GlazeFab(
                label: 'btn_add'.tr(),
                tooltip: 'btn_add'.tr(),
                onTap: onAdd,
              ),
            ),
    );
  }
}
