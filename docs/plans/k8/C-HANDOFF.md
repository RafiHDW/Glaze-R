# K8 package C: chat and data

- Worktree: `C:\Users\rathore\.codex\worktrees\k8-c\Glaze-R`
- Branch: `codex/k8-chat-data`
- Foundation: `0da759a7faa4d4323c2ab04c14e57ecb2fcc833b`
- HEAD: the newest commit on the branch (`git log -1`)

## Plugins and upstream #913

Done:

- Plugins page leads with what waits for the user (access reviews, updates),
  then installed plugins with a switch and a menu. Adding a plugin is the "+".
- Plugin page has visible tabs: Info, Permissions, the plugin's own settings,
  Data (export, import, clear, history, uninstall).
- Permissions are grouped by what they reach, each with a switch or a mode.
- Access review sheet, one plugin after another.
- Uninstall, clear and import say what is lost and have a Cancel.

### Permission migration

- A Tavo package is read again once (`kTavoInferenceVersion = 3`). What its code
  is found to need, and what was never shown before, arrives switched off and
  is kept in the registry record under `reviewPermissions`.
- Hosts read from code (`hostsFoundInCode`) are off until switched on one by one
  and never come on with the internet switch. This is stricter than upstream.
- A plugin allowed to reach any address keeps that choice, but is limited to
  the approved list while a newly found host waits.
- An update's new hosts are blocked and listed for review.
- Closing the sheet or "Decide later" leaves the review waiting for the next
  launch. "Done" keeps everything not switched on off.
- Disabled plugins are not asked about at launch; they keep the notice.
- Registry writes now queue. Two quick switches could overwrite each other and
  bring back a permission just taken away.

### For A: shell startup

In `shell_screen.dart`:

1. Import `../plugins/screens/plugin_access_review.dart` (adjust the path).
2. In the existing post-frame startup callback, after onboarding and guide
   checks, add:

   ```dart
   if (mounted) await offerPluginPermissionReview(context, ref);
   ```

3. Call it once per launch. It returns at once when nothing waits.

### For A: permission settler (not C's file)

`lib/features/plugins/services/plugin_permission_settler.dart`, for a plugin
arriving by sync or backup:

1. Add `kPluginReviewKey` to `kPluginPermissionFields`.
2. In the same-author branch of `settle`, compute
   `PluginStore.newPluginHosts(local.manifest, manifest, old)` when `network`
   is not itself newly added; append the result to `blockedHosts`.
3. Set the review to the local pending review plus added permissions plus those
   hosts.

Until then a native `.glzp` arriving by sync with extra declared hosts is not
put up for review. Hosts found in code stay off either way.

## Memory and summaries

Done:

- Summary and Memory Books are flat rows. Each says its state once and spells
  out actions only when a decision waits. The rest is in the row's menu.
- Summary leads with how much of the chat is retold. Notes have a section of
  their own. Merging is a mode with its own bar.
- Memory Books: selection by long press or menu, with approve, write and delete
  for the picked rows. Batches run one after another through the existing
  controller; nothing in the controller changed.
- Deleting an approved memory or a written draft now asks first.
- Entry and block editors are sheets with Save in the header, and ask before
  unsaved text is dropped. Both settings sheets ask too.
- Settings stay one scroll; prompt, connection, budget, selection, blocks and
  injection are folded.
