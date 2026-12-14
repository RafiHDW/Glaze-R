import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/character_folder.dart';
import '../../core/state/character_folder_provider.dart';
import '../../shared/widgets/folder_name_dialog.dart';
import '../../shared/widgets/glaze_bottom_sheet.dart';
import '../../shared/widgets/glaze_toast.dart';
import '../settings/app_settings_provider.dart';
import 'library_tabs_provider.dart';

/// Asks for a name and creates a folder, handing its id to [onCreated].
void promptCreateFolder(
  BuildContext context,
  WidgetRef ref, {
  required ValueChanged<String> onCreated,
}) {
  GlazeBottomSheet.show<void>(
    context,
    title: 'folder_create_title'.tr(),
    child: FolderNameDialog(
      confirmLabel: 'btn_create'.tr(),
      onSubmit: (name) async {
        final folder = await ref
            .read(characterFolderRepoProvider)
            .create(name: name);
        onCreated(folder.id);
      },
    ),
  );
}

/// What can be done to [tab] itself: rename or delete a folder, hide Our Picks.
/// Empty for All and Favorites.
List<BottomSheetItem> libraryTabMenuItems(
  BuildContext context,
  WidgetRef ref,
  LibraryTab tab,
) {
  void close() => Navigator.of(context, rootNavigator: true).pop();
  final folder = tab.folder;
  return [
    if (folder != null) ...[
      BottomSheetItem(
        icon: Icons.edit_rounded,
        label: 'folder_rename_title'.tr(),
        onTap: () {
          close();
          _promptRename(context, ref, folder);
        },
      ),
      BottomSheetItem(
        icon: Icons.delete_rounded,
        label: 'folder_delete_title'.tr(),
        isDestructive: true,
        onTap: () {
          close();
          _confirmDelete(context, ref, folder);
        },
      ),
    ],
    if (tab.isPicks)
      BottomSheetItem(
        icon: Icons.visibility_off_rounded,
        label: 'library_hide_picks'.tr(),
        onTap: () {
          close();
          setOurPicksVisible(ref, false);
          GlazeToast.show(context, 'our_picks_hidden_toast'.tr());
        },
      ),
  ];
}

void setOurPicksVisible(WidgetRef ref, bool visible) {
  final settings = ref.read(appSettingsProvider).value;
  if (settings == null) return;
  ref
      .read(appSettingsProvider.notifier)
      .save(settings.copyWith(showOurPicks: visible));
}

void _promptRename(
  BuildContext context,
  WidgetRef ref,
  CharacterFolder folder,
) {
  GlazeBottomSheet.show<void>(
    context,
    title: 'folder_rename_title'.tr(),
    child: FolderNameDialog(
      initialName: folder.name,
      confirmLabel: 'btn_save'.tr(),
      onSubmit: (name) =>
          ref.read(characterFolderRepoProvider).rename(folder.id, name),
    ),
  );
}

void _confirmDelete(
  BuildContext context,
  WidgetRef ref,
  CharacterFolder folder,
) {
  GlazeBottomSheet.show<void>(
    context,
    title: 'folder_delete_title'.tr(),
    bigInfo: BottomSheetBigInfo(
      icon: Icons.delete_outline,
      description: 'folder_delete_confirm'.tr(),
    ),
    items: [
      BottomSheetItem(
        label: 'btn_delete'.tr(),
        isDestructive: true,
        centered: true,
        onTap: () {
          Navigator.of(context, rootNavigator: true).pop();
          ref.read(characterFolderRepoProvider).delete(folder.id);
        },
      ),
      BottomSheetItem(
        label: 'btn_cancel'.tr(),
        centered: true,
        onTap: () => Navigator.of(context, rootNavigator: true).pop(),
      ),
    ],
  );
}
