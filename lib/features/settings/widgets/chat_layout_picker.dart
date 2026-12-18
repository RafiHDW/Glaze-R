import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/glaze_bottom_sheet.dart';

/// The chat layouts, in the order they are offered.
const kChatLayouts = ['default', 'janitor', 'bubble'];

String chatLayoutLabel(String layout) =>
    'layout_${kChatLayouts.contains(layout) ? layout : 'default'}'.tr();

/// Bottom sheet that lets the user pick one of [kChatLayouts] from its
/// thumbnail. [current] is the active layout key; [onSelect] receives the
/// chosen one, after the sheet is popped.
Future<void> showChatLayoutPicker(
  BuildContext context, {
  required String current,
  required ValueChanged<String> onSelect,
}) {
  return GlazeBottomSheet.show<void>(
    context,
    title: 'menu_chat_layout'.tr(),
    child: ChatLayoutCards(
      current: current,
      onSelect: (layout) {
        Navigator.of(context, rootNavigator: true).pop();
        onSelect(layout);
      },
    ),
  );
}

/// [kChatLayouts] side by side, as tappable thumbnails.
class ChatLayoutCards extends StatelessWidget {
  const ChatLayoutCards({
    super.key,
    required this.current,
    required this.onSelect,
  });

  final String current;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final active = kChatLayouts.contains(current) ? current : 'default';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final layout in kChatLayouts) ...[
              if (layout != kChatLayouts.first) const SizedBox(width: 10),
              Expanded(
                child: LayoutPreviewCard(
                  title: chatLayoutLabel(layout),
                  subtitle: 'layout_${layout}_desc'.tr(),
                  isActive: active == layout,
                  onTap: () => onSelect(layout),
                  child: LayoutMiniPreview(layout: layout),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tappable card framing a [LayoutMiniPreview] thumbnail with a title/subtitle.
class LayoutPreviewCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isActive;
  final VoidCallback onTap;
  final Widget child;

  const LayoutPreviewCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isActive,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isActive,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isActive
                  ? context.cs.primary.withValues(alpha: 0.16)
                  : context.cs.surfaceContainer,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isActive
                    ? context.cs.primary.withValues(alpha: 0.45)
                    : context.cs.outlineVariant,
                width: isActive ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(aspectRatio: 0.88, child: child),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: context.cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: context.cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Schematic thumbnail of a chat layout (`default` = full-width left-aligned
/// log; `janitor` = text indented beside the avatar; `bubble` = left/right
/// bubbles).
class LayoutMiniPreview extends StatelessWidget {
  final String layout;

  const LayoutMiniPreview({super.key, required this.layout});

  @override
  Widget build(BuildContext context) {
    final bubble = layout == 'bubble';
    final surface = context.cs.surfaceContainerHighest.withValues(alpha: 0.55);
    final line = context.cs.outlineVariant.withValues(alpha: 0.8);
    final user = context.cs.primary.withValues(alpha: 0.85);
    final char = context.cs.surface.withValues(alpha: 0.95);

    // Render at a fixed design size (ratio ≈ 0.88) and scale to fit the
    // available box. Keeps the schematic from overflowing when the host card
    // is narrower than the content's intrinsic height (e.g. narrow windows).
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 140,
        height: 159,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: surface,
            border: Border.all(color: line),
          ),
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 12,
                decoration: BoxDecoration(
                  color: context.cs.onSurface.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              if (layout == 'janitor') ...[
                const _MiniIndentedMessage(),
                const SizedBox(height: 14),
                const _MiniIndentedMessage(isUser: true),
              ] else if (!bubble) ...[
                const _MiniHeaderRow(),
                const SizedBox(height: 6),
                const _MiniTextLine(widthFactor: 0.82),
                const SizedBox(height: 4),
                const _MiniTextLine(widthFactor: 0.66),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: context.cs.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MiniHeaderRow(isUser: true),
                      SizedBox(height: 6),
                      _MiniTextLine(widthFactor: 0.76),
                    ],
                  ),
                ),
              ] else ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: _MiniBubble(
                    color: char,
                    widthFactor: 0.7,
                    alignRight: false,
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: _MiniBubble(
                    color: user,
                    widthFactor: 0.64,
                    alignRight: true,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniIndentedMessage extends StatelessWidget {
  final bool isUser;

  const _MiniIndentedMessage({this.isUser = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MiniAvatar(isUser: isUser),
        const SizedBox(width: 6),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MiniName(),
              SizedBox(height: 6),
              _MiniTextLine(widthFactor: 1),
              SizedBox(height: 4),
              _MiniTextLine(widthFactor: 0.7),
            ],
          ),
        ),
      ],
    );
  }
}

class _MiniAvatar extends StatelessWidget {
  final bool isUser;

  const _MiniAvatar({required this.isUser});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        color: isUser
            ? context.cs.primary.withValues(alpha: 0.75)
            : context.cs.onSurface.withValues(alpha: 0.22),
      ),
    );
  }
}

class _MiniName extends StatelessWidget {
  const _MiniName();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 7,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: context.cs.onSurface.withValues(alpha: 0.35),
      ),
    );
  }
}

class _MiniHeaderRow extends StatelessWidget {
  final bool isUser;

  const _MiniHeaderRow({this.isUser = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _MiniAvatar(isUser: isUser),
        const SizedBox(width: 6),
        const _MiniName(),
      ],
    );
  }
}

class _MiniTextLine extends StatelessWidget {
  final double widthFactor;

  const _MiniTextLine({required this.widthFactor});

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 7,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: context.cs.onSurface.withValues(alpha: 0.16),
        ),
      ),
    );
  }
}

class _MiniBubble extends StatelessWidget {
  final Color color;
  final double widthFactor;
  final bool alignRight;

  const _MiniBubble({
    required this.color,
    required this.widthFactor,
    required this.alignRight,
  });

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(alignRight ? 12 : 4),
            topRight: Radius.circular(alignRight ? 4 : 12),
            bottomLeft: const Radius.circular(12),
            bottomRight: const Radius.circular(12),
          ),
          border: Border.all(
            color: context.cs.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: alignRight
                    ? context.cs.onPrimary.withValues(alpha: 0.6)
                    : context.cs.onSurface.withValues(alpha: 0.18),
              ),
            ),
            const SizedBox(height: 4),
            FractionallySizedBox(
              widthFactor: 0.72,
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: alignRight
                      ? context.cs.onPrimary.withValues(alpha: 0.42)
                      : context.cs.onSurface.withValues(alpha: 0.12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
