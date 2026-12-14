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
