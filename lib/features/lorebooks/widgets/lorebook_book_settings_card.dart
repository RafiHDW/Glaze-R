import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/lorebook.dart';
import '../../../core/state/lorebook_provider.dart';
import 'lorebook_settings_card.dart';

/// The card over a lorebook's entries that opens the book's own settings level
/// (adapted from hydall/Glaze #902 without vector settings).
///
/// Shows whether the book follows the global defaults or carries its own
/// overrides, together with the effective scan depth, entry cap and recursion
/// setting so they can be checked without opening the settings level.
class LorebookBookSettingsCard extends ConsumerWidget {
  final LorebookSettings? settings;
  final VoidCallback? onTap;

  const LorebookBookSettingsCard({
    super.key,
    required this.settings,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final global = ref.watch(lorebookSettingsProvider);
    final custom = settings != null;
    final scanDepth = settings?.scanDepth ?? global.scanDepth;
    final maxEntries =
        settings?.maxInjectedEntries ?? global.maxInjectedEntries;
    final recursive = settings?.recursiveScan ?? global.recursiveScan;

    return LorebookSettingsCardFrame(
      title: 'title_lorebook_settings'.tr(),
      hint: custom
          ? 'lorebook_book_card_custom'.tr()
          : 'lorebook_book_card_global'.tr(),
      stats: [
        ('lorebook_stat_depth'.tr(), '$scanDepth'),
        ('lorebook_stat_max'.tr(), '$maxEntries'),
        ('label_recursive_scan'.tr(), recursive ? 'on'.tr() : 'off'.tr()),
      ],
      onTap: onTap,
    );
  }
}
