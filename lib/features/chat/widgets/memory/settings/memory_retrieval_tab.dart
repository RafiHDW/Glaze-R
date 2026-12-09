import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../../../shared/widgets/list_controls.dart';
import '../../../../../shared/widgets/menu_group.dart';
import 'memory_settings_draft.dart';

/// Retrieval — how a memory is matched and where it is injected.
///
/// Tuning rather than day-to-day settings, so [matchingSections] sits behind a
/// disclosure. The generation API that used to share this file is its own
/// section now: see `memory_api_section.dart`.
class MemoryRetrievalSections {
  final MemorySettingsDraft draft;

  /// Called after any mutation of [draft] so the host can rebuild.
  final VoidCallback onChanged;

  const MemoryRetrievalSections({
    required this.draft,
    required this.onChanged,
  });

  List<Widget> matchingSections(BuildContext context) {
    return [
      MenuGroup(
        header: 'label_embedding_target'.tr(),
        helpTerm: 'memorybook-injection',
        items: [
          MenuSelectorItem(
            label: 'label_embedding_target'.tr(),
            currentValue: draft.injectionTarget == 'macro'
                ? 'memory_injection_macro'.tr()
                : 'memory_injection_hard_block'.tr(),
            onTap: () => _pickInjectionTarget(context),
          ),
        ],
      ),
    ];
  }

  void _pickInjectionTarget(BuildContext context) {
    showGlazePickerSheet(
      context,
      title: 'label_embedding_target'.tr(),
      items: [
        GlazePickerItem(
          label: 'memory_injection_hard_block'.tr(),
          isActive: draft.injectionTarget != 'macro',
          value: 'hard_block',
        ),
        GlazePickerItem(
          label: 'memory_injection_macro'.tr(),
          isActive: draft.injectionTarget == 'macro',
          value: 'macro',
        ),
      ],
      onSelect: (value) {
        draft.injectionTarget = value as String;
        onChanged();
      },
    );
  }
}
