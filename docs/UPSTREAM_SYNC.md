# Glaze-R upstream sync log

Use the [implementation plan](plans/GLAZE_R_UPSTREAM.md) for the next task and handoff. This log tracks individual changes across releases. A reviewed change can still be pending.

**Reviewed through 2026-12-14** · [Glaze main at f84e68de](https://github.com/hydall/Glaze/commit/f84e68de846f49cc5fca6f7886db15feb0d2110c) · PRs #896–#923 (25 merged, 3 closed without merge). The shared ancestor was #893. Glaze-R already adapted #895. The comparison used [Glaze-R after K7](https://github.com/RafiHDW/Glaze-R/pull/34) at `8e8d045d`.

## Decisions

Port means start from the upstream patch. Adapt means retain selected behavior in the fork. Covered points to a replacement. Watch records an unresolved idea. A dash in the commit column means the PR did not merge. The last column tracks work in Glaze-R.

| Glaze PR | Main commit | Decision | Batch | Scope or reason | Glaze-R status |
|---|---|---|---|---|---|
| [#895](https://github.com/hydall/Glaze/pull/895) | fe3480e9 | Adapt | Baseline | Chat time while open, excluding the removed extension scheduler | Merged [#11](https://github.com/RafiHDW/Glaze-R/pull/11) |
| [#896](https://github.com/hydall/Glaze/pull/896) | ff4571ad | Skip | — | Image generation was removed | — |
| [#897](https://github.com/hydall/Glaze/pull/897) | 3d769bb4 | Port | U1a | Keep the caret visible without Android window jumps | Merged at `3ab9344f` in [Glaze-R #36](https://github.com/RafiHDW/Glaze-R/pull/36) |
| [#898](https://github.com/hydall/Glaze/pull/898) | 83c35164 | Port | U2a | Offer Hub notifications for file imports | Merged at `1564c6bd` in [Glaze-R #40](https://github.com/RafiHDW/Glaze-R/pull/40) |
| [#899](https://github.com/hydall/Glaze/pull/899) | f9411c25 | Port | U2a | Clarify update consent after #898 | Merged at `1564c6bd` in [Glaze-R #40](https://github.com/RafiHDW/Glaze-R/pull/40) |
| [#900](https://github.com/hydall/Glaze/pull/900) | d43f3c3b | Port | U1b | Fit memory to the visible history window | Merged at `d9a1473c` in [Glaze-R #37](https://github.com/RafiHDW/Glaze-R/pull/37) |
| [#901](https://github.com/hydall/Glaze/pull/901) | 82db7e1d | Port | U1a | Keep the editor full height after #897 | Merged at `3ab9344f` in [Glaze-R #36](https://github.com/RafiHDW/Glaze-R/pull/36) |
| [#902](https://github.com/hydall/Glaze/pull/902) | d320c68a | Adapt | K8 | Lorebook search, settings and multi-select without vectors | Adapted locally on codex/k8-integration |
| [#903](https://github.com/hydall/Glaze/pull/903) | 60dfa63c | Adapt | K8 | Theme folders, filters, search and multi-select | Adapted locally on codex/k8-integration |
| [#904](https://github.com/hydall/Glaze/pull/904) | 6d8c74f6 | Adapt | U4a | Sync usage totals and add a device picker | Merged at `c51ad52e` in [Glaze-R #45](https://github.com/RafiHDW/Glaze-R/pull/45) |
| [#905](https://github.com/hydall/Glaze/pull/905) | 5eae0da6 | Port | U1c | Explain Chub access restrictions | Merged at `13f085ae` in [Glaze-R #38](https://github.com/RafiHDW/Glaze-R/pull/38) |
| [#906](https://github.com/hydall/Glaze/pull/906) | 45ee928c | Port | U1a | Copy stored text before display transformations | Merged at `3ab9344f` in [Glaze-R #36](https://github.com/RafiHDW/Glaze-R/pull/36) |
| [#907](https://github.com/hydall/Glaze/pull/907) | 3ae54f73 | Port | U2b | Resolve plugin assets in CSS | Merged at `e50ba2cd` in [Glaze-R #41](https://github.com/RafiHDW/Glaze-R/pull/41) |
| [#908](https://github.com/hydall/Glaze/pull/908) | 31a0c5dc | Port | U1b | Respect Unicode mode in regex scripts and lore keys | Merged at `d9a1473c` in [Glaze-R #37](https://github.com/RafiHDW/Glaze-R/pull/37) |
| [#909](https://github.com/hydall/Glaze/pull/909) | 8b77b75e | Port | U2b | Deliver plugin events on the shared page | Merged at `e50ba2cd` in [Glaze-R #41](https://github.com/RafiHDW/Glaze-R/pull/41) |
| [#910](https://github.com/hydall/Glaze/pull/910) | d84ec427 | Port | U2b | Pass measured safe insets to panels | Merged at `e50ba2cd` in [Glaze-R #41](https://github.com/RafiHDW/Glaze-R/pull/41) |
| [#911](https://github.com/hydall/Glaze/pull/911) | — | Covered | U3a | Closed, conditional macro support included in #914 | Merged through Glaze-R #42 at `1f5cd5cd` |
| [#912](https://github.com/hydall/Glaze/pull/912) | 839c0f7f | Adapt | U3b | Allow bounded plugin context after history | Merged at `3600b2f0` in [Glaze-R #43](https://github.com/RafiHDW/Glaze-R/pull/43) |
| [#913](https://github.com/hydall/Glaze/pull/913) | f0bca7ef | Adapt | K8 | Show detected network hosts and review permissions | Adapted locally on codex/k8-integration |
| [#914](https://github.com/hydall/Glaze/pull/914) | 66705786 | Adapt | U3a | SillyTavern variables, operators and conditional whitespace | Merged at `1f5cd5cd` in [Glaze-R #42](https://github.com/RafiHDW/Glaze-R/pull/42) |
| [#915](https://github.com/hydall/Glaze/pull/915) | 12cb47bd | Adapt | K8 | Update original contributor credits in About | Adapted locally on codex/k8-integration |
| [#916](https://github.com/hydall/Glaze/pull/916) | 35a64ffa | Skip | — | Upstream website credits only | — |
| [#917](https://github.com/hydall/Glaze/pull/917) | cf62ca29 | Port | U2b | Preserve custom Tavo event payloads | Merged at `e50ba2cd` in [Glaze-R #41](https://github.com/RafiHDW/Glaze-R/pull/41) |
| [#918](https://github.com/hydall/Glaze/pull/918) | — | Covered | U2b | Closed, replaced by #922 | — |
| [#919](https://github.com/hydall/Glaze/pull/919) | 65652ab9 | Adapt | U4b | Fit names in the redesigned grid and profile | Merged at `fd735b52` in [Glaze-R #44](https://github.com/RafiHDW/Glaze-R/pull/44) |
| [#920](https://github.com/hydall/Glaze/pull/920) | 8ab0ff96 | Port | U1d | Show edits immediately and recover failed writes | Merged at `4950b849` in [Glaze-R #39](https://github.com/RafiHDW/Glaze-R/pull/39) |
| [#921](https://github.com/hydall/Glaze/pull/921) | — | Watch | — | Closed without merge, revisit selection scrolling if superseded | — |
| [#922](https://github.com/hydall/Glaze/pull/922) | 74aed38d | Port | U2b | Handle fractional viewport widths after #917 | Merged at `e50ba2cd` in [Glaze-R #41](https://github.com/RafiHDW/Glaze-R/pull/41) |
| [#923](https://github.com/hydall/Glaze/pull/923) | 8de35403 | Port | U1c | Read Janitor lore from the latest user turn | Merged at `13f085ae` in [Glaze-R #38](https://github.com/RafiHDW/Glaze-R/pull/38) |

## Next review

1. Fetch both main branches. Compare the last reviewed commit with the new upstream tip using `git log --first-parent --oneline f84e68de..upstream/main` on the first pass. Substitute the current checkpoint on later passes.
2. Check [all PR states](https://github.com/hydall/Glaze/pulls?q=is%3Apr+sort%3Aupdated-desc) since the review, including older PRs that merged late, reopened or were replaced. Check direct commits too. PR numbers alone miss those changes.
3. Compare each change with current Glaze-R behavior, open PRs and prior ports. Squash merges change commit IDs. Record the reason for skipped changes and link replacements.
4. Append new rows, update reopened items and advance the review date and commit together. Keep pending and deferred rows until resolved. Schedule new work separately from the current batch.
5. For active ports record the branch or linked Glaze-R PR. Confirm the squash merge on origin before recording Merged. Reconcile any stale rows in the next PR and preserve the original source links.
