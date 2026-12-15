# K9B · P1-1 theme folder sync compatibility — handoff

15 December 2026. Worktree
`C:\Users\rathore\.codex\worktrees\k9b-theme-folders\Glaze-R`, branch
`codex/k9b-theme-folder-sync` (draft PR #47), based on `origin/main`
`7f02712e`. Four local commits: `887e5bfa` (first version), `1c52e81d`
(first review fixes), `a2d40155` (second review fixes) and the third review
fix on top (HEAD: see `git log --oneline -5`; the exact SHA is in the
re-review note that goes with this handoff). Not pushed; draft PR #47 still
shows `887e5bfa`. P1-2 (`pureBlack`),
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
    converges. Merge rules unchanged by both reviews; the second review added
    a strict reader (`tryParse`) for history from storage or the cloud.
  - `ThemeFolderSyncStore` (`lib/features/cloud_sync/adapters/theme_folder_sync_store.dart`):
    compares the database with the last merged state (the journal) to find
    local changes:
    - folder versions = row `updatedAt` (create and rename bump it);
    - membership versions = `addedAt`;
    - a missing folder or membership becomes a tombstone stamped when
      first seen;
    - an edit without a newer clock gets `max(now, previous + 1)`;
    - an ID held by a row of another domain, or by a lorebook row it may
      not claim, is never read as a deletion.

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
    (`FolderRepo.deleteFoldersOutsideDomain`). It never writes a theme row,
    a row with the ID of a local theme row, or a row that
    `ThemeFolderOwnership` gives to theme folder sync (see "Second review",
    finding 3). Rows of other domains are always applied.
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
holds a known lorebook, in which case it is left alone too. (Tightened by
the second review, findings 3 and 4: one rule for both adapters, and an
unknown lorebook inventory now keeps lorebook rows.)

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

## Second review fixes (Codex re-review of `1c52e81d`, verdict "fix before merging")

Codex's follow-up file (`review_followup_test.dart`, 5 new tests from line
375) was copied in and run against `1c52e81d`: **5 failed**, the same 5 and
the same messages as Codex's `followup.log`. After the fixes: **5 passed**.
The file was then removed; it is not committed. I agree with all five
findings; each is ported as permanent tests (below), several widened.

### 1 · P1 — a blocked push republished deleted folders through the K8 mirror

Cause: when the theme folders file was blocked (listed, missing or
damaged, version unknown here), the push held only `theme_folders.json`.
The generic `folders` payload still went out with this device's theme
rows, so an unfixed K8 device got back a folder another device had
deleted.

Decision: **while blocked, hold the generic `folders` payload too.** It
uses the same mechanism as the theme entry: not pushed, the cloud keeps
its manifest entry, this device keeps its own previous entry (so it does
not claim to know the cloud file). Both representations stay as they
were until the block clears. The exception message now says folder
changes from this device wait.

Considered and rejected: publishing this device's generic rows with the
cloud's theme rows spliced in. It keeps lorebook and persona folder edits
flowing, but needs a manifest hash that matches neither the local payload
nor a payload any device built, and it still needs a fallback when the
cloud `folders` file is unreadable. Holding is simpler and never wrong
about theme rows.

Recovery: once a device that knows the file restores it, the next push
from the blocked device merges the history first (so its theme rows show
the deletions) and then pushes `folders` normally, held changes included.

### 2 · P1 — a structurally invalid cloud file (`{}`) was read as empty

Cause: any JSON object counted as readable. `{}` parsed to an empty
state, so the listed-but-damaged path never ran and the device uploaded
its own folders over the deletions.

Decision: **validate structure before trusting cloud history.**
`ThemeFolderState.tryParse` accepts only the payload format: marker
`__themeFolders: 1`, `folders` and `members` lists, every record with a
non-empty ID and correctly typed fields (`version`, `sortOrder`,
`createdAt` ints; `name` string; `color` string or null; `deleted` bool
if present). Unknown extra fields are allowed. Nothing is skipped: a
history missing one bad record could be missing a deletion.

