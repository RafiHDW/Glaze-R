# K9B · P1-1 theme folder sync compatibility — handoff

15 December 2026. Worktree
`C:\Users\rathore\.codex\worktrees\k9b-theme-folders\Glaze-R`, branch
`codex/k9b-theme-folder-sync`, based on `origin/main` `7f02712e`. Committed
locally only. No push, PR, merge or release. P1-2 (`pureBlack`) and
`minReaderFormat` are not part of this change.

Background: K9A audit (P1-1) and proposal, both in
`C:\Users\rathore\.codex\worktrees\k9-functional\Glaze-R\docs\plans\k9\`
(uncommitted there).

## What changed

- **New merge-only singleton `theme_folders`** (`cloudPath` →
  `theme_folders.json`), modelled on `usage_stats`.
  - `ThemeFolderState` (`lib/features/cloud_sync/services/theme_folder_state.dart`):
    folders and memberships with per-item versions and tombstones. Merge
    keeps the higher version per item; a tie goes to the tombstone, then
    to the larger encoded record. Order independent, so every device
    converges.
  - `ThemeFolderSyncStore` (`lib/features/cloud_sync/adapters/theme_folder_sync_store.dart`):
    keeps the last merged state per device (prefs key
    `gz_sync_theme_folders_v1`, behind `ThemeFolderSyncStateStorage`).
    Compares it with the database to find local changes:
    - folder versions = row `updatedAt` (create and rename bump it);
    - membership versions = `addedAt`;
    - a missing folder or membership becomes a tombstone stamped when
      first seen;
    - an edit without a newer clock gets `max(now, previous + 1)`.

    Tombstones expire after 365 days. Rows are written back only when the
    merged state differs.
- **Engine** (`sync_engine.dart`): `_mergeCloudThemeFolders` runs before
  every manifest build (push, pull, pending pull).
  - It reads `theme_folders.json` **whenever the manifest does not list it
    with the local hash**, including when an older build dropped the
    entry. This resolves the three-device overwrite.
  - It also folds in theme rows from `folders.json` when that file differs
    from the local copy (migration and unfixed K8 devices).
  - Pull loops skip merge-only types (`_isMergeOnly`), so the singleton is
    never a conflict and never deleted, even by an explicit cloud
    tombstone.
- **Manifest builder**: adds the `theme_folders` entry (hash of the
  payload), like `usage_stats`.
- **`FolderSyncStore`**:
  - `getAll` emits raw rows (`FolderRepo.getAllFolderRows`), so unknown
    domains are no longer rewritten to `lorebook`. Theme rows stay in the
    payload as a mirror for builds without the singleton.
  - `applyAll` replaces only non-theme folders
    (`FolderRepo.deleteFoldersOutsideDomain`). It never writes a theme row
    or any folder or membership whose ID is a known theme folder (live,
    tombstoned, local, or theme-domain in the payload). This drops the
    lorebook copies that older builds push.
- **Repair**:
  - Every merge rewrites rows by folder ID across domains, so a lorebook
    row holding a theme folder's ID becomes a theme folder again.
  - Once per device: a lorebook folder whose members are all theme preset
    IDs and none are lorebook IDs moves to `theme`. Empty or mixed folders
    are left alone. Wired in `sync_provider.dart` with
    `ThemePresetStorage.getAll` and the lorebook repo.
- **Wiring**: optional `themeFolderStore` on `SyncService`,
  `SyncManifestBuilder` (named) and `SyncEngine` (last optional
  positional). No schema change, no migration, no new dependency.

## Compatibility

| Peer build | Behaviour |
| --- | --- |
| Fixed ↔ fixed | Item-level merge, edits from all devices survive, deletions propagate. |
| Pre-K8 | Still bounces theme rows in `folders.json` to `lorebook` and drops the `theme_folders` manifest entry when it pushes. Fixed devices ignore the copy (ID filter) and re-read the file anyway. |
| K8 at `7f02712e` (unfixed) | Keeps seeing theme folders through the mirror. Its additions and renames reach fixed devices. Its **deletions do not** (absence is not deletion), and it still suffers the original bug locally. Fixed on update. |
| Backups | Prefs are backed up whole, so the snapshot and the folder tables restore together; no false tombstones. A pre-K8 build restoring a fixed backup behaves like the pre-K8 row above. |

Trigger correction to K9A: a pre-K8 device uploads the bounced copy only
after **some local folder change** (any domain). Right after a pull, the
engine accepts the re-encoded copy as equal (`acceptedLocalHashes`), so it
does not push it. The bug is real but needs that edit.

Known limits:

- A deletion is stamped when the device first syncs after it, not when
  it happened. A rename made elsewhere in between loses to it.
- Clocks are device clocks (last writer wins).
- A device offline for more than 365 days can bring back a pruned
  deleted item.
- While an older build is in use, fixed devices re-upload one small file
  per sync (the manifest entry keeps disappearing).

## Tests

New, all synthetic, mocked cloud (`FakeCloudAdapter`), in-memory SQLite:

- `test/cloud_sync/theme_folder_state_test.dart` (8): last writer wins,
  delete vs rename, order independence with ties, canonical payload,
  mirror parsing, pruning, malformed input.
- `test/cloud_sync/theme_folder_sync_store_test.dart` (14): K8 data as
  first state, stable payload, tombstones for folders and memberships,
  edits without a newer clock, domain isolation, cloud apply keeping other
  domains and ordering, cloud tombstone, ID collision repair, idempotent
  merge, one-time heuristic repair, `FolderSyncStore` raw domains, theme
  preservation and lorebook-copy filter.
- `test/cloud_sync/theme_folder_mixed_sync_test.dart` (10): real
  `SyncEngine` per device with fixed, unfixed-K8 and pre-K8 folder stores:
  - upgrade from K8-synced data (folders, members, order, lorebook
    domain);
  - three devices with an old build in between, in both pull-first and
    the app's push-first ("full") order;
  - deletion that the old build cannot revive;
  - membership removal;
  - conflicting edits (later rename wins, later delete beats earlier
    rename);
  - missing file plus missing manifest entry;
  - explicit cloud tombstone for the singleton;
  - unfixed K8 device in the mix;
  - repair of a device already damaged.

  The pre-K8 and unfixed K8 stores reproduce those builds' folder
  adapters.
- Mutation check: making the engine skip the file when the manifest
  doesn't list it fails three of these tests.

Commands, one at a time, Windows, Flutter 3.44.9:

| Command | Result |
| --- | --- |
| `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | exit 0, 16 findings = K8 baseline, none in changed files |
| `flutter test --no-pub test/characterization/shared_prefs_keys_test.dart test/cloud_sync test/folder_repo_test.dart test/folder_sync_store_test.dart test/k8/chat_data/sync_test.dart test/k8/foundation/theme_organization_test.dart test/sync_lifecycle_test.dart test/usage_stats_ledger_test.dart test/backup_importer_test.dart` | 202 passed |
| `flutter test --no-pub --exclude-tags db-migration` | 5,247 passed, 94 skipped, 1 failed (5 m 18 s). The failure is `blurred_image_test.dart` "paints what ImageFiltered would have painted": pixel difference 155.8 against a limit of 2. It passes alone on this branch and on unchanged `7f02712e`, and the change does not touch it. Load-dependent flake; watch it in CI. |

