# Copilot Release Audit Report

- **Target branch:** `h1/copilot-release-fixes` (isolated from `1a55532d`)
- **Repository:** `rusty4444/ares`
- **Audit scope:** All 13 `copilot/*` PRs/branches on `origin` (7 open, 6 merged) plus local branch `pr-447`.

## Summary Table

| PR | Branch | Head SHA | Issue | Status / Diff | Disposition |
| --- | --- | --- | --- | --- | --- |
| #502 | `copilot/support-open-workstream-session-links` | `ba52d307` | #498 | Open draft, 4 files (+235/-1) | **Integrated (adapted)** |
| #501 | `copilot/nextgen-android-fix-scroll-behavior` | `9c5099c0` | #494 | Open draft, 3 files (+472/-33) | **Integrated (adapted)** |
| #454 | `copilot/fix-live-workers-screen-issue` | `0139642c` | #451 | Open draft, 0 files (`Initial plan`) | **Empty investigative PR — blocked on reporter Hermes rev/config** |
| #427 | `copilot/render-latex-math-in-chat-replies` | `4402b469` | #418 | Open draft, 0 files (`Initial plan`) | **Implemented clean-room (zero-dep pure Flutter)** |
| #426 | `copilot/fix-ca-not-trusted-android` | `8d0fb67c` | #417 | Open draft, 0 files (`Initial plan`) | **Already resolved in Ares 5.2.4 (#417 closed)** |
| #421 | `copilot/refs-409-builtin-tailscale-support-android` | `333509d5` | #409 | Open draft, 0 files (`Initial plan`) | **Exploratory — blocked on owner embedded-tsnet approval** |
| #420 | `copilot/feature-first-class-android-auto-support` | `b087cd59` | #252 | Open draft, 0 files (`Initial plan`) | **Exploratory — blocked on cold-process & Play policy** |
| #485 | `copilot/nextgen-fix-unread-chat-highlighting` | `3132a381` | — | Merged, ancestor of `1a55532d` | **Already merged** |
| #447 | `copilot/fix-chat-return-key-behavior` (`pr-447`) | `91cb856c` | — | Merged, ancestor of `1a55532d` | **Already merged** |
| #425 | `copilot/support-hermes-genui-cards` | `203d9f13` | — | Merged, ancestor of `1a55532d` | **Already merged** |
| #424 | `copilot/refs-415-add-nanobot-support` | `f0fa406e` | #415 | Merged, ancestor of `1a55532d` | **Already merged** |
| #419 | `copilot/fix-android-app-session-persistence` | `f451f40b` | — | Merged, ancestor of `1a55532d` | **Already merged** |
| #412 | `copilot/always-on-context-meter` | `ea758422` | — | Merged, ancestor of `1a55532d` | **Already merged** |

## Detailed Findings & Source Equivalence

### 1. PR #502 — Open workstream sessions from bot chat (`ba52d307`, Issue #498)
- **What it fixes:** Parses `@session:<id>` chips and Markdown `conduit://session/<id>[?profile=<p>]` links in NextGen chat replies, opening same-profile targets via `onOpenSessionId` (wired in `NgMainPage` and added to `NgParallelChatPane`) and cross-profile targets via pushed `BotChatPage(..., reportActivity: false)` without clobbering `AgentActivityBoard`.
- **Audit & hardening applied during port:**
  - Switched `_SessionChipSyntax` from `onMatch` returning `false` to `tryMatch` returning `false`, because in `package:markdown` `7.3.1` `InlineSyntax.tryMatch` returns `true` even when `onMatch` returns `false` without advancing `parser.pos` — which would otherwise hang `InlineParser` on `person@session:not-a-chip`.
  - Updated `BotChatPage` title rendering to omit `' · '` when `profile.trim().isEmpty`.
  - Verified provenance: `conduit://` links reject `..`, `/`, userinfo, ports, fragments, non-`profile` query params, and foreign hosts; `BotChatPage` uses `NgScope.of(context).connection` only (never cross-host credentials).
- **Evidence:** `test/rich_render_test.dart` (`workstream links and chips open stored session ids`).

