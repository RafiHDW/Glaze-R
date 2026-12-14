import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/ui_scale.dart';

const _kNsfw = Color(0xFFFF4444);
const _kSfw = Color(0xFF4CAF50);

/// A character's tags: one row to swipe on a phone, wrapped where there is a
/// mouse, which cannot drag a row.
class DetailTags extends StatelessWidget {
  final List<String> tags;
  final bool wrap;

  const DetailTags({super.key, required this.tags, required this.wrap});

  @override
  Widget build(BuildContext context) {
    final chips = [for (final tag in tags) _TagChip(tag)];
    const padding = EdgeInsets.symmetric(horizontal: 16);
    if (wrap) {
      return Padding(
        padding: padding,
        child: Wrap(spacing: 8, runSpacing: 8, children: chips),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      primary: false,
      padding: padding,
      child: Row(spacing: 8, children: chips),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String tag;

  const _TagChip(this.tag);

  @override
  Widget build(BuildContext context) {
    final rating = switch (tag.toUpperCase()) {
      'NSFW' => _kNsfw,
      'SFW' => _kSfw,
      _ => null,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color:
            rating?.withValues(alpha: 0.2) ??
            context.cs.onSurface.withValues(alpha: 0.08),
        borderRadius: context.glazeBorderRadius(8),
      ),
      child: Text(
        tag,
        style: TextStyle(
          fontSize: 13,
          height: 1.3,
          fontWeight: FontWeight.w500,
          color: context.cs.onSurface,
        ),
      ),
    );
  }
}
