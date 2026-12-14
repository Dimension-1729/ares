# Handoff: App Background / Keyboard Resume Stale Composer Gap

- **Branch:** `h1/keyboard-resume-insets` (from `21798070`)
- **Worktree:** `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/keyboard-resume-insets`

## Root Cause

1. **Mobile focus retention across background:** Flutter's `FocusManager._respondToLifecycleChange` is disabled on `TargetPlatform.iOS` and `TargetPlatform.android`. Neither `_NgChatViewState.didChangeAppLifecycleState` (`lib/nextgen/ui/chat_view.dart`) nor `_InputPanelState.didChangeAppLifecycleState` released active editable focus when the app entered background (`hidden`/`paused`), leaving `_focus.hasFocus == true` and an open `TextInputConnection` after the OS dismissed the soft keyboard.
2. **Pause/resume without a keyboard-hide metric:** On iOS (`FlutterViewController` / `FlutterSceneDelegate`) and some Android resume paths, minimizing the app while the keyboard is open can suspend/dismiss the OS keyboard without delivering a final `viewInsets.bottom = 0` frame to `FlutterView`. Upon returning to `resumed`, `Scaffold` (`NgMainPage` / `NgChatView`) still read the stale pre-background `MediaQuery.viewInsets.bottom` (~340 pt), shrinking `Scaffold.body` and leaving a giant empty black region below the composer above the home indicator until the user tapped the composer to reopen and dismiss the keyboard.
3. **Raw `FlutterView.viewInsets` duplication:** `keyboardHeightOf` (`lib/core/widgets/keyboard_room.dart`) and `aboveComposerMaxHeight` (`lib/core/utils/above_composer.dart`) read `View.maybeOf(context).viewInsets.bottom / view.devicePixelRatio` directly whenever an outer `Scaffold` removed `MediaQuery.viewInsets.bottom`, bypassing any `MediaQuery` reconciliation above `Scaffold`.

## Per-Platform Policy & Implementation

- **Shared Dart lifecycle & per-`FlutterView` inset guard (`lib/core/widgets/keyboard_room.dart`, `lib/core/utils/above_composer.dart`):**
  - Added `KeyboardInsetGuard` (idempotent per `viewId`, wired in `HermesApp` in `lib/main.dart`, `NgMainPage` in `lib/nextgen/ui/main_page.dart`, and `NgChatView` in `lib/nextgen/ui/chat_view.dart`).
  - Uses `View.maybeOf(context)` and per-view `view.devicePixelRatio` (never global `firstView`).
  - **Transient `inactive` (`resumed -> inactive -> resumed`):** Ignored (no unfocus, no `TextInput.clearClient`, no inset override) so notification shades, Face ID, and permission dialogs keep the keyboard intact.
  - **Actual background (`hidden`/`paused`/`detached` on iOS & Android only):** Releases active editable focus once per background transition via `releaseMobileFocusOnBackground` / `_focus.unfocus()`, preserving draft `text` and `TextSelection`, and snapshots the per-view physical bottom inset.
  - **Resume (`resumed`):**
    - If a hide metric (`0`) already arrived while backgrounded, no override is applied.
    - If `view.viewInsets.bottom > 0` without a background hide metric, `KeyboardInsetGuard` defaults to keyboard-hidden (`viewInsets.bottom = 0.0` while restoring `padding.bottom = max(padding.bottom, viewPadding.bottom)` so iPhone home indicator and Android 3-button/gesture nav safe areas remain intact) and queries `com.hermesagent.ares/viewport` (`getKeyboardInset`).
    - If the native platform confirms the keyboard is genuinely retained visible (`visible: true` and `bottomInset > 0`), the override clears immediately so the composer stays above the keyboard with zero overlap.
    - When a delayed `didChangeMetrics` arrives, an editable `TextField` in the same `FlutterView` gains focus, or `KeyboardInsetGuard.notifyUserKeyboardRequest(context)` fires on composer `onTap`, normal metric tracking resumes immediately.
  - Updated `aboveComposerMaxHeight` (`lib/core/utils/above_composer.dart`) to delegate to `keyboardHeightOf(context)`.
- **iOS (`ios/Runner/SceneDelegate.swift`):**
  - Added `AresViewportChannel` on `com.hermesagent.ares/viewport` (`getKeyboardInset`) observing `UIResponder.keyboard{Will,Did}ChangeFrameNotification`, `UIResponder.keyboard{Will,Did}HideNotification`, and `UIScene.didEnterBackgroundNotification`, and checking active `firstResponder` across `windowScene.windows`. Returns `{visible, bottomInset}` in points.
- **Android (`android/app/src/main/kotlin/com/hermesagent/hermes_android/MainActivity.kt`, `WindowViewport.kt`):**
  - Re-dispatches `WindowViewport.refresh(window.decorView)` on `onWindowFocusChanged(true)` in addition to `onResume()`.
  - Serves `com.hermesagent.ares/viewport` (`getKeyboardInset`) on Android R+ (API 30+) via `WindowInsets.Type.ime()` (returns `null` on `< API 30` so Dart falls back to its lifecycle default without confusing nav bar insets with IME).
