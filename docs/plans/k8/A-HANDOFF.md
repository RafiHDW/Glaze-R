# K8 Agent A · foundation ready

**B and C branch from 0da759a7faa4d4323c2ab04c14e57ecb2fcc833b.** This file is recorded in a following documentation commit. Use the pinned foundation even if A advances. No push required on the same machine.

Base fd735b52, upstream f84e68de, branch codex/k8-foundation, worktree k8-a/Glaze-R. Read DESIGN.md, OWNERSHIP.md and VERIFICATION.md in this folder. The untracked Komikku roadmap remains in the original working directory. Reviewed local Flutter references are in the Agent A worktree under build/k8-foundation.

Foundation includes grouped More, shared destination and settings search, direct diagnostics access, live summaries, palette previews, accessible selection actions, editorFloating and confirmDismiss on GlazeListScreen, explicit Save and discard helpers, localized text, regression fixtures, and corrected U4b status. No production data, routes or WebView assets were migrated.

Verification commands and baseline caveats are recorded in VERIFICATION.md. Final analysis with CI flags returned the same 17 nonfatal findings as baseline. Focused tests passed, git diff --check passed. Full baseline has two Windows teardown locks. Physical Android, interactive Windows, integrated tests and CI remain pending. No pending foundation edits or B/C prerequisites.

Next A action is theme organization (#903). Inspect folder sync and unknown-domain fallback before introducing the theme domain. Continue app settings, provider and onboarding workflows, diagnostics, glossary, credits (#915), shared requests and C's startup review hook. B owns remaining #902, C owns #913. Preserve all protected behavior in OWNERSHIP.md. No publishing or merging to main without authorization.

## A checkpoint after ace90052

Resumed k8-a on codex/k8-foundation. B 45ec4189 and C c747bbe8 report complete, clean. Origin main still fd735b52, PRs 1–45 merged. Adapted #903 to a saved library from Appearance and More search, without Studio or the upstream empty catalog. Import does not activate the theme. The folder adapter preserves raw domains. Added #915 credits and upstream portrait. Six foundation tests passed with previews at all three sizes including opening and searching My Themes. PNGs local only. Next finish settings, onboarding and utilities, review both branches and integrate locally. Device and integrated gates pending.

## A checkpoint after b32c9a5f

Phone settings index, provider sections, prompt reset confirmation and exact whitespace, onboarding review, log filters and glossary ranking in place. First focused run 169 passed, 5 skipped, 2 failures (duplicate Material You summary, Logs row no longer last). Fixed both and reran affected files, 38 passed and 3 skipped. Reviewed local B and C diffs by domain and checked both merge bases 0da759a7. C replaces delete-all drafts with select all and confirmed batch delete. Follow up on whitespace draft detection, window close, startup ordering (actual owner app.dart), #913 settlement and localization. Origin refreshed once at fd735b52. Next create codex/k8-integration locally from this checkout and merge B 45ec4189 and C c747bbe8. No publication.

## Integrated checkpoint after e51bb55d

A 6aa70dcb, B 45ec4189 and C c747bbe8 are ancestors of the local integration branch in k8-a. No main merge required. B/C worktrees untouched. Merged all 226 C strings and eight B strings per language, changed C fixtures to load production translations and verified key parity. Added local plugin settlement and startup sequencing, sheet guards, automatic sync threshold, theme window, localized editor actions and narrow tab sizing.

Initial combined test/k8 run passed 89 and failed three on localized button names and an offscreen phone row. Updated the finders. The 31-test focused rerun including backup secrets and the sync threshold passed. The Windows lock was a test ZIP stream kept open for deferred reads. Reading the small test fixture into memory closed it before teardown. Production backup code unchanged by that fix. Chromium 384 passed and migrations 78 passed. The Android SDK reports no connected devices. Integrated full test and final analysis follow. No live credentials, publication or K9.

## Candidate checkpoint after 779f0526

First integrated Flutter run with migrations excluded had 5,202 passes, 94 skips, two assertions and five editor cases marked incomplete. A concurrent Flutter invocation encountered a Windows native-assets lock. The corrected memory assertion checks preserved whitespace, and the provider test scrolls its shortcut into view. Character disposal queues the exact narrative draft using the keep-alive notifier instead of accessing a disposed ref. All 30 cases from the three affected files passed together, including immediate editor teardown. Both new theme organization tests passed. A clean full run on this candidate is warranted because of the incomplete editor file. Run Flutter commands one at a time. Windows setup analysis clean, setup tests 29 passed, launcher and packer compiled with local MSVC Debug, triage tests 47 passed. Check VERIFICATION.md for final results.