- Engine: a file that fails `tryParse` is treated exactly like invalid
  JSON: listed with an unknown hash → blocked (finding 1 applies);
  listed with a hash this device wrote or merged → repaired; unlisted →
  replaced (logged).
- Store: `merge(cloud: …)` refuses a malformed payload with
  `ThemeFolderSyncStateException` and writes nothing, so no other path
  (pull apply) can read it as empty either.
- A future format (marker ≠ 1) was treated as damaged here. The third
  review showed that is not enough (damaged files can be repaired or
  replaced, newer ones must never be); see below.

### 3 · P1 — generic apply deleted a persona folder the merge had protected

Cause: the theme store never claimed a persona row with a theme folder's
ID, but `FolderSyncStore.applyAll` skipped every row whose ID was a known
theme folder ID. It deleted the persona folder (wholesale replace) and
then refused to write it back.

Decision: **one ownership rule for both adapters,
`ThemeFolderOwnership`** (`core/application/sync_repo_interfaces.dart`).
Theme rows belong to theme sync. A lorebook row with a known theme
folder ID belongs to theme sync only when the lorebook inventory is
known and none of its members is a lorebook. Every other domain
(persona, image style, regex, unknown) never does. The theme store's
`claimable` and the generic `applyAll` both call it;
`SyncThemeFolderStore.knownFolderIds()` is replaced by `ownership()`.
`applyAll` still never writes over a local theme row. Memberships follow
their folder.

### 4 · P2 — a failed lookup let a real lorebook folder be deleted

Cause: the theme and lorebook lookups were fetched together; if either
failed, the lorebook IDs were null, and null meant "every lorebook row
with a theme ID is claimable". A cloud tombstone then deleted a real
lorebook folder.

Decision: **an unknown inventory keeps ambiguous data.** Lookups are now
independent. The repair needs both. Claiming a lorebook row needs the
lorebook IDs; without them no lorebook row is claimed (by the theme
store, and by `applyAll`, which then writes it like any lorebook row).
The theme record stays in the history and is not read as a local
deletion. The next sync with working lookups resolves it.

Test change: the default test stores now pass `lorebookIds: {}` (no
lorebooks), as the app always passes the lookups (`forLibraries`).
Without that, three existing tests that rely on reclaiming a bounced copy
fail, which is the intended new behaviour for a store without lookups; a
new test covers that case explicitly.

### 5 · P2 — a malformed primary journal slot blocked recovery

Cause: the slot decoder caught only `FormatException`; a mistyped field
threw a `TypeError` out of `load`, so a healthy mirror was never tried.

Decision: **validate each slot on its own** with `tryParse` (state and
pending) plus a typed `seq`. A slot that fails is ignored; the newest
valid slot wins, even if an invalid one claims a higher `seq`. Only when
no slot is valid does the existing quarantine-and-report path run. The
lenient readers (`fromJson`, `fromFoldersMirror`) no longer throw on
mistyped fields either.

## Third review fix (Codex re-review of `a2d40155`)

Codex: all 13 earlier reproductions and the 241 focused tests pass; one
correction requested. Its diagnostic file (`review_limits_test.dart`, 4
tests) was copied in and run against the fix, then removed (not
committed): the 2 newer-format tests **pass**; the 2 held-lorebook tests
still fail, as agreed (deferred, below).

### P1 — a newer-format file was overwritten with format 1

Cause: a file with marker `__themeFolders: 2` went down the "damaged"
path. That path blocks only a listed file under a hash this device does
not know. So a valid newer file was replaced with format 1 when its
manifest entry was missing (unlisted → replaced) or when the manifest
still held this device's previous format 1 hash (known → repaired),
losing whatever the newer build stored.

Decision: **a newer format is not damage and is never overwritten.**

- `ThemeFolderState.isNewerFormat`: the marker is an integer above
  `formatVersion` (1). Anything else that fails `tryParse` (no marker, a
  string marker, wrong types) is still damage, handled as before.
