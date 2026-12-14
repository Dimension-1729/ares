# Handoff: Model Wheel & Modal Picker Safe Area (`h1/model-wheel-safe-area`)

Base commit: `21798070` (`feat/hermes-1.0-parity`)  
Branch: `h1/model-wheel-safe-area`

## Root Cause

The clipped footer in Zach's Samsung Galaxy S25 Ultra screenshot (`462x1000`, ratio `2.1645` -> `412x892` logical dp) is **inside the modal bottom sheet** (`_NgModelWheelSheet` in [lib/nextgen/ui/model_wheel_sheet.dart](lib/nextgen/ui/model_wheel_sheet.dart)), not the chat composer behind it (`NgChatView`'s `_composer` already wraps in `SafeArea(top: false)`).

Specifically:
1. `showNgSheet` ([lib/nextgen/ui/widgets.dart](lib/nextgen/ui/widgets.dart)) calls `showModalBottomSheet(..., useSafeArea: true, isScrollControlled: true, showDragHandle: true)`. Flutter's `ModalBottomSheetRoute` wraps `useSafeArea: true` sheets in `SafeArea(bottom: false, child: content)`, intentionally keeping the sheet's surface extending into the bottom system bar region and leaving bottom content clearance to the sheet child.
2. On Android 15+ edge-to-edge with three-button navigation, `MediaQuery.viewPadding.bottom` is `48` (or `72` scaled) and `HermesSystemUi` ([lib/core/widgets/hermes_system_ui.dart](lib/core/widgets/hermes_system_ui.dart)) paints the opaque navigation surface over that bottom strip while the OS three-button bar renders there.
3. `_NgModelWheelSheet._buildContent` previously only padded by `MediaQuery.viewInsetsOf(context).bottom` (keyboard height = `0` when closed) and had no `SafeArea` or bottom safe-area inset. Its bottom row (`ng-wheel-current` model pill + `_NgSpaceThinkingSlider` + hint text, plus local-device capability badges and cloud-providers row) therefore extended flush to `y = screenHeight` behind the three-button navigation bar.
4. `_ModelSheet` ([lib/nextgen/ui/model_sheet.dart](lib/nextgen/ui/model_sheet.dart)) and `_ModelChoiceSheet` ([lib/nextgen/ui/model_choice_sheet.dart](lib/nextgen/ui/model_choice_sheet.dart)) used `DraggableScrollableSheet` + `ListView` without keyboard `viewInsets` clearance, without `padding.bottom == 0 && viewPadding.bottom > 0` fallback when an ancestor strips `padding.bottom` without shrinking the `Navigator`, and with fixed `40`/`44` chip row heights that could clip at `textScale >= 2.0`.
5. Inside `_NgSpaceThinkingSlider`, the label rows used fixed non-flexible `Text` widgets with `Spacer()`, which could `RenderFlex overflow` on `320px` width at `textScale = 2.5`.

## Fix & Inset Reasoning

1. **Shared bottom clearance helper & wrapper** ([lib/nextgen/ui/widgets.dart](lib/nextgen/ui/widgets.dart)):
   - Added `ngSheetBottomClearance(BuildContext context)`:
     - Reads `keyboard = media.viewInsets.bottom`, `viewBottom = media.viewPadding.bottom`, and `padBottom = media.padding.bottom`.
     - When `padBottom > 0`, uses `math.max(padBottom, viewBottom)` (single inset: `24` for gesture nav, `48`/`72` for button nav, `0` on desktop/web).
     - When `padBottom == 0 && viewBottom > 0` (e.g., nested route / `MediaQuery.removePadding(removeBottom: true)`, keyboard open, or an outer `SafeArea`), checks `Navigator.maybeOf(context)?.context.findRenderObject()` (`RenderBox.localToGlobal` bottom `dy`) to compute `(navBottom - (media.size.height - viewBottom)).clamp(0.0, viewBottom)`. This preserves the full `viewBottom` inset when a route stripped `MediaQuery.padding.bottom` without moving the `Navigator` off the bottom of the screen, while returning `0` when an ancestor `SafeArea` or resized `Scaffold` already lifted the `Navigator` above the bar (preventing double-insetting).
     - Returns `math.max(keyboard, safeBottom)` so opening the soft keyboard (`300` >= `48`) never double-pads `300 + 48 = 348`, and dismissing the keyboard cleanly restores `safeBottom`.
   - Added `NgSheetInset` (`StatefulWidget` with post-frame sync on dynamic resizes when `padding.bottom == 0 && viewPadding.bottom > 0`) which clamps effective bottom padding to `constraints.maxHeight`, applies `Padding(padding: EdgeInsets.only(bottom: effective))` **outside** the scrollable sheet body, and strips `MediaQuery.padding.bottom` (`MediaQuery.removePadding(removeBottom: true)`) for descendants so inner `ListView`s never double-inset gesture or button nav bars.
   - Kept `showNgSheet` unchanged for unrelated sheets that already wrap their own `SafeArea` + `viewInsets` padding (avoiding double keyboard insets on `session_dock.dart`, `connect_screen.dart`, etc.).

