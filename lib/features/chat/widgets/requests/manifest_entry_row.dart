import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/llm/prompt/exact_lorebook_manifest.dart';
import '../context_coverage/coverage_reasons.dart';
import 'inspector_fold.dart';
import 'inspector_surface.dart';

/// One entry from a past turn's manifest: what was injected, where, and the
/// text as it was rendered into the prompt. The raw manifest codes
/// (`keyword`, `worldInfoAfter`) are spelled out as sentences.
class ManifestEntryRow extends StatelessWidget {
  const ManifestEntryRow({super.key, required this.entry});

  final ExactLorebookManifestEntry entry;

  @override
  Widget build(BuildContext context) => InspectorFold(
    nested: true,
    title: entry.name,
    body: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InspectorNote(
          'coverage_manifest_source'.tr(
            args: [manifestSourceLabel(entry.source)],
          ),
          strong: true,
        ),
        InspectorNote(
          'coverage_lore_position'.tr(
            args: [coveragePositionLabel(entry.classification)],
          ),
        ),
        InspectorNote(
          'coverage_manifest_order'.tr(args: ['${entry.injectionIndex + 1}']),
        ),
        const SizedBox(height: 6),
        InspectorTextBox(
          maxHeight: 240,
          child: SelectableText(
            entry.renderedContent.isEmpty
                ? entry.rawContent
                : entry.renderedContent,
            style: inspectorTextStyle(context),
          ),
        ),
      ],
    ),
  );
}