- Engine (`_mergeCloudThemeFolders`): checked first, before the manifest
  or any remembered hash is consulted. A newer file blocks the push the
  same way as a blocked damaged file: `theme_folders.json` is not
  uploaded, the generic `folders` payload (K8 mirror) is held too, the
  uploaded manifest keeps the cloud's entry for both (or none, if the
  file was unlisted) and this device keeps its own previous entries.
  Nothing from the newer file or the mirror is folded in; the local
  repair still runs. Applies to push, pull and resolve paths, since all
  three call the same check.
- Error: new `ThemeFolderUpdateRequiredException` (a subclass of
  `ThemeFolderSyncStateException`, so existing handling still applies).
  The message says the folders were saved by a newer version of Glaze-R,
  were left as they are, that folder changes from this device wait until
  the app is updated here, and that everything else synced. Thrown after
  the rest of the push has completed, as the blocked case does.
- Store: `merge(cloud: …)` refuses a newer payload with the same
  exception before reading it, so no other path can treat it as empty or
  damaged.
- Recoverable: as soon as the file is readable by this build (after the
  update), the next sync merges it and sends the held changes.

## Deferred to stale-sync PR-1 — mandatory regression cases

Codex confirmed the disclosed limit and deferred the general fix to
stale-sync PR-1. Do not fix it here. PR-1 must turn these into passing
tests (source: `review_limits_test.dart`, tests "held lorebook survives
pull, restored=false/true"; both fail on this branch):

1. **Held lorebook edit lost on pull, block not cleared.** Devices A and B
   (fixed) sync a theme folder `x`. A deletes `x` and syncs. The cloud
   `theme_folders.json` is removed (listed but missing, unknown to B). B
   creates lorebook folder `l` with member `book`, then `sync(pushFirst:
   true)` → blocked (expected), `folders` held. B then pulls. Expected:
   `l` and its member survive on B. Actual: the pull applies the cloud
   `folders` payload wholesale and `l` is gone.
2. **Same, after recovery.** As 1, but A syncs (restoring the file) before
   B pulls. Expected and actual as in 1.

The cause is the wholesale `folders` apply on pull, not theme folder
sync; it is the same stale-pull problem as any two devices editing
generic folders. PR-1's three-way guard should keep local-only generic
changes on pull.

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
- While blocked, this device's generic folder edits (lorebook, persona,
  …) wait. Its first push after the block clears sends them. A **pull**
  before that push applies the cloud `folders` payload under the
  existing wholesale rule and can drop them (stale-sync PR-1 territory;
  the same happens today whenever two devices edit generic folders).
- Without the lorebook lookup (failed or absent), a bounced lorebook
  copy of a deleted theme folder stays visible as a lorebook folder until
  a sync with working lookups removes it.
- A newer `theme_folders.json` format (integer marker above 1) blocks
  this build's theme folder and generic folder pushes until the app is
  updated here, whether or not the manifest lists the file. It is never
  overwritten. A device that is never updated keeps reporting the
  update-required error. Its other generic folder edits (lorebook,
  persona, …) wait too, and a pull meanwhile can drop them (the deferred
  PR-1 cases above).

## Tests

All synthetic, mocked cloud (`FakeCloudAdapter`), in-memory SQLite.

