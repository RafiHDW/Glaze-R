import 'package:flutter/widgets.dart';

/// Marks a catalog hosted outside the Browse tab (onboarding), where an import
/// keeps the user on the catalog instead of jumping to the Characters tab.
class CatalogEmbedScope extends InheritedWidget {
  const CatalogEmbedScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CatalogEmbedScope>() != null;

  @override
  bool updateShouldNotify(CatalogEmbedScope oldWidget) => false;
}
