import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'shared_prefs_provider.dart';

/// Whether the build watermark — version, branch and build date pinned to the
/// bottom-right corner — is hidden.
///
/// Hidden by default on every channel; About shows the same details. Users can
/// turn it on in Settings → Advanced (`BuildWatermarkToggle`).
///
/// Stored as "hide" under the key the old dev-only switch used, so an install
/// that already made a choice keeps it.
final hideBuildWatermarkProvider =
    NotifierProvider<HideBuildWatermarkNotifier, bool>(
  HideBuildWatermarkNotifier.new,
);

class HideBuildWatermarkNotifier extends Notifier<bool> {
  static const _prefsKey = 'hideBuildWatermark';

  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider).value;
    return prefs?.getBool(_prefsKey) ?? true;
  }

  Future<void> set(bool value) async {
    state = value;
    final prefs = await ref.read(sharedPreferencesProvider.future);
    await prefs.setBool(_prefsKey, value);
  }
}
