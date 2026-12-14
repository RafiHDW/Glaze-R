import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';

import '../../core/db/repositories/character_repo.dart';

enum SortType {
  name(CharacterSortField.name, 'sort_name', SortDir.asc),
  date(CharacterSortField.date, 'sort_date', SortDir.desc),
  lastChat(CharacterSortField.lastChat, 'sort_last_chat', SortDir.desc);

  const SortType(this.field, this._labelKey, this.initialDir);

  /// The same order in the paged library query.
  final CharacterSortField field;
  final String _labelKey;

  /// The direction picking this order starts with: A to Z, newest first.
  final SortDir initialDir;

  String get label => _labelKey.tr();
}

enum SortDir {
  asc(CharacterSortDir.asc),
  desc(CharacterSortDir.desc);

  const SortDir(this.queryDir);

  final CharacterSortDir queryDir;
}

/// How a library view is ordered and filtered. Starts newest first, in step
/// with `kDefaultInfiniteCharactersKey`, which is warmed up at launch.
@immutable
class LibraryView {
  final SortType sortBy;
  final SortDir sortDir;
  final bool favOnly;

  const LibraryView({
    this.sortBy = SortType.date,
    this.sortDir = SortDir.desc,
    this.favOnly = false,
  });

  LibraryView copyWith({SortType? sortBy, SortDir? sortDir, bool? favOnly}) =>
      LibraryView(
        sortBy: sortBy ?? this.sortBy,
        sortDir: sortDir ?? this.sortDir,
        favOnly: favOnly ?? this.favOnly,
      );

  /// Picks [type], or turns the order around when it is already the one used.
  LibraryView toggled(SortType type) => type == sortBy
      ? copyWith(sortDir: sortDir == SortDir.asc ? SortDir.desc : SortDir.asc)
      : copyWith(sortBy: type, sortDir: type.initialDir);
}