- **Desktop (macOS / Windows / Linux) & hardware keyboard:**
  - `isMobileSoftKeyboardPlatform` returns `false`; `KeyboardInsetGuard` does not unfocus or reconcile metrics on desktop, leaving multi-window `FlutterView` focus restoration and hardware keyboard layouts unaffected.

## Coordination Note for `h1/model-wheel-safe-area`

- `lib/nextgen/ui/session_dock.dart`, `model_sheet.dart`, `model_wheel_sheet.dart`, `model_choice_sheet.dart`, and `test/model_management_screen_test.dart` were **not** modified in this lane.
- `ngAboveComposerMaxHeight` in `lib/nextgen/ui/session_dock.dart` (lines 1428–1433) still computes `math.max(media.viewInsets.bottom, view.viewInsets.bottom / view.devicePixelRatio)` directly. Once `h1/model-wheel-safe-area` merges, `ngAboveComposerMaxHeight` can call `keyboardHeightOf(context)` instead so cards stacked above the composer (`NgSessionDock`, `ComposerContextStatus`, `ComposerReferenceAssist`) also observe `0.0` during stale-inset reconciliation if the engine retains a stale non-zero `view.viewInsets.bottom`.

## Verification & Artifacts

### Semantic RED / GREEN Reproduction (exact same final bytes of `test/keyboard_resume_insets_test.dart`)
- **RED (`logs/keyboard-resume-red.log`)** on base `21798070` in detached temporary worktree:
  - Command: `flutter test --no-pub test/keyboard_resume_insets_test.dart`
  - Result: **4 passed, 8 failed** (semantic failures on stale composer gap / retained focus without IME across iOS, Android, rapid loops, chat switch, scroll preservation, portrait/landscape/nav variants, and `_InputPanel`; 4 control cases passed: transient `inactive`, retained-visible keyboard, desktop resume, per-`FlutterView` DPR).
- **GREEN (`logs/keyboard-resume-green.log`)** on `h1/keyboard-resume-insets`:
  - Command: `flutter test --no-pub test/keyboard_resume_insets_test.dart`
  - Result: **12 passed, 0 failed**.

### Rendered Widget Screenshots
- `artifacts/keyboard-resume/before-stale-gap.png` (captured on `21798070` via `ARTIFACT_OUT=artifacts/keyboard-resume/before-stale-gap.png flutter test --no-pub --dart-define=CAPTURE_ARTIFACTS=true --plain-name "capture keyboard-resume widget artifact" test/keyboard_resume_insets_test.dart`)
- `artifacts/keyboard-resume/after-reanchored.png` (captured after fix via `ARTIFACT_OUT=artifacts/keyboard-resume/after-reanchored.png flutter test --no-pub --dart-define=CAPTURE_ARTIFACTS=true --plain-name "capture keyboard-resume widget artifact" test/keyboard_resume_insets_test.dart`)

### Static Analysis & Dart Suites
- `flutter analyze --no-pub --fatal-infos lib/core/widgets/keyboard_room.dart lib/core/utils/above_composer.dart lib/main.dart lib/nextgen/ui/main_page.dart lib/nextgen/ui/chat_view.dart lib/core/workspace/parallel_workspace.dart lib/core/widgets/gateway_wake_controls.dart lib/core/widgets/kanban_dock.dart test/keyboard_resume_insets_test.dart`: **No issues found!**
- `flutter test --no-pub test/keyboard_resume_insets_test.dart test/composer_keyboard_matrix_test.dart test/nextgen_dock_keyboard_test.dart test/nextgen_parallel_keyboard_test.dart test/nextgen_foreground_catch_up_test.dart test/nextgen_pane_resume_test.dart test/desktop_composer_layout_test.dart test/hermes_deeplink_platform_test.dart test/attachment_pdf_native_registration_test.dart`: **153 passed, 0 failed.**
- `flutter test --no-pub test/composer_recheck_regression_ng_test.dart test/composer_review_regression_ng_test.dart test/nextgen_notifications_test.dart test/keep_awake_lifecycle_test.dart`: **50 passed, 0 failed.**

### Native Verification & Limitations
- iOS Swift type-check against real `Flutter.framework` (`arm64-apple-ios15.0-simulator`, `-warnings-as-errors`):
  - `xcrun swiftc -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target arm64-apple-ios15.0-simulator -typecheck -F "/opt/homebrew/share/flutter/bin/cache/artifacts/engine/ios/Flutter.xcframework/ios-arm64_x86_64-simulator" -warnings-as-errors ios/Runner/SceneDelegate.swift apple/AresApple.swift ios/Runner/PhoneUse/*.swift` -> passed (`SWIFT_TYPECHECK_OK`).
  - Note: `./tool/native_tests/ios_typecheck.sh` currently fails on base too because it omits `ios/Runner/PhoneUse/*.swift` from its `swiftc` arguments.
- **Limitations:** No full iOS simulator app build/run (`ios/Pods` not installed in worktree) and no Android Gradle Robolectric run (`gradlew`/`gradle` not present in worktree) were executed in this lane; parent owns full suite and native verification after lane merge.
