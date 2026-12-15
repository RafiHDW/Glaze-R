import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/utils/error_format.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/glaze_action_button.dart';
import '../../../shared/widgets/glaze_error_block.dart';
import '../../../shared/widgets/glaze_spinner.dart';
import '../../../shared/widgets/menu_group.dart';
import '../../../shared/widgets/picker_search_field.dart';
import '../../character_list/widgets/library_message.dart';
import 'api_connection_probe.dart';
import 'api_settings_form.dart';

/// The Models section of Setup: the model chat uses on the active connection,
/// and the list the provider offers. The list is only fetched when asked for.
class ApiModelsView extends StatefulWidget {
  const ApiModelsView({
    super.key,
    required this.form,
    required this.probe,
    required this.connection,
  });

  final ApiSettingsForm form;
  final ApiConnectionProbe probe;

  /// The rows naming the connection these models belong to.
  final Widget connection;

  @override
  State<ApiModelsView> createState() => _ApiModelsViewState();
}

class _ApiModelsViewState extends State<ApiModelsView> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final probe = widget.probe;
    final query = _search.text.trim().toLowerCase();
    final shown = [
      for (final model in probe.models)
        if (model.toLowerCase().contains(query)) model,
    ];
    final padding = MediaQuery.paddingOf(context);
    return CustomScrollView(
      key: const PageStorageKey('setup-models'),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.only(top: padding.top),
          sliver: SliverList.list(
            children: [
              widget.connection,
              MenuGroup(
                items: [
                  MenuFieldItem(
                    label: 'onboarding_label_model'.tr(),
                    controller: widget.form.model,
                    placeholder: 'gemini-3-pro-preview',
                    suffix: probe.models.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.refresh_rounded, size: 20),
                            color: context.cs.onSurfaceVariant,
                            tooltip: 'settings_fetch_models'.tr(),
                            onPressed: probe.fetchModels,
                          ),
                  ),
                ],
              ),
              if (probe.models.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: PickerSearchField(
                    controller: _search,
                    hint: 'settings_search_models'.tr(),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
            ],
          ),
        ),
        if (shown.isEmpty || probe.loadingModels)
          SliverToBoxAdapter(
            child: _status(context, searching: query.isNotEmpty),
          )
        else
          ListenableBuilder(
            listenable: widget.form.model,
            builder: (context, _) {
              final current = widget.form.model.text.trim();
              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: shown.length,
                  itemBuilder: (context, index) {
                    final model = shown[index];
                    final selected = model == current;
                    return Semantics(
                      selected: selected,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: ColoredBox(
                          color: selected
                              ? context.cs.primary.withValues(alpha: 0.12)
                              : Colors.transparent,
                          child: MenuItem(
                            label: model,
                            trailing: selected
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 20,
                                    color: context.cs.primary,
                                  )
                                : null,
                            onTap: () => widget.form.setModel(model),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        SliverPadding(padding: EdgeInsets.only(bottom: padding.bottom + 16)),
      ],
    );
  }

  /// What stands in for the list while there is none to show.
  Widget _status(BuildContext context, {required bool searching}) {
    final probe = widget.probe;
    if (probe.loadingModels) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: GlazeSpinner()),
      );
    }
    final error = probe.modelsError;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlazeErrorBlock(message: formatError(error)),
            const SizedBox(height: 12),
            Center(
              child: GlazeActionButton(
                icon: Icons.refresh_rounded,
                label: 'btn_retry'.tr(),
                onTap: probe.fetchModels,
              ),
            ),
          ],
        ),
      );
    }
    if (probe.models.isNotEmpty && searching) {
      return LibraryMessage(
        icon: Icons.search_off_rounded,
        title: 'search_no_results'.tr(),
      );
    }
    // Typing an endpoint or key changes whether there is anything to ask.
    return ListenableBuilder(
      listenable: Listenable.merge([widget.form.endpoint, widget.form.apiKey]),
      builder: (context, _) => LibraryMessage(
        icon: Icons.memory_outlined,
        title: 'settings_models_not_loaded'.tr(),
        hint: probe.canConnect
            ? 'settings_models_not_loaded_hint'.tr()
            : 'settings_err_endpoint_key'.tr(),
        action: GlazeActionButton(
          icon: Icons.refresh_rounded,
          label: 'settings_fetch_models'.tr(),
          tone: GlazeActionTone.primary,
          onTap: probe.canConnect ? probe.fetchModels : null,
        ),
      ),
    );
  }
}
