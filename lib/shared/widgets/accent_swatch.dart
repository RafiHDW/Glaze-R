import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/color_utils.dart';

/// Circular 48dp-touch-target accent color swatch with contrast-safe check/icon.
class AccentSwatch extends StatelessWidget {
  const AccentSwatch({
    super.key,
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final mark = icon ?? (selected ? Icons.check_rounded : null);
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          highlightShape: BoxShape.circle,
          customBorder: const CircleBorder(),
          focusColor: context.cs.primary.withValues(alpha: 0.20),
          mouseCursor: SystemMouseCursors.click,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Ink(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? context.cs.onSurface : context.cs.outline,
                    width: selected ? 2.5 : 1,
                  ),
                ),
                child: mark == null
                    ? null
                    : Icon(
                        mark,
                        size: 18,
                        color: highContrastForeground(color),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
