import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/build_watermark_provider.dart';
import '../../../shared/widgets/menu_group.dart';
import 'settings_highlight.dart';

/// "Show build info" switch in Settings → Advanced.
class BuildWatermarkToggle extends ConsumerWidget {
  final String? highlightId;

  const BuildWatermarkToggle({super.key, required this.highlightId});

  static const settingId = 'show_build_watermark';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return highlightIf(
      settingId,
      highlightId,
      MenuSwitchItem(
        label: 'menu_show_build_watermark'.tr(),
        description: 'desc_show_build_watermark'.tr(),
        // Stored as "hide", shown as "show", like the tooltips switch.
        value: !ref.watch(hideBuildWatermarkProvider),
        onChanged: (show) =>
            ref.read(hideBuildWatermarkProvider.notifier).set(!show),
      ),
    );
  }
}