Not run: migration suite (no schema change), WebView suite (no asset
change), real devices, real cloud accounts, CI.

## Follow-up found while testing (not fixed, out of scope)

**Pre-existing: push overwrites a stale wholesale singleton.** Confirmed
by an early run of the upgrade test before its helper was changed to pull
first. `SyncEngine.pushEntities` uploads any entry whose hash differs from
the cloud. There is no check that the cloud copy is newer, and
`fullSync` pushes before it pulls. A fresh or stale device therefore
replaces `folders.json`, and by the same code path the other wholesale
singletons (`lorebooks`, `api_presets`, `theme_presets`, …), with its own
older copy. Example: a new fixed device ran "full" first and erased
another device's lorebook folder from the cloud. Theme folders are now
immune. Recommend a separate K9 investigation: skip the push when the
local entry is unchanged since the previous sync and the cloud hash moved,
or pull singletons first in `fullSync`. Severity likely P1; it needs its
own repro test on `main`.

## Restart

1. `git -C C:\Users\rathore\.codex\worktrees\k9b-theme-folders\Glaze-R log --oneline -2`
2. Generated code and `.env` were copied from the K9A worktree (same
   commit). `pubspec.lock` has the local pub-get drift; it is **not**
   committed.
3. Next: review, then decide on publishing a PR (needs your OK). Then P1-2
   and the stale-push follow-up as separate branches.
