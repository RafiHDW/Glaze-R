import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/platform/clipboard_images.dart';
import '../../../shared/theme/surface_colors.dart';

/// The strip of queued attachments above the input. A single image keeps the
/// roomy preview it always had; several become square thumbnails, wrapping
/// onto a second row on a narrow phone.
class ComposerAttachments extends StatelessWidget {
  final List<ClipboardImage> attachments;
  final ValueChanged<int> onRemove;
  final BoxBorder? border;

  const ComposerAttachments({
    super.key,
    required this.attachments,
    required this.onRemove,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final single = attachments.length == 1;
    return Align(
      alignment: Alignment.centerLeft,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < attachments.length; i++)
            _AttachmentThumb(
              key: ObjectKey(attachments[i]),
              imageBytes: attachments[i].bytes,
              onRemove: () => onRemove(i),
              border: border,
              size: single ? 150 : 84,
              fit: single ? BoxFit.contain : BoxFit.cover,
            ),
        ],
      ),
    );
  }
}

class _AttachmentThumb extends StatelessWidget {
  final Uint8List imageBytes;
  final VoidCallback onRemove;
  final BoxBorder? border;
  final double size;
  final BoxFit fit;

  const _AttachmentThumb({
    super.key,
    required this.imageBytes,
    required this.onRemove,
    required this.size,
    required this.fit,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: size, maxHeight: size),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: border ?? Border.all(color: context.surfaces.hairlineBorder),
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: fit == BoxFit.cover
                ? SizedBox.square(
                    dimension: size,
                    child: Image.memory(imageBytes, fit: fit),
                  )
                : Image.memory(imageBytes, fit: fit),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Tooltip(
              message: 'btn_delete'.tr(),
              child: InkResponse(
                mouseCursor: SystemMouseCursors.click,
                radius: 20,
                onTap: onRemove,
                child: SizedBox.square(
                  dimension: 36,
                  child: Center(
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