| File | Tests | Covers |
| --- | --- | --- |
| `test/cloud_sync/theme_folder_state_test.dart` | 11 (was 10; 8 at `887e5bfa`) | third review (1): a newer marker is told apart from damage (`isNewerFormat`, 7 non-newer shapes). Earlier: + `tryParse` accepts its payload and extra fields; rejects 15 malformed shapes |
| `test/cloud_sync/theme_folder_sync_store_test.dart` | 36 (was 35; 14 at `887e5bfa`) | third review (1): a newer cloud payload throws `ThemeFolderUpdateRequiredException` and changes neither rows nor payload. Second review (7): malformed cloud refused (3 shapes), failed theme lookup keeps real lorebook folder, failed or missing lorebook lookup keeps rows until it works, persona round trip through generic apply, one ownership rule across all domains and lookup states, bad record in primary slot, newer malformed slot loses to older good one (3 shapes). Earlier: + other domains (2), concurrent edits (4), interrupted persistence and corruption (5), memberships and pruning (2), repair every merge and failing lookup (2, replaces "only once") |
| `test/cloud_sync/theme_folder_mixed_sync_test.dart` | 29 (was 26; 10 at `887e5bfa`) | third review (3): a newer file is left alone when unlisted and when listed under this device's own earlier hash (push-first and pull-first; file, manifest entry and K8 mirror unchanged; a fresh device does not replace it either; recovers and converges once readable), and the update-required message. The listed-file table now uses a string marker for its format case, since a newer integer marker is no longer damage. Second review (6): blocked push holds the K8 mirror (K8 device sees no resurrection; held lorebook edit goes out after the block), listed file not trusted when it is `{}`, lacks `members`, has another format marker, or has a mistyped record (block, untouched file, repair, converge), bad primary history slot recovers from the mirror without quarantine. Earlier: lost manifest with K8 mirror, interrupted publication, listed-missing file (block, repair, converge), damaged file repair, damaged history slot, manifest hash = upload, concurrent writer, stale file under current hash, bounced-only upgrade, repair with the app's lookups (`forLibraries`, real `ThemePresetStorage` and `LorebookRepo`) |

Before/after evidence, third review:

- Codex's `review_limits_test.dart` (copied in, run, removed): the 2
  newer-format tests pass; the 2 held-lorebook tests fail (deferred to
  PR-1, above).
- Mutation check: engine newer-format check disabled → both new
  mixed-sync newer-file tests fail; restored → all 76 theme sync tests
  pass.

Before/after evidence, second review:

- Codex's follow-up file against `1c52e81d`: 5 failed (matches
  `followup.log`). Against the fix: 5 passed.
- Mutation checks (each fix disabled in turn, the three theme suites
  re-run): no `folders` hold → mirror test + 4 listed-file tests fail; no
  engine validation → 4 listed-file tests fail; lenient store read → the
  malformed-cloud store test fails; other domains owned → 2 new + 1
  earlier domain test fail; unknown lorebooks claimable → 2 fail; lenient
  journal read → newer-malformed-slot test fails.

Before/after evidence, first review:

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
| `flutter test --no-pub test/cloud_sync/review_limits_test.dart` (Codex's third-review file, copied in, then removed) | 2 passed (newer format), 2 failed (held lorebook, deferred to PR-1) |
| `flutter test --no-pub test/characterization/shared_prefs_keys_test.dart test/cloud_sync test/folder_repo_test.dart test/folder_sync_store_test.dart test/k8/chat_data/sync_test.dart test/k8/foundation/theme_organization_test.dart test/sync_lifecycle_test.dart test/usage_stats_ledger_test.dart test/backup_importer_test.dart` | 246 passed (241 after the second review + 5 new) |
| `flutter test --no-pub test/cloud_sync/theme_folder_state_test.dart test/cloud_sync/theme_folder_sync_store_test.dart test/cloud_sync/theme_folder_mixed_sync_test.dart` | 76 passed (71 + 5 new) |
| `flutter test --no-pub --exclude-tags db-migration` | 5,292 passed, 94 skipped, 0 failed (4 m 5 s; 5,287 + 5 new) |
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

1. `git -C C:\Users\rathore\.codex\worktrees\k9b-theme-folders\Glaze-R log --oneline -4`
2. Generated code and `.env` were copied from the K9A worktree (same
   commit). `pubspec.lock` has the local pub-get drift; it is **not**
   committed.
3. Next: Codex re-review of the third fix commit. Draft PR #47 has not
   received `1c52e81d`, `a2d40155` or this commit; publishing needs your OK.
   Stale-sync PR-1 starts only after that review.
