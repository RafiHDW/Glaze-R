# K9B · Stale-sync PR-1 (stale-push guard, three-way decisions) — handoff

Updated 16 December 2026. **Read §§ 12–13 for current recovery behavior and
local verification.** Sections 10 and 11 record earlier review rounds.
Publication remains separate from this local work.

| | |
| --- | --- |
| Worktree | `C:\Users\rathore\.codex\worktrees\k9b-stale-push\Glaze-R` |
| Branch | `codex/k9b-stale-push-guard` (local only, not pushed, no PR) |
| Base | `origin/main` = `1b79d6be3cb23c068ea37fe18a2446440e2f5d2d` (fetched and verified before editing; main had not moved) |
| Commits | `b9a5c8cf` (PR-1), `a423bc07` (review round 1, § 10), `acfe4d06` (§ 11), and the local recovery correction (§ 12, see `git log --oneline -4`) |
| Source | investigation `codex/k9b-stale-sync` @ `f582234a` (read, ported selectively, not merged); merged PR #47 handoff `docs/plans/k9/K9B-P1-1-HANDOFF.md` |

Not in this change: PR-2 (durable deletion tombstones), PR-3 (item-level
merge of collection singletons), `pureBlack`, changes to the main manifest
format, schema changes, new dependencies, UI redesign.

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
| Pull kept a local edit to a listed item | previous base kept |
| Pull found an unpublished local item absent from the cloud | no base recorded |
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
- `lib/features/cloud_sync/services/sync_publication.dart` (new, § 11):
  write-ahead notices of pushes and the reconciled view of the cloud. It
  replaces `sync_payload_digests.dart` from § 10, which was removed.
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

1. `git -C C:\Users\rathore\.codex\worktrees\k9b-stale-push\Glaze-R log --oneline -4`
   (four local commits on `1b79d6be` through review round 3).
2. Generated files exist in the worktree; if regenerating:
   `dart run build_runner build --delete-conflicting-outputs`, then
   `dart run easy_localization:generate -S assets/translations -s en.json -f keys -o locale_keys.g.dart`.
   Leave `pubspec.lock` drift uncommitted.
3. Read in this order: `sync_push_plan.dart` (tables), `sync_engine.dart`
   `pushEntities` and the two pull loops, `_finalizePull`,
   `resolveConflict`, then `folder_sync_scope.dart` and the scope helpers at
   the end of the engine.
4. Run `test/k9/stale_sync_pr1_test.dart` (groups 10–14 are the review
   blockers), then the focused list in § 11.
5. Points worth a second opinion: the upgrade guard (§ 2), the folder scope
   memo instead of a manifest field, deletion kept when the cloud copy was
   edited, `lastSync` rule; from § 10: what counts as "holds data"; from
   § 11: the notice design, the one-hour cleanup rule, refusing changes when
   notices cannot be listed, and the "own stopped push" base rule.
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

> **Superseded by § 11.** The per-device fingerprint memo described here
> protected only devices that happened to hold a record, so it was replaced
> by write-ahead notices. The root cause and the round-1 tests (group 12)
> still apply and still pass.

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

## 11 · Review round 2 (Codex review of `a423bc07`)

