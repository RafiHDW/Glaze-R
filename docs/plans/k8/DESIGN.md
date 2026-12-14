# K8 · shared Flutter patterns

K8 extends the accepted K1–K7 app. More is the task index for managing a roleplay library, connections and personal data. Keep in-session tools bound to the active chat. Preserve the five destinations, tab stacks, catalog consent and redirects. Keep the recent chats pane beside the Windows rail, right inspector, docking, floating editors, resizing, focus and keyboard actions.

## Visual authority

Use the existing Flutter app and the approved local Taison reference in Documents/Codex/Glaze-R/Komikku-2026-12-13/taison.png. Use library.png for dense lists and detail.png for hierarchy. Never bundle the reference images. Compare against the executable examples in test/k8/foundation/foundation_test.dart. Keep phone controls reachable with text scaling and the keyboard open. Honor reduced motion, safe areas and translated text. Use the existing platform typography and user font choices.

Use context.cs and context.surfaces. Glaze dark defaults are #000000 canvas, #0D0C0A surface, #191612 overlay, #FFB347 accent, #603D0D selection, #F2EDE8 text, #BDB6AC secondary and #262320 dividers. Resolve all other schemes through the current provider. Preserve light mode, user palettes, Material You, old preferences and optional character accents. Indicate selection with shape or icon as well as color.

## Component contracts

| Need | Use |
| --- | --- |
| Grouped destinations | More groups and existing SettingsContent / SettingsSections. QuietMenuGroups with MenuGroup and the appropriate MenuItem type. Show useful live values, hide repetitive hints until search. |
| Palette sample | PalettePreview shows a miniature conversation in the candidate ColorScheme. Expose a single selected button to assistive technology. |
| Management list | GlazeListScreen, GlazeListItem, list controls, search and folder widgets. Provide GlazeListSelection. Keep the existing compact desktop header and phone action bar. |
| Inline editor | editing, editorActions, editorHeaderBottom, editorFab and the new editorFloating. Align the overlay inside the bounded body and reserve bottom padding. Do not cover the FAB. Editor overlays disappear when returning to list mode. |
| Explicit Save | Import shared/widgets/editor_actions.dart and use editorSaveAction(onSave) in editorActions. Validate and await persistence before closing. Keep draft and show the error on a failed write. |
| Discard | Await confirmEditorDiscard(context) only for a dirty explicit form. False includes Cancel and dismissal. Check mounted and draft identity after awaiting. Use canPop/onBack and the same decision for confirmDismiss on a downward fling. Route barriers and window close need their own host safeguards. |
| Autosave | Omit the Save action and discard prompt. Keep debounced text, immediate switches and the existing serialized flush on every exit. Do not save consent or destructive actions implicitly. |
| Overlay | GlazeBottomSheet.show for menus and confirmations. Use showGlazeSheet with SheetView for bounded forms and lists. Keep desktop sheet and popup dispatch. Render errors with GlazeErrorBlock, GlazeErrorDialog or GlazeToast. |

## Examples

Open More, search for Appearance, then choose a palette. The route and its matching search hit use the same action. The test fixture also opens a selected management list, edits a place, cancels a discard and saves. It uses synthetic data and has no production route. Preserve domain-specific Save and autosave behavior even when the controls look alike.

Prefer existing short transitions. Search input, filtering and repeated selection should respond immediately. Avoid extra animation on these interactions. Existing shell transitions and navigation state remain authoritative.
