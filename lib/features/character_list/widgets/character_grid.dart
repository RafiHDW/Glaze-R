import 'package:flutter/material.dart';

import '../../../core/models/character.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/glaze_spinner.dart';
import '../../../shared/widgets/responsive_grid.dart';
import 'character_card.dart';

const kLibraryGridMargin = 12.0;
const kLibraryGridGap = 10.0;

/// Two columns on a phone, then as many as fit at a comfortable cover width.
SliverGridDelegate libraryGridDelegate(double width) => ResponsiveGridDelegate(
  availableWidth: width,
  minCellExtent: 180,
  childAspectRatio: 2 / 3,
  mainAxisSpacing: kLibraryGridGap,
  crossAxisSpacing: kLibraryGridGap,
);

/// The library's covers. Shared by the Characters screen and the picker.
class CharacterGrid extends StatelessWidget {
  final List<Character> characters;
  final double topPadding;
  final double bottomPadding;
  final bool isLoadingMore;
  final bool hasMore;
  final ScrollController? controller;

  /// Identifies the list whose scroll offset is kept while it is off screen.
  final String? storageId;

  /// Shown instead of the covers while [characters] is empty.
  final Widget? emptyState;

  /// Picker mode: see [CharacterCard.onPick].
  final ValueChanged<Character>? onPick;

  const CharacterGrid({
    super.key,
    required this.characters,
    this.topPadding = 0,
    this.bottomPadding = 16,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.controller,
    this.storageId,
    this.emptyState,
    this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final storageId = this.storageId;
    return CustomScrollView(
      key: storageId == null ? null : PageStorageKey(storageId),
      controller: controller,
      slivers: [
        if (characters.isEmpty && emptyState != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(top: topPadding, bottom: bottomPadding),
              child: emptyState,
            ),
          )
        else ...[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              kLibraryGridMargin,
              topPadding + kLibraryGridMargin,
              kLibraryGridMargin,
              0,
            ),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) => SliverGrid(
                gridDelegate: libraryGridDelegate(constraints.crossAxisExtent),
                delegate: SliverChildBuilderDelegate(
                  // Keyed by character, so a card deleted mid-list does not
                  // leave its finished dust cloud to the one that takes its
                  // place.
                  (context, i) => CharacterCard(
                    key: ValueKey(characters[i].id),
                    character: characters[i],
                    onPick: onPick,
                  ),
                  childCount: characters.length,
                ),
              ),
            ),
          ),
          if (hasMore || isLoadingMore)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 56,
                child: isLoadingMore
                    ? Center(
                        child: SizedBox.square(
                          dimension: 22,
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
  }
}
