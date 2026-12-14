# Glaze-R upstream implementation plan

**U1a · Chat editing and copy** is tracked in [Glaze-R #36](https://github.com/RafiHDW/Glaze-R/pull/36). Confirm the squash commit on origin/main before checking it off in the next tracking update. U1b needs separate authorization. K7 landed in [Glaze-R #33](https://github.com/RafiHDW/Glaze-R/pull/33) and [#34](https://github.com/RafiHDW/Glaze-R/pull/34). Pause K8 until U1–U4 are complete. K9 remains the Android and Windows release review.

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

- [ ] **U1a · #897 → #901, #906.** Test long multiline edits with the Android keyboard open, moving the caret in both directions, cancel and save. Check stable scroll, full editor height and native K7 controls. Copy a regex-rendered message and a plain message. Compare clipboard text with stored source including whitespace.
- [ ] **U1b · #900, #908.** Test tight and generous context budgets with overlapping memory and visible history. Preserve recent turns, avoid duplicate memory and check inspector totals. Exercise Unicode property escapes with and without the u flag in both scripts and lore keys.
- [ ] **U1c · #905, #923.** Test Chub success, restricted access, cancelled sign-in and unrelated failures. Use sanitized Janitor fixtures for legacy system lore, leading user context, both and neither. Preserve actual user prose and prevent duplicate entries. Keep K5 Browse navigation.
- [ ] **U1d · #920 after U1a.** Test immediate edit display on long chats, delayed and failed writes, a second edit, immediate generation and switching chats. Confirm rollback and visible errors without overwriting newer edits. Reopen to check persistence.

### U2 · Plugins

- [ ] **U2a · #898 → #899.** Import a file, accept or decline Hub notices, retry offline and check duplicate imports. A notice must leave installation and permission changes subject to explicit confirmation.
- [ ] **U2b · #910, #907, #909, #917 → #922 (replaces #918).** Test CSS files and backgrounds, same-page event delivery exactly once, absent and custom payloads, safe insets and fractional widths. Check ordinary panels and fullscreen panels. Preserve sandbox boundaries and isolation between plugins.

### U3 · Prompt compatibility

- [ ] **U3a · #914 includes #911.** Port macro behavior without Studio dependencies. Test chat and global variable isolation, assignments, fallback operators, nesting, ordinary if and #if whitespace. Verify previews cannot repeat writes and existing presets still render.
- [ ] **U3b · #912 after U3a.** Reconcile shared generation code. Test context roles, ordering after history, invalid positions, limits, denied capabilities and disabled plugins. Check final payload and inspector against U1b budgets. Replace removed extension test fixtures with focused plugin tests.

### U4 · Sync and character names

- [ ] **U4a · #904.** Preserve Glaze-R #11 time tracking. Test migration from older manifests, two devices, repeated sync, reinstall, interrupted sync and conflict recovery. Verify totals and device filters without double counting or losing local history. Use disposable data.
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

| Field | Current state |
|---|---|
| Batch and owner | U1a only · Codex |
| Branch, worktree, base and PR | `codex/u1a-chat` · `u1a/Glaze-R` · base `2b280577` (#35) · [Glaze-R #36](https://github.com/RafiHDW/Glaze-R/pull/36) |
| Completed and local changes | Ported #897 then #901 in chat_bridge_controller.js, textarea_caret.js and chrome/index.js. chat_screen.dart sends keyboard visibility with native controls. #906 uses the editor source. chat_message_mapper.dart and think_tags.dart preserve outer whitespace while filtering reasoning. Added edit_keyboard_height and message_copy_source specs and updated webview_assets and display_regex_edit_source tests. Code committed in `096ea715`. No pending app changes. |
| Local verification | Four upstream cases failed before porting. All 12 focused Chromium cases and all 355 WebView cases passed (npm ci, npx playwright install chromium, npm test). 228 focused Flutter tests passed. flutter analyze with CI flags reported 17 nonfatal findings. git diff --check passed. |
| Windows host and CI | Full flutter test hit two backup_secrets_test teardown failures (Windows file lock, errno 32), reproduced on unmodified 2b280577. See [Glaze-R #36](https://github.com/RafiHDW/Glaze-R/pull/36) for final suite totals and [latest CI](https://github.com/RafiHDW/Glaze-R/pull/36/checks). |
| Device checks | No Android device connected. Interactive Windows app and OS clipboard untested. Hot restart before checking multiline edits, caret movement both ways, save, cancel and exact copied whitespace on device. |
| Next action | Verify #36 against origin/main. If open, resume the branch and check CI before squash merge. If merged, reconcile U1a in both documents on the next authorized batch. |

### U1d handoff (Antigravity)

| Field | Current state |
|---|---|
| Batch and owner | U1d only · Antigravity |
| Branch, worktree, base and PR | `feat/u1d-instant-message-edits` · `Glaze-R-worktrees/u1d-instant-message-edits` · base `3ab9344f` (#36) · [Glaze-R #39](https://github.com/RafiHDW/Glaze-R/pull/39) (draft) |
| Changed files | `lib/features/chat/controllers/chat_message_ops_controller.dart`, `lib/features/chat/chat_session_service.dart`, `assets/translations/en.json`, `assets/translations/ru.json`, `test/chat_message_edit_outcome_test.dart`, `docs/UPSTREAM_SYNC.md`, `docs/plans/GLAZE_R_UPSTREAM.md` |
| Completed and adaptations | Ported `hydall/Glaze` #920 (`8ab0ff96`): optimistic edit paint + immediate editor close, queued durable commit on `ChatSessionWriteQueue`, post-regex session/index guard, safe rollback with visible error toast (`error_edit_message_failed`), and Glaze-R cache-safe rollback (`ChatSessionService.restoreCacheIfSame`) across session switches. Added 18 deterministic regression tests. Code committed in `5c0c1b72`. |
| Local verification | `test/chat_message_edit_outcome_test.dart` 18/18 passed; focused U1a/chat Flutter tests 254/254 passed; `agent_ops_localization_contract_test.dart` 1/1 passed after generating `locale_keys.g.dart`; `flutter analyze --no-fatal-infos --no-fatal-warnings` 0 errors (17 pre-existing nonfatal findings); full `flutter test` 5,018 passed, 93 skipped, with only the 2 known Windows `backup_secrets_test.dart` file-lock teardown failures (`errno 32`); WebView Playwright suite 355/355 passed (`npm ci`, `npx playwright install chromium`, `npm test`); `git diff --check` passed. |
| CI and blockers | Waiting for CI on [Glaze-R #39](https://github.com/RafiHDW/Glaze-R/pull/39) and merge gate: do not merge until both U1b and U1c are merged into `origin/main`. |
| Device checks | Android device and interactive Windows app manual checks untested in this environment. |
| Next action | Monitor CI on #39 and merge status of U1b and U1c; once both merge into `origin/main`, incorporate `origin/main`, re-verify (including U1a regressions), wait for green CI, mark #39 ready and squash-merge. |

When resuming, replace these values with the agent, branch, checkout location or worktree name, base SHA, PR link, changed files, pending edits, commands and outcomes, failures and one concrete next step. Keep machine-specific secrets out of the public record.
