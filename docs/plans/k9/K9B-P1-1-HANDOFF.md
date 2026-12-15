# K9B · P1-1 theme folder sync compatibility — handoff

15 December 2026. Worktree
`C:\Users\rathore\.codex\worktrees\k9b-theme-folders\Glaze-R`, branch
`codex/k9b-theme-folder-sync` (draft PR #47), based on `origin/main`
`7f02712e`. Two local commits: `887e5bfa` (first version) and the review
fixes on top (HEAD: see `git log --oneline -3`; the exact SHA is in the
re-review note that goes with this handoff). Not pushed. P1-2 (`pureBlack`),
`minReaderFormat` and the general stale-push fix (K9B stale-sync PR-1) are not
part of this change.

Background: K9A audit (P1-1) and proposal, both in
`C:\Users\rathore\.codex\worktrees\k9-functional\Glaze-R\docs\plans\k9\`
(uncommitted there). Stale-sync investigation (separate branch
`codex/k9b-stale-sync`, not merged):
`C:\Users\rathore\.codex\worktrees\k9b-stale-sync\Glaze-R\docs\plans\k9\K9B-STALE-SYNC-INVESTIGATION.md`.

## What changed

- **New merge-only singleton `theme_folders`** (`cloudPath` →
  `theme_folders.json`), modelled on `usage_stats`.
  - `ThemeFolderState` (`lib/features/cloud_sync/services/theme_folder_state.dart`):
    folders and memberships with per-item versions and tombstones. Merge
    keeps the higher version per item; a tie goes to the tombstone, then
    to the larger encoded record. Order independent, so every device
    converges. Unchanged by the review fixes.
  - `ThemeFolderSyncStore` (`lib/features/cloud_sync/adapters/theme_folder_sync_store.dart`):
    compares the database with the last merged state (the journal) to find
    local changes:
    - folder versions = row `updatedAt` (create and rename bump it);
    - membership versions = `addedAt`;
    - a missing folder or membership becomes a tombstone stamped when
      first seen;
    - an edit without a newer clock gets `max(now, previous + 1)`;
    - an ID held by a row of another domain is never read as a deletion.

    Tombstones expire after 365 days.
  - `ThemeFolderJournal` (`theme_folder_sync_journal.dart`): the history,
    in prefs, see "Persistence" below.
  - `ThemeFolderRows` (`theme_folder_rows.dart`): all database access,
    snapshot reads in one transaction, guarded writes, repair.
- **Engine** (`sync_engine.dart`): `_mergeCloudThemeFolders` runs before
  every manifest build (push, pull, pending pull). See "Cloud state" below.
  Pull loops skip merge-only types (`_isMergeOnly`), so the singleton is
  never a conflict and never deleted, even by an explicit cloud tombstone.
- **Manifest builder**: adds the `theme_folders` entry (hash of the
  payload), like `usage_stats`.
- **`FolderSyncStore`**:
  - `getAll` emits raw rows (`FolderRepo.getAllFolderRows`), so unknown
    domains are no longer rewritten to `lorebook`. Theme rows stay in the
    payload as a mirror for builds without the singleton.
  - `applyAll` replaces only non-theme folders
    (`FolderRepo.deleteFoldersOutsideDomain`). It never writes a theme row
    or any folder or membership whose ID is a known theme folder (live,
    tombstoned, pending, local, or theme-domain in the payload).
- **Wiring**: `ThemeFolderSyncStore.forLibraries` (used by
  `sync_provider.dart`) looks up theme presets (`ThemePresetStorage`) and
  lorebooks (`LorebookRepo`) for the repair. Optional `themeFolderStore` on
  `SyncService`, `SyncManifestBuilder` (named) and `SyncEngine` (last optional
  positional). `ThemeFolderSyncStateException` lives in
  `core/application/sync_repo_interfaces.dart`.
- No schema change, no migration, no new dependency, no cloud format change
  (the `theme_folders.json` payload is the same as in `887e5bfa`).

## Review fixes (Codex review of `887e5bfa`, verdict "fix before merging")

### 1 · P1 — missing or inconsistent cloud state

Decision: **the file is the truth, the manifest entry is a hint.**

- `theme_folders.json` is read on **every** sync (one small download).
  This covers a file uploaded before an interrupted manifest update, a
  manifest rewritten by an older build without the entry, a lost manifest,
  and a stale file under the current hash (concurrent writers, restored
  revisions).
- The generic `folders.json` mirror is read when its listed hash differs
  from the local one **or when nothing lists it** (lost manifest), so K8
  theme rows survive a lost manifest.
- The push decision for this entry compares the local payload with the
  **content actually read**, not the listed hash. A stale or missing file
  is rewritten.
- **Listed but missing or unreadable**: the file held history, deletions
  included. If the listed hash is this device's current payload hash or its
  previous manifest entry, the device knows that content and **repairs** the
  file. Otherwise the push leaves the file alone, uploads the manifest with
  the **cloud's** entry kept (others still see the gap) while the local
  manifest keeps its own previous entry, finishes everything else, and then
  throws `ThemeFolderSyncStateException`. Recovery: the device that wrote
  that version repairs it on its next sync; then everyone converges. Pull
  never throws for this; it just skips the cloud copy (local repair still
  runs).
- Unlisted unreadable file: replaced (logged). Unlisted missing file: empty
  (normal first sync, older builds).
- The manifest entry hash is the hash of the payload **actually uploaded**
  (`_uploadedThemeFoldersHash`), even when an edit lands between the
  manifest build and the upload.

### 2 · P1 — concurrent local edits

Decision: **optimistic revalidation, no transaction across network.**
`merge` reads one snapshot of theme rows, lorebook rows and their
memberships (one read transaction), plans the merge, then writes in a
transaction that first re-reads the rows and compares a fingerprint. If
anything changed (rename, membership edit, deletion), nothing is written
and the merge is planned again from the new rows; after 5 attempts it
throws `ThemeFolderSyncStateException` rather than overwrite. Cloud reads
happen before `merge` is called, so no transaction ever spans a network
call. Store operations are serialised in-process.

### 3 · P1 — interrupted persistence and corruption

Decision: **journal in prefs, no schema change.** A SQLite table would make
the history atomic with the rows but needs a migration; the journal gets
the same guarantee without one.

- Each record has a sequence number and is written to two prefs keys in
  turn: `gz_sync_theme_folders_v1` then `gz_sync_theme_folders_v1_mirror`.
  Loading takes the newest readable one, so one damaged or older slot
  loses nothing.
- Before a merge writes rows it journals `{state, pending: merged}`; after
  the commit, `{state: merged}`. If the app stops in between, the next run
  resolves per folder and per membership: the pending record if the rows
  match it, the earlier one if they match that, otherwise (edited since)
  the pending one. A row written by a merge is never taken for a local
  edit, so no tombstone is manufactured (the 100 → 200 → 300 case).
- A failed prefs write throws (sync error). Before the commit nothing is
  written; after it, the pending record recovers.
- Both slots damaged: raw values are kept under
  `gz_sync_theme_folders_v1_corrupt`, the history restarts empty and the
  sync throws once with a message that unsynced local theme folder
  deletions may come back. The next sync proceeds.
- `887e5bfa` records (`{state, repaired}`, no sequence) still load (as
  sequence 0). That build never shipped, so this is only for test
  profiles. Prefs backups carry both slots with the folder tables.

### 4 · P2 — repair of damaged K8 profiles

Decision: **no one-time flag.** The engine now always calls `merge`, which
runs the strict heuristic repair first: a lorebook folder whose members
are all known theme preset IDs and none a known lorebook ID moves to
`theme`. Empty, mixed and orphan-member folders and other domains are
never moved. It runs only when both lookups succeed; a failing lookup
skips it for that sync (nothing consumed). A flag would only add the
"consumed before the inventories were ready" failure; the check is cheap
and idempotent. The old test "only once" now asserts the opposite (a
folder bounced later is repaired too).

### 5 · P2 — cross-domain safety

Decision: **only lorebook rows are legacy candidates.** A theme record
(live or tombstone) whose ID belongs to a persona, image-style, regex or
unknown-domain folder never deletes or rewrites it; the record is kept in
the history, not written and not taken for a local deletion. A lorebook
row with a theme ID is moved back or removed (original repair), unless it
holds a known lorebook, in which case it is left alone too.

### Disagreements with the probe file

- *listed missing file does not erase deletion history*: the probe expects
  B's push to succeed silently. Here B's push **throws** (by design) and
  leaves the cloud entry and the missing file alone; C then sees no
  folder, and once A syncs the file is restored and A, B and C converge
  with the deletion. The test asserts all of that.
- *newer valid cloud rename after interrupted local commit*: the probe
  resets the only prefs value. With the journal that exact state cannot
  arise (the pending record is written before the commit), so it is ported
  twice: literally (older primary slot vs newer mirror) and as a real
  interruption (the post-commit save fails, then restart).
- *unrelated cloud merge preserves interleaved local rename*: ported with
  the hook on the journal's slot writes; same assertion.
- The other five probes are ported with their assertions unchanged.

## Compatibility

| Peer build | Behaviour |
| --- | --- |
| Fixed ↔ fixed | Item-level merge, edits from all devices survive, deletions propagate. |
| Pre-K8 | Still bounces theme rows in `folders.json` to `lorebook` and drops the `theme_folders` manifest entry when it pushes. Fixed devices ignore the copy (ID filter) and read the file anyway. |
| K8 at `7f02712e` (unfixed) | Keeps seeing theme folders through the mirror. Its additions and renames reach fixed devices. Its **deletions do not** (absence is not deletion), and it still suffers the original bug locally. Fixed on update. |
| Backups | Prefs are backed up whole, so both journal slots and the folder tables restore together; a pending record resolves on the next sync. |

Stale-sync PR-1 (not started): its three-way guard must exempt
`_isMergeOnly` types and keep this entry's own push decision (content
hash, blocked file). The overlap is in `pushEntities` only.

## Known limits

- A deletion is stamped when the device first syncs after it, not when it
  happened. A rename made elsewhere in between loses to it.
- Clocks are device clocks (last writer wins).
- A device offline for more than 365 days can bring back a pruned deleted
  item.
- While an older build is in use, fixed devices re-upload one small file
  per sync (the manifest entry keeps disappearing).
- Concurrent cloud writers: the last file upload wins, but no device loses
  its edits; each re-reads the file and re-uploads the union on its next
  sync. Convergence needs one more sync after the race.
- A listed-but-missing file stays blocked until a device that knows its
  version syncs. If that device is gone for good, the user must clear the
  cloud data (existing wipe) or restore the file; the error says so in
  plain terms. Unlisted damaged files are overwritten without that check.
- Both journal slots damaged: unsynced local deletions of theme folders can
  come back (reported once).
- Generic `folders.json` and other wholesale singletons still have the
  stale-push problem (K9B stale-sync investigation); not changed here.

## Tests

All synthetic, mocked cloud (`FakeCloudAdapter`), in-memory SQLite.

| File | Tests | Covers |
| --- | --- | --- |
| `test/cloud_sync/theme_folder_state_test.dart` | 8 | unchanged |
| `test/cloud_sync/theme_folder_sync_store_test.dart` | 28 (was 14) | + other domains (2), concurrent edits (4), interrupted persistence and corruption (5), memberships and pruning (2), repair every merge and failing lookup (2, replaces "only once") |
| `test/cloud_sync/theme_folder_mixed_sync_test.dart` | 20 (was 10) | + lost manifest with K8 mirror, interrupted publication, listed-missing file (block, repair, converge), damaged file repair, damaged history slot, manifest hash = upload, concurrent writer, stale file under current hash, bounced-only upgrade, repair with the app's lookups (`forLibraries`, real `ThemePresetStorage` and `LorebookRepo`) |

Before/after evidence:

- Codex's probe file (`review_probe_test.dart`, 8 tests) run against
  unchanged `887e5bfa`: **8 failed** (same 8 as Codex's log). The file was
  copied in, run and removed; it is not committed.
- Ported versions on the fixed code: all pass.
- Mutation checks (each fix disabled in turn, ported suites re-run): no
  revalidation → 4 concurrent-edit tests fail; ignoring the pending record
  → interrupted-commit test fails; primary slot only → 3 fail; claiming
  other domains → domain test fails; ignoring lorebook members → lorebook
  guard test fails; never blocking → listed-missing test fails; reading
  only on hash mismatch → 2 fail; no uploaded-hash fix → manifest-hash test
  fails; no mirror without a listing → lost-manifest test fails; no repair
  → 4 fail; trusting the listed hash for the push → 3 fail.

Commands, one at a time, Windows, Flutter 3.44.9:

| Command | Result |
| --- | --- |
| `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | exit 0, 16 findings = K8 baseline, none in changed files |
| `flutter test --no-pub test/characterization/shared_prefs_keys_test.dart test/cloud_sync test/folder_repo_test.dart test/folder_sync_store_test.dart test/k8/chat_data/sync_test.dart test/k8/foundation/theme_organization_test.dart test/sync_lifecycle_test.dart test/usage_stats_ledger_test.dart test/backup_importer_test.dart` | 226 passed (202 before + 24 new) |
| `flutter test --no-pub test/cloud_sync/theme_folder_state_test.dart test/cloud_sync/theme_folder_sync_store_test.dart test/cloud_sync/theme_folder_mixed_sync_test.dart` | 56 passed (32 original + 24 new) |
| `flutter test --no-pub --exclude-tags db-migration` | 5,272 passed, 94 skipped, 0 failed (4 m 11 s) |
| `git diff --check` | clean |

A first full run had one failure (`agent_ops_localization_contract_test`)
caused by an accidental `dart format` of the gitignored generated
`locale_keys.g.dart` in this worktree; the file was restored from the K9A
worktree (same commit) and the rerun above is clean. Not a code issue.

Not run: migration suite (no schema change), WebView suite (no asset
change), real devices, real cloud accounts, CI.

## Changed files (vs `7f02712e`)

- `lib/core/application/sync_repo_interfaces.dart`
- `lib/core/db/repositories/folder_repo.dart`
- `lib/features/cloud_sync/adapters/folder_sync_store.dart`
- `lib/features/cloud_sync/adapters/theme_folder_rows.dart` (new in fixes)
- `lib/features/cloud_sync/adapters/theme_folder_sync_journal.dart` (new in fixes)
- `lib/features/cloud_sync/adapters/theme_folder_sync_store.dart`
- `lib/features/cloud_sync/services/sync_engine.dart`
- `lib/features/cloud_sync/services/sync_manifest.dart`
- `lib/features/cloud_sync/services/sync_service.dart`
- `lib/features/cloud_sync/services/theme_folder_state.dart`
- `lib/features/cloud_sync/sync_models.dart`
- `lib/features/cloud_sync/sync_provider.dart`
- `test/cloud_sync/theme_folder_*_test.dart` (3)
- `docs/plans/k9/K9B-P1-1-HANDOFF.md`

## Restart

1. `git -C C:\Users\rathore\.codex\worktrees\k9b-theme-folders\Glaze-R log --oneline -3`
2. Generated code and `.env` were copied from the K9A worktree (same
   commit). `pubspec.lock` has the local pub-get drift; it is **not**
   committed.
3. Next: Codex re-review of the fix commit. Then decide on publishing
   (needs your OK). Stale-sync PR-1 starts only after that review.
