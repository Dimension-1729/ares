# Handoff: Native Annotate Install/Teardown Lifecycle Fix

- **Branch:** `h1/annotate-native-lifecycle` (branched from `bc028baf`)
- **Worktree:** `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/annotate-native-lifecycle`

## Root Cause
In `AgentBrowserController.startAnnotate()` (`lib/core/agent_browser/agent_browser_controller.dart`), an eager `unawaited(rawInstallFuture.then(...))` listener was registered **before** `await rawInstallFuture.timeout(annotateInstallTimeout)`:
1. When `rawInstallFuture` resolved normally on real native `WKWebView`, Dart ran the pre-registered `.then(...)` callback before the `await` continuation could set `_annotateMode = true`.
2. Because `_annotateMode` was still `false` (only `_annotateStarting` was `true`), `!_annotateMode` evaluated to `true` and immediately queued `_teardownAnnotateOverlay(_annotateSessionId)`, destroying every successful native overlay.
3. Additionally, the post-await cancellation/staleness branch unconditionally incremented `_annotateSessionId` and tore down the DOM overlay even when a newer annotate session had already superseded the old attempt, allowing a stale install completion or timeout to clobber a newer active overlay.

## Fix Summary
- `lib/core/agent_browser/agent_browser_controller.dart`:
  - Replaced the eager pre-await `rawInstallFuture.then(...)` listener with explicit install-attempt ownership checks (`_isAnnotateStartAttemptCurrent(session, startGen, engine)` checking `_disposed`, `_isOpen`, `identical(_engine, engine)`, `_annotateStarting`, `!_annotateMode`, `_annotateSessionId == session`, `_pageGeneration == startGen`, `_appForeground`, `_viewMounted`).
  - Added `_teardownOrphanAnnotateInstallIfIdle(engine)` so late-install cleanup detaches orphan overlays on timeout, cancel (`stopAnnotate`), navigation, background, or unmount **only** when `!_disposed && identical(_engine, engine) && !_annotateMode && !_annotateStarting` — never destroying a newer starting or active session.
  - Only attaches the post-timeout `.then(...)` orphan cleanup when `timedOut == true` (and runs idle orphan cleanup on non-timed-out superseded completions).
  - Increments `_annotateSessionId` in `dispose()`.
  - Kept `AgentBrowserAnnotateScript`'s Dart-owned epoch/session install and unconditional teardown semantics unchanged.

## Regression Coverage
- `test/agent_browser_annotate_review_fixes_test.dart`:
  - Added `_StatefulAnnotateDom` + `_createStatefulAnnotateController` backed by `FakeAgentBrowserEngine` with persistent `overlayInstalled`, `hostCount`, `installedSession`, `teardownCalls`, `drainCalls`, and `syncedMarkers` state.
  - Added `Annotate native install/teardown lifecycle (stateful DOM)` regression tests covering:
    - Immediate microtask and async delayed install success surviving microtask ordering with overlay intact and pick polling functional.
    - Install timeout followed by late completion detaching the orphan overlay.
    - Cancel/restart and timeout/restart races where stale install completion cannot destroy a newer active or starting overlay.
    - Navigation, app background, view unmount, and controller dispose detaching late overlays safely without post-dispose JS calls.
  - Verified the final regression test bytes fail against `bc028baf` (no compile failures; fails on `overlayInstalled == true` assertions) and pass with the fix.

## Verification Summary
- `flutter analyze` on `lib/core/agent_browser` and all 8 `test/agent_browser_*.dart` files: passed (`No issues found!`).
- Focused `flutter test --no-pub` across all 8 `agent_browser_*` test files (75 tests total): all passed.
- Native macOS `WKWebView` (`WebViewFlutterAgentEngine`) probe (`artifacts/native-annotate-fixed/`):
  - Production controller `summary`: `allPassed: true`, `stepsTotal: 8`, `stepsPassed: 8`, `stepsFailed: 0` (no diagnostic bypasses triggered).
  - Limitations: DOM click/drag/Escape inputs were dispatched via evaluated synthetic DOM events (`isTrusted = false`), not OS-level hardware pointer/keyboard events; macOS `WKWebView` is metadata-only (`supportsRegionScreenshot = false`), so these runs do not validate iOS, Android, or Windows WebView2 pixel cropping.