Codex's verdict was "fix before merging". All five round-1 reproductions
passed, and 451 tests passed independently. Five new probes failed
(`review_round2_test.dart`, `round2.log` in Codex's temp checkout). **All 5
failed on `a423bc07`.** They were copied into this worktree, run, ported, and
removed.

### Root cause (shared by all five)

A push that stops after its file uploads, but before its manifest upload,
leaves files the manifest does not describe. The round-1 guard checked a file
only when the device held a fingerprint of the base, and only on the plain
"upload over unchanged" path. Every other path trusted the listed manifest:

| Path | What went wrong |
| --- | --- |
| Deletion of a synced entry | removed A's unpublished edit of X |
| Local removal (`dropAbsent`) | unlisted A's unpublished X |
| "Equal" reached without any transfer | no fingerprint, so the push overwrote LA |
| Turning on API keys | the forced re-upload (equal path) overwrote PA |
| Same-ID new entity | no manifest entry, so the push overwrote A's new file |

A device-local record cannot fix this: a device that has none (fresh,
upgraded, equal-without-transfer) has no evidence either way. Treating
"unknown" as "unsafe" would block every upgraded device forever.

### Decision: write-ahead notices

All of this is in `sync_publication.dart` and the engine.

**What a push does now:**

1. Reads the manifest, then lists `pending/` and reads every notice. A notice
   is a small JSON file per push:
   `pending/<deviceId>-<createdAt>.json`.
2. Rebuilds the cloud view (`SyncPublicationView.reconcile`, oldest notice
   first):
   - An announced upload whose file's fingerprint matches **replaces the
     listed entry**.
   - An announced deletion whose file is gone **unlists it**.
   - Anything else leaves the listed entry: the change never happened, or was
     overwritten since.
3. Runs every existing decision on that view: three-way upload, delete,
   `dropAbsent`, the forced API-key upload, missing-file repair and held
   keys. Because all of them read the same view, none needs its own check.
4. Before touching any file, uploads its own notice. The notice lists every
   upload and deletion it will make, with the fingerprint of each uploaded
   payload (SHA-256 of the JSON, 32 hex characters).
5. Uploads the files. If an entry's content changed after it was announced,
   it is not uploaded. Its cloud entry and base stay as they were, and the
   next push sends it.
6. Uploads the manifest. That manifest starts from the view, so it also
   publishes other devices' verified changes.
7. Deletes its own notice and its earlier one, if any. Other devices' notices
   are deleted only when older than an hour.

**Pulls** read the same view, so they apply what the files really hold.

**Not announced:** merge-only aggregates, reconciliation state and theme
folders. Every reader folds those in from the file itself, so nothing is
lost.

### Why this design

- **Every destructive change** (upload, forced upload, deletion, unlisting)
  reads one view built from facts in the cloud. Nothing depends on what a
  device remembers.
- **Recovery needs no particular device.** Any new-build device that pushes
  publishes the stopped push. The stopped device's own retry also publishes
  it.
- **No deadlock.** A notice only adds facts. A notice nobody can verify
  leaves the listed entry, which is the old behaviour. Old notices are
  removed after a successful push.
- **Cloud format.** The `pending/` folder is new and additive. The manifest
  and entry files are unchanged, and older builds ignore the folder.

### Edge cases and choices

| Case | Behaviour |
| --- | --- |
| The `pending/` listing fails (provider error) | A push that would change nothing completes as before (the existing "listFolder throws" test). A push that would change something throws `SyncPublicationUnknownException` before touching anything, and the next sync retries. A pull carries on with the listed manifest (a pull never changes cloud data) |
| A notice or announced file cannot be downloaded (not "not found") | Push: stops. Pull: that notice or file is skipped |
| A damaged notice, or one from a newer format | Ignored (no protection from it; documented) |
| The stopped device itself | Its verified changes become its bases, so its retry or later edits publish without asking about itself. "Own" needs the device ID **and** the notice time it recorded locally before uploading the notice. A copied app data folder shares the ID but cannot hijack the other copy's push (tested) |
| A copied device ID | One file per push (ID + time), so copies never overwrite or delete each other's notices (tested) |
| Empty cloud | The first push writes a notice, then files, then the manifest, then removes the notice |
| API keys | A notice holds a truncated SHA-256 of the payload, never key text |
| Cleanup age | One hour. A younger notice may belong to a push still uploading. Removing one early would be safe for the cloud data (the published manifest lists every verified change), but it could hide a push still in flight. Notices that are never cleaned cost reads only, never correctness |

**Cost per sync:**

- **Push:**
  - one folder listing;
  - when it changes something, one notice upload, one notice delete, and one
    extra local read per announced entry (for the fingerprint).
- **Pull:** one folder listing.
- **Only while notices exist:** one download per notice, plus one per
  announced file.

There are no per-entry downloads in normal operation, unlike round 1, and no
per-device records in prefs (the round-1 memo was removed).

### Unavoidable limits

- **Older builds** neither write nor read notices. An older build's stopped
  push is still undetectable, and an older build can still overwrite. The
  release note is unchanged: update every device.
- **Concurrency.** Two pushes at the same moment still race on the manifest
  (no conditional upload on these providers). Notices make the files
  recoverable, but a later manifest can still unlist a younger concurrent
  change until the next push republishes it from the notice.
- **Binary assets.** Avatars, galleries, preset images and plugin zips go up
  with their entry but are not fingerprinted.
- **Interrupted deletion.** An announced deletion whose file is gone is
  applied like a published deletion. A device holding an unchanged copy may
  still re-upload it (durable tombstones are PR-2).

### Tests

The five probes are now permanent, extended, and all pass.

| File | Added |
| --- | --- |
| `test/k9/stale_sync_pr1_test.dart` group 13 (12 tests) | deletion; local removal; equal without transfer; API keys turned on; same-ID new character (asked about); another device publishes the stopped push, and a manifest-only reader then sees it; the stopped device retries with later edits; copied device ID neither hijacks nor removes the other's notice; notice lifecycle (kept by a failed push, kept while young, removed when old, none after normal pushes); unlistable notices change nothing, then the next push goes ahead; content changed after the announcement is held and sent next time; empty-cloud initialisation leaves no notice |
| `test/cloud_sync/sync_publication_test.dart` (new, 7) | reconcile rules (match, mismatch, deletion only when gone, entry absent or no manifest, the matching notice wins); round-trip and rejection of damaged or newer notices; fingerprint round-trip |
| `test/k9/stale_sync_harness.dart` | listing failures and an after-upload hook |
| removed | `sync_payload_digests.dart` and its test (superseded) |

All round-1 groups (10–12) and every PR #47 test pass unchanged.

Mutation checks were run on `stale_sync_pr1_test`, `test/cloud_sync` and
`sync_lifecycle_test`. Unmodified: 277 passed. Each fix was disabled in turn,
and the files were restored and checked with `cmp`.

| Disabled | Failures |
| --- | --- |
| notices ignored | 16 |
| announced-content check | 1 |
| refusal when notices cannot be listed | 1 |
| own stopped push as base | 1 |
| "own" by device ID alone | 1 |
| one notice file per device instead of per push | 1 |
| own notice not removed | 4 |

**Commands** (on the corrected tree):

| Command | Result |
| --- | --- |
| `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | exit 0, the same 16 baseline findings, none in changed files |
| focused list (as in § 10) | 444 passed, 3 skipped, 0 failed |
| `flutter test --no-pub --exclude-tags db-migration` | 5,446 passed, 97 skipped, 0 failed (3 m 39 s) |
| `git diff --check` | clean |

**Not run:** the migration suite, the WebView suite, real devices, real
cloud providers (listing and "not found" behaviour of Google Drive and
Dropbox is assumed from the adapters' existing use), CI.

## 12 · Review round 3 on `acfe4d06`

All four independent probes failed again on the unmodified engine in this
worktree. The original tests used a shared fake cloud and separate device
preferences. Group 14 in `test/k9/stale_sync_recovery_test.dart` keeps those
cases and extends them. This section supersedes the corresponding rules
in § 11.

### What changed

1. **Retry ownership.** Each notice path includes the device ID, time and a
   random suffix. The device saves outstanding paths in preferences before
   uploading. Reconciliation records the matching path for each entry.
   Both push and pull adopt only entries from those exact paths for this
   device. This works before the first local manifest and across multiple
   failed pushes. Cleanup removes those paths after publication. The
   one-hour rule for other devices still applies. A timestamp left by the
   earlier build alone cannot establish ownership, so a later edit may
   require a conflict choice on upgrade.
2. **Unreadable cloud state.** A listed notice that disappears, cannot be
   read, fails validation or uses an unsupported version stops both push
   and pull. The same applies to unreadable announced JSON. A confirmed
   missing entry file still participates in deletion recovery. A failed
   folder listing allows only a no-op push, which writes no manifest.
   New notices include a checksum of the changes. Older notices without
   it still receive structural validation. The checksum detects accidental
   corruption and provides no authentication.
3. **API presets.** Notices record the inclusion switch for the upload.
   Recovery checks the file fingerprint, recomputes the manifest hash
   from the items and detects nonempty API or embedding keys even for
   older notices. Only a completed upload replaces the recovered flag.
   The notice contains hashes and metadata. Recovery errors omit provider
   text and JSON fragments that could contain credentials.
4. **Payload changes.** The engine checks the planned hash against the
   local payload using the existing type-specific normalization. Repairs
   and explicit API-key mode overrides publish the actual payload hash.
   Chat uploads cost one additional batched metadata read per push with
   chats. Missing or changed data at announcement or upload keeps the
   previous cloud entry and local base, including absence. Skipped tasks
   do not increase the upload count. The persona avatar fixture now
   supplies the same image store to the builder and engine as production.

### Recovery and limits

Retry on an updated build with a working connection. If a notice or file
remains unreadable, back up the cloud folder and restore the damaged file
from provider history where available. Preserve pending notices until the
unpublished files have been recovered. A valid retry resumes automatically.
A provider without recoverable history may require manual reconciliation.

The older-client, concurrent-writer and binary-asset limits in § 11 remain.
PR-2 still owns durable deletions and PR-3 still owns collection union.
No real provider, device, migration, WebView JavaScript suite or CI run
was used for this correction.

### Local verification

Group 14 exercises copied IDs, repeated interrupted writes, an interrupted
first push, both conflict choices, a newer edit during resolution, damaged
and unsupported notices, failed downloads, recovery after repair, both API
modes and skipped uploads, legacy embedding keys, disappearing characters
and changes between planning and announcement. Publication unit tests also
cover same-millisecond paths and loss of one change from a valid notice.

| Check | Result |
| --- | --- |
| Original round-3 probes on `acfe4d06` | 4 failed out of 4, matching the independent log |
| `flutter test --no-pub test/k9/stale_sync_pr1_test.dart test/cloud_sync/sync_publication_test.dart` | 100 passed, 3 skipped |
| Focused list from § 10, including temporary copies of the 17 theme-folder and 14 stale-sync review probes | 491 passed, 3 skipped in 44 seconds. All seven temporary test files removed after the run |
| `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | Exit 0, 16 existing findings outside changed files |
| `flutter test --no-pub --exclude-tags db-migration -r expanded` | 5,462 passed, 97 skipped in 3 minutes 26 seconds, permanent tests only |
| `git diff --check` | Clean |

The formatter reports the same two pre-existing hunks in
`test/sync_lifecycle_test.dart` as on `acfe4d06`. Both are outside the
fixture changes and were left alone. The existing `pubspec.lock` drift
remains unstaged.

## 13 · Finish review of `e14ad300`

Two regression tests failed before the fixes. A pull could mark an
unpublished local character as synced. A later cloud upload with the same
ID then replaced the character without a conflict. Pull now records no
base for unpublished items. A failed manifest download could also leave a
pull working from pending notices alone. Both directions now stop on an
unreadable manifest or missing entries map. A confirmed missing file still
allows recovery of an interrupted first push.

`SyncPublicationStore` owns manifest reads, notices and retry ownership.
It prepares the pending directory before listing it so the first pull
works with older libraries on providers that reject missing directories.
The directory test uses a fake provider. Live Dropbox and Google Drive
behavior remains unverified.

Run both `test/k9/stale_sync_pr1_test.dart` and
`test/k9/stale_sync_recovery_test.dart` for the complete stale-sync suite.
Groups 12–14 now live in the recovery file.

Local verification on Windows used the existing dependency resolution
with `--no-pub`. The focused sync run passed 308 tests with 3 skips.
A fresh full run passed 5,465 tests with 97 skips in 3 minutes 30 seconds.
All 78 migration tests and 384 WebView tests passed separately. Analysis
reported 16 existing findings outside the changed files and no errors.
The full rerun supersedes an earlier run started before the pending
directory change, which failed the new directory test.
