import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';

/// A small conversation, painted with the candidate scheme. The selection
/// marker belongs to the surrounding app so it stays visible on every sample.
class PalettePreview extends StatelessWidget {
  const PalettePreview({
    super.key,
    required this.label,
    this.semanticsLabel,
    required this.scheme,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String? semanticsLabel;
  final ColorScheme scheme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final width = MediaQuery.textScalerOf(context).scale(78).clamp(78.0, 144.0);
    return Semantics(
      label: semanticsLabel ?? label,
      button: true,
      selected: selected,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: width,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                children: [
                  Container(
                    height: 94,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        width: 2,
                        color: selected ? cs.primary : cs.outlineVariant,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 6,
                              backgroundColor: scheme.primaryFixed,
                            ),
                            const Spacer(),
                            if (selected)
                              CircleAvatar(
                                radius: 8,
                                backgroundColor: cs.primary,
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: cs.onPrimary,
                                ),
                              ),
                          ],
                        ),
                        const Spacer(),
                        _Bubble(
                          color: scheme.surfaceContainerHighest,
                          ink: scheme.onSurface,
                        ),
                        const SizedBox(height: 5),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: _Bubble(
                            color: scheme.primaryFixed,
                            ink: scheme.onPrimaryFixed,
                          ),
                        ),
                        const Spacer(),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: SizedBox(
                            height: 10,
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: CircleAvatar(
                                radius: 5,
                                backgroundColor: scheme.primaryFixed,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected ? cs.primary : cs.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.color, required this.ink});
  final Color color;
  final Color ink;
  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 13,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(6),
    ),
    child: ColoredBox(color: ink.withValues(alpha: 0.72)),
  );
}
