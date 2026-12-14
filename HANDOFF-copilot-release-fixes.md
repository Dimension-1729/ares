# Handoff: `h1/copilot-release-fixes`

- **Branch:** `h1/copilot-release-fixes` (based on `1a55532d`)
- **Audit Artifacts:**
  - `artifacts/copilot-release-audit/REPORT.md`
  - `artifacts/copilot-release-audit/prs.json`

## Included Functional Fixes

1. **PR #502 (`ba52d307`, Issue #498) — Workstream Session Links (`@session:` & `conduit://session/`)**
   - `lib/core/screens/bots_screen.dart`: added `BotChatPage.reportActivity` (default `true`) and clean title formatting when `profile` is empty.
   - `lib/nextgen/ui/parallel_chat_pane.dart`: wired `onOpenSessionId` to `_resume`.
   - `lib/nextgen/ui/chat_view.dart`: added `_SessionChipSyntax` (using `tryMatch` so invalid `@session:` tokens never stall `InlineParser`), `_sessionLink` strict URI validation, and `onTapLink` routing using `NgScope.of(context)` (`onOpenSessionId` on matching profile; `BotChatPage(..., reportActivity: false)` otherwise, same connection only).
   - `test/rich_render_test.dart`: added `'workstream links and chips open stored session ids'`.

2. **PR #501 (`9c5099c0`, Issue #494) — NextGen Reply-Start Scroll & Reading Position Preservation**
   - `lib/core/widgets/transcript_reader.dart`: added `preserveEntry(Object id, double globalTop)` while preserving `alignment` parameter on `_reveal`.
   - `lib/nextgen/ui/chat_view.dart`: added reply-start anchoring (`_alignReplyStart`, `_queueTranscriptAnchor`, `_pauseReplyFollowing`) integrated with `NgHistoryWindowBanner`, `chat.viewingHistoryWindow` / `returnToLatest()`, `NgStickyPromptOverlay`, `NgTimelineScrubber`, `attached && hasSize` RenderBox guards for offstage/hidden routes, mid-drag `ScrollUpdateNotification` invalidation, and `tailGrew` gating so `loadOlder()` prepends never trigger `preserveEntry`.
   - `test/nextgen_reply_scroll_test.dart`: 9 regression tests covering streaming reply-start anchoring, successive sends, reading mid-reply, idle/steer/stop resume, reader in history, find navigation, history windows, and offstage routes.

3. **PR #427 (`4402b469`, Issue #418) — Clean-Room Zero-Dependency LaTeX Math Rendering**
   - `lib/core/render/latex_math.dart`: pure-Flutter/Dart LaTeX parser & renderer (`LatexBlockMathSyntax`, `LatexDisplayInlineMathSyntax`, `LatexInlineMathSyntax`, `LatexMathBlockBuilder`, `LatexMathInlineBuilder`, `LatexMathView`) supporting `$...$`, `\(...\)`, `$$...$$`, `\[...\]`, fractions, roots, sub/superscripts, accents, big operators with limits, matrices/cases, Greek & math symbols, raw-source fallback, and currency/code-span protection. **Zero new pub dependencies (`pubspec.yaml` and `pubspec.lock` untouched).**
   - `lib/core/render/rich_blocks.dart`: removed regex math pre-splitting so inline code spans and fenced code blocks are respected by `package:markdown`.
   - `lib/core/render/rich_transcript.dart`: updated `MathBlock` to typeset via `LatexMathView` while preserving localized `render_maths_source` / `render_inline_maths_source` labels.
   - Wired into `lib/nextgen/ui/chat_view.dart`, `lib/core/widgets/markdown_file_preview.dart`, and `lib/core/widgets/delegated_task_timeline.dart`.
   - `test/latex_math_render_test.dart`: regression tests for inline/display math, currency & code preservation, and malformed/unclosed fallback.

## Merge Overlap Notes for Parent Integration

- **`lib/nextgen/ui/chat_view.dart`** is also modified by the in-progress keyboard lane (`e350cb22`, `h1/keyboard-resume-insets`). Changes are in non-overlapping regions (`_appBackgrounded`/`KeyboardInsetGuard` in `e350cb22` vs transcript scroll anchoring, `_AssistantBlock` syntaxes/links in this lane), with only the `NgChatViewState` field block (`_focus`/`_reader`/`_scroll`) adjacent. Keep both when merging.
- **`pubspec.yaml`**, **`pubspec.lock`**, **`test/model_management_screen_test.dart`**, **`lib/main.dart`**, **`lib/core/widgets/keyboard_room.dart`**, **`lib/core/utils/above_composer.dart`**, **`lib/nextgen/ui/main_page.dart`**, and model-wheel files (`e2d43122`) were **not** modified.
- No new l10n strings were added; all 14 locale ARB files remain untouched.

## Verification Commands & Exact Results

- **Static analysis:**
  ```sh
  flutter analyze --fatal-infos
  ```
  Result: `No issues found! (ran in 5.4s)`

- **Targeted regression & related test suite (run after final edit):**
  ```sh
  flutter test \
    test/nextgen_reply_scroll_test.dart \
    test/latex_math_render_test.dart \
    test/rich_render_test.dart \
    test/render_strings_l10n_test.dart \
    test/render_recheck_blockers_test.dart \
    test/nextgen_long_chat_test.dart \
    test/nextgen_server_timeline_test.dart \
    test/nextgen_sticky_prompt_header_test.dart \
    test/nextgen_timeline_scrubber_test.dart \
    test/transcript_timeline_ownership_test.dart \
    test/nextgen_parallel_keyboard_test.dart \
    test/workspace_workers_wire_test.dart \
    test/workspace_workers_navigation_test.dart \
    test/android_user_ca_tls_test.dart
  ```
  Result: `132` tests executed, `132` passed, `0` failed, `0` skipped.

- **Old-fail -> New-pass proofs:**
  - `flutter test test/nextgen_reply_scroll_test.dart` on unpatched `1a55532d`: `2` passed, `7` failed -> after fix: `9` passed, `0` failed.
  - `flutter test test/latex_math_render_test.dart` on unpatched `1a55532d`: `1` passed, `1` failed -> after fix: `2` passed, `0` failed.

## Remaining Owner Decisions / Blocked Investigative Copilot PRs

1. **PR #454 / Issue #451 (Live workers gateway failure):** Empty PR (`0139642c`). Awaiting reporter's Hermes revision and connection settings to diagnose whether the 5.0.x report was a stale `WorkspaceTarget`, identity mismatch, or non-`WorkspaceException` surfaced as `ng_the_gateway_connection_dropped_try_again`.
2. **PR #426 / Issue #417 (Android user-installed CA trust):** Empty PR (`8d0fb67c`). Issue #417 is closed as fixed in 5.2.4 via `AndroidUserCaStore` + `TlsClientFactory`; PR #426 can be closed on GitHub when ready.
3. **PR #421 / Issue #409 (Built-in Tailscale support):** Empty PR (`333509d5`). Blocked on owner approval of embedded `tsnet` runtime packaging/licensing/binary size.
4. **PR #420 / Issue #252 (Android Auto):** Empty PR (`b087cd59`). Blocked on cold-process reply delivery design and Google Play policy decisions.
