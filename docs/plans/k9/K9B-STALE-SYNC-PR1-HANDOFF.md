# K9B · Stale-sync PR-1 (stale-push guard, three-way decisions) — handoff

15 December 2026. Synchronization and data integrity (Claude). For Codex
independent review before publication.

| | |
| --- | --- |
| Worktree | `C:\Users\rathore\.codex\worktrees\k9b-stale-push\Glaze-R` |
| Branch | `codex/k9b-stale-push-guard` (local only, not pushed, no PR) |
| Base | `origin/main` = `1b79d6be3cb23c068ea37fe18a2446440e2f5d2d` (fetched and verified before editing; main had not moved) |
| Commits | `b9a5c8cf` (PR-1) and a second commit with the review corrections (§ 10); exact SHA in the review note (`git log --oneline -3`) |
| Source | investigation `codex/k9b-stale-sync` @ `f582234a` (read, ported selectively, not merged); merged PR #47 handoff `docs/plans/k9/K9B-P1-1-HANDOFF.md` |

Not in this change: PR-2 (durable deletion tombstones), PR-3 (item-level
merge of collection singletons), `pureBlack`, cloud format changes, schema
changes, new dependencies, UI redesign.

## 1 · What was wrong (verified on the base)

All 17 investigation reproductions and both PR #47 "held lorebook" cases
fail on `1b79d6be` (see § 6). Root causes, re-checked against the current
engine (the investigation predates PR #47; line numbers there are stale):

1. **Push never asked whether the cloud moved.** `pushEntities` uploaded
   every entry whose local hash differed from the cloud hash. A stale or
   fresh device could not tell "I changed it" from "someone else changed it",
   so its old or empty copy replaced newer cloud data.
2. **Pull conflicts used timestamps that do not move.** Singletons and
   never-edited entries carry `updatedAt` 0 or the previous value, so a pull
   silently applied the cloud copy over unsynced local edits.
3. **The uploaded manifest was rebuilt from local entries only.** Entries
   the pusher did not have vanished for other devices.
4. **The local manifest recorded the local state after every push** (and
   after a pull, for conflicted entries), i.e. it claimed versions the
   device never exchanged with the cloud.
5. **A fresh push ended first-sync protection** by writing `lastSync`.
6. PR #47 held the generic `folders` payload while theme folders were
   blocked, but the next **pull applied the cloud `folders` payload
   wholesale** and dropped the held lorebook folder (Codex's mandatory
   cases).

## 2 · Decisions

**The base.** The device's previous manifest entry is the base: the last
version this device and the cloud both held. After this change it is
written only when that is true:

| Event | Base recorded |
| --- | --- |
| Push uploaded the entry, or found it equal | the local entry |
| Push skipped the entry (cloud moved) | previous base kept (or none) |
| Pull applied or semantically accepted the cloud copy | the cloud entry (+ `acceptedLocalHashes` as before) |
| Pull kept a local-only edit | previous base kept |
| Pull raised a conflict | previous base kept (or none) |
| User chose "cloud" | the cloud entry |
| User chose "local" | the **cloud entry the user saw and declined**, so the next push uploads the local copy over exactly that version and later pulls do not ask again |
| Generic folders differ only in theme rows (pull) | the cloud entry (nothing to apply; the next push refreshes the K8 mirror) |

`acceptedLocalHashes` is applied by the manifest builder before any
comparison, so re-encodings and stripped API keys are not local edits.

**Push table** (`SyncPushPlan.push`, live local entry; not merge-only, not
reconciliation state, not theme folders):

| Cloud entry | Local vs base | Cloud vs base | Action |
| --- | --- | --- | --- |
| absent or deleted | — | — | upload (as before; re-announces entries older builds dropped) |
| same hash as local | — | — | equal (no upload; missing-file repair as before) |
| present, no base | — | — | **skip, needs pull** (fresh device protection) |
| present | changed | unchanged | upload |
| present | unchanged | changed | **skip, needs pull** (stale copy) |
| present | changed | changed differently | **skip, needs pull** (conflict on pull) |

Local deletions (`SyncPushPlan.delete`): delete the cloud file only when the
cloud copy is unchanged since the base; **keep** it when it was edited
elsewhere since, or when there is no base (this device never synced that
version; § 10, blocker 2), so it comes back on pull instead of being deleted
unseen. Cloud entries this device lacks entirely are dropped
from the uploaded manifest only when this device synced that exact version
(`dropAbsent`, the old outcome for untracked local removals); everything
else stays listed.

**Pull table** (`SyncPushPlan.pull`):

| Local entry | Base | Decision |
| --- | --- | --- |
| absent | any | pull |
| pending local deletion | any | pull (as before; tombstones are PR-2) |
| same hash as cloud | any | current |
| present, holds no data (empty collections, settings without regex scripts) | none | pull (hydrate) |
| present, holds data | none | **conflict**, whatever the timestamps (§ 10, blocker 1) |
| changed | cloud unchanged | **keep local**, no conflict, base kept — unless the cloud file is not the base's file (§ 10, blocker 3), then conflict |
| unchanged | cloud changed | pull — **unless** the local entry is recorded newer than the cloud entry, then conflict (upgrade safety, below) |
| changed | cloud changed differently | **conflict**, whatever the timestamps |

The same table runs in `pullEntities` and `applyPendingPull`. In
`applyPendingPull` a conflict not resolved as cloud becomes "kept local" with
base = the cloud entry when `pushLocalChanges` is set; otherwise its base is
kept and the conflict returns on the next pull.

**Upgrade safety (one-directional guard).** Older builds recorded the local
copy as the base for unresolved conflicts (`_finalizePull`) and for "keep
local" (`resolveConflict`). On upgrade such a base makes an unsynced edit
look unchanged. Where only the cloud looks changed but the local entry's
timestamp is newer than the cloud entry's, the pull asks instead of
applying. This can only turn a pull into a conflict, never the reverse. Cost:
with real clock skew between devices, an entry edited only remotely can be
asked about once (the old engine asked in the same case). Uploads stamp the
uploaded entry newer than the cloud entry they replace, so peers without a
base see the uploaded copy as newer.

**Manifest.** The uploaded manifest starts from the cloud manifest's entries
and overlays what this push uploaded or found equal; deleted entries are
removed; PR #47's held keys (blocked theme folders file and the generic
`folders` payload) keep the cloud entry exactly as before. The local
manifest gets only uploaded/equal entries plus previous bases for skipped
keys. `lastSync` is not set by a push while the device has never pulled
(unless the cloud was empty), so a fresh push does not end first-sync
protection.

