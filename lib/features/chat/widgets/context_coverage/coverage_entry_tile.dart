import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/llm/lorebook_coverage.dart';
import '../../../../core/llm/tokenizer.dart';
import '../memory/memory_books_controls.dart';
import '../requests/inspector_fold.dart';
import '../requests/inspector_surface.dart';
import 'coverage_reasons.dart';

/// The line under an entry's title: its lorebook, and the message its keys
/// fired in. Empty when neither is known.
String coverageEntrySubtitle(CoverageEntry e) => <String>[
  if (e.lorebookName.isNotEmpty) e.lorebookName,
  if (e.matchMessageIndex != null)
    'lorebook_matched_in_message'.tr(args: ['${e.matchMessageIndex! + 1}']),
].join(' · ');

/// One lorebook entry in the inspector's coverage list.
///
/// Closed it is the entry's name, its book and its cost, plus what kept it out
/// of the prompt when something did. Open, the same verdict is a sentence,
/// followed by the keys that fired and the text itself.
class CoverageEntryTile extends StatelessWidget {
  const CoverageEntryTile({super.key, required this.entry});

  final CoverageEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return InspectorFold(
      nested: true,
      title: e.comment.isNotEmpty ? e.comment : e.id,
      subtitle: coverageEntrySubtitle(e),
      state: e.cutOff == null ? null : lorebookStatusShortLabel(e),
      trailing: 'coverage_tokens_short'.tr(
        args: ['${estimateTokens(e.content)}'],
      ),
      body: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, line) in lorebookCoverageReasons(e).indexed)
            InspectorNote(line, strong: index == 0),
          if (e.matchedKeys.isNotEmpty || e.matchedSecondaryKeys.isNotEmpty)
            MemoryRowMeta(
              'coverage_matched_keys'.tr(
                args: [
                  [...e.matchedKeys, ...e.matchedSecondaryKeys].join(', '),
                ],
              ),
            ),
          if (e.content.isNotEmpty) ...[
            const SizedBox(height: 8),
            InspectorTextBox(
              maxHeight: 240,
              child: SelectableText(
                e.content,
                style: inspectorTextStyle(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
