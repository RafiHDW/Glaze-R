import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../shared/shell/shell_header_provider.dart';
import '../../shared/shell/title_bar_header.dart';
import '../../shared/widgets/glaze_tab_bar.dart';
import '../presets/preset_list_screen.dart';
import 'api_settings_screen.dart';

enum SetupSection {
  presets('tab_presets', Icons.tune),
  api('tab_api', Icons.cloud_outlined),
  models('tab_models', Icons.memory_outlined);

  const SetupSection(this.labelKey, this.icon);
  final String labelKey;
  final IconData icon;

  static SetupSection fromUri(Uri uri) =>
      values.asNameMap()[uri.queryParameters['section']] ?? presets;

  String location([Uri? source]) => (source ?? Uri())
      .replace(
        path: '/setup',
        queryParameters: {...?source?.queryParametersAll, 'section': name},
      )
      .toString();
}

/// The section is part of the branch URL, so a restored branch and a legacy
/// link both select the correct view. API and Models share one form state.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.section});
  final SetupSection section;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  bool _visitedPresets = false;
  bool _visitedApi = false;

  bool get _showPresets => widget.section == SetupSection.presets;

  void _visit() {
    _visitedPresets |= _showPresets;
    _visitedApi |= !_showPresets;
  }

  @override
  void initState() {
    super.initState();
    _visit();
  }

  @override
  void didUpdateWidget(SetupScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visit();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        bottom: false,
        minimum: EdgeInsets.only(
          top: TitleBarHeaderScope.of(context)
              ? kTitleBarHiddenHeaderHeight
              : 0,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: GlazeTabBar(
                style: GlazeTabBarStyle.underline,
                tabs: [
                  for (final section in SetupSection.values)
                    GlazeTabItem(
                      label: section.labelKey.tr(),
                      icon: section.icon,
                    ),
                ],
                activeIndex: widget.section.index,
                onChanged: (next) {
                  if (next == widget.section.index) return;
                  context.go(
                    SetupSection.values[next].location(
                      GoRouterState.of(context).uri,
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: DetachedShellHost(
                child: IndexedStack(
                  index: _showPresets ? 0 : 1,
                  children: [
                    if (_visitedPresets)
                      PresetListScreen(
                        startExpanded: true,
                        inSetup: true,
                        active: _showPresets,
                      )
                    else
                      const SizedBox.shrink(),
                    if (_visitedApi)
                      ApiSettingsScreen(
                        startExpanded: true,
                        inSetup: true,
                        modelsOnly: widget.section == SetupSection.models,
                      )
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
