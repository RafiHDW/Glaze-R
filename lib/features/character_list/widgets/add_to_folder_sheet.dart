import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/character_folder_provider.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/ui_scale.dart';
import '../../../shared/widgets/folder_name_dialog.dart';
import '../../../shared/widgets/glaze_bottom_sheet.dart';
import '../../../shared/widgets/sheet_view.dart';

/// Multi-select sheet to toggle a character's folder memberships. A character
/// may be in many folders; tapping a row toggles that membership immediately
/// (the sheet stays open). Adding to a folder it's already in is a no-op.
class AddToFolderSheet extends ConsumerWidget {
  final String characterId;

  const AddToFolderSheet({super.key, required this.characterId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(characterFoldersProvider).value ?? const [];
    final memberships =
        ref.watch(folderMembershipsProvider).value ?? FolderMemberships.empty;
    final selected = memberships.foldersOf(characterId);
    final repo = ref.read(characterFolderRepoProvider);

    return SheetView(
      title: 'action_add_to_folder'.tr(),
      showHandle: true,
      bodyPadding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _NewFolderTile(
            onTap: () => GlazeBottomSheet.show<void>(
              context,
              title: 'folder_create_title'.tr(),
              child: FolderNameDialog(
                confirmLabel: 'btn_create'.tr(),
                onSubmit: (name) async {
                  final folder = await repo.create(name: name);
                  await repo.addMember(folder.id, characterId);
                },
              ),
            ),
          ),
          if (folders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'folder_empty'.tr(),
                  style: TextStyle(color: context.cs.onSurfaceVariant),
                ),
              ),
            ),
          for (final folder in folders)
            _FolderToggleTile(
              name: folder.name,
              count: memberships.countFor(folder.id),
              selected: selected.contains(folder.id),
              onTap: () {
                if (selected.contains(folder.id)) {
                  repo.removeMember(folder.id, characterId);
                } else {
                  repo.addMember(folder.id, characterId);
                }
              },
            ),
        ],
      ),
    );
  }
}

/// Bulk variant of [AddToFolderSheet]: tapping a folder adds every character in
/// [characterIds] to it at once, then closes the sheet and runs [onDone].
class AddCharactersToFolderSheet extends ConsumerWidget {
  final Set<String> characterIds;
  final VoidCallback? onDone;

  const AddCharactersToFolderSheet({
    super.key,
    required this.characterIds,
    this.onDone,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(characterFoldersProvider).value ?? const [];
    final memberships =
        ref.watch(folderMembershipsProvider).value ?? FolderMemberships.empty;
    final repo = ref.read(characterFolderRepoProvider);

    Future<void> addAllTo(String folderId) async {
      for (final id in characterIds) {
        await repo.addMember(folderId, id);
      }
    }

    return SheetView(
      title: 'action_add_to_folder'.tr(),
      showHandle: true,
      bodyPadding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _NewFolderTile(
            onTap: () => GlazeBottomSheet.show<void>(
              context,
              title: 'folder_create_title'.tr(),
              child: FolderNameDialog(
                confirmLabel: 'btn_create'.tr(),
                onSubmit: (name) async {
                  final folder = await repo.create(name: name);
                  await addAllTo(folder.id);
                  onDone?.call();
                },
              ),
            ),
          ),
          if (folders.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'folder_empty'.tr(),
                  style: TextStyle(color: context.cs.onSurfaceVariant),
                ),
              ),
            ),
          for (final folder in folders)
            _FolderToggleTile(
              name: folder.name,
              count: memberships.countFor(folder.id),
              selected: characterIds.every(
                (id) => memberships.foldersOf(id).contains(folder.id),
              ),
              bulkAction: true,
              onTap: () async {
                await addAllTo(folder.id);
                if (context.mounted) {
                  Navigator.of(context, rootNavigator: true).pop();
                }
                onDone?.call();
              },
            ),
        ],
      ),
    );
  }
}

class _NewFolderTile extends StatelessWidget {
  final VoidCallback onTap;
  const _NewFolderTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final radius = context.glazeBorderRadius(kGlazeControlRadius);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cs.primaryContainer.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: cs.primary.withValues(alpha: 0.3)),
        ),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Icon(
                  Icons.create_new_folder_rounded,
                  size: 20,
                  color: cs.primary,
                ),
                const SizedBox(width: 12),
                Text(
                  'folder_new'.tr(),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: cs.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FolderToggleTile extends StatelessWidget {
  final String name;
  final int count;
  final bool selected;
  final bool bulkAction;
  final VoidCallback onTap;

  const _FolderToggleTile({
    required this.name,
    required this.count,
    required this.selected,
    this.bulkAction = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final radius = context.glazeBorderRadius(kGlazeControlRadius);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: '$name ($count)',
        child: Material(
          color: selected
              ? cs.primaryContainer.withValues(alpha: 0.25)
              : cs.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: selected
                  ? cs.primary.withValues(alpha: 0.4)
                  : cs.outlineVariant,
            ),
          ),
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    Icons.folder_rounded,
                    size: 20,
                    color: selected ? cs.primary : cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: selected
                            ? FontWeight.w500
                            : FontWeight.w400,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  Text(
                    '$count',
                    style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : bulkAction
                        ? Icons.add_circle_outline_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 22,
                    color: selected
                        ? cs.primary
                        : cs.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
