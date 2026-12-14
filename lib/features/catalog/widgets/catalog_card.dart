import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/character.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/ui_scale.dart';
import '../../../shared/widgets/nsfw_blur.dart';
import '../../character_list/widgets/character_cover.dart';
import '../catalog_models.dart';
import '../third_party_providers_provider.dart';

/// A catalog character as a library cover, with who made it and how long it is
/// under the name. The tags and the blurb wait in the preview.
class CatalogCard extends ConsumerWidget {
  final CatalogItem item;
  final VoidCallback onTap;

  const CatalogCard({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The blur is a display choice only: an adult row stays in the grid, its
    // image is just drawn through [NsfwBlur] when the setting is on.
    final blur = ref.watch(blurNsfwImagesProvider) && shouldBlurNsfwItem(item);
    final radius = context.glazeBorderRadius(kCoverRadius);
    final creator = item.creator ?? '';
    final tokens = item.tokens > 0
        ? 'catalog_tokens'.tr(namedArgs: {'count': _compact(item.tokens)})
        : '';
    final facts = [if (creator.isNotEmpty) '@$creator', ?tokens.nonEmpty];

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: NsfwBlur(enabled: blur, child: _buildArt()),
            ),
            // The fade belongs to the text, so it grows with large type.
            Align(
              alignment: Alignment.bottomCenter,
              child: ExcludeSemantics(
                child: Stack(
                  children: [
                    const Positioned.fill(child: CoverTitleFade()),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 40, 8, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CoverTitle(item.name),
                          for (final fact in facts)
                            Text(
                              fact,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                height: 1.4,
                                color: Color(0xCCFFFFFF),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (item.messageCount > 0)
              Positioned(
                top: 6,
                right: 6,
                child: ExcludeSemantics(
                  child: _MessageCount(_compact(item.messageCount)),
                ),
              ),
            Semantics(
              button: true,
              label: [item.name, ...facts].join(', '),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  borderRadius: radius,
                  hoverColor: Colors.white.withValues(alpha: 0.08),
                  focusColor: context.cs.primary.withValues(alpha: 0.35),
                  onTap: onTap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArt() {
    final fallback = CharacterCoverImage(
      character: Character(id: item.id, name: item.name),
    );
    final url = item.avatarUrl;
    if (url == null || url.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (_, _) => fallback,
      errorWidget: (_, _, _) => fallback,
    );
  }
}

extension on String {
  String? get nonEmpty => isEmpty ? null : this;
}

String _compact(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
  return '$n';
}

/// How many messages people have sent this character.
class _MessageCount extends StatelessWidget {
  final String count;

  const _MessageCount(this.count);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: context.glazeBorderRadius(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.chat_bubble_outline_rounded,
            size: 11,
            color: Colors.white,
          ),
          const SizedBox(width: 4),
          Text(
            count,
            style: const TextStyle(
              fontSize: 11,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
