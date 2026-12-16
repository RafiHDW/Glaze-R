import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/character_provider.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/utils/avatar_image.dart';

import 'typing_dots.dart';

class HistoryPortrait extends ConsumerWidget {
  const HistoryPortrait({
    super.key,
    required this.name,
    required this.path,
    required this.width,
    required this.selected,
    required this.unread,
    required this.generating,
  });
  final String name;
  final String? path;
  final double width;
  final bool selected, unread, generating;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(avatarVersionProvider);
    final image = glazeAvatarImage(path);
    final cs = context.cs;
    final initial = name.trim().characters;
    final fallback = ColoredBox(
      color: cs.surfaceContainerHighest,
      child: Center(
        child: FittedBox(
          child: Text(
            initial.isEmpty ? '?' : initial.first.toUpperCase(),
            style: TextStyle(
              fontSize: width * .52,
              fontWeight: FontWeight.w500,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: width * 1.4,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: image == null
                  ? fallback
                  : Image(
                      image: image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => fallback,
                    ),
            ),
            if (selected || unread || generating)
              PositionedDirectional(
                bottom: -2,
                end: -3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cs.primary,
                    border: Border.all(width: 2, color: cs.surface),
                  ),
                  child: selected
                      ? Icon(Icons.check_rounded, size: 20, color: cs.onPrimary)
                      : generating
                      ? SizedBox.square(
                          dimension: 18,
                          child: Center(
                            child: MediaQuery.disableAnimationsOf(context)
                                ? Icon(
                                    Icons.edit_rounded,
                                    size: 14,
                                    color: cs.onPrimary,
                                  )
                                : TypingDots(color: cs.onPrimary, size: 3),
                          ),
                        )
                      : const SizedBox.square(dimension: 9),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
