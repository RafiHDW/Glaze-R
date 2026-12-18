import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'glaze_spinner.dart';

/// The floating action button: Material's 56pt rounded square in the accent
/// colour, lifted off the list by a soft shadow. Given a [label] it stretches
/// to the extended FAB, for when the icon alone wouldn't say enough.
///
/// The glyph picks black or white against the accent, so a pale accent keeps
/// a dark plus and a deep one keeps a light plus.
class GlazeFab extends StatelessWidget {
  final IconData icon;
  final String? label;

  /// A smaller second line under [label] — the live step of a long action, so
  /// the label can keep saying what the action is.
  final String? subtitle;
  final String tooltip;

  /// Null, or [busy], disables the button and fades it.
  final VoidCallback? onTap;

  /// Swaps the icon for a spinner while the action runs.
  final bool busy;

  const GlazeFab({
    super.key,
    required this.tooltip,
    required this.onTap,
    this.icon = Icons.add_rounded,
    this.label,
    this.subtitle,
    this.busy = false,
  });

  static const double _height = 56;

  @override
  Widget build(BuildContext context) {
    final accent = context.cs.primaryFixed;
    final glyph =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
        ? Colors.white
        : Colors.black;
    final enabled = onTap != null && !busy;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );

    final leading = busy
        ? SizedBox.square(
            dimension: 22,
            child: GlazeSpinner(color: glyph, glow: false),
          )
        : Icon(icon, size: label == null ? 28 : 22, color: glyph);

    final content = label == null
        ? SizedBox.square(
            dimension: _height,
            child: Center(child: leading),
          )
        : SizedBox(
            height: _height,
            child: Padding(
              padding: const EdgeInsets.only(left: 18, right: 22),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  leading,
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: glyph,
                            fontWeight: FontWeight.w500,
                            fontSize: 15,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: glyph.withValues(alpha: 0.75),
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );

    return Tooltip(
      message: tooltip,
      child: AnimatedOpacity(
        opacity: enabled || busy ? 1 : 0.5,
        duration: const Duration(milliseconds: 150),
        child: Material(
          color: busy ? accent.withValues(alpha: 0.7) : accent,
          shape: shape,
          elevation: 3,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
            onTap: enabled ? onTap : null,
            splashColor: glyph.withValues(alpha: 0.15),
            highlightColor: glyph.withValues(alpha: 0.08),
            child: content,
          ),
        ),
      ),
    );
  }
}
