# K8 ownership

Fork base `fd735b52`. Upstream reference `f84e68de`. The exact shared commit is recorded in A-HANDOFF.md on the tip of codex/k8-foundation. Read that record before creating a worktree. Never branch from the historical K2 working directory's HEAD.

## Shared rules

Use one isolated worktree per agent. For B and C use `git worktree add -b <branch> <absolute-path> <foundation-sha>` under the local Codex worktrees directory in k8-b/Glaze-R and k8-c/Glaze-R respectively. Resume an existing checkout in place. Verify the parent using git merge-base. Read DESIGN.md and VERIFICATION.md. Preserve the original untracked roadmap. Local checkpoints only. No push, PR, merge to main, release, cleanup or K9.

Each owner writes only their own A-HANDOFF.md, B-HANDOFF.md or C-HANDOFF.md here and their domain tests under test/k8/{foundation,editors,chat_data}. Own existing tests only for your domain. A owns cross-domain tests. Before a five-hour limit record HEAD, base, worktree, pending changes, commands and exact outcomes, dependencies, device gaps and next step. Put localization requests with English and Russian wording and shared API requests in the handoff. Send A the checkpoint SHA. No repeated main merges. A integrates the reviewed local commits and refreshes main once before full verification.

## A · codex/k8-foundation

Sole owner of shared widgets, theme, shell, router, folder domain and folder repository, translations, assets, pubspec and shared docs. Own menu, tools, glossary, onboarding, picks, diagnostics, catalog/widgets (including lorebook_build_settings), and settings except B's files. Only A changes completed root screens for essential entry wiring. A handles #903, #915, and shell startup wiring for C's #913. Keep changes to completed screens narrow.

## B · codex/k8-editors

Under lib/features own personas, presets, lorebooks (#902 without vectors), regex and character_gallery. In character_list own character_editor_screen, character_actions, character_add_sheet, character_detail_menus, character_update_from_file_helper, library_folder_actions, library_menu and widgets/{add_to_folder_sheet,character_picker_sheet,character_variations_sheet,import_progress_dialog,library_sort_sheet}. In settings own api/**, api_settings_screen, api_config_draft, api_list_provider, api_preset_selection_provider, api_preset_sort, context_budget_check, widgets/{api_slot_group,auxiliary_slots_tab}. Keep the single API/Models form. Consume A's shared components and lorebook build settings.

## C · codex/k8-chat-data

Under lib/features own plugins/screens and plugins/widgets. #913 exceptions within plugins are compat/tavo/tavo_manifest_converter, models/installed_plugin, providers/plugin_library_provider, services/{plugin_package_reader,plugin_store}. Supply A the permission-review entry point. Newly discovered network hosts and capabilities require explicit consent. Own backup/backup_screen and cloud_sync/widgets. In chat/widgets own memory/**, memory*, summary*, requests/**, context_coverage/**, context_coverage_card, prompt_*, chat_stats*, authors_note_sheet, custom_prompt_manager_sheet, macro_limit_sheet, message_scripts_prompt_sheet, output_limit_sheet, tokenizer*, triggered_items_sheet, variant_picker_sheet, magic_drawer*, quick_replies_panel, chat_quick_switchers, session_actions, session_picker_sheet, message_actions and message_delete_confirmation. In chat_history own chat_picker_sheet, chat_history_actions and history_group_actions.

## Protected

Keep generation, WebView, session controllers, secure storage, sync and backup engines, DB schema and plugin sandbox unchanged. Escalate demonstrated dependencies to A before crossing boundaries. Do not restore Studio, embeddings, vector indexing, image generation, ExtBlocks, translator or removed AI tools. Keep user-owned themes, scripts and embedded content intact.
