import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/lorebook.dart';
import '../../../core/state/lorebook_provider.dart';

/// Writes the global lorebook settings and persists them.
void updateLorebookSettings(WidgetRef ref, LorebookGlobalSettings settings) {
  ref.read(lorebookSettingsProvider.notifier).state = settings;
  saveLorebookSettings(settings);
}
