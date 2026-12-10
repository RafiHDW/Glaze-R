# Glaze-R Redesign Blueprint & Long-Chat Scroll Baseline

This document defines the **Glaze-R `v2` Redesign** for **Android** and **Windows** (modeled on [`anzutm/anibase-local`](https://github.com/anzutm/anibase-local) `v2-redesign`) and records the **PR 1 Long-Chat Scroll Baseline** measured before any UI or chat-chrome changes.

> **Branching & CI rule:** Every phase lands as a focused PR branched off `main`, gated on `flutter analyze`, `flutter test`, and `test/webview_js` (`npm test`).

---

## 1. Agreed Design Direction (`v2-redesign`)

### Typography & Surfaces
- **Font:** Local **Neue Montreal** (`Light`, `Regular`, `Medium`, `Bold` + Italics) with tight display tracking (`-0.025em` to `-0.035em`), crisp tabular counts, and `10px` uppercase tracked eyebrows.
- **Obsidian Canvas & Glass Pills:** `#040607` deep canvas, `#0B0E11` elevated surface, dark glass pills (`rgba(15, 18, 20, 0.58–0.88)`) with `1px` `rgba(255, 255, 255, 0.10–0.13)` borders and subtle top inner specular highlights, paired with `#F4F4F5` primary ink and `#98A2B3` muted text.
- **Primary & Secondary CTAs:** Solid crisp `#FFFFFF` pill primary buttons (`#09090B` dark ink) paired with circular dark-glass icon buttons for secondary actions.
- **Accents & Modes:** Curated `v2` accents (`Blue #3B82F6`, `Amber #F59E0B`, `Emerald #10B981`), user custom accent, and Light Mode parity.

### Platform Shells (Android + Windows)
- **Windows:** Top split floating glass pills (Brand / `< Back` pill on the left; `Chats · Characters · Tools · Settings | Search Ctrl+K | Icons` pill on the right) over a centered editorial container (`<= 1440px`), replacing the stiff 3-column bordered layout and floating window manager. Collapsible recent-chats and inspector drawers appear inside chat.
- **Android:** Bottom floating dark-glass pill dock (`999px` radius) for the 4 tabs (`Chats`, `Characters`, `Tools`, `Settings`) with floating `< Back` and action pills at the top on detail and chat screens.

### Core Surfaces
- **Characters & Detail Hero:** Full-bleed spotlight hero banner fading into `#040607`, portrait poster grid with pill badges, and a full-bleed Character Detail hero with status eyebrow, bold title, `Read more` synopsis, solid white `Start Chat` pill CTA, and circular action icons.
- **Chats (`ChatHistory`):** Editorial header + count, horizontal **Continue** banner cards, and clean grouped conversation rows with hairline separators.
- **Settings:** Quiet unboxed rows separated by `1px` hairlines (`rgba(255, 255, 255, 0.07)`), with sticky left section navigation on Windows.
- **Chat Screen Split:** Keep the virtualized `InAppWebView` message list (`UseVirtualScroll`) for long-chat scroll performance and Shadow DOM isolation; move chat header, pill composer, and drawer into native Flutter widgets.

---

## 2. Long-Chat Scroll Baseline (PR 1 — Observed)

Measured on branch `perf/long-chat-scroll-baseline` (`main` @ `9d02da75`) via headless Chromium (`test/webview_js/specs/long_chat_scroll_baseline.spec.js`) and Dart unit tests (`test/chat_long_scroll_baseline_test.dart`):

| Metric | Baseline Value | Notes |
|---|---:|---|
| Initial 20-message open (`setMessages`) | **20.9 ms** | Matches `ChatState.initialPageSize = 20` |
| Cold 1,000-message load (`setMessages`) | **248.4 ms** | Includes date separators + Shadow DOM build |
| Mounted `.message-section` window @ 1,000 | **18 rows** | `531` total live DOM nodes |
| Detached nodes retained in `vl.itemMap` | **1,001 items** | All loaded rows stay retained in JS memory |
| JS Heap @ 1,000 messages | **9.5 MB** | Headless Chromium baseline |
| 25-step fast wheel fling (1,000 msgs) | **76 ms avg / 91 ms max** | Includes 45 ms step wait (~31 ms/step work); **0** blank frames, **0** duplicates |
| `scrollToMessage('m500')` jump & settle | **764 ms** | Includes 600 ms `_settleOn` correction pass |
| 10-page `prependMessages` (200 → 400) | **11.2 ms avg / 13.5 ms max** | Max anchor drift: **0.1 px** |
| Streaming 10-chunk `updateMessage` @ 1,000 | **43 ms avg** | Includes 25 ms chunk spacing (~18 ms work); `pinnedToBottom == true` |

### Key Baseline Takeaways for Redesign PRs
1. **Virtualization window works well** (`18` mounted rows out of `1,000`, `0` blank viewports, `0.1 px` prepend drift), so keep `UseVirtualScroll` and `ChatState` 20-message paging intact.
2. **Watch `vl.itemMap` retention & `ResizeObserver` churn** when moving chat chrome to native Flutter: never trigger full `setMessages` resets on composer resize, keyboard animation, or header state changes.
3. **Preserve `ChatMessageSync` incremental paths**: edits, appends, and `loadOlderMessages` prepends must continue bypassing `clearAll()`.

---

## 3. Redesign PR Roadmap (Branched off `main`)

1. **PR 1 — Long-Chat Scroll Baseline (`perf/long-chat-scroll-baseline`)**
   - Add 1,000-message Playwright scroll/memory/prepend/stream benchmark spec and Dart paging baseline tests.
   - Record baseline metrics and update this blueprint.
2. **PR 2 — `v2` Design Tokens, Neue Montreal & Surface Kit**
   - Bundle `Neue Montreal` (`Light`, `Regular`, `Medium`, `Bold` + Italics) and implement `#040607` obsidian tokens, dark glass pills, solid `#FFFFFF` pill CTAs, and hairline rows.
3. **PR 3 — Native Flutter Chat Header, Pill Composer & Drawer**
   - Move chat header, composer, and drawer out of the WebView closed shadow DOM into native Flutter widgets while keeping the WebView message viewport and verifying against PR 1 scroll metrics.
4. **PR 4 — Android & Windows `v2` Screens & Navigation Shells**
   - Roll out the split floating pill topbar (Windows), bottom glass pill dock (Android), spotlight hero, poster character grid, full-bleed Character Detail hero, and quiet hairline Settings.
