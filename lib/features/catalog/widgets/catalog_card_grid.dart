import 'package:flutter/material.dart';

import '../../character_list/widgets/character_grid.dart';
import '../catalog_models.dart';
import 'catalog_card.dart';

/// Catalog covers in the library's grid. Shared by Browse and a creator's page.
class CatalogCardGridSliver extends StatelessWidget {
  final List<CatalogItem> items;
  final void Function(CatalogItem item) onTap;

  const CatalogCardGridSliver({
    super.key,
    required this.items,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.all(kLibraryGridMargin),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) => SliverGrid.builder(
          gridDelegate: libraryGridDelegate(constraints.crossAxisExtent),
          itemCount: items.length,
          itemBuilder: (context, i) =>
              CatalogCard(item: items[i], onTap: () => onTap(items[i])),
        ),
      ),
    );
  }
}