- The memory graph is a translated sheet instead of an English-only dialog.
- The desktop window's own close button still closes an editor without asking.
  That is the shared `glaze_sheet.dart` (A's file).

## Prompt inspection and chat tools

Done:

- Prompt inspector, requests, preview, coverage, triggered items and tokenizer
  are flat, folded sections that use words instead of badges.
- Author's Note has a labelled "Send the note" switch and translated roles.
- Quick replies: the edit page has Save and a discard question; deleting asks.
- Deleting a version or a pass now asks, follows the confirm-delete setting and
  stops if the chat has moved on meanwhile.
- "Branch from here" is spelled out in the message menu.
- Script consent: keeping scripts off is the primary button.
- Drawer uses theme colours and shows keyboard focus.

Looked at and left alone: custom prompt manager, macro and output limits,
variant picker, chat picker, chat history and group actions. The live chat
screen was not touched.

## Statistics

- The sheet is split into data, figures and pickers.
- A chat's time is labelled as the character's time, because that is what the
  ledger counts. Deleted characters are still listed.
- Usage tracking, the device filter and stats sync are unchanged.

## Backup and restore

- Keys are left out by default, and the page says what either choice means.
- Restoring shows the file's name, size and date and offers to save a backup
  first. A stopped restore says whether any data was touched.
- Formats, importers and services are unchanged. The importers report stages
  in English; `backup_stage.dart` maps them to translated text.

## Cloud sync

- Status, progress, result and errors are said once, on the sheet.
- The connect page says the cloud files are not encrypted. The key switch says
  the same when it is on. Keys are still off by default.
- Conflicts show both dates. Keeping one side for all of them now asks first.
- Disconnect asks. The wipe keeps both steps: a yes, then the provider's name
  typed out. Leaving during a sync asks.
- Engine, controller, providers and services are unchanged. Tests use a fake
  service and no credentials.

## For A: translations

Merge `test/k8/chat_data/translations/en.json` and `ru.json` (226 keys each)
into `assets/translations/`. **Until then the app shows raw key names.**

- Let the new files win. They reword `plugins_empty`, `plugins_intro`,
  `plugins_permissions_found_hint`, `stats_first_msg` and
  `sync_phase_{uploading,downloading,reading}`.
- `plugins_review_any_*` is built from an enum name, so a search for unused keys
  reports it wrongly.

## For A: shared files and docs

1. `plugin_permission_settler.dart` and `shell_screen.dart`, as described above.
2. `docs/ARCHITECTURE.md` § 9.1 and the #913 row in the upstream sync record.
3. Bug from before K8, in `cloud_sync/sync_provider.dart`:
   `notifySyncMessageGenerated` always uploads after 5 messages and ignores the
   number the user sets. It should read `service.autoSyncMessageCount`.
4. `GlazeTabBar` (underline) gives every tab the same narrow width. At 320 wide
   the Statistics tabs read "Char…" and "Gen…" although there is room beside
   them. Sizing tabs by their label, or using the full width, would fix it.

## Existing tests that changed

These described the old layout or wording:
`chat_stats_character_names`, `chat_stats_device_picker`,
`inspector_bottom_inset`, `memory_activity_section`, `memory_auto_generate_hint`,
`memory_books_search`, `memory_draft_card`, `memory_draft_jobs`,
`memory_entry_card`, `message_delete_confirmation`, `summary_settings_sheet`,
`live_chat_screen`, `sync_conflict_layout`. In the last one the wide row's buttons are now checked
against the row, not the name, because the dates sit under the name.

## Verification

- Full Flutter suite at `ea56ccb4`: 5,276 passed, 94 skipped, 4 failed.
  - 2 in `backup_secrets_test`: the known Windows teardown locks (errno 32).
  - 2 in `live_chat_screen_test`: it looked for the old "Branch" label, and the
    next test failed after it. Fixed in the test; the whole file passes. The
    full suite was not run again after that.
- WebView suite: 384 passed.
- `flutter analyze`: 17 findings, none an error. One came from this branch (an
  unused import in a test) and has since been removed.
- `pubspec.yaml`, `pubspec.lock` and `assets/` are unchanged.
- Screens were reviewed as rendered previews at 320, 412 and 1280 wide, and in
  Russian, light, at 2x text. Tests write them to `build/k8-chat-data`.
- Not done: a run of the real app on a device, or a sync with a real account.

## Remaining work and pending edits

None in C's files. What is left is A's: translations, the shell call, the
permission settler, the two documents, the upload-count bug and the tab widths.

## Next action

Merge this branch, then copy the 226 keys from
`test/k8/chat_data/translations/{en,ru}.json` into `assets/translations/`.