**Generic `folders` and theme rows (`FolderSyncScope`).** The generic
payload mirrors theme rows for builds without `theme_folders`. Theme sync
owns and merges those rows, and `FolderSyncStore.applyAll` never writes them.
Whole-hash three-way decisions therefore saw any theme folder edit as an
edit on both sides and raised a "Folders" conflict between two fixed
devices (three PR #47 tests failed this way during development). For the
`folders` entry only, when the whole-hash decision would skip, pull or
conflict, the engine re-decides on a **scope hash**: the rows the generic
apply writes (same ownership and membership rule as `applyAll`), plus preset
folders. The base's scope is remembered in a small local-only prefs memo
(`gz_sync_folder_scopes_v1`, full payload hash → scope hash, 16 entries).
If the base scope is unknown (first sync after upgrade, memo lost), the
whole-hash decision stands: a conflict, never a silent loss. Nothing new is
uploaded.

**User feedback.** `pushEntities` returns `SyncPushResult(uploaded,
needsPull)`. `SyncService.cloudNewerCount` holds the last push's skip count
(manual or automatic) and is cleared by a pull or wipe. The sync sheet's
status line shows "N items changed in the cloud and were not uploaded.
Download first." after a manual push, and also when the sheet is opened
after a quiet automatic push. English and Russian plural strings
(`sync_result_needs_pull`). Automatic push shows nothing else.

## 3 · Compatibility with merged PR #47

Kept unchanged: `_isMergeOnly` (usage stats, theme folders) keep their
two-way push and are skipped by both pull loops; the theme folders entry keeps
its own content-hash push decision and blocked/newer-format handling; held
keys (theme file + generic `folders`) keep the cloud entry and the previous
local entry; `_uploadedThemeFoldersHash` still fixes the manifest hash;
journal, revalidation, ownership, repair untouched. `reconciliation_state`
keeps its two-way push (merged before the build). No change to
`FolderSyncStore`, `ThemeFolderSyncStore` or their files.

Test changes to PR #47's suite, each with a reason in the code:

- `three devices: an old build in between overwrites nothing`: the harness's
  "old build" runs the current engine, which now keeps other devices'
  manifest entries. The test now drops the `theme_folders` entry itself, the
  way a real older engine does, so it still covers that recovery.
- New group `stale-sync PR-1, generic folders` (7 tests): both mandatory
  held-lorebook cases with full recovery and convergence; theme-only edits on
  two devices raise no conflict (pull-first and push-first); missing base
  scope → explicit conflict, "local" converges; concurrent lorebook folders →
  explicit conflict, both choices converge with no repeat.

Other existing tests changed:

- `sync_lifecycle_test.dart`, 2 tests: they wrote the current local state as
  the synced manifest by hand before pushing, which no production path does
  (only the engine writes the manifest). Removed those two setup lines; the
  assertions are unchanged.
- `k8/chat_data/sync_test.dart`: the fake service gets `cloudNewerCount`;
  2 new sheet tests.

## 4 · Older builds (unchanged risk, release note needed)

A pre-fix build can still overwrite the cloud with a stale or empty copy. A
fixed device then sees that copy as a cloud change: if it had its own unsynced
edit, it gets a conflict instead of silent loss; if it had none, it pulls the
damaged copy (it cannot tell it from a real edit). **Release note: update
every device; until then pull before push.** A `minReaderFormat` gate remains
the optional hardening from the investigation.

## 5 · Remaining limitations

- **Collections are still whole-file.** Different edits inside one
  lorebooks / API presets / prompt presets / folders / plugins / settings
  payload on two devices are an explicit conflict; "keep local" or "keep
  cloud" drops the other side's items (PR-3).
- **First sync with real local data** is now an explicit conflict per
  differing entry (§ 10). Either choice keeps one whole side of a
  collection; the union is PR-3.
- **Deletions** still do not propagate for per-ID entities (5d, 5e), and a
  pending local deletion is overridden by a pull (PR-2). New here: a deletion
  never removes a cloud copy edited elsewhere since the base.
- **Clock skew** can cause one extra conflict for a remote-only edit when a
  base was written with a skewed newer timestamp (upgrade guard, above). No
  loss.
- **Edit landing between manifest build and upload** (generic entries): the
  manifest lists the older hash while the file holds the newer content. Self
  healing (the next push re-uploads; peers converge). Since § 10 a peer's
  push over such a file is held while it has a fingerprint for the base.
- **Concurrent pushes** within the same second can still interleave manifest
  writes (no conditional upload). Unchanged.
- The folder scope memo is per device in the app; in the PR #47 mixed-build
  test harness all devices share one prefs store, so the memo is shared
  there. Outcomes are the same (the memo maps content to its scope); the
  "memo missing" path has its own test.

## 6 · Evidence

Windows, Flutter 3.44.9, `--no-pub`. Generated code produced in this worktree
(`build_runner`, `easy_localization:generate`); `.env` copied from the PR #47
worktree; `pubspec.lock` pub-get drift **not committed**.

**Before (base `1b79d6be`, engine change stashed):** investigation
`stale_sync_repro_test.dart` + Codex `review_limits_test.dart` →
**19 failed**: REPRO 1a, 1b, 1c, 1d, 1f, 1g, 2a, 2b, 2c, 3a, 3b, 3d, 4 ×2,
5c, 5d, 5e and both "held lorebook survives pull" cases; 7 CONTROL and the 2
newer-format cases passed.

**After, same two files:** 4 failed, exactly the out-of-scope ones: 3a, 3b
(PR-3: they assert a merge without conflict; PR-1 gives an explicit
conflict instead, now asserted) and 5d, 5e (PR-2). Both held-lorebook
cases pass. Both diagnostic files were then removed (not committed); their
PR-1 cases are ported.

**Permanent tests added:**

| File | Tests | Covers |
| --- | --- | --- |
| `test/k9/stale_sync_harness.dart` | — | ported harness; `push` returns `SyncPushResult`; per-row resolution; legacy-manifest and manifest inspection helpers |
| `test/k9/stale_sync_pr1_test.dart` | 47 + 3 skipped | 1a–1g, 2a–2c, 3a (conflict + both choices × per-row/all, converge, no repeat), 3b, 3c, 3d, 4 ×2, 5a–5c, 6a–6c; fresh install, first-sync state, equal timestamps, clock skew ±1 h, interrupted push after partial upload, local-only edit kept, cloud-only entries kept, skipped base kept, delete vs remote edit, character choices × 2 paths through push/pull/full sync, API keys (upload when cloud unmoved, never over newer cloud, stripped copy no conflict/no upload), K8/K9 upgrades (legacy base asked again, normal edit, never-synced entry). Skipped with reason: PR-3 merge, PR-2 5d/5e |
| `test/cloud_sync/sync_push_plan_test.dart` | 15 | full decision tables, timestamps ignored, guard, scoped decisions |
| `test/cloud_sync/folder_sync_scope_test.dart` | 6 | theme rows out of scope, bounced vs real lorebook row, order independence, memo bound/damage |
| `test/cloud_sync/theme_folder_mixed_sync_test.dart` | +7 | § 3 |
| `test/k8/chat_data/sync_test.dart` | +2 | sheet message after manual push and after quiet auto push |

**Commands** (one at a time):

| Command | Result |
| --- | --- |
| `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | exit 0, 16 findings = existing baseline, none in changed files |
| `flutter test --no-pub test/k9 test/cloud_sync test/sync_lifecycle_test.dart test/sync_preset_images_test.dart test/folder_sync_store_test.dart test/folder_repo_test.dart test/k8/chat_data/sync_test.dart test/k8/foundation/theme_organization_test.dart test/usage_stats_ledger_test.dart test/backup_importer_test.dart` | 354 passed, 3 skipped, 0 failed |
| `flutter test --no-pub --exclude-tags db-migration` | 5,408 passed, 97 skipped, 0 failed (4 m 29 s) |
| `git diff --check` | clean |

Re-run of the investigation file and Codex's diagnostic file on the final
code (copied in, run, removed): 24 passed, 4 failed (3a, 3b, 5d, 5e only).

Mutation checks (each fix disabled in turn; `stale_sync_pr1_test`,
`theme_folder_mixed_sync_test`, `sync_lifecycle_test`; unmodified 171 passed):

| Disabled | Failures |
| --- | --- |
| three-way push (back to "upload whenever hashes differ") | 26 |
| upgrade guard | 8 |
| generic folders scope | 6 (both held-lorebook cases, both theme-only cases, 2 PR #47 tests) |
| pull keeps bases of kept/conflicted entries | 14 |
| push keeps previous base for skipped entries | 7 |

Not run: migration suite (no schema change), WebView render suite (no asset
change under `assets/chat_webview`), real devices, real cloud accounts, CI.

## 7 · Changed files

- `lib/features/cloud_sync/services/sync_push_plan.dart` (new): pure
  decisions, `SyncPushResult`.
- `lib/features/cloud_sync/services/folder_sync_scope.dart` (new): generic
  folders scope hash and memo; empty-scope hash (§ 10).
- `lib/features/cloud_sync/services/sync_payload_digests.dart` (new, § 10):
  local-only fingerprints of synced cloud files.
- `lib/features/cloud_sync/services/sync_engine.dart`: push loop and
  manifests, pull loops, `_finalizePull` kept bases, `resolveConflict`
  touches only its entry, folder scope helpers.
- `lib/features/cloud_sync/services/sync_service.dart`: `cloudNewerCount`.
- `lib/features/cloud_sync/services/sync_controller.dart`,
  `lib/features/cloud_sync/widgets/sync_sheet.dart`: status line.
- `assets/translations/en.json`, `ru.json`: `sync_result_needs_pull`.
- Tests listed in § 6; `test/sync_lifecycle_test.dart` (2 setups).
- This handoff.

## 8 · PR-2 and PR-3 follow-up cases (not started)

PR-2, durable tombstones:

- 5d: character deleted on A; B pulls; B must lose it.
- 5e: same; B full-syncs; A pulls; A must not get it back.
- A pending local deletion must survive a pull when the cloud copy is
  unchanged since the base (today the pull restores it).
- Edit vs delete: today the edit wins silently on the deleting device
  (PR-1 keeps the cloud copy); PR-2 should decide whether to ask.

PR-3, item-level merge (base snapshot per collection):

- 3a/3b: different lorebooks added on two devices merge with no conflict
  (skipped test in `stale_sync_pr1_test.dart`).
- Same for API presets, prompt presets, plugins (zips: never delete one the
  merged list holds), settings keys in `local_storage`, generic folders.
- First sync with real local collection content: union instead of hydrate.

## 9 · Restart for Codex review

1. `git -C C:\Users\rathore\.codex\worktrees\k9b-stale-push\Glaze-R log --oneline -3`
   (two commits on `1b79d6be`: PR-1, then the review corrections).
2. Generated files exist in the worktree; if regenerating:
   `dart run build_runner build --delete-conflicting-outputs`, then
   `dart run easy_localization:generate -S assets/translations -s en.json -f keys -o locale_keys.g.dart`.
   Leave `pubspec.lock` drift uncommitted.
3. Read in this order: `sync_push_plan.dart` (tables), `sync_engine.dart`
   `pushEntities` and the two pull loops, `_finalizePull`,
   `resolveConflict`, then `folder_sync_scope.dart` and the scope helpers at
   the end of the engine.
4. Run `test/k9/stale_sync_pr1_test.dart` (groups 10–12 are the review
   blockers), then the focused list in § 10.
5. Points worth a second opinion: the upgrade guard (§ 2), the folder scope
   memo instead of a manifest field, deletion kept when the cloud copy was
   edited, `lastSync` rule; from § 10: what counts as "holds data", the
   fingerprint check's "own copy" exception, and its download cost.
6. Publishing (push, PR) needs the user's OK.

## 10 · Review corrections (Codex review of `b9a5c8cf`)

Codex's verdict was "fix before merging": 371 tests passed, and five new
probes reproduced three blockers. The probes were
`review_pr1_test.dart` and `review_older_test.dart`, in Codex's temp
checkout. **Before the fix, all 5 failed on `b9a5c8cf`.** They were copied
into this worktree, run, ported, then removed.

### Blocker 1 · First sync discarded local data

**Root cause.** When an entry had no base, the pull fell back to the old
rules:

- On a first sync (`lastSync` 0), the engine took the cloud copy
  unconditionally.
- Otherwise it fell back to the timestamp rule.

So a device that had never synced lost its own lorebook LB (lorebooks are one
whole-file collection) and its edited character X, with no conflict. This
happened in both pull and full sync, whether X was dated now or an hour
earlier.

**Decision.** With no base, nothing can tell which side is newer, and
timestamps are not trusted for it. So a local copy that **holds data** is
never replaced unasked: `SyncPushPlan.pull(localHoldsData: true)` returns a
conflict unless the two copies are equal (hash or semantic). An empty local
copy still takes the cloud's, so a normal empty installation hydrates as
before. "Holds data" is decided by `_holdsLocalDataWithoutBase`:

| Entry | Holds data when |
| --- | --- |
| collections (lorebooks, API presets, prompt presets, UI themes, plugins, trackers) | any item |
| `folders` | any generic or preset folder outside theme rows (the empty `FolderSyncScope` hash) |
| `local_storage` | global or Studio regex scripts present; other device preferences hydrate as before |
| per-ID entities (character, chat, persona, studio preset or config, …) | the entity exists |
| `reconciliation_state` | never (it is merged) |

A device's unrelated entities (other IDs) still sync with no conflict.

**On the same rule, a cloud tombstone** over a local copy this device never
synced is now a conflict instead of a silent deletion. The two lifecycle
tombstone tests now set up the realistic base: the device synced the entity
before another device deleted it. A new lifecycle test covers the no-base
case.

**Cost.** One local read per entry that has no base and exists locally.
Entries the device lacks are pulled without a read.

### Blocker 2 · Deletion without a common base

**Root cause.** `SyncPushPlan.delete` deleted the cloud file when there was no
base ("as before"). So a device that had never synced X could delete
another device's X.

**Decision.** A deletion needs a usable base whose hash equals the cloud
entry's. With no base, or a changed cloud copy, the cloud copy is kept, the
push counts it as "needs pull", and the next pull brings X back.
Deleting a version this device synced still deletes it (new control test).
Durable tombstones remain PR-2.

### Blocker 3 · Interrupted manifest publication

**Root cause.** A push uploads the entry files first and the manifest last.
If the manifest upload fails, the cloud file holds A's new content (LA), but
the manifest still lists the old hash. Device B's base has that old hash, so
B saw "cloud unchanged" and uploaded its own copy over LA.

**Options considered:**

| Option | Rejected or chosen because |
| --- | --- |
| Recompute manifest hashes from the cloud file | Rejected: hashes are type-specific (normalization, singleton wrappers, memory-book hash, `acceptedLocalHashes`), so it is fragile across types and builds |
| A sync hash inside every payload, or a "push in progress" marker file | Rejected: cloud format change; a stale marker blocks entries until its device returns |
| Upload the manifest first | Rejected: other devices would then read files that do not exist yet |
| **Local fingerprints of synced files** | **Chosen:** no cloud format change, works without the interrupted device coming back |

**Decision.** `SyncPayloadDigests` (new, prefs key
`gz_sync_payload_digests_v1`, local only, never uploaded) records the
fingerprint of every file this device uploaded or applied. A fingerprint is
the SHA-256 of the decoded JSON, truncated to 32 hex characters. Each record
is tied to the manifest hash listed at the time, so a stale record never
decides anything.

- **When records are written.** A push records them only after its manifest
  upload succeeds; a pull records them when it finalizes. "Keep cloud"
  records the applied file. "Keep local" forgets the record, because the
  declined file may be one no record describes.
- **When the file is checked.** `_cloudFileIsBase` runs before an upload
  replaces a cloud copy the manifest calls unchanged (push), and before a
  pull keeps a local edit over such a copy (pull). It downloads the cloud
  file and compares it with the recorded fingerprint.
- **If the file differs:**
  - Push: the entry is skipped as diverged and counted as "needs pull".
  - Pull: the entry becomes a conflict.
- **Exceptions:**
  - The cloud file already equals this device's own copy (its own interrupted
    push): the upload goes ahead, and the retry publishes it.
  - No record (synced by an older build or before this change), no file, or
    an unreadable file: behaves as before.
  - Merge-only aggregates, reconciliation state and theme folders are never
    checked, because they are folded in from the file itself.

**Recovery, retry, published hashes:**

- **A retries first.** The retry publishes. B's later push is then a normal
  divergence and conflict.
- **B pushes first.** B holds its lorebooks and LA stays. B's pull asks.
  - "Keep cloud" applies LA. A's retry then publishes, and all devices
    converge with no repeat.
  - "Keep local" replaces LA on purpose. A's retry then holds and asks
    instead of overwriting.
- **A device with no local edit** only pulls, and gets LA once it is
  published.
- **A pull-first device** with edits elsewhere pushes those as usual. Only the
  unpublished entry asks.
- **Published hashes:** a device that pulls everything ends with exactly the
  hashes in the cloud manifest, and its next push uploads nothing and skips
  nothing.

**Cost.**

- One extra download per entry whose cloud copy a push would replace, and per
  locally edited entry a pull keeps, while a fingerprint exists. A full sync
  of one edited chat downloads that chat twice more.
- Unchanged entries and newly created ones cost nothing.
- Storage is about 90 bytes per synced entry in prefs. Records are pruned to
  the entries the device's manifest holds after each push.

**Remaining limits.**

- Protection starts once a device has synced an entry with this build.
- A file replaced under an unchanged manifest by an **older** build is not
  detected unless this device holds a fingerprint for the base.
- Concurrent pushes at the same moment are still not locked.

### Tests

These were ported from the probes and extended. All are permanent, and they
pass with the fix.

| File | Added |
| --- | --- |
| `test/k9/stale_sync_pr1_test.dart` | group 10 (blocker 1): pull and full sync × local copy dated now or an hour earlier; both choices converge; settings hydrate but own regex scripts ask; empty install hydrates; unrelated local entities sync. Group 11 (blocker 2): unsynced device cannot delete; synced device still deletes. Group 12 (blocker 3): no overwrite; pull asks and "cloud" converges with the retry; "local" then the retry asks; retry first then normal conflict; pull-only device; pull-first device; published hashes match pulled state. 18 tests |
| `test/cloud_sync/sync_payload_digests_test.dart` (new) | 4: recall tied to the manifest hash; round-trip fingerprint; forget and retain; damaged store |
| `test/cloud_sync/sync_push_plan_test.dart` | delete without base keeps the cloud copy; no-base pull is a conflict whatever the timestamps, empty hydrates |
| `test/sync_lifecycle_test.dart` | tombstone over a never-synced copy is a conflict; 2 tombstone tests given a real base; studio preset deletion test no longer rewrites the manifest by hand before the deleting push (the push now needs the real base) |

Mutation checks run on `stale_sync_pr1_test`, `test/cloud_sync` and
`sync_lifecycle_test`. Each fix was disabled in turn, and the files were
restored and checked with `cmp`.

| Disabled | Failures |
| --- | --- |
| no-base pull hydrates again (decision module) | 9 |
| holds-data check always "empty" (engine) | 8 |
| holds-data check always "data" (would break hydration) | 72 |
| deletion without base allowed | 2 |
| cloud file check always passes | 4 |

**Commands** (on the corrected tree):

| Command | Result |
| --- | --- |
| `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | exit 0, the same 16 baseline findings, none in changed files |
| `flutter test --no-pub test/k9 test/cloud_sync test/k8 test/sync_lifecycle_test.dart test/sync_conflict_layout_test.dart test/sync_serialization_test.dart test/folder_sync_store_test.dart test/sync_port_architecture_test.dart test/sync_chat_refresh_test.dart test/sync_preset_refresh_test.dart test/sync_preset_images_test.dart test/sync_session_consistency_repo_test.dart` | 429 passed, 3 skipped, 0 failed |
| `flutter test --no-pub --exclude-tags db-migration` | 5,431 passed, 97 skipped, 0 failed (5 m 10 s) |
| `git diff --check` | clean |

All PR #47 tests pass unchanged by this correction:
`theme_folder_mixed_sync_test`, including both held-lorebook cases, the
API-key cases and the conflict-resolution groups.

**Not run:** the migration suite (no schema change), the WebView suite,
real devices, real cloud accounts, CI.
