import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/models/lorebook.dart';
import '../../../shared/widgets/glaze_bottom_sheet.dart';

/// What the lorebook entry menus can do (adapted from hydall/Glaze #902
/// without vector actions).
class LorebookEntryMenuActions {
  final VoidCallback? onEdit;
  final void Function(bool enabled) onSetEnabled;
  final VoidCallback? onMatchGlobal;
  final VoidCallback onDelete;

  const LorebookEntryMenuActions({
    this.onEdit,
    required this.onSetEnabled,
    this.onMatchGlobal,
    required this.onDelete,
  });
}

void _run(BuildContext context, VoidCallback action) {
  Navigator.of(context, rootNavigator: true).pop();
  action();
}

/// The ⋮ menu of one entry: edit, enable/disable, reset matching to global,
/// and confirmed delete.
void showLorebookEntryMenu(
  BuildContext context, {
  required LorebookEntry entry,
  required LorebookEntryMenuActions actions,
}) {
  GlazeBottomSheet.show<void>(
    context,
    title: entry.comment.isNotEmpty ? entry.comment : 'unnamed_entry'.tr(),
    items: [
      if (actions.onEdit case final onEdit?)
        BottomSheetItem(
          label: 'btn_edit'.tr(),
          icon: Icons.edit_outlined,
          onTap: () => _run(context, onEdit),
        ),
      BottomSheetItem(
        label:
            (entry.enabled
                    ? 'lorebook_entries_disable'
                    : 'lorebook_entries_enable')
                .tr(),
        icon: entry.enabled
            ? Icons.toggle_off_outlined
            : Icons.toggle_on_outlined,
        onTap: () => _run(context, () => actions.onSetEnabled(!entry.enabled)),
      ),
      if (actions.onMatchGlobal case final onMatchGlobal?)
        BottomSheetItem(
          label: 'lorebook_entries_match_global'.tr(),
          icon: Icons.undo_rounded,
          onTap: () => _run(context, onMatchGlobal),
        ),
      BottomSheetItem(
        label: 'btn_delete'.tr(),
        icon: Icons.delete_outline,
        isDestructive: true,
        onTap: () => _run(context, actions.onDelete),
      ),
    ],
  );
}

/// The overflow menu for multi-selected lorebook entries: enable/disable,
/// reset matching to global, and confirmed batch deletion.
void showLorebookEntriesSelectionMenu(
  BuildContext context, {
  required List<LorebookEntry> entries,
  required LorebookEntryMenuActions actions,
}) {
  final anyDisabled = entries.any((e) => !e.enabled);
  final anyEnabled = entries.any((e) => e.enabled);
  GlazeBottomSheet.show<void>(
    context,
    title: '${entries.length} ${'selected_count'.tr()}',
    items: [
      if (anyDisabled)
        BottomSheetItem(
          label: 'lorebook_entries_enable'.tr(),
          icon: Icons.toggle_on_outlined,
          onTap: () => _run(context, () => actions.onSetEnabled(true)),
        ),
      if (anyEnabled)
        BottomSheetItem(
          label: 'lorebook_entries_disable'.tr(),
          icon: Icons.toggle_off_outlined,
          onTap: () => _run(context, () => actions.onSetEnabled(false)),
        ),
      if (actions.onMatchGlobal case final onMatchGlobal?)
        BottomSheetItem(
          label: 'lorebook_entries_match_global'.tr(),
          icon: Icons.undo_rounded,
          onTap: () => _run(context, onMatchGlobal),
        ),
      BottomSheetItem(
        label: 'btn_delete'.tr(),
        icon: Icons.delete_outline,
        isDestructive: true,
        onTap: () => _run(context, actions.onDelete),
      ),
    ],
  );
}

/// Confirms deleting [count] lorebook entries before mutating the list.
void confirmDeleteLorebookEntries(
  BuildContext context, {
  required int count,
  required VoidCallback onConfirm,
}) {
  GlazeBottomSheet.show<void>(
    context,
    title: 'action_delete'.tr(),
    bigInfo: BottomSheetBigInfo(
      icon: Icons.delete_outline_rounded,
      description: 'lorebook_entries_delete_confirm'.tr(args: ['$count']),
    ),
    items: [
      BottomSheetItem(
        label: 'btn_delete'.tr(),
        isDestructive: true,
        centered: true,
        onTap: () => _run(context, onConfirm),
      ),
      BottomSheetItem(
        label: 'btn_cancel'.tr(),
        centered: true,
        onTap: () => Navigator.of(context, rootNavigator: true).pop(),
      ),
    ],
  );
}
