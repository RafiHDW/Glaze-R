import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glaze_flutter/core/db/app_db.dart';
import 'package:glaze_flutter/core/db/repositories/folder_repo.dart';
import 'package:glaze_flutter/core/models/folder.dart';
import 'package:glaze_flutter/features/settings/theme_list_controls.dart';
import 'package:glaze_flutter/features/settings/theme_preset_sort.dart';
import 'package:glaze_flutter/shared/theme/theme_preset.dart';

void main() {
  test(
    'import timestamps and combined theme filters keep the original preset',
    () {
      const imported = ThemePreset(
        id: 'imported_123',
        name: 'Morning',
        themeMode: kThemeModeLight,
        bgImage: 'data:image/png;base64,AA==',
      );
      expect(themePresetCreatedAt(imported), 123);
      expect(
        themePresetCreatedAt(const ThemePreset(id: 'default', name: 'Glaze')),
        0,
      );
      const filters = ThemeListFilters(
        modes: {kThemeModeLight},
        backgroundImage: true,
      );
      expect(filters.matches(imported), isTrue);
      expect(
        filters.matches(imported.copyWith(themeMode: kThemeModeDark)),
        isFalse,
      );
      expect(
        const ThemeListFilters(customFont: true).matches(imported),
        isFalse,
      );
    },
  );
  test(
    'removing a theme membership leaves the same lorebook ID untouched',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = FolderRepo(db);
      for (final domain in [FolderDomain.lorebook, FolderDomain.theme]) {
        final group = await repo.create(domain: domain, name: 'Shared name');
        await repo.addMember(group.id, 'shared-id');
        expect((await repo.getFolders(domain)).single.domain, domain);
      }
      expect(FolderDomain.fromWireName('theme'), FolderDomain.theme);
      await repo.deleteMembersForMember(FolderDomain.theme, 'shared-id');
      expect(await repo.watchMembers(FolderDomain.theme).first, isEmpty);
      expect(
        await repo.watchMembers(FolderDomain.lorebook).first,
        hasLength(1),
      );
    },
  );
}