2. **Model wheel sheet** ([lib/nextgen/ui/model_wheel_sheet.dart](lib/nextgen/ui/model_wheel_sheet.dart)):
   - Wrapped loading, error, empty, and main wheel states in `NgSheetInset`.
   - Clamped `_NgModelWheelSheet`'s `ConstrainedBox(maxHeight: ...)` to `math.min(cap, math.min(box.maxHeight, screenMax))` where `screenMax = media.size.height * 0.85 - bottomClearance` and `cap = (isLocal ? 560.0 : 500.0) * textScale.clamp(1.0, 1.5)`, keeping the `SingleChildScrollView` viewport strictly above the OS nav bar and soft keyboard on all screen sizes (portrait `412x892`, landscape `892x412`, narrow `320x520`, and `textScale = 2.0+`).
   - Made the current-model pill width responsive (`math.min(143.0, rowBox.maxWidth * 0.48)`), wrapped `_NgSpaceThinkingSlider` header/endpoint labels in `Flexible` with ellipsis, replaced the fixed `height: 32` capability badge box with `ConstrainedBox(minHeight: 32)`, and added horizontal inset/centering to the bottom hint text.

3. **Classic list/search model sheet & model choice sheet** ([lib/nextgen/ui/model_sheet.dart](lib/nextgen/ui/model_sheet.dart), [lib/nextgen/ui/model_choice_sheet.dart](lib/nextgen/ui/model_choice_sheet.dart)):
   - Wrapped `DraggableScrollableSheet` in `NgSheetInset` so both `_ModelSheet` (chat list/search fallback) and `_ModelChoiceSheet` (`showNgModelChoice`) clear three-button nav, gesture nav, and soft keyboard without double-insetting `ListView`.
   - Scaled chip-row `SizedBox` heights with `textScaler` (`math.max(40/44, base * scale)`) to prevent vertical clipping at large text scales while keeping `textScale = 1.0` layout identical.

## Verification

- **Static analysis (`--fatal-infos`)**:
  - `flutter analyze --fatal-infos`
  - Result: exited `0` (`No issues found! (ran in 16.5s)`).
- **Focused regression & layout suite (16 files, 275 tests passing)**:
  - Command:
    ```sh
    flutter test \
      test/model_wheel_safe_area_test.dart \
      test/nextgen_model_wheel_test.dart \
      test/bots_model_wheel_pick_test.dart \
      test/bots_profile_create_test.dart \
      test/bots_profile_edit_test.dart \
      test/bots_review_regression_test.dart \
      test/nextgen_model_picker_test.dart \
      test/model_picker_nextgen_sheet_test.dart \
      test/nextgen_model_switch_test.dart \
      test/nextgen_models_page_test.dart \
      test/theme_system_ui_test.dart \
      test/composer_keyboard_matrix_test.dart \
      test/context_composer_spacing_test.dart \
      test/desktop_composer_layout_test.dart \
      test/nextgen_dock_keyboard_test.dart \
      test/nextgen_parallel_keyboard_test.dart
    ```
  - Result: exited `0`; `All tests passed!` (`275` tests, including `7` new tests in [test/model_wheel_safe_area_test.dart](test/model_wheel_safe_area_test.dart) covering S25 `412x892` 3-button nav, `0`/`24`/`48`/`72` inset matrix, agent form `showNgModelWheelPicker`, `320x520` + `textScale 2.5` + `892x412` landscape, keyboard open `300` -> dismiss `0`, nested route `padding.bottom == 0` with `viewPadding.bottom == 48` vs `SafeArea`-lifted `Navigator`, and `_ModelSheet` / `showNgModelChoice`).

## Visual Artifacts (`artifacts/model-wheel-safe-area/`)

Captured via Flutter `RenderRepaintBoundary.toImage` (`ARES_WHEEL_PREVIEW=artifacts/model-wheel-safe-area`):
- Before fix (reproduction): [artifacts/model-wheel-safe-area/before-three-button-nav.png](artifacts/model-wheel-safe-area/before-three-button-nav.png)
- After fix (S25 `412x892`, 3-button nav `48dp`, dark): [artifacts/model-wheel-safe-area/fixed-three-button-nav-dark.png](artifacts/model-wheel-safe-area/fixed-three-button-nav-dark.png)
- After fix (agent form plain picker, `412x892`, 3-button nav `48dp`, dark): [artifacts/model-wheel-safe-area/fixed-agent-form-picker-dark.png](artifacts/model-wheel-safe-area/fixed-agent-form-picker-dark.png)
- After fix (landscape `892x412`, 3-button nav `48dp`, dark): [artifacts/model-wheel-safe-area/fixed-landscape-dark.png](artifacts/model-wheel-safe-area/fixed-landscape-dark.png)
- After fix (`textScale 2.0`, `412x892`, 3-button nav `48dp`, dark): [artifacts/model-wheel-safe-area/fixed-large-text-dark.png](artifacts/model-wheel-safe-area/fixed-large-text-dark.png)

## Limitations

- No Android emulator (`emulator` binary not installed; `adb devices` empty) was available in this workspace, so checks are Flutter widget/render tests and `RenderRepaintBoundary` PNG captures rather than on-device or AVD execution.
- Full repository test suite and APK/release tasks remain owned by parent integration.
