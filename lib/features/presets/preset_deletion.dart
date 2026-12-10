import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/preset_folder.dart';
import '../../core/state/preset_folder_provider.dart';
import '../../shared/widgets/glaze_bottom_sheet.dart';
import 'preset_list_provider.dart';

/// Deletes a preset and drops its folder membership rows, so no folder is left
/// holding a member that no longer exists. Every delete path (editor menu, list
/// row menu, bulk delete) goes through here.
Future<void> deletePresetAndFolderMemberships(
  WidgetRef ref,
  String presetId,
  PresetKind kind,
) async {
  if (kind == PresetKind.normal) {
    await ref.read(presetListProvider.notifier).remove(presetId);
  }
  await ref
      .read(presetFolderRepoProvider)
      .deleteMembersForPreset(presetId, kind);
}

/// Confirmation sheet for destructive preset/folder deletion.
Future<bool> confirmPresetDelete(
  BuildContext context, {
  required String title,
  required String description,
}) async {
  final confirmed = await GlazeBottomSheet.show<bool>(
    context,
    title: title,
    bigInfo: BottomSheetBigInfo(
      icon: Icons.delete_outline,
      description: description,
    ),
    items: [
      BottomSheetItem(
        label: 'action_delete'.tr(),
        centered: true,
        isDestructive: true,
        onTap: () => Navigator.of(context, rootNavigator: true).pop(true),
      ),
      BottomSheetItem(
        label: 'action_cancel'.tr(),
        centered: true,
        onTap: () => Navigator.of(context, rootNavigator: true).pop(false),
      ),
    ],
  );
  return confirmed ?? false;
}
