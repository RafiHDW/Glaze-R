# Glaze-R upstream implementation plan

**U1, U2, U3 and U4a are merged.** U3b landed in [Glaze-R #43](https://github.com/RafiHDW/Glaze-R/pull/43) (`3600b2f0`) and U4a landed in [Glaze-R #45](https://github.com/RafiHDW/Glaze-R/pull/45) (`c51ad52e`). U4b is tracked in [Glaze-R #44](https://github.com/RafiHDW/Glaze-R/pull/44). K7 landed in [Glaze-R #33](https://github.com/RafiHDW/Glaze-R/pull/33) and [#34](https://github.com/RafiHDW/Glaze-R/pull/34). Pause K8 until U1–U4 are complete. K9 remains the Android and Windows release review.

The [sync log](../UPSTREAM_SYNC.md) maps every source PR to its merged commit and fork status. Numbers below refer to hydall/Glaze unless labeled Glaze-R. Each checkbox is a proposed Glaze-R PR. Check it after confirming the merge. Keep the active branch and evidence in the handoff below.

## Resume in Codex, Claude Code or Antigravity

> Read AGENTS.md, CLAUDE.md, docs/WORKFLOW.md, docs/plans/GLAZE_R_UPSTREAM.md and docs/UPSTREAM_SYNC.md. Check Git worktrees, local changes and Glaze-R PRs. Resume the active task or start the first unfinished authorized batch. Preserve existing work. Verify the batch, update both documents and leave the next action before switching agents.

1. Run `git status -sb`, `git worktree list`, `git remote -v`, `git fetch origin main` and `git fetch upstream main`. If upstream is missing, add it with `git remote add upstream https://github.com/hydall/Glaze.git`.
2. Run `gh pr list -R RafiHDW/Glaze-R --state all --limit 50`. Inspect the relevant PR with `gh pr view <number> -R RafiHDW/Glaze-R` and compare with origin/main. A checked box, green checks or a closed PR alone cannot establish a merge.
3. Resume an existing branch in its worktree. If interrupted without notes, inspect staged, unstaged and untracked files, recent commits and the PR diff first. If a draft exists, continue it. For new work branch from fresh origin/main. Avoid parallel edits to one batch.
4. Inspect each source with `git diff <sha>~1 <sha>`. Port selected changes and tests with attribution. For merge commits such as #899, #900 and #904 use the first-parent diff or `git cherry-pick -x -m 1 <sha>`. For ordinary commits use `git cherry-pick -x <sha>` when appropriate. Adapt conflicting code manually. Never merge upstream/main wholesale.
5. Target **RafiHDW/Glaze-R:main** for every PR, following the fork-specific rule in [CLAUDE.md](../../CLAUDE.md) over inherited upstream examples. Link sources, describe deviations and report verification. Preserve squash merges and green CI. A handoff grants no additional publishing or merge authority.

## Progress and acceptance checks

The 15 Port rows applied together in a temporary index against `8e8d045d`. This only checked patch compatibility. Recheck each smaller batch against its actual base. Bring over relevant upstream regression tests and add fork-specific coverage for each behavior below.

### U1 · Chat, prompts and imports

- [x] **U1a · #897 → #901, #906.** Test long multiline edits with the Android keyboard open, moving the caret in both directions, cancel and save. Check stable scroll, full editor height and native K7 controls. Copy a regex-rendered message and a plain message. Compare clipboard text with stored source including whitespace.
- [x] **U1b · #900, #908.** Test tight and generous context budgets with overlapping memory and visible history. Preserve recent turns, avoid duplicate memory and check inspector totals. Exercise Unicode property escapes with and without the u flag in both scripts and lore keys.
- [x] **U1c · #905, #923.** Test Chub success, restricted access, cancelled sign-in and unrelated failures. Use sanitized Janitor fixtures for legacy system lore, leading user context, both and neither. Preserve actual user prose and prevent duplicate entries. Keep K5 Browse navigation.
- [x] **U1d · #920 after U1a.** Test immediate edit display on long chats, delayed and failed writes, a second edit, immediate generation and switching chats. Confirm rollback and visible errors without overwriting newer edits. Reopen to check persistence.

### U2 · Plugins

- [x] **U2a · #898 → #899.** Import a file, accept or decline Hub notices, retry offline and check duplicate imports. A notice must leave installation and permission changes subject to explicit confirmation.
- [x] **U2b · #910, #907, #909, #917 → #922 (replaces #918).** Test CSS files and backgrounds, same-page event delivery exactly once, absent and custom payloads, safe insets and fractional widths. Check ordinary panels and fullscreen panels. Preserve sandbox boundaries and isolation between plugins.

### U3 · Prompt compatibility

- [x] **U3a · #914 includes #911.** Port macro behavior without Studio dependencies. Test chat and global variable isolation, assignments, fallback operators, nesting, ordinary if and #if whitespace. Verify previews cannot repeat writes and existing presets still render.
- [x] **U3b · #912 after U3a.** Reconcile shared generation code. Test context roles, ordering after history, invalid positions, limits, denied capabilities and disabled plugins. Check final payload and inspector against U1b budgets. Replace removed extension test fixtures with focused plugin tests.

### U4 · Sync and character names

- [x] **U4a · #904.** Preserve Glaze-R #11 time tracking. Test migration from older manifests, two devices, repeated sync, reinstall, interrupted sync and conflict recovery. Verify totals and device filters without double counting or losing local history. Use disposable data.
- [ ] **U4b · #919.** Keep K3 grid and K4 single-page profile. Test short, long, unbroken and multilingual names at large text sizes on narrow and wide layouts. Check accessible full names, overflow and reduced motion. Keep portrait colors and existing actions.

## Fork safeguards and verification

- Keep Glaze-R identity, update channels, disabled upstream publishing workflows, Android navigation and Windows rail with recent chats. Preserve themes, optional character colors, native chat controls, drafts and imported layouts.
- Keep removed features out, including image generation, embeddings, Studio, ExtBlocks, translator and built-in AI tools. Preserve explicit saves, discard prompts, plugin consent and atomic writes. Keep credentials and real chat data out of commits.
- Follow [setup and generation instructions](../../CONTRIBUTING.md). For each code PR run focused tests, `flutter analyze`, `flutter test` and the WebView suite. In `test/webview_js` run `npm ci`, `npx playwright install chromium` and `npm test`. Check `git diff --check` and CI on the latest push.
- Record local, CI, Android and Windows results separately. Mark unavailable checks as untested with the reason. Chromium fixtures cannot establish native keyboard, clipboard or device behavior. Hot restart after WebView asset changes.

## Return to K8

Carry forward #902 for lorebook settings, search and selection without vectors, #903 for theme organization, #913 for host disclosure with explicit permission review, and #915 for upstream credits alongside fork branding. Verify each against the redesigned settings, import and save flows. Keep K9 for fresh and upgraded profiles on Android and Windows. The separate Komikku roadmap may exist only in the original checkout.

## Active handoff

Update this block at meaningful checkpoints, especially before switching tools. Keep it in the active branch. Uncommitted work stays in its original worktree. For another machine, push a checkpoint when authorized and record its branch and PR. Reconcile merged work in the next batch.

### U3b handoff (Codex)

- `codex/u3b-plugin-context` in `u3b/Glaze-R` from `1f5cd5cd07d6c940b155bc186bf76e67739625e9`. [Glaze-R #43](https://github.com/RafiHDW/Glaze-R/pull/43).
- Verified GitHub MERGED and ancestry on fetched RafiHDW/Glaze-R main for #41 plugin compatibility (`feat/u2b-plugin-compatibility`, `e50ba2cd`), #40 Hub notices (`codex/u2a-plugin-hub`, `1564c6bd`) and #42 macros (`feat/u3a-macro-compatibility`, `1f5cd5cd`).
- Adapted [pusyagirrrl's #912](https://github.com/hydall/Glaze/pull/912) at `839c0f7f`. Each successful handler gets eight contexts. Recheck generation permission, page ownership and chat lifetime. Use request-local depth-zero blocks even for empty history and preset-free requests.
- Changed `plugin_sdk.js`, `plugin_host.js`, `plugin_hooks.dart`, `plugin_chat_runtime.dart`, `prompt_build_providers.dart`, `stream_generation_service.dart`, `prompt_payload_builder.dart`, `fallback_prompt_builder.dart`, `plugin_chat_runtime_test.dart`, `plugin_prompt_context_test.dart`, `memory_history_window_fit_test.dart`, `plugin_add_context.spec.js`, ARCHITECTURE and both trackers.
- 175 focused Flutter tests and three focused Chromium tests passed. Analysis passed with 17 existing findings. Windows reproduced the two backup teardown locks on unchanged `1f5cd5cd` and the branch. The memory draft hint missed its translation during the full run and passed separately on base. See [#43](https://github.com/RafiHDW/Glaze-R/pull/43) for final local results and [checks](https://github.com/RafiHDW/Glaze-R/pull/43/checks) for CI. No dependency blockers. Physical Android, interactive Windows and live model calls untested. Hot restart after changing WebView assets.
- Status: Merged in [Glaze-R #43](https://github.com/RafiHDW/Glaze-R/pull/43) at `3600b2f0` on `origin/main`.

### U2a handoff · Codex

- Branch `codex/u2a-plugin-hub` in `u2a/Glaze-R` from `13f085aedaac62567d5aa3e949d0ad2ca1de35ae`.
- [Glaze-R #40](https://github.com/RafiHDW/Glaze-R/pull/40) ports #898 then #899 with attribution. The Hub sheet names the listed publisher. Explicit declines survive same-author file updates. Offline lookups and dismissals leave the next confirmed import eligible. Stale answers cannot follow a replacement.
- Changed files under `lib/features/plugins/` are `models/installed_plugin.dart`, `providers/plugin_library_provider.dart`, `services/plugin_store.dart`, `screens/plugins_screen.dart` and `screens/plugin_hub_link_offer.dart`. Also changed `assets/translations/{en,ru}.json`, `test/plugins/plugin_hub_{link_offer,choice}_test.dart` and both upstream trackers.
- Local checks passed for all 139 plugin tests, analysis with CI flags (17 existing findings), all 355 WebView tests after npm ci and Playwright Chromium installation, and git diff --check. Full Windows Flutter run (5,064 passed, 94 skipped) reproduced both backup_secrets_test teardown locks (errno 32), also seen before the port on the unchanged app. The first complete Linux run caught a localization race in the new widget test. It now waits for the localized host before using its widget reference. See [Glaze-R #40](https://github.com/RafiHDW/Glaze-R/pull/40) for final totals and [CI results](https://github.com/RafiHDW/Glaze-R/pull/40/checks).
- Device checks pending. No Android device connected. Interactive Windows file picker and live Hub were not tested. Automated checks used temporary packages, a simulated Hub and phone and desktop widget layouts.
- Integrated origin/main at `e50ba2cd` after #41 landed. Only the sync table conflicted. U3a remains independent.
- Status: Merged in [Glaze-R #40](https://github.com/RafiHDW/Glaze-R/pull/40) at `1564c6bd` on `origin/main`.

## Completed U1 handoffs

U1a merged in [Glaze-R #36](https://github.com/RafiHDW/Glaze-R/pull/36) at `3ab9344f`. All five GitHub checks passed on each U1 PR. Device checks below remain open.

### U1b · Memory and Unicode

| Field | Current state |
|---|---|
| Batch and owner | U1b only · Codex |
| Branch, worktree, base and PR | `codex/u1b-prompts` · `u1b/Glaze-R` · base `3ab9344f` (#36) · [Glaze-R #37](https://github.com/RafiHDW/Glaze-R/pull/37) |
| Completed and local changes | `7c9f5247` ports #900 in prompt_builder and #908 in regex_service and glaze_matcher. Added memory_history_window_fit and expanded regex_service and lorebook_regex_key tests. Kept inspector Copy by omitting unrelated JSON sharing and translations. No pending code edits. |
| Local verification | 142 focused Flutter tests passed, including tight and generous budgets, fully visible and partially visible sources, exact recent turns, inspector counts against provider messages and Unicode with and without u. All 355 WebView cases passed (npm ci, npx playwright install chromium, npm test). flutter analyze with CI flags matched the 17 nonfatal baseline findings. git diff --check passed. |
| Windows host and CI | Full flutter test reproduced both backup_secrets_test cleanup failures (file lock, errno 32) seen on unmodified `3ab9344f`. See [Glaze-R #37](https://github.com/RafiHDW/Glaze-R/pull/37) for final totals and [latest checks](https://github.com/RafiHDW/Glaze-R/pull/37/checks). |
| Device checks | No Android device connected. Interactive Windows app and live provider requests untested. U1a keyboard and clipboard checks still pending. |
| Status | Merged in Glaze-R #37 at `d9a1473c` on origin/main. |

### U1c handoff · Claude Code

| Field | Current state |
|---|---|
| Batch and owner | U1c only · Claude Code |
| Branch, worktree, base and PR | `feat/u1c-imports` · `.claude/worktrees/u1c-imports` in the original checkout · base `3ab9344f` (#36), then merged `d9a1473c` (#37, U1b) and `4950b849` (#39, U1d) · [Glaze-R #38](https://github.com/RafiHDW/Glaze-R/pull/38) |
| Completed and local changes | Cherry-picked #905 and #923 with `-x`. #905: chub_provider.dart, chub_login_sheet.dart, catalog_detail_launcher.dart, en.json and ru.json. The notice is adapted to the K5 card sheet (`_CardPlaceholder` with `LibraryMessage`, upstream's `_ErrorView` is gone here) and that placeholder now scrolls when text outgrows it. #923: janitor_separate.dart, janitor_extractor.dart, janitor_lore_budget.dart and janitor_webview_proxy.dart, unchanged from upstream. Added chub_access_flow_test.dart, two review images, and cases in chub_access_restricted_test.dart and janitor_separate_test.dart. fake_chat_page.dart can now answer page scripts. No pending app changes. |
| Local verification | On the tree with U1b merged in: flutter analyze with CI flags reported 17 nonfatal findings, as on the base. 273 focused catalog, Chub, Janitor, Browse and U1b tests, 78 database migration tests and all 355 WebView cases passed. Full flutter test on the Windows host had 4,961 passes, 94 skips and two backup_secrets_test teardown failures (Windows file lock, errno 32), reproduced on unmodified 3ab9344f. git diff --check passed. See #38 for totals after U1d was merged in. |
| CI | [Latest checks](https://github.com/RafiHDW/Glaze-R/pull/38/checks) |
| Device checks | No Android device and no interactive Windows app test. Outstanding: Chub sign-in and age verification on the real site in a restricted region, and a live Janitor closed-lorebook extraction. |
| Known, not changed | The Chub sign-in sheet's header overflows at 320 px with doubled text. It did so before this batch. |
| Status | Merged in Glaze-R #38 at `13f085ae` on origin/main. |

### U1d handoff (Antigravity)

| Field | Current state |
|---|---|
| Batch and owner | U1d only · Antigravity |
| Branch, worktree, base and PR | `feat/u1d-instant-message-edits` · `Glaze-R-worktrees/u1d-instant-message-edits` · base `3ab9344f` (#36) · [Glaze-R #39](https://github.com/RafiHDW/Glaze-R/pull/39) |
| Changed files | `lib/features/chat/controllers/chat_message_ops_controller.dart`, `lib/features/chat/chat_session_service.dart`, `assets/translations/en.json`, `assets/translations/ru.json`, `test/chat_message_edit_outcome_test.dart`, `docs/UPSTREAM_SYNC.md`, `docs/plans/GLAZE_R_UPSTREAM.md` |
| Completed and adaptations | Ported `hydall/Glaze` #920 (`8ab0ff96`): optimistic edit paint + immediate editor close, queued durable commit on `ChatSessionWriteQueue`, post-regex session/index guard, safe rollback with visible error toast (`error_edit_message_failed`), and Glaze-R cache-safe rollback (`ChatSessionService.restoreCacheIfSame`) across session switches. Added 18 deterministic regression tests. Code committed in `5c0c1b72`. |
| Local verification | `test/chat_message_edit_outcome_test.dart` 18/18 passed; focused U1a/chat Flutter tests 254/254 passed; `agent_ops_localization_contract_test.dart` 1/1 passed after generating `locale_keys.g.dart`; `flutter analyze --no-fatal-infos --no-fatal-warnings` 0 errors (17 pre-existing nonfatal findings); full `flutter test` 5,018 passed, 93 skipped, with only the 2 known Windows `backup_secrets_test.dart` file-lock teardown failures (`errno 32`); WebView Playwright suite 355/355 passed (`npm ci`, `npx playwright install chromium`, `npm test`); `git diff --check` passed. |
| CI | [All checks passed](https://github.com/RafiHDW/Glaze-R/pull/39/checks). |
| Device checks | Android device and interactive Windows app manual checks untested in this environment. |
| Status | Merged in Glaze-R #39 at `4950b849` on origin/main. |

### U2b handoff · Claude Code

| Field | Current state |
|---|---|
| Batch and owner | U2b only · Claude Code |
| Branch, worktree, base and PR | `feat/u2b-plugin-compatibility` · `.claude/worktrees/u2b-plugins` in the original checkout · base `13f085ae` (#38) · [Glaze-R #41](https://github.com/RafiHDW/Glaze-R/pull/41) |
| Changed files | `assets/chat_webview/plugins/plugin_host.js`, `plugin_sdk.js` and `compat/tavo_compat.js`; `test/webview_js/harness/plugins.html`, `specs/plugins.spec.js`, `specs/plugin_files_in_css.spec.js`, `specs/plugin_compatibility.spec.js`; `docs/ARCHITECTURE.md` and both tracking documents |
| Completed and adaptations | Cherry-picked #910, #907, #909, #917 and #922 with `-x`, unchanged. #918 is covered by #922. One adaptation: the Tavo layer reshapes only the names the SDK delivers as app events, so a plugin's own `generation:mine` keeps its payload too. Insets come from the `layout` message of the native chat screen. Sandboxes, frame policies and permissions unchanged. |
| Local verification | On base `13f085ae`: flutter analyze with CI flags reported 17 nonfatal findings, as on the base. Full flutter test on the Windows host had 5053 passes, 94 skips and 2 failures, both the known backup_secrets_test teardown file lock (errno 32), reproduced on the unmodified base. All 378 WebView cases passed (npm ci, npx playwright install chromium, npm test), 23 of them new. The fork cases that cover each port fail on the base assets. git diff --check passed. |
| CI | [Latest checks](https://github.com/RafiHDW/Glaze-R/pull/41/checks) |
| Device checks | Chromium fixtures only. Outstanding: Android WebView (status bar, keyboard, a fractional-width phone), Windows WebView2, iOS, and a real Tavo plugin such as PUSYA SOCIAL. |
| Status | Merged in Glaze-R #41 at `e50ba2cd` on origin/main. |

### U3a handoff (Antigravity)

| Field | Current state |
|---|---|
| Batch and owner | U3a only · Antigravity |
| Branch, worktree, base and PR | `feat/u3a-macro-compatibility` · `Glaze-R-worktrees/u3a-macro-compatibility` · base `13f085ae` (#38), merged `origin/main` through `1564c6bd` (#40 U2a + #41 U2b) · [Glaze-R #42](https://github.com/RafiHDW/Glaze-R/pull/42) |
| Changed files | `lib/core/llm/{macro_engine,variable_macros,st_variable_ops,st_macros,st_macro_values_builder,macro_limits,prompt_builder,fallback_prompt_builder,prompt_worker_codec}.dart`, `lib/core/llm/prompt/prompt_result.dart`, `lib/features/chat/{chat_screen,bridge/bridge_handlers,bridge/chat_bridge_controller,bridge/chat_message_mapper,services/stream_generation_service,services/saved_message_writer,services/continuation_message_merger,widgets/chat_webview_callbacks,widgets/chat_webview_surface,widgets/chat_webview_widget,widgets/webview_callbacks,widgets/macro_limit_sheet}.dart`, `assets/chat_webview/{bridge/interaction_dispatch.js,renderer/message_renderer.js,styles.css}`, `assets/translations/{en,ru}.json`, `docs/{ARCHITECTURE,THEME_LAYOUTS,UPSTREAM_SYNC,plans/GLAZE_R_UPSTREAM}.md`, `test/{variable_macros,st_variable_macros,st_macros,macro_limits,u3a_macro_compatibility}_test.dart`, `test/characterization/{bridge_selection_edit_swipe,webview_callback_contract}_test.dart`, `test/webview_js/specs/macro_limit_chip.spec.js` |
| Completed and adaptations | Adapted `hydall/Glaze` #914 (`66705786`, includes #911) in `69447382`: ported ST variable shorthand/operators, variable macros, `{{if}}`/`{{#if}}` whitespace handling, utility/chat/card/model/time macros, `MacroLimits` caps, and the "Macro limit reached" chip/sheet. Excluded `lib/core/llm/studio/studio_context_preparer.dart` and Studio branches in `stream_generation_service.dart` (Studio removed in Glaze-R). Added 11 Glaze-R-specific tests in `test/u3a_macro_compatibility_test.dart`. Reconciled U2a (#40, `1564c6bd`) and U2b (#41, `e50ba2cd`) after merging `origin/main`. |
| Local verification | Post-merge focused U3a/U2a/macro/prompt/bridge/localization tests: 194/194 passed; `flutter analyze --no-fatal-infos --no-fatal-warnings`: 0 errors (17 pre-existing nonfatal baseline findings); pre-merge full `flutter test` (Windows host): 5,113 passed, 94 skipped, 2 failed (only the 2 known Windows `backup_secrets_test.dart` teardown file-lock failures, `errno 32`); WebView Playwright suite: 381/381 passed (including U2b and U3a specs); `git diff --check` passed. |
| Merge | GitHub confirmed #42 merged at `1f5cd5cd` on `origin/main`. |
| Device checks | Android device testing, interactive Windows app testing, and live paid model requests untested in this environment. |

### U4a handoff · Claude Code

| Field | Current state |
|---|---|
| Batch and owner | U4a only · Claude Code |
| Branch, worktree, base and PR | `feat/u4a-usage-sync` · `Glaze-R-worktrees/u4a-usage-sync` · base `1f5cd5cd` (#42), then merged `3600b2f0` (#43, U3b) · [Glaze-R #45](https://github.com/RafiHDW/Glaze-R/pull/45) |
| Changed files | `lib/core/services/{usage_stats_ledger,model_usage_service}.dart`, `lib/core/services/backup/{backup_exporter,flutter_backup_importer}.dart`, `lib/features/chat/widgets/{chat_stats_sheet,chat_stats_device_picker,session_lifecycle_tracker}.dart`, `lib/features/cloud_sync/sync_models.dart`, `lib/features/cloud_sync/services/{sync_engine,sync_manifest}.dart`, `lib/features/cloud_sync/services/gdrive/{gdrive_files,gdrive_folders}.dart`, `assets/translations/{en,ru}.json`, `docs/ARCHITECTURE.md`, both trackers, `test/{usage_stats_ledger,sync_lifecycle,backup_importer,gdrive_lookup,chat_stats_device_picker}_test.dart` |
| Completed and adaptations | Cherry-picked #904 (`6d8c74f6`) with `-x -m 1`, without the removed `info_block` case. Manifest 15 → 16. Fork changes: the cloud counters are read unless the local ones match, also when the manifest does not list them; an unreadable file stops the sync; a failed Google Drive lookup is an error, not a missing file; a `.glz` backup is merged into the slot of its device; the picker uses the UI kit and numbers repeated names by device id. |
| Local verification | With U3b merged in, flutter analyze with CI flags: 17 nonfatal findings, as on the base. Full flutter test on the Windows host: 5,168 passed, 94 skipped, 2 failed, both the known backup_secrets_test teardown locks (errno 32), reproduced on unmodified `1f5cd5cd`. WebView suite: 384 passed. git diff --check passed. |
| CI | [Latest checks](https://github.com/RafiHDW/Glaze-R/pull/45/checks) |
| Device checks | Outstanding: Android phone, interactive Windows app, and a real Dropbox or Google Drive account with two devices. |
| Status | Merged in [Glaze-R #45](https://github.com/RafiHDW/Glaze-R/pull/45) at `c51ad52e` on `origin/main`. |

### U4b handoff (Antigravity · Gemini 4 Neon)

| Field | Current state |
|---|---|
| Batch and owner | U4b only · Antigravity (Gemini 4 Neon) |
| Branch, worktree, base and PR | `feat/u4b-character-names` · `Glaze-R-worktrees/u4b-character-names` · base `1f5cd5cd` (#42), merged `origin/main` through `c51ad52e` (#43 U3b + #45 U4a) · [Glaze-R #44](https://github.com/RafiHDW/Glaze-R/pull/44) |
| Changed files | `lib/features/character_list/widgets/{fitted_card_name,hero_name_marquee,character_cover,detail_header}.dart`, `test/character_name_fit_test.dart`, `docs/UPSTREAM_SYNC.md`, `docs/plans/GLAZE_R_UPSTREAM.md` |
| Completed and adaptations | Adapted `hydall/Glaze` #919 (`65652ab9`) to Glaze-R's K3 cover grid (`CoverTitle`) and K4 single-page profile (`DetailHeader`) without restoring the old profile sheet. `FittedCardName` keeps short K3 names stable at 13px (`growFontSize` optional/off by default), shrinks long and unbroken space-delimited words in 0.5 steps down to 11px before ellipsizing, and lets CJK/Kana/Thai wrap naturally across 2 lines. `HeroNameMarquee` keeps 1–2 line names calm in `DetailHeader`, runs overflowing or unbroken words as a single-line horizontal ticker tape respecting LTR/RTL reading order, excludes the duplicate loop copy from semantics so full names are announced once, and disables forced animation without clipping under reduced motion or large text scale (`> 1.35x`). Preserved K7 portrait colors, existing actions, navigation, and typography. Reconciled U3b (#43, `3600b2f0`) and U4a (#45, `c51ad52e`) after merging `origin/main`. |
| Local verification | Pre-merge full `flutter test` (Windows host): 5,148 passed, 94 skipped, 3 failed (2 known Windows `backup_secrets_test.dart` teardown locks `errno 32` + 1 parallel-load `live_chat_generation_test.dart` that passed 1/1 isolated). Post-merge on combined `c51ad52e`: focused U4b/K3/K4/K7 tests (71/71 passed), `flutter analyze --no-fatal-infos --no-fatal-warnings` (0 errors, 17 pre-existing nonfatal findings), WebView Playwright suite (384/384 passed), and `git diff --check` passed. Rendered visual comparisons inspected on phone layouts. |
| CI and blockers | U3b (#43, `3600b2f0`) and U4a (#45, `c51ad52e`) verified merged on `origin/main`; waiting for green CI on the post-merge push of [Glaze-R #44](https://github.com/RafiHDW/Glaze-R/pull/44). |
| Device checks | Physical Android device and interactive Windows app visual/motion checks untested in this environment. |
| Next action | Wait for green CI on #44 after integrating `origin/main` (`c51ad52e`), mark #44 ready, squash-merge with matching head SHA, and verify the merge SHA on `origin/main`. |

When resuming, replace these values with the agent, branch, checkout location or worktree name, base SHA, PR link, changed files, pending edits, commands and outcomes, failures and one concrete next step. Keep machine-specific secrets out of the public record.
