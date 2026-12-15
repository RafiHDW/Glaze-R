import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../../../core/navigation/router.dart';
import '../../theme/app_colors.dart';
import '../shell_header_provider.dart';
import '../title_bar_header.dart';

/// Widest the screen's title may grow in the title bar, so some empty bar is
/// always left to drag the window by.
const double _kMaxTitleWidth = 720;

/// The header of the screen in the desktop middle column, drawn inside the
/// app's title bar (see [TitleBarHeaderScope]). The desktop navigation bar
/// handles Back; the caption strip keeps the screen title, actions, and drag
/// area.
///
/// Follows the router, the way the shell's own header did: the header shown is
/// the one published under the branch the current location belongs to, or a
/// page's own outside the branches.
class TitleBarScreenHeader extends ConsumerWidget {
  /// How far the bar runs on past this header's right edge (the caption
  /// buttons), so the title centres on the whole window rather than on the
  /// header alone.
  final double endInset;

  const TitleBarScreenHeader({super.key, this.endInset = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, _) => _BranchHeader(
        branch: titleBarHeaderBranchForLocation(
          router.routerDelegate.currentConfiguration.uri.toString(),
        ),
        endInset: endInset,
      ),
    );
  }
}

class _BranchHeader extends ConsumerWidget {
  final int branch;
  final double endInset;

  const _BranchHeader({required this.branch, required this.endInset});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(
      shellHeaderProvider.select((e) => resolveShellHeader(e, branch)),
    );
    final config = entry?.config;

    // Cross-fades on a screen switch only, like the shell header: a screen
    // updating its own title keeps the same key.
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerLeft,
        children: [...previous, ?current],
      ),
      child: config == null || config.hidden
          ? _TitleBarRow(
              key: const ValueKey('title-bar-empty'),
              endInset: endInset,
            )
          : KeyedSubtree(
              key: ObjectKey(entry!.key),
              child: _HeaderRow(config: config, endInset: endInset),
            ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  final ShellHeaderConfig config;
  final double endInset;

  const _HeaderRow({required this.config, required this.endInset});

  /// A plain title lets a drag on the text through to the bar behind it,
  /// unless the screen wants taps on it ([onTap]).
  static Widget _titleText(
    BuildContext context,
    String title,
    VoidCallback? onTap,
  ) {
    final text = Text(
      title,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: context.cs.onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    );
    if (onTap == null) return IgnorePointer(child: text);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final title =
        config.titleWidget ??
        (config.title != null
            ? _titleText(context, config.title!, config.onTitleTap)
            : null);

    return _TitleBarRow(
      leading: config.showBack ? null : config.leading,
      middle: title,
      trailing: config.actions == null || config.actions!.isEmpty
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: config.actions!),
      endInset: endInset,
    );
  }
}

enum _Slot { leading, middle, trailing }

/// [leading] on the left, [trailing] on the right and [middle] centred on the
/// window, over empty bar that drags the window: a press only lands there when
/// none of the three takes it.
class _TitleBarRow extends StatelessWidget {
  final Widget? leading;
  final Widget? middle;
  final Widget? trailing;
  final double endInset;

  const _TitleBarRow({
    super.key,
    this.leading,
    this.middle,
    this.trailing,
    required this.endInset,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: DragToMoveArea(child: SizedBox.expand())),
        Positioned.fill(
          child: CustomMultiChildLayout(
            delegate: _CenteredTitleLayout(endInset),
            children: [
              if (leading != null) LayoutId(id: _Slot.leading, child: leading!),
              if (middle != null) LayoutId(id: _Slot.middle, child: middle!),
              if (trailing != null)
                LayoutId(id: _Slot.trailing, child: trailing!),
            ],
          ),
        ),
      ],
    );
  }
}

/// Centres the middle slot on the box plus [endInset] past its right edge —
/// the whole window — and slides it aside only as far as it takes to clear
/// the leading and trailing slots, the way [NavigationToolbar] does.
class _CenteredTitleLayout extends MultiChildLayoutDelegate {
  final double endInset;

  _CenteredTitleLayout(this.endInset);

  /// Space kept clear between the title and its neighbours.
  static const double _gap = 12;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints.loose(size);
    double centreY(Size child) => (size.height - child.height) / 2;

    var leadingWidth = 0.0;
    if (hasChild(_Slot.leading)) {
      final leading = layoutChild(_Slot.leading, loose);
      leadingWidth = leading.width;
      positionChild(_Slot.leading, Offset(0, centreY(leading)));
    }

    var trailingWidth = 0.0;
    if (hasChild(_Slot.trailing)) {
      final trailing = layoutChild(_Slot.trailing, loose);
      trailingWidth = trailing.width;
      positionChild(
        _Slot.trailing,
        Offset(size.width - trailing.width, centreY(trailing)),
      );
    }

    if (hasChild(_Slot.middle)) {
      final start = leadingWidth + _gap;
      final end = size.width - trailingWidth - _gap;
      final available = math.max(0.0, end - start);
      final middle = layoutChild(
        _Slot.middle,
        BoxConstraints(
          maxWidth: math.min(available, _kMaxTitleWidth),
          maxHeight: size.height,
        ),
      );
      final centred = (size.width + endInset - middle.width) / 2;
      final x = centred
          .clamp(start, math.max(start, end - middle.width))
          .toDouble();
      positionChild(_Slot.middle, Offset(x, centreY(middle)));
    }
  }

  @override
  bool shouldRelayout(_CenteredTitleLayout oldDelegate) =>
      oldDelegate.endInset != endInset;
}
