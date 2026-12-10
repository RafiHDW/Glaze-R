import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/widgets/responsive_grid.dart';
import '../../../core/models/character.dart';
import '../../../shared/shell/desktop/desktop_layout_provider.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/glaze_bottom_sheet.dart';
import '../../../shared/widgets/glass_surface.dart';
import '../../../shared/widgets/glaze_spinner.dart';
import '../character_detail_screen.dart';
import '../character_sort.dart';
import 'character_card.dart';
import '../../../shared/widgets/glaze_sheet.dart';

class CharacterGrid extends StatelessWidget {
  final List<Character> characters;
  final int totalCount;
  final SortType sortBy;
  final SortDir sortDir;
  final VoidCallback onSortDirToggle;
  final ValueChanged<SortType> onSortTypeChanged;
  final double topPadding;
  final double bottomPadding;

  /// Extra room the desktop scrollbar leaves at the top of the viewport, so a
  /// header floating over the column (the title-bar search strip on Windows)
  /// does not sit under the thumb. The framework's Material scrollbar reads its
  /// padding from the ambient [MediaQuery], so this is applied there.
  final double scrollbarTopPadding;
  final bool isLoadingMore;
  final bool hasMore;
  final bool favOnly;
  final VoidCallback? onFavOnlyToggle;

  /// Optional sliver inserted right after the top padding (e.g. the folders
  /// section).
  final Widget? headerSliver;

  /// When set, cards are rendered inside this folder and expose "Remove from
  /// folder".
  final String? folderId;

  /// Resolves the full pool of characters the dice may pick from. The grid only
  /// holds the currently rendered cards ([characters]), which in the paginated
  /// My-Characters view is just the loaded page — picking from that would bias
  /// the dice toward already-scrolled rows. When provided, [randomPool] returns
  /// every character matching the active view (filters/folder included) so the
  /// dice draws from the complete set. Falls back to [characters] when null.
  final List<Character> Function()? randomPool;

  /// Fills the space below [headerSliver] instead of the controls and the
  /// grid while [characters] is empty.
  final Widget? emptyState;

  /// Picker mode: cards hand the tapped character here instead of opening it
  /// (see [CharacterCard.onPick]), and the dice is gone — a random pick has no
  /// place in choosing a specific character.
  final ValueChanged<Character>? onPick;

  const CharacterGrid({
    super.key,
    required this.characters,
    required this.totalCount,
    required this.sortBy,
    required this.sortDir,
    required this.onSortDirToggle,
    required this.onSortTypeChanged,
    this.topPadding = 0,
    this.bottomPadding = 16,
    this.scrollbarTopPadding = 0,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.favOnly = false,
    this.onFavOnlyToggle,
    this.headerSliver,
    this.folderId,
    this.randomPool,
    this.emptyState,
    this.onPick,
  });

  /// The pool the shuffle button draws from — always the currently matching set
  /// (active filters, search and the hidden toggle already applied upstream via
  /// [randomPool]); falls back to the rendered cards when no resolver is given.
  List<Character> _randomPool() => randomPool?.call() ?? characters;

  /// Opens one random character straight in the detail sheet.
  Future<void> _openRandom(BuildContext context) async {
    final pool = _randomPool();
    if (pool.isEmpty) return;
    final picked = pool[Random().nextInt(pool.length)];
    final result = await showGlazeSheet<String>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CharacterDetailScreen(charId: picked.id),
    );
    if (result != null && result.isNotEmpty && context.mounted) {
      context.go(result);
    }
  }

  /// The dice / filter / sort row.
  ///
  /// Desktop mirrors Vue's `.desktop-mode .sort-controls`: the row starts at
  /// the left edge and the sort-type pill leads the direction toggle (CSS
  /// `justify-content: flex-start` with `order: 1 / 2`). Elsewhere it stays
  /// right-aligned with the toggle first, as the phone build has it.
  ///
  /// Wrap, not Row: the sort pill carries a translated label, so in a narrow
  /// column (a small desktop window, where the middle column gives up width to
  /// the sidebars) a Row overflowed instead of moving the controls onto a
  /// second line.
  Widget _buildControls(BuildContext context) {
    final isDesktop = isDesktopLayout(context);

    final sortDirButton = _SortDirButton(
      isAsc: sortDir == SortDir.asc,
      onTap: onSortDirToggle,
    );
    final sortTypePill = _SortTypePill(
      sortBy: sortBy,
      onChanged: onSortTypeChanged,
    );

    final row = Wrap(
      alignment: isDesktop ? WrapAlignment.start : WrapAlignment.end,
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (characters.isNotEmpty && onPick == null)
          _DiceButton(onTap: () => _openRandom(context)),
        if (onFavOnlyToggle != null)
          _FavoritesFilterButton(active: favOnly, onTap: onFavOnlyToggle!),
        if (isDesktop) ...[
          sortTypePill,
          sortDirButton,
        ] else ...[
          sortDirButton,
          sortTypePill,
        ],
      ],
    );

    // One backdrop capture for the whole row instead of one per chip: these
    // are plain siblings that never overlap, which is what makes sharing
    // correct. See [GlassBackdropGroup].
    return GlassBackdropGroup(child: row);
  }

  @override
  Widget build(BuildContext context) {
    final grid = CustomScrollView(
      slivers: [
        if (topPadding > 0)
          SliverToBoxAdapter(child: SizedBox(height: topPadding)),
        ?headerSliver,
        if (characters.isEmpty && emptyState != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomPadding),
              child: emptyState,
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _buildControls(context),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Text(
                '$totalCount ${'count_characters'.plural(totalCount)}',
                style: TextStyle(
                  fontSize: 11,
                  color: context.cs.onSurfaceVariant,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 0),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) => SliverGrid(
                // Two fixed columns turned into two poster-sized cards on a
                // desktop window; Vue used `minmax(220px, 1fr)` here.
                gridDelegate: ResponsiveGridDelegate(
                  availableWidth: constraints.crossAxisExtent,
                  minCellExtent: 180,
                  childAspectRatio: 2 / 3,
                ),
                delegate: SliverChildBuilderDelegate(
                  // No explicit RepaintBoundary: SliverChildBuilderDelegate already
                  // wraps each child in one (addRepaintBoundaries: true by default).
                  //
                  // Keyed by character id so Flutter matches each card's State to its
                  // character across list changes. Without this, deleting a card mid-
                  // list left its slot's State (which still holds the finished dust
                  // cloud) attached to the character that shifted up into that slot —
                  // showing an empty slot instead of the next card.
                  //
                  (ctx, i) => CharacterCard(
                    key: ValueKey(characters[i].id),
                    character: characters[i],
                    folderId: folderId,
                    onPick: onPick,
                  ),
                  childCount: characters.length,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: hasMore || isLoadingMore ? 56 : 0,
              child: isLoadingMore
                  ? Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: GlazeSpinner(color: context.cs.primary),
                      ),
                    )
                  : null,
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
        ],
      ],
    );

    if (scrollbarTopPadding <= 0) return grid;
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(top: scrollbarTopPadding),
      ),
      child: grid,
    );
  }
}

