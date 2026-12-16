import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The library's tab bodies side by side: a swipe follows the finger, a tab tap
/// slides to a neighbour and jumps to anything further away.
///
/// Pages are addressed by id, so adding, deleting or hiding a tab keeps the
/// others where they are.
class LibraryPager extends StatefulWidget {
  final List<String> ids;
  final int index;
  final ValueChanged<String> onChanged;
  final bool swipeEnabled;
  final Widget Function(BuildContext context, String id) pageBuilder;

  const LibraryPager({
    super.key,
    required this.ids,
    required this.index,
    required this.onChanged,
    required this.pageBuilder,
    this.swipeEnabled = true,
  });

  @override
  State<LibraryPager> createState() => _LibraryPagerState();
}

class _LibraryPagerState extends State<LibraryPager> {
  late final _controller = PageController(initialPage: widget.index);
  late int _index = widget.index;

  /// Set while the page list and the controller disagree: the page the viewport
  /// clamps to in between was not picked by the user.
  bool _syncing = false;

  @override
  void didUpdateWidget(LibraryPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pagesChanged = !listEquals(oldWidget.ids, widget.ids);
    if (widget.index == _index && !pagesChanged) return;
    _index = widget.index;
    _syncing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _goToIndex(animate: !pagesChanged);
    });
  }

  void _goToIndex({required bool animate}) {
    _syncing = false;
    if (!_controller.hasClients) return;
    final distance = ((_controller.page ?? 0) - _index).abs();
    if (distance < 0.001) return;
    if (!animate || distance > 1 || MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(_index);
      return;
    }
    _controller.animateToPage(
      _index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPageChanged(int page) {
    if (_syncing || page == _index || page >= widget.ids.length) return;
    _index = page;
    widget.onChanged(widget.ids[page]);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      // A page added at the end (a new folder) does not relayout the viewport,
      // so its scroll extent stays one page short and jumping to the new last
      // page clamps to the one before. Rebuilding on a count change gives it
      // the right extent; the shared controller keeps the current page.
      key: ValueKey(widget.ids.length),
      controller: _controller,
      physics: widget.swipeEnabled
          ? null
          : const NeverScrollableScrollPhysics(),
      onPageChanged: _onPageChanged,
      itemCount: widget.ids.length,
      findChildIndexCallback: (key) {
        final index = widget.ids.indexOf((key as ValueKey<String>).value);
        return index < 0 ? null : index;
      },
      itemBuilder: (context, index) {
        final id = widget.ids[index];
        return KeyedSubtree(
          key: ValueKey(id),
          child: widget.pageBuilder(context, id),
        );
      },
    );
  }
}
