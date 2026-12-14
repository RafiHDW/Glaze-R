import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/llm/converters/reasoning_effort.dart';
import '../../../core/llm/converters/thinking_budget.dart';
import '../../../core/llm/transport/llm_protocol.dart';
import '../../../shared/widgets/menu_group.dart';
import 'api_choice_sheet.dart';
import 'api_protocol_support.dart';
import 'api_settings_form.dart';

/// Whether the model is asked to think, and how hard.
class ApiReasoningGroup extends StatelessWidget {
  const ApiReasoningGroup({super.key, required this.form});

  final ApiSettingsForm form;

  static String _effortLabel(String effort) =>
      reasoningEffortSteps.contains(effort)
      ? 'reasoning_effort_$effort'.tr()
      : effort;

  /// What the step turns into on the wire for the selected protocol, so
  /// `Maximum → high` is not a surprise.
  String? _effortHint(String effort) {
    if (effort == 'auto') return 'reasoning_effort_hint_auto'.tr();
    final protocol = form.values.protocol;
    final model = form.model.text.trim();
    if (protocol == LlmProtocol.gemini) {
      // Level-based Gemini models take a named level, not a budget share.
      final level = calculateGoogleBudgetTokens(
        maxTokens: 0,
        reasoningEffort: effort,
        model: model,
      );
      if (level is String) {
        if (level == effort) return null;
        return 'reasoning_effort_hint_sent'.tr(namedArgs: {'value': level});
      }
    }
    if (protocol == LlmProtocol.anthropic || protocol == LlmProtocol.gemini) {
      return 'reasoning_effort_hint_budget'.tr();
    }
    final resolved = resolveReasoningEffort(
      protocol: protocol,
      effort: effort,
      model: model,
    );
    if (resolved == null || resolved == effort) return null;
    return 'reasoning_effort_hint_sent'.tr(namedArgs: {'value': resolved});
  }

  void _setEffort(String effort) =>
      form.edit((v) => v.copyWith(reasoningEffort: effort));

  @override
  Widget build(BuildContext context) {
    final values = form.values;
    return MenuGroup(
      compact: true,
      header: 'label_reasoning_settings'.tr(),
      helpTerm: 'preset-reasoning',
      items: [
        if (values.offersResponsesSwitch)
          MenuSwitchItem(
            label: 'label_use_responses_api'.tr(),
            description: 'desc_use_responses_api'.tr(),
            value: values.useResponsesApi,
            onChanged: (on) =>
                form.edit((v) => v.copyWith(useResponsesApi: on)),
          ),
        MenuSwitchItem(
          label: 'label_reasoning'.tr(),
          helpTerm: 'reasoning-native',
          description: 'desc_reasoning'.tr(),
          value: values.showNativeReasoning,
          onChanged: (on) =>
              form.edit((v) => v.copyWith(showNativeReasoning: on)),
        ),
        MenuSwitchItem(
          label: 'label_request_native_reasoning'.tr(),
          description: 'desc_request_native_reasoning'.tr(),
          value: values.requestReasoning && !values.omitReasoning,
          onChanged: (on) => form.edit(
            (v) => v.copyWith(requestReasoning: on, omitReasoning: false),
          ),
        ),
        MenuSelectorItem(
          label: 'label_reasoning_effort'.tr(),
          helpTerm: 'reasoning-effort',
          currentValue: _effortLabel(values.reasoningEffort),
          included: !values.omitReasoningEffort,
          onIncludedChanged: (on) =>
              form.edit((v) => v.copyWith(omitReasoningEffort: !on)),
          onTap: () => showApiChoiceSheet(
            context,
            title: 'label_reasoning_effort'.tr(),
            current: values.reasoningEffort,
            choices: [
              for (final effort in reasoningEffortSteps)
                (
                  value: effort,
                  label: _effortLabel(effort),
                  hint: _effortHint(effort),
                ),
            ],
            onPicked: _setEffort,
          ),
          onReset:
              values.omitReasoningEffort ||
                  values.reasoningEffort == apiDefaults.reasoningEffort
              ? null
              : () => _setEffort(apiDefaults.reasoningEffort),
        ),
      ],
    );
  }
}
