# K8 combined PR draft

Not opened. Publish only on explicit instruction, as one draft PR from
`codex/k8-integration` against `RafiHDW/Glaze-R:main`.

## Title

feat(k8): redesign editors, chat tools, data screens and More

## Body

K8 brings the editors, the chat tools and the data screens onto the warm
amber AMOLED design, groups More, and adds theme organization, plugin access
review and safer draft handling. Three workstreams (A foundation and app
surfaces, B editors, C chat and data) were built on one shared foundation and
integrated locally into this single branch, together with
Antigravity's visual fixes from an independent visual audit.

## Shell, settings and More (A)

- Group More into sections and share one destination and settings search
  (`more_groups.dart`, `menu_search_index.dart`); API opens the existing Setup
  form, Tools stays in the sidebar.
- Organize saved themes in a library opened from Appearance and More search:
  import without activating, folders (new `FolderDomain.theme`), search,
  filters, manual order, export and confirmed delete. Built-ins stay
  protected and the active custom theme survives palette navigation.
- Palette previews, provider sections, prompt reset confirmation, onboarding
  review, log filters, glossary ranking, credits for upstream authors (#915).
- Start-up prompts run one after another on the root navigator: onboarding,
  then the crash report offer, then the plugin access review, then update
  checks (`_startupPrompts` in `lib/app.dart`).
- The automatic cloud push reads the user's saved message threshold instead
  of a fixed 5 (`notifySyncMessageGenerated`).

## Editors (B)

- Character editor in four tabs; a new character has an explicit Save and a
  discard question, an existing one autosaves and flushes its last debounced
  snapshot on close.
- Gallery viewer with confirmed delete; folder and variation sheets on theme
  tokens.
- Personas, presets, lorebooks (#902 without vectors) and regex get header
  search, filtered Select all and confirmed batch delete; lorebooks get a
  book settings level.
- The API key field masks again when the connection changes; reduced motion
  is honored in API settings.

## Chat and data (C)

- Prompt inspector, tokenizer, requests timeline and coverage redesigned; the
  coverage deep link opens the next request on its coverage block.
- Summaries, memory books and their settings, quick replies, statistics,
  backup (restore review) and cloud sync (conflicts section) redesigned.
- Plugins (#913): access review for newly found permissions and hosts, which
  arrive switched off; registry writes are queued so two quick switches
  cannot undo each other; review records and grants stay out of backups and
  sync.

## Visual fixes (Antigravity)

- Standardize switches on `GlazeSwitch` (third-party providers, script rows,
  parameter toggles, Janitor context sources); `GlazeSwitch` gains an optional
  `materialTapTargetSize`.
- Theme library on desktop: an add button in the header instead of the
  floating button, and a compact selection bar in place of the controls row;
  the custom font toggle uses `MenuSwitchItem` on a glass surface.
- Chat layout picker, lorebook connection badges, log warnings, coverage
  verdicts and login errors use theme tokens or light/dark-aware colors
  instead of raw Material colors, for light-mode contrast.
- Lorebook connections sheet: long lorebook names wrap instead of
  overflowing, and the scope chips wrap on narrow screens.
- Regression tests in `test/k8/visual_fixes_test.dart`.

## Integration fixes

- Desktop sheet windows: the close button leaves the window from any inner
  level again (an open request in the inspector, a glossary article) instead
  of stepping back one level, and still asks a dirty editor first through the
  sheet's `confirmDismiss`, the same check a fling down uses
  (`GlazeSheetCloseGuard` in `glaze_sheet.dart`).
- Character drafts are flushed through a keep-alive notifier on disposal;
  two Windows backup tests read their ZIP fixture into memory so no file
  handle outlives teardown.
- K8 chat and data tests wait (bounded, 10 s) for a tap target that real IO
  renders, instead of a fixed settle budget that a loaded run could outlast.

## Unchanged by design

Generation, the WebView chat bridge and assets, the DB schema, the plugin
sandbox and the sync and backup engines.

## Verification

Run locally on Windows with Flutter 3.44.9, one command at a time:

- `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`: exit 0,
  16 nonfatal findings, none in a changed file.
- `flutter test --no-pub --exclude-tags db-migration`: 5,216 passed,
  94 skipped, including the four new visual regression tests.
- `flutter test test/db_migration_test.dart --tags db-migration`: 78 passed.
- `npm test` in `test/webview_js`: 384 Chromium tests passed.
- `git diff --check`: clean.
- New regression test `close leaves an inner level and asks a dirty editor
  first` fails before the sheet close fix and passes after.
- Earlier sandboxed runs reported two inspector cases as incomplete. The
  tester process ended mid-test (Flutter on Windows hides tester exit codes);
  it did not reproduce in any run outside the sandbox. Details in
  `docs/plans/k8/VERIFICATION.md`.

Not run: physical Android, an interactive Windows session, real provider or
cloud-account logins, live update installation, GitHub CI.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
