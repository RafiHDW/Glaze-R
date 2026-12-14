import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/character_folder.dart';
import '../../core/state/character_folder_provider.dart';
import '../settings/app_settings_provider.dart';
import 'character_sort.dart';
import 'filtered_characters_provider.dart';

/// Id of the tab holding the whole library.
const kAllCharactersTabId = '__all__';

/// One tab over the library: All, Favorites, a user folder or Our Picks.
@immutable
class LibraryTab {
  final String id;

  /// The folder behind the tab; null for the three built-in tabs.
  final CharacterFolder? folder;

  const LibraryTab(this.id, {this.folder});

  bool get isAll => id == kAllCharactersTabId;
  bool get isFavorites => id == kFavoritesFolderId;
  bool get isPicks => id == kPicksFolderId;
}

/// Tabs in display order. Our Picks comes last and can be hidden in settings.
final libraryTabsProvider = Provider<List<LibraryTab>>((ref) {
  final folders = ref.watch(characterFoldersProvider).value ?? const [];
  final showPicks = ref.watch(
    appSettingsProvider.select((s) => s.value?.showOurPicks ?? true),
  );
  return [
    const LibraryTab(kAllCharactersTabId),
    const LibraryTab(kFavoritesFolderId),
    for (final folder in folders) LibraryTab(folder.id, folder: folder),
    if (showPicks) const LibraryTab(kPicksFolderId),
  ];
});

/// What a library tab shows for [view] and [search].
CharacterQuery libraryQuery(
  LibraryTab tab,
  LibraryView view, {
  String search = '',
}) => CharacterQuery(
  search: search,
  favOnly: tab.isFavorites || view.favOnly,
  sortBy: view.sortBy,
  sortDir: view.sortDir,
  folderId: tab.folder?.id,
);
