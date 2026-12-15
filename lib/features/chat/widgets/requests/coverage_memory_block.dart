import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../state/memory_activity_provider.dart';
import '../memory_activity_section.dart';
import 'inspector_fold.dart';

/// The memory half of a coverage view — the same section the card under the
/// chat header shows, so "which memories are in the prompt" is answered by one
/// widget wherever it is asked.
///
/// [caption] says which run the numbers belong to: the stored diagnostics of a
/// past turn, or the last run when the view is about the next request (memory
/// selection only happens during generation, so there is nothing newer to show).
class CoverageMemoryBlock extends StatelessWidget {
  const CoverageMemoryBlock({
    super.key,
    required this.activity,
    required this.caption,
    this.sessionId,
  });

  final MemoryActivityState? activity;
  final String caption;
  final String? sessionId;

  @override
  Widget build(BuildContext context) {
    final activity = this.activity;
    final summary = activity == null
        ? null
        : MemoryActivitySummary.of(activity);
    return InspectorFold(
      nested: true,
      title: 'coverage_tab_memory'.tr(),
      subtitle: summary == null
          ? 'coverage_nothing_recorded'.tr()
          : [
              'coverage_memory_counts'.tr(
                args: [
                  '${summary.selectedCount}',
                  '${summary.totalCandidates}',
                  '${summary.selectedTokens}',
                ],
              ),
              caption,
            ].join(' · '),
      enabled: activity != null,
      body: (context) => activity == null
          ? const SizedBox.shrink()
          : MemoryActivitySection(activity: activity, sessionId: sessionId),
    );
  }
}
