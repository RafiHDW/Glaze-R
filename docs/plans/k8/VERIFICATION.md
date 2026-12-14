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

## Integration gates still required

B and C run focused tests per domain. Coordinate full Windows suites with A. A runs full analysis, full Flutter tests, dedicated tagged DB migration tests, complete Chromium suite and git diff --check on the integrated candidate. Only publish with authorization. Require all five GitHub checks on that head. Record real Android and interactive Windows results separately. Both are untested at this checkpoint. No K9 work.
