# K8 verification

## Baseline on fd735b52

15 December 2026, Windows host with Flutter 3.44.9 and Dart 3.12.2. Used the example environment and no real credentials. Flutter pub get resolved seven transitive package versions differently from the repository lock. Kept the generated package configuration local and restored the repository lock without committing changes.

- Build runner and localization generation completed. Flutter analysis with CI flags found 17 nonfatal findings.
- Full `flutter test --reporter expanded` completed in 3m54s with 5,193 passed, 94 skipped, two failures. Both backup_secrets_test.dart keyless round trips failed in directory cleanup with Windows errno 32 on unchanged app code. This suite is red. Keep these failures visible and investigate any change to that signature.
- In test/webview_js ran npm ci, npx playwright install chromium and npm test. All 384 passed. No WebView edits in the foundation.

## Shared foundation

The 20-file focused Flutter run passed 152 tests with three opt-in golden skips. It covered navigation including notification routes, desktop layout, menu search and window chrome, theme persistence and slots, color picker, regex gestures and controls, lorebook and preset lists, desktop editor, settings security and reset, character library and history. More now has a horizontal text-field scrollable. The existing scroll regression selects the vertical list and keeps its 160-pixel restoration and reduced-motion re-tap checks.

The six foundation cases passed both in normal testing and with fixture rendering. Phone layouts use 320×640 and 412×840. The 1280×800 Windows layout simulates the Windows target in Flutter. The preview helper loads Flutter's Roboto for system text, including the Segoe UI alias. Actual device fonts may differ.

To regenerate local references in PowerShell with FLUTTER_ROOT pointing to the Flutter SDK, set `$env:K8_PREVIEWS='1'` and run `flutter test --update-goldens test/k8/foundation/foundation_test.dart`. Clear K8_PREVIEWS afterward. The generated PNGs under test/k8/foundation/previews are local review artifacts. A's initial copies are in build/k8-foundation inside the k8-a checkout. Do not commit reference PNGs.

## Original integration gates

B and C run focused tests per domain. Coordinate full Windows suites with A. A runs full analysis, full Flutter tests, dedicated tagged DB migration tests, complete Chromium suite and git diff --check on the integrated candidate. Only publish with authorization. Require all five GitHub checks on that head. Record real Android and interactive Windows results separately. Both are untested at this checkpoint. No K9 work.


## Combined candidate 8dddeb9d

The integration checkout is `C:\Users\rathore\.codex\worktrees\k8-a\Glaze-R`. The original fork base is `fd735b52`. All testing used local fixtures. The existing generated Drift and Freezed code was reused. Regenerated English localization keys with the CI generator. The seven local transitive dependency differences described above still apply. The tracked lockfile matches the base.

| Check | Local result |
| --- | --- |
| `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | Exit 0, 16 nonfatal findings. All are outside the changed files. |
| `flutter test --no-pub --exclude-tags db-migration --reporter expanded` | 5,209 passed, 94 skipped. The process returned failure because the last two inspector cases and their teardown did not complete. No assertion failed in this run. |
| `flutter test --no-pub --concurrency=1 --reporter expanded test/k8` | All 98 tests passed in 2m16s, including both inspector cases and teardown. No cases skipped. The cause of the incomplete run under parallel execution remains unconfirmed. |
| `flutter test --no-pub test/db_migration_test.dart --tags db-migration --reporter expanded` | 78 passed. |
| `npm test` under `test/webview_js` | 384 Chromium tests passed. |
| Windows setup | Analyzed and tested an isolated copy in `build/k8-setup` with the CI font. No analyzer findings, 29 tests passed. The CMake Debug build compiled both setup launcher and packer under MSVC. GitHub uses MinGW. |
| Bug triage | 47 Python unit tests passed in an isolated Python 3.12 environment. |
| Localization | All 226 C values per language checked against shipped JSON, eight B labels adopted. No missing literal translation calls found in changed Dart files. |
| Git | `git diff --check fd735b52...HEAD` clean. No tracked lockfile changes, generated screenshots or secrets. |

The first combined run caught a stale trimmed-memory expectation and a phone provider test that tapped beyond the horizontal viewport. That run also marked five editor tests incomplete. The corrected three-file run passed all 30 tests, including the new immediate-disposal regression on both platforms. Two additional theme tests cover imported order, combined filters and membership isolation. The two baseline keyless backup tests now pass. Their ZIP readers use in-memory bytes to avoid retaining a Windows file handle through teardown.

The full command remains red. All cases it flagged completed successfully in the serial K8 suite on the same candidate. Keep both results visible until CI runs. Logs in the local build directory include `k8-candidate.log`, `k8-candidate-analysis.log`, `k8-serialized.log`, `integration-migrations.log` and `integration-web.log`.

### Review evidence

The foundation and integrated phone and Windows previews are local Flutter renders, with synthetic accounts and an in-memory database. See `build/k8-foundation` and `build/k8-integrated`. The latter captures More, Appearance, themes, providers, selection, editor and discard states at 320, 412 and 1280 logical pixels. Other tested layouts include Russian, light mode, large text and narrow windows. Rendering with a simulated platform does not establish native font, pointer, screen reader or real permission dialog behavior.

The Android SDK listed no attached device. No interactive Windows app session, real provider login, cloud-account sync, live update installation or restore of personal data was performed. GitHub checks require an authorized publication of the single combined branch. No push, PR, merge to main or release has been made.

## Final integration review

15 December 2026, same Windows host and Flutter 3.44.9, run outside the Codex
sandbox by the final integration engineer. Base `c9b73507`, origin/main
`fd735b52`. Each Flutter command ran alone; nothing else used the checkout.

| Check | Local result |
| --- | --- |
| `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | Exit 0, 16 nonfatal findings, none in a changed file. |
| `flutter test --no-pub --exclude-tags db-migration --reporter expanded` | Exit 0. 5,212 passed, 94 skipped, no incomplete tests. |
| `flutter test --no-pub test/db_migration_test.dart --tags db-migration` | 78 passed. |
| `npm test` under `test/webview_js` | 384 Chromium tests passed. |
| `git diff --check origin/main` | Clean. |

