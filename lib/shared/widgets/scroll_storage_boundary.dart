import 'package:flutter/widgets.dart';

/// Stops [child]'s scrollables from sharing a saved scroll position with the
/// list around it.
///
/// A list keyed with a [PageStorageKey] saves its offset under that key, and
/// Flutter files every scrollable below it under the same key unless that
/// scrollable has a key of its own. A text field is a horizontal scrollable,
/// so a field rebuilt as it scrolls back into view restored the *list's*
/// vertical offset as its own: its text started far to the right and sprang
/// back. Below this boundary an unkeyed scrollable has no storage entry at
/// all, while the list above still restores its own offset.
class ScrollStorageBoundary extends StatelessWidget {
  final Widget child;

  const ScrollStorageBoundary({super.key, required this.child});

  /// Never written to: below the boundary only a scrollable with its own
  /// [PageStorageKey] gets an entry, and then under that key alone.
  static final PageStorageBucket _bucket = PageStorageBucket();

  @override
  Widget build(BuildContext context) =>
      PageStorage(bucket: _bucket, child: child);
}
