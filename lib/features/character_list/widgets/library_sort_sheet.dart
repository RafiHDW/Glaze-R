import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/glaze_bottom_sheet.dart';
import '../../../shared/widgets/menu_group.dart';
import '../character_sort.dart';

/// Opens the sort and filter sheet. It stays open and applies each change at
/// once, so the library behind it shows the result.
void showLibrarySortSheet(
  BuildContext context, {
  required LibraryView view,
  required ValueChanged<LibraryView> onChanged,
  bool showFavoritesFilter = true,
}) {
  GlazeBottomSheet.show<void>(
    context,
    title: 'library_sort_filter'.tr(),
    child: _LibrarySortSheet(
      initial: view,
      onChanged: onChanged,
      showFavoritesFilter: showFavoritesFilter,
    ),
  );
}

class _LibrarySortSheet extends StatefulWidget {
  final LibraryView initial;
  final ValueChanged<LibraryView> onChanged;
  final bool showFavoritesFilter;

  const _LibrarySortSheet({
    required this.initial,
    required this.onChanged,
    required this.showFavoritesFilter,
  });

  @override
  State<_LibrarySortSheet> createState() => _LibrarySortSheetState();
}

class _LibrarySortSheetState extends State<_LibrarySortSheet> {
  late LibraryView _view = widget.initial;

  void _apply(LibraryView view) {
    setState(() => _view = view);
    widget.onChanged(view);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuGroup(
          header: 'sort_by'.tr(),
          items: [for (final type in SortType.values) _sortRow(type)],
        ),
        if (widget.showFavoritesFilter)
          MenuGroup(
            items: [
              MenuSwitchItem(
                label: 'library_favorites_only'.tr(),
                value: _view.favOnly,
                onChanged: (on) => _apply(_view.copyWith(favOnly: on)),
              ),
            ],
          ),
      ],
    );
  }

  Widget _sortRow(SortType type) {
    final active = type == _view.sortBy;
    final ascending = _view.sortDir == SortDir.asc;
    return Semantics(
      selected: active,
      child: MenuItem(
        label: type.label,
        value: active
            ? (ascending ? 'sort_ascending' : 'sort_descending').tr()
            : null,
        trailing: active
            ? Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: Icon(
                  ascending
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  size: 20,
                  color: context.cs.primary,
                ),
              )
            : null,
        onTap: () => _apply(_view.toggled(type)),
      ),
    );
  }
}