class _SortDirButton extends StatelessWidget {
  final bool isAsc;
  final VoidCallback onTap;

  const _SortDirButton({required this.isAsc, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(cursor: SystemMouseCursors.click, child: GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 32,
        height: 32,
        child: GlassSurface(
          borderRadius: BorderRadius.circular(16),
          tint: context.cs.surface,
          border: Border.all(color: context.cs.primary.withValues(alpha: 0.18)),
          child: Center(
            child: AnimatedRotation(
              turns: isAsc ? 0.5 : 0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: Icon(
                Icons.arrow_downward_rounded,
                size: 18,
                color: context.cs.primary,
              ),
            ),
          ),
        ),
      ),
    ));
  }
}

class _DiceButton extends StatelessWidget {
  final VoidCallback onTap;

  const _DiceButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MouseRegion(cursor: SystemMouseCursors.click, child: GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 32,
        height: 32,
        child: GlassSurface(
          borderRadius: BorderRadius.circular(16),
          tint: context.cs.surface,
          border: Border.all(color: context.cs.primary.withValues(alpha: 0.18)),
          child: Center(
            child: Icon(
              Icons.casino_rounded,
              size: 18,
              color: context.cs.primary,
            ),
          ),
        ),
      ),
    ));
  }
}

class _FavoritesFilterButton extends StatelessWidget {
  final bool active;
  final VoidCallback onTap;

  const _FavoritesFilterButton({required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 32,
          child: GlassSurface(
            borderRadius: BorderRadius.circular(16),
            tint: active ? cs.primary : cs.surface,
            border: Border.all(
              color: active
                  ? cs.primary
                  : cs.primary.withValues(alpha: 0.18),
            ),
            child: Center(
              child: Icon(
                active ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 17,
                color: active ? cs.onPrimary : cs.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SortTypePill extends StatelessWidget {
  final SortType sortBy;
  final ValueChanged<SortType> onChanged;

  const _SortTypePill({required this.sortBy, required this.onChanged});

  String get _label => switch (sortBy) {
    SortType.name => 'sort_name'.tr(),
    SortType.date => 'sort_date'.tr(),
    SortType.lastChat => 'Last chat',
  };

  @override
  Widget build(BuildContext context) {
    return MouseRegion(cursor: SystemMouseCursors.click, child: GestureDetector(
      onTap: () => _showPicker(context),
      child: SizedBox(
        height: 32,
        child: GlassSurface(
          borderRadius: BorderRadius.circular(16),
          tint: context.cs.surface,
          border: Border.all(color: context.cs.primary.withValues(alpha: 0.18)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.cs.primary,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: context.cs.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    ));
  }

  void _showPicker(BuildContext context) {
    BottomSheetItem build(String label, SortType type) => BottomSheetItem(
      label: label,
      actions: sortBy == type
          ? [
              BottomSheetAction(
                icon: Icons.check_rounded,
                color: context.cs.primary,
                onTap: () {
                  Navigator.of(context, rootNavigator: true).pop();
                  onChanged(type);
                },
              ),
            ]
          : const [],
      onTap: () {
        Navigator.of(context, rootNavigator: true).pop();
        onChanged(type);
      },
    );

    GlazeBottomSheet.show<void>(
      context,
      title: 'sort_by'.tr(),
      items: [
        build('sort_name'.tr(), SortType.name),
        build('sort_date'.tr(), SortType.date),
        build('Last chat', SortType.lastChat),
      ],
    );
  }
}
