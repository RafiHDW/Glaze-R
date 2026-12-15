import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/llm/lorebook_coverage.dart';
import '../../../../shared/widgets/glaze_action_button.dart';
import '../../../../shared/widgets/glaze_error_block.dart';
import '../../../../shared/widgets/glaze_filter_chip_bar.dart';
import '../../../../shared/widgets/glaze_spinner.dart';
import '../../state/lorebook_coverage_provider.dart';
import '../requests/inspector_fold.dart';
import 'coverage_entry_tile.dart';
import 'coverage_summary.dart';

/// Which lorebook entries the next request would carry.
///
/// Reads the same [lorebookCoverageProvider] the card under the chat header
/// reads, so the two can never report different numbers. The rows sit in the
/// page: a capped list that scrolled on its own inside the page trapped the
/// drag.
class LorebookCoverageSection extends ConsumerStatefulWidget {
  const LorebookCoverageSection({super.key, required this.charId});

  final String charId;

  @override
  ConsumerState<LorebookCoverageSection> createState() =>
      _LorebookCoverageSectionState();
}

class _LorebookCoverageSectionState
    extends ConsumerState<LorebookCoverageSection> {
  static const _page = 12;

  CoverageFilter _filter = CoverageFilter.injected;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final coverage = ref.watch(lorebookCoverageProvider(widget.charId));
    return coverage.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(child: GlazeSpinner()),
      ),
      error: (e, _) => GlazeErrorBlock.fromError(e),
      data: _list,
    );
  }

  Widget _list(CoverageResult result) {
    if (result.totalCandidates == 0) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: InspectorNote('coverage_no_active_books'.tr()),
      );
    }
    final entries = filterCoverageEntries(result.entries, _filter);
    final shown = _showAll ? entries : entries.take(_page).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        GlazeFilterChipBar<CoverageFilter>(
          current: _filter,
          options: CoverageFilter.values,
          // The counts ride on the filters: what is in, what was cut, and what
          // stayed quiet is one line instead of a legend above a second line.
          labelBuilder: (f) =>
              '${coverageFilterLabel(f)} '
              '${filterCoverageEntries(result.entries, f).length}',
          onSelected: (f) => setState(() {
            _filter = f;
            _showAll = false;
          }),
        ),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: InspectorNote('lorebook_no_entries_category'.tr()),
          ),
        for (final entry in shown)
          CoverageEntryTile(
            key: ValueKey('${entry.lorebookId}/${entry.id}'),
            entry: entry,
          ),
        if (entries.length > shown.length)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: GlazeActionButton(
                icon: Icons.expand_more_rounded,
                label: 'memory_show_all_n'.plural(entries.length),
                onTap: () => setState(() => _showAll = true),
              ),
            ),
          ),
      ],
    );
  }
}
