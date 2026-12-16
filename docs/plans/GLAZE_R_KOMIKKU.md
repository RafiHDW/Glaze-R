# Glaze-R redesign · Komikku layout, Glaze AMOLED Amber

**13 December 2026 · Planning only.** Next action is a read-only review of K1. Implementation needs a separate request. K numbers identify stages, independent of GitHub PR numbers.

## What changes

Android gets Komikku's compact library, navigation, typography, transitions, detail layout and settings patterns in Flutter. Character art leads the design. Glaze keeps its roleplay workflows, brand, data and user themes. Windows uses the same visual language with desktop controls and panes.

This plan replaces the visual direction and remaining screen work in [the v2 blueprint](../GLAZE_R_PLAN.md). Retain its long-chat baseline. On 13 December, [#22](https://github.com/RafiHDW/Glaze-R/pull/22) through [#25](https://github.com/RafiHDW/Glaze-R/pull/25) were merged. The checked-out `feat/v2-navigation-shells` tree matched `RafiHDW/Glaze-R:main` at `1db8a193`. Recheck before implementation. Keep the native chat controls, WebView viewport, working navigation state and theme storage. Retire the floating glass dock, display tracking, editorial headers and white primary actions in the new default.

## What the user sees

| Bottom tab, left to right | First screen | Important actions |
| --- | --- | --- |
| Characters | Library with search, filter/sort and overflow above a swipeable category strip | All, Favorites and existing folders. Two portrait columns on phones. Create, import, organize, select and edit remain reachable. |
| Setup | Presets, API and Models as top tabs | Select or edit regular and Studio presets, configure connections and agents, choose a model for the current connection. |
| Chats | Searchable conversation history | Resume from a row, select multiple conversations and use existing history actions. Preserve recency and any existing pinning. |
| Browse | Existing Discover catalog | Switch source, search, filter, open creator or character, review and import. |
| More | Compact grouped rows with leading icons and separators | Personas, lorebooks, regex, plugins, statistics, glossary, backups, cloud sync, settings, appearance, about and logs. |

Keep Chats as the proposed initial destination because it owns `/` today. Its center position is independent of startup. On Android, show a full-width bottom bar on the five root screens. Put the selected capsule behind the icon only. Keep all labels visible. Detail, editors and live chat use their own back controls. Preserve each tab's search, scroll, navigation stack and drafts. Back closes an overlay, search or nested view before leaving its parent. Keep current re-tap behavior where applicable.

**Reference mapping**

| User screenshot | Reproduce | Adapt to Glaze |
| --- | --- | --- |
| `library.png` | Short app bar, underlined category tabs, close-set covers, restrained corners, lower title gradient | Use real character names and meaningful existing badges. Keep a readable fallback for missing artwork. No invented counts or spotlight carousel. |
| `detail.png` | Faded portrait backdrop, sharp cover beside title and metadata, action row, expandable description, tags, lower list and prominent action | Use creator and character actions, existing sessions and gallery. Resume the last chat when available, otherwise start a chat. Keep new chat accessible. |
| `taison.png` | Taison's appearance previews, grouped More rows, history layout and centered empty state | Use Glaze branding, relevant settings and useful empty-state actions. Exclude manga-specific actions and decorative marketing artwork. |

Local reference copies are in `%USERPROFILE%\Documents\Codex\Glaze-R\Komikku-2026-12-13\`. Treat them as visual references only. Keep them out of the app bundle and Git. Use the screenshots for visible composition and the [pinned Komikku source](https://github.com/komikku-app/komikku/tree/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc) for missing measurements. The source may differ from the screenshot version.

- [NavigationBar](https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/presentation-core/src/main/java/tachiyomi/presentation/core/components/material/NavigationBar.kt) and [HomeScreen](https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/app/src/main/java/eu/kanade/tachiyomi/ui/home/HomeScreen.kt) give an 80 dp bar before system insets, Material labelLarge text and a 200 ms tab fade-through. Respect reduced motion.
- [MangaCover](https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/app/src/main/java/eu/kanade/presentation/manga/components/MangaCover.kt) provides a 2:3 book ratio. Add columns as space allows. Preserve user density and list options.
- [Theme](https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/app/src/main/java/eu/kanade/presentation/theme/TachiyomiTheme.kt) and [typography](https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/presentation-core/src/main/java/tachiyomi/presentation/core/theme/Typography.kt) use Material roles. Start with Android system typography and compare rendered sizes, line heights and weights on device. A screenshot cannot establish the exact installed font. Retain custom UI and message font choices.

## Appearance contract

| Role | Dark Glaze default | Placement |
| --- | --- | --- |
| Background | `#000000` | Root screens, app bar, chat canvas |
| Surface | `#0D0C0A` | Navigation, search and composer |
| Elevated surface | `#191612` | Dialogs, menus and sheets |
| Accent | `#FFB347` | Active underline, icons, primary action fill with dark ink |
| Selected container | `#603D0D` | Selected navigation icon background |
| Primary / secondary text | `#F2EDE8` / `#BDB6AC` | Titles, body and metadata |
| Divider | `#262320` | Subtle grouping. Provide separate visible focus and control states. |

**Appearance** offers System, Light and Dark, palette previews, custom colors, Pure black dark mode and optional character colors. Pure black starts on for fresh Glaze dark installs. Turning it off returns to the warm charcoal background `#151311` and surface `#211E1A`. Light uses its own contrast-safe darker amber action colors. Preserve independent light/dark slots, Material You, existing palettes, imported layouts, backgrounds and font overrides. Keep original red selectable.

**Proposed upgrade behavior** gives fresh installs and deliberate resets the new Glaze default. Keep saved selections on upgrade, including red, and make Glaze easy to select. Never infer intent from a matching hex value alone. Verify old backups, missing keys, imported themes, plugin access and reset behavior before choosing storage changes.

**Proposed character colors** start off. When enabled, derive an accent locally from the portrait for that character's detail and chat only. Keep pure black surfaces, semantic error colors and explicit message styling. Check foreground contrast, fall back to the selected palette for missing or unusable images, and restore the global theme on exit. Avoid per-frame sampling, stale colors after a fast switch and remote uploads.

## K1 · First review and first visible change

**Review now, read-only.** Trace how fresh installs, existing profiles and restored backups reach the UI. Identify current defaults, persisted values, fallback paths, shared Flutter and WebView color consumers, and any conflicts with the proposed behavior. Return the smallest safe K1 change set, tests, screenshot targets and unresolved decisions. Do not create a branch, edit files, run builds, update goldens or start implementation during review.

| Inspect | Question for the reviewer |
| --- | --- |
| `lib/shared/theme/theme_preset.dart`, `theme_preset_storage.dart`, `theme_provider.dart`, `built_in_themes.dart` | Where do fresh, reset, restored and legacy presets differ? How does the existing `#7996CE` migration interact with the current `#C42A4A` fallback? |
| `lib/shared/theme/messenger_palette.dart`, `app_colors.dart`, `app_theme.dart`, `surface_colors.dart` | Which values override the scheme? Where should pure black and warm charcoal resolve? Which surfaces would change unintentionally? |
| `lib/shared/theme/theme_font_provider.dart`, `app_theme.dart`, `ui_scale.dart` | How can default UI text follow Material typography while explicit Neue Montreal, downloaded fonts, script fallback and chat text remain available? |
| `lib/features/settings/theme_preset_screen.dart`, `lib/shared/theme/theme_settings_schema.dart` and existing translation resources | Can the existing Appearance screen expose the two background options and preview the palette without a new settings system? |
| Theme backup, import, plugin and chat theme consumers | Which serialized fields, public names and renderer behavior have to stay stable? |

**After separate implementation approval**, deliver one usable vertical slice. Open More's current equivalent, Settings → Appearance, select Glaze, toggle pure black, preview the result, leave and reopen. The selected colors and typography should persist through restart. Make the minimal Appearance controls work first. Reserve its full gallery redesign for K8. Keep navigation, character screens, extracted portrait colors, chat widgets, WebView source and model logic outside K1. Shared theme changes can affect these screens, so inspect them for regressions.

**K1 evidence**

1. Test fresh dark, pure black off, light, follow-system slot switching, original red, Material You, a custom/imported theme, backup restore and reset. Assert persistence after reload and no overwritten explicit values.
2. Start with `test/theme_foundation_test.dart`, `test/theme_preset_migration_test.dart`, `test/theme_provider_persistence_test.dart`, `test/theme_slots_test.dart` and `test/theme_backup_recovery_test.dart`. Include import, schema, chat theme and Appearance golden coverage for affected paths.
3. Compare the same Appearance view in black, charcoal and light. Inspect readable text, focus, selected indicators, input states and sheet separation on Android and Windows. Show one existing character grid as a regression check. Review image changes before updating golden files.
4. Confirm a saved custom UI font, message font, wallpaper and layout still work. Record any unavailable device checks separately. K1 is complete when the default and upgrade paths both pass, with no route changes.

## Remaining rollout

Use one focused change per reviewable unit. Stages can span several PRs. Keep intermediate versions navigable and preserve prior entry points until replacements work.

| Stage | Work | Demonstrate before moving on |
| --- | --- | --- |
| **K2 · Navigation** | Extract Discover from `character_list_screen.dart` with its own state. Reuse the existing preset, API, model, Tools and Settings views as functional destinations. Change `lib/core/navigation/router.dart`, shared shell, desktop navigation and onboarding labels together. | Open all five destinations, switch away and back with saved state, launch legacy links, return from chat and test catalog-disabled behavior. No placeholder tabs or duplicated catalog requests. |
| **K3 · Characters** | Build the screenshot's library grid, folder-backed tabs, title overlay, search, filters, sort and overflow. Preserve Favorites, Our Picks, selection, random pick, file and URL imports, export and desktop drops. | Compare a populated 360 dp screen with `library.png`. Test empty, offline, missing art, long names, large libraries, folder back, multi-select and scroll restoration. |
| **K4 · Character detail** | Adapt the cover and metadata header, actions, tags, expandable text, gallery and sessions. Retain create, edit, update from file and deletion confirmations. Add local optional character colors here once default styling is stable. | Open a profile, switch characters quickly, resume and start separate sessions, edit and return to the same grid position. Verify missing art and disabled dynamic colors. |
| **K5 · Setup and Browse** | Review Setup and Browse separately. Use one source of truth for the selected API and model. Preserve Studio, LLM and auxiliary agent settings, validation, testing and save/cancel behavior. Finish source selection, browse results, catalog detail and import. | Switch providers with unsaved edits, handle no configured API and verify model choice in chat. Exercise catalog login gates, blur settings, source changes, offline retry, duplicate import and return to results. |
| **K6 · Chats** | Replace large banners with compact history rows, search, dates, secondary actions, selection and empty states. Reuse the underlying history logic in the Windows recent pane. | Open a result, resume, return to the previous query, select multiple rows and cancel a destructive action. Preserve notification and deep-link routing. Treat new persistent pinning as separate scope if absent. |
| **K7 · Live chat** | Restyle the native header, drawer, search, quick switchers, composer, attachment and message actions. Apply optional profile colors without rebuilding the message viewport. Keep imported layouts and message rendering intact. | Test drafts, multiline input, keyboard insets, send, stop, retry, edit, swipe, branch, streaming, search jump, older-message loading and return from background. Compare long-chat results to the baseline. |
| **K8 · More and remaining screens** | Finish Taison-style settings and palette previews. Restyle app/API settings, tool lists, editors, memory, Studio, plugin host, statistics, glossary, backup, sync, diagnostics, onboarding, dialogs and sheets in separate groups. | Trace each previous menu action to a destination. Verify edits, explicit saves, discard prompts, permissions, import/export, restore, conflict handling and onboarding skip/resume. Keep third-party content under its owner's control. |
| **K9 · Release review** | Check every route, sheet, empty/loading/error state, shortcut and visual regression across Android and Windows. Compare a fresh profile with an upgraded one. | Record screenshots and test results by platform, remaining risks and rollback steps. Keep rollout and publication separate from design approval. |

### Navigation and data safeguards

- Map existing `/` to Chats, `/characters` to Characters, `/characters?tab=discover` to Browse, `/tools/presets` and `/settings/api` to their Setup sections, and remaining Tools/Settings paths to More. Preserve `?open=`, other query parameters, legacy redirects and chat URLs. Audit numeric branch indices in shell providers, shortcuts, notifications, onboarding and tests.
- When the catalog is hidden, respect the existing visibility and consent rules. Proposed behavior removes Browse from the visible destinations, routes old Discover links safely to Characters and performs no catalog fetch. Keep the other destinations stable by identity.
- On Windows, keep recent chats beside the navigation rail in chat, the right inspector, resizable panes, file drop, windows, search and keyboard shortcuts. Keep desktop behavior at narrow widths. Avoid simultaneous competing navigation stacks.
- Preserve stored characters, conversations, presets, API secrets, drafts, permissions and backups. Reuse repositories and providers. Keep explicit save, immediate preview and cancel semantics distinct. No new account, network dependency or data migration solely for visual polish.

### Verification for implementation stages

1. Before edits, follow the repo's feature workflow and verify the latest fork base. Read [project conventions](../../CLAUDE.md), [workflow](../WORKFLOW.md), [invariants](../INVARIANTS.md) and applicable rules. Preserve unrelated work and make this plan available in the implementation checkout.
2. Exercise touched flows with focused tests. For K2 include `navigation_smoke_test.dart`, `notification_navigation_test.dart`, `desktop_layout_test.dart` and onboarding tests. Check selected destination, state and back behavior in addition to widget counts.
3. Run `flutter analyze`, `flutter test` and the Playwright suite via `npm test` in `test/webview_js` with dependencies installed. For K7 retain 20-message paging and incremental sync. Recheck the 1,000-message case for blank frames, duplicates, prepend drift, streaming pinning and full resets during keyboard or composer changes.
4. Inspect narrow and typical Android phones, landscape, large text, gesture insets, light/dark, reduced motion, screen-reader labels and translated strings. Check narrow and wide Windows layouts with keyboard and pointer. Capture comparable views with non-sensitive fixtures.
5. Report automated checks, emulator screenshots and real-device observations separately. Record baseline failures against the same base. Keep changes reversible by stage, with no dependency on deleting preferences or user data.
