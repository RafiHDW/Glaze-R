import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/db/repositories/info_blocks_repository.dart';
import '../../../../core/utils/image_tag_markup.dart';
import '../../models/info_block.dart';
import 'block_context.dart';
import 'block_handler.dart';

/// No-op stub: in-chat image generation has been removed in Glaze-R.
/// ExtBlocks itself is scheduled for removal in PR 1.6.
class BlockImageRenderer {
  const BlockImageRenderer({
    required this.ref,
    required this.repo,
    required this.publishStreamingBlockContent,
  });

  final Ref ref;
  final InfoBlocksRepository repo;
  final StreamingBlockPublisher publishStreamingBlockContent;

  /// Whether [content] has anything for this renderer to do.
  static bool hasWork(String content) =>
      ImageTagMarkup.hasImageGenTags(content);

  Future<String> render({
    required BlockContext context,
    required String sourceContent,
  }) async => sourceContent;

  Future<InfoBlock?> rerun({
    required BlockContext context,
    int? blockIndex,
  }) async => null;
}