The 5,212 count is the 5,209 of the candidate plus the new sheet window test,
and the two inspector cases that did not complete before.

### The incomplete inspector cases

- The test runner prints "did not complete" only when a test file's process
  connection closes while a test is still active. A hung test would have run
  into the 10-minute widget test timeout instead; the inspector case was
  active for under two minutes before the run ended.
- On Windows the Flutter tool ignores a `flutter_tester` exit code
  (`FlutterTesterTestDevice.finished` returns early), so a tester that crashes
  or is killed leaves no message, only the incomplete tests.
- Agent A's session log shows only read-only commands during the 12:16–12:20
  candidate run. The earlier 12:10–12:14 run, whose editor cases did not
  complete in the same way, overlapped at least seven other Flutter commands
  in this checkout, including a second `flutter test`.
- Not reproduced here in three full runs, one parallel and one CPU-loaded K8
  run, nor by tearing the coverage page down mid-build. A verbose full run
  logged every tester exit as the normal kill code.
- Conclusion: the tester process ended under the Codex-sandboxed or concurrent
  run environment, not a defect in the inspector or its test. Not proven
  further without a reproduction; watch CI.

### Fixes in this review

- Desktop sheet window close button: K8 had changed it to `maybePop`, so in
  the prompt inspector with a request open, or in a glossary article, close
  only stepped back one level. It closes from any level again and still asks
  a dirty editor first through the sheet's `confirmDismiss`.
  `test/glaze_sheet_window_test.dart` covers both; the new case fails on the
  old code.
- K8 chat and data tests: `tapText` waits up to 10 seconds in real time for
  its target. One full run failed when the plugin library loaded more slowly
  than the fixed settle budget and the launch button was not there yet.

### Not run

Physical Android, an interactive Windows session, real provider or
cloud-account logins, live update installation, GitHub CI.

## Combined candidate with visual fixes

Antigravity's `codex/k8-visual-fixes` (`97dbd22a`, five commits on
`c9b73507`) was reviewed and merged with `--no-ff` as `c04a2ba2`. No file
overlaps with the review fixes in `ec5eb0c8`; the merge was clean and needed
no follow-up change. Same host, one command at a time.

| Check | Local result |
| --- | --- |
| `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | Exit 0, the same 16 nonfatal findings in the same files, none changed by K8. |
| `flutter test --no-pub test/k8/visual_fixes_test.dart test/glaze_sheet_window_test.dart` | 11 passed. |
| `flutter test --no-pub --exclude-tags db-migration --reporter expanded` | Exit 0. 5,216 passed, 94 skipped, no incomplete tests. |
| `flutter test --no-pub test/db_migration_test.dart --tags db-migration` | 78 passed. |
| `npm test` under `test/webview_js` | 384 Chromium tests passed. |
| `git diff --check origin/main...HEAD` | Clean. |

Review notes: switch haptics are kept, because `GlazeSwitch` fires them
itself. The light/dark green and amber values match the existing
`CoverageTone` pair but are repeated in four files rather than shared; a
design-token cleanup is left for later.
