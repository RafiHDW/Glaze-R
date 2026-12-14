import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/widgets/glaze_bottom_sheet.dart';
import '../settings/app_settings_provider.dart';
import 'character_detail_launcher.dart';
import 'filtered_characters_provider.dart';
import 'library_folder_actions.dart';
import 'library_tabs_provider.dart';

/// The top bar's ⋮ menu: a random character, folders, and what can be done to
/// the open tab.
///
/// [randomFrom] is the query the random pick draws from. It is the whole
/// matching library, not only the covers loaded so far.
void showLibraryMenu(
  BuildContext context,
  WidgetRef ref, {
  required LibraryTab tab,
  required CharacterQuery randomFrom,
  required ValueChanged<String> onFolderCreated,
}) {
  void close() => Navigator.of(context, rootNavigator: true).pop();
  final picksShown = ref.read(appSettingsProvider).value?.showOurPicks ?? true;
  GlazeBottomSheet.show<void>(
    context,
    items: [
      BottomSheetItem(
        icon: Icons.casino_outlined,
        label: 'library_random'.tr(),
        onTap: () {
          close();
          final pool = ref.read(filteredCharactersProvider(randomFrom));
          if (pool.isEmpty) return;
          openCharacterDetail(context, pool[Random().nextInt(pool.length)].id);
        },
      ),
      BottomSheetItem(
        icon: Icons.create_new_folder_outlined,
        label: 'folder_new'.tr(),
        onTap: () {
          close();
          promptCreateFolder(context, ref, onCreated: onFolderCreated);
        },
      ),
      ...libraryTabMenuItems(context, ref, tab),
      if (!picksShown)
        BottomSheetItem(
          icon: Icons.visibility_outlined,
          label: 'library_show_picks'.tr(),
          onTap: () {
            close();
            setOurPicksVisible(ref, true);
          },
        ),
    ],
  );
}