### 2. PR #501 — Keep NextGen replies readable from the start (`9c5099c0`, Issue #494)
- **What it fixes:** Anchors incoming NextGen replies at their top edge in the reversed transcript and keeps the reader's passage stationary when scrolled away or navigating via find/timeline/history, resuming reply-start following on explicit send, steer, stop-and-send, retry, or Jump to Latest.
- **Audit & adaptation onto `1a55532d`:**
  - Preserved `TranscriptReaderState._reveal`'s `{double alignment = 0.32}` parameter alongside `{double? globalTop}` for `preserveEntry` (which `3a32f209` did not have).
  - Preserved `NgHistoryWindowBanner`, `NgStickyPromptOverlay`, `NgTimelineScrubber`, and `chat.returnToLatest()` in `TranscriptReader.onLatest` when `chat.viewingHistoryWindow` is `true`, plus pausing reply-following in `_jumpToTimelinePrompt` and refusing tail-jumps while `chat.viewingHistoryWindow` is `true`.
  - Added `box.attached && box.hasSize` guards around all `localToGlobal` calls so offstage/hidden routes never throw layout assertions.
  - Added `ScrollUpdateNotification` (`dragDetails != null`) invalidation and `tailGrew` gating for `reader.preserveEntry` so `chat.loadOlder()` prepending older history at the top of the reversed list never triggers `preserveEntry` or snaps the reader back to `offset = 0.0` (verified against `test/nextgen_long_chat_test.dart`).
- **Old-fail / New-pass evidence:** `test/nextgen_reply_scroll_test.dart` failed 7/9 tests on unpatched `1a55532d` and passes 9/9 after integration.

### 3. PR #427 — LaTeX math rendering gap (`4402b469`, Issue #418)
- **What PR #427 had:** 0 files changed (`Initial plan` only).
- **Codebase gap found:** `lib/core/render/rich_transcript.dart` (`MathBlock`) explicitly rendered raw text with `'Maths source'` / `'Inline maths source'` (`// The expression is shown as written; it is not typeset.`), and `lib/core/render/rich_blocks.dart` matched `$...$` via regex even inside backtick code spans.
- **Clean-room zero-dependency implementation:** Added `lib/core/render/latex_math.dart` (pure Flutter/Dart LaTeX AST parser + widget renderer with bounded depth/length, supporting `$...$`, `\(...\)`, `$$...$$`, `\[...\]`, fractions, roots, superscripts/subscripts, accents, big operators with limits, matrices/cases, Greek & math symbols, horizontal scroll for wide display math, graceful raw-source fallback, and currency/code-span preservation). Wired into `NgChatView`, `MarkdownFilePreview`, `DelegatedTaskTimeline`, and `MathBlock` (preserving `render_maths_source` / `render_inline_maths_source` l10n assertions in `test/render_strings_l10n_test.dart`), with zero `pubspec.yaml` or `pubspec.lock` changes.
- **Old-fail / New-pass evidence:** `test/latex_math_render_test.dart` failed on unpatched `1a55532d` and passes 2/2 after integration.

### 4. PR #426 — Android user-installed CA trust (`8d0fb67c`, Issue #417)
- **Finding:** Empty investigative PR (0 files changed). Linked issue #417 was closed on 2026-12-10 after user confirmation in 5.2.4. Ares already implements `AndroidUserCaStore` (`AndroidUserCaStore.kt` + `lib/core/services/android_user_ca_store.dart`) + `TlsClientFactory` (`SecurityContext(withTrustedRoots: true)` with `setTrustedCertificatesBytes`, no `badCertificateCallback`).
- **Verification:** `test/android_user_ca_tls_test.dart` passed.

### 5. PR #454 — Live workers gateway failure (`0139642c`, Issue #451)
- **Finding:** Empty investigative PR (0 files changed). Reporter saw `ng_the_gateway_connection_dropped_try_again` (`WorkspaceFailure.stale` / `WorkspaceFailure.mismatch` or non-`WorkspaceException` error in `WorkspaceWorkersScreen`) on Ares 5.0.x (`e648a02 + #448`); owner asked for Hermes revision and connection settings, which remain unconfirmed.
- **Verification:** `test/workspace_workers_wire_test.dart` and `test/workspace_workers_navigation_test.dart` passed on current tree.

### 6. PR #421 (`333509d5`, Issue #409) & PR #420 (`b087cd59`, Issue #252)
- Both are empty exploratory/assessment PRs (0 files changed) waiting on owner architectural/product/Play-policy decisions (embedded tsnet runtime; cold-process Android Auto reply & Play Store distribution). No experimental runtime or manifest/signing changes were packaged.
