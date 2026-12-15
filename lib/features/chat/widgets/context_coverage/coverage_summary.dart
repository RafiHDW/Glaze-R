import 'package:easy_localization/easy_localization.dart';

import '../../../../core/llm/lorebook_coverage.dart';

/// Which slice of the coverage the list is showing.
enum CoverageFilter { injected, cutOff, notTriggered, all }

String coverageFilterLabel(CoverageFilter filter) => switch (filter) {
  CoverageFilter.injected => 'filter_activated'.tr(),
  CoverageFilter.cutOff => 'filter_cut_off'.tr(),
  CoverageFilter.notTriggered => 'filter_not_triggered'.tr(),
  CoverageFilter.all => 'filter_all'.tr(),
};

List<CoverageEntry> filterCoverageEntries(
  List<CoverageEntry> entries,
  CoverageFilter filter,
) => switch (filter) {
  CoverageFilter.injected =>
    entries.where((e) => e.activated && e.cutOff == null).toList(),
  CoverageFilter.cutOff => entries.where((e) => e.cutOff != null).toList(),
  CoverageFilter.notTriggered => entries.where((e) => !e.activated).toList(),
  CoverageFilter.all => entries,
};
