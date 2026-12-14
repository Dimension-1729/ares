# Handoff: Cache Status UI (`h1/cache-status-ui`)

Base commit: `6c54d945` (`feat/hermes-1.0-parity`)  
Branch: `h1/cache-status-ui`

## Summary of Changes

1. **Shared compact cache status row above context meter**
   - Moved `VisibleStatusClock` and `PromptCacheStatus` into shared [lib/core/widgets/prompt_cache_status.dart](lib/core/widgets/prompt_cache_status.dart) and re-exported them from [lib/nextgen/ui/status_clock.dart](lib/nextgen/ui/status_clock.dart).
   - Updated [lib/core/widgets/composer_context_status.dart](lib/core/widgets/composer_context_status.dart) with `cacheStatus` (and optional `promptCacheWarmUntil` / `cacheNow`) rendered immediately above `composer-context-meter` (`composer-context-breakdown-toggle`), and updated [lib/nextgen/ui/chat_view.dart](lib/nextgen/ui/chat_view.dart) to pass `PromptCacheStatus` to `cacheStatus:` instead of `meterDetail:`, eliminating the old raw status text below the meter.
   - Styled the row as a compact pill aligned to the `16px` start inset (`EdgeInsetsDirectional.fromSTEB(16, 6, 16, 0)`) matching `ContextUsageBar`, using theme tokens (`NgColors` when present, `HermesTokens`, `Theme.of(context).colorScheme`), `tabularFigures()`, concise localized strings (`Cache warm · 4:32` / `Cache cold`), and distinct semantic labels (`Prompt cache warm, {time} remaining` / `Prompt cache cold`).
   - Preserves live server deadline authority (`NgUsage.cacheDeadline` / `chat.promptCacheWarmUntil` untouched) and renders `SizedBox.shrink()` with zero reserved gap when `until == null` or the status setting is disabled.

2. **Theme-aware custom-painted flame & snowflake icons with lifecycle/motion gating**
   - Implemented `PromptCacheIcon` (`_FlamePainter` for warm, `_SnowflakePainter` for cold) in [lib/core/widgets/prompt_cache_status.dart](lib/core/widgets/prompt_cache_status.dart) inside a fixed `14x14` `RepaintBoundary` driven directly by `CustomPainter(repaint: phase)` (no full-UI repaints or `setState` per frame; no packages/assets/fonts).
   - Warm flame uses subtle vertical breath and tip sway (`1800ms` seamless cycle); cold snowflake uses slow 60-degree 6-fold-symmetric rotation and gentle drift (`12s` seamless cycle). Warm <-> cold transitions use `AnimatedContainer` + `AnimatedSwitcher` (`200ms`, or `Duration.zero` under reduced motion).
   - Honours `MediaQuery.disableAnimations`, `WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations`, `TickerMode`, `ModalRoute.isCurrentOf`, and `AppLifecycleState` (`paused` stops ticking/animation; `resumed` restores); disposes controllers and timers cleanly with `mounted` guards.

3. **Per-device persisted Settings switches & startup hydration**
   - Added [lib/core/services/prompt_cache_ui_preference.dart](lib/core/services/prompt_cache_ui_preference.dart) (`promptCacheStatusEnabled`, `promptCacheAnimationEnabled` `ValueNotifier<bool>`s defaulting to `true`, backed by `SharedPreferences` keys `hermes_prompt_cache_status_enabled` and `hermes_prompt_cache_animation_enabled`). Corrupt/non-bool values fall back safely to `true`.
   - Loaded synchronously in `NextGenPreferences.load(prefs)` ([lib/nextgen/nextgen_preferences.dart](lib/nextgen/nextgen_preferences.dart)) and in the post-frame startup block in [lib/main.dart](lib/main.dart).
   - Added shared `SettingsItem` (`id: 'chat.prompt_cache_status'`, `SettingsCategory.chat`) in [lib/core/screens/settings_screen.dart](lib/core/screens/settings_screen.dart) so both Classic (`SettingsScreen`) and NextGen (`NgSettingsPage`) plus `SettingsBrowser` search expose live `"Prompt cache status"` (`settings-prompt-cache-status-switch`) and `"Animate cache icon"` (`settings-prompt-cache-animation-switch`). Disabling `"Prompt cache status"` disables `"Animate cache icon"` with an explanatory subtitle (`ng_cacheui_setting_animate_disabled_hint`) while preserving the stored animation preference across toggles and reloads, and issues zero Dashboard/model HTTP requests.

4. **Localization (all 14 ARBs)**
   - Appended 9 `ng_cacheui_*` keys in identical source order across all 14 ARB files (`app_en.arb`, `app_ar.arb`, `app_de.arb`, `app_es.arb`, `app_fr.arb`, `app_ja.arb`, `app_ko.arb`, `app_pt.arb`, `app_pt_BR.arb`, `app_ru.arb`, `app_uk.arb`, `app_zh.arb`, `app_zh_Hans.arb`, `app_zh_Hant.arb`) and regenerated `lib/l10n/app_localizations*.dart` via `flutter gen-l10n`.

## Verification Commands & Outputs

- **Localization generation & placeholder/order audit**:
  - `env -u PYTHONPATH flutter gen-l10n && dart run tool/check_l10n_placeholders.dart`
  - Result: exited `0`; `All 13 locales: complete source-ordered keys and matching placeholders/ICU structure.`
- **Static analysis (`--fatal-infos`)**:
  - `env -u PYTHONPATH flutter analyze --fatal-infos`
  - Result: exited `0`; `No issues found! (ran in 5.3s)`
- **Focused regression & unit/widget/screenshot suite (23 test files)**:
  - Command:
    ```sh
    env -u PYTHONPATH flutter test \
      test/h1_status_clock_test.dart \
      test/prompt_cache_status_ui_test.dart \
      test/prompt_cache_screenshots_test.dart \
      test/context_composer_spacing_test.dart \
      test/composer_meter_right_justified_test.dart \
      test/composer_context_meter_test.dart \
      test/context_usage_bar_test.dart \
      test/desktop_composer_layout_test.dart \
      test/composer_keyboard_matrix_test.dart \
      test/composer_review_regression_ng_test.dart \
      test/composer_recheck_regression_ng_test.dart \
      test/generation_speed_widget_test.dart \
      test/settings_redesign_test.dart \
      test/settings_platform_gating_test.dart \
      test/settings_licenses_test.dart \
      test/theme_source_guard_test.dart \
      test/theme_app_integration_test.dart \
      test/theme_palette_picker_test.dart \
      test/l10n_placeholders_test.dart \
      test/l10n_locales_smoke_test.dart \
      test/l10n_locale_resolution_test.dart \
      test/l10n_de_ng_regression_test.dart \
      test/l10n_ja_smoke_test.dart
    ```
  - Result: exited `0`; `All tests passed!` (`+276` reported test cases passing, 0 failures; note `test/context_composer_spacing_test.dart` runs its pixel golden on macOS and all layout assertions pass).

## Deterministic Screenshots

Capture harness: [test/prompt_cache_screenshots_test.dart](test/prompt_cache_screenshots_test.dart) (uses `RenderRepaintBoundary.toImage(pixelRatio: 1)` against live `NgChatView` and `NgSettingsPage` / `SettingsScreen` widgets with local `Roboto`, `MaterialIcons`, and `Geist` font loading and synthetic fixture data; no gateway or private data).

Re-capture command:
```sh
env -u PYTHONPATH flutter test test/prompt_cache_screenshots_test.dart
```

Generated artifacts under `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/cache-status-ui/`:
- `mobile-dark-warm.png` — `390x844` (`52256` bytes)
- `mobile-dark-cold.png` — `390x844` (`51770` bytes)
- `desktop-light-warm.png` — `1280x800` (`63672` bytes)
- `desktop-light-cold.png` — `1280x800` (`62808` bytes)
- `settings-mobile-dark.png` — `390x844` (`98362` bytes)
- `settings-desktop-light.png` — `1280x800` (`101032` bytes)

All six screenshots were visually inspected after generation.

## Files Touched

- Modified:
  - `lib/core/screens/settings_screen.dart`
  - `lib/core/widgets/composer_context_status.dart`
  - `lib/main.dart`
  - `lib/nextgen/nextgen_preferences.dart`
  - `lib/nextgen/ui/chat_view.dart`
  - `lib/nextgen/ui/status_clock.dart`
  - `lib/l10n/app_*.arb` (14 files) and generated `lib/l10n/app_localizations*.dart` (12 files)
  - `test/h1_status_clock_test.dart`
- Added:
  - `lib/core/services/prompt_cache_ui_preference.dart`
  - `lib/core/widgets/prompt_cache_status.dart`
  - `test/prompt_cache_status_ui_test.dart`
  - `test/prompt_cache_screenshots_test.dart`
  - `HANDOFF-cache-status-ui.md`

## Known Gaps / Notes

- Classic `ChatScreen` was previously retired in this branch in favour of `NgChatView`; shared footer behavior lives in `ComposerContextStatus` (`lib/core/widgets/composer_context_status.dart`) and shared settings live in `SettingsScreen` (`lib/core/screens/settings_screen.dart`), which hosts both Classic `SettingsScreen` and NextGen `NgSettingsPage`.
- Full unfiltered repository test suite and native Android/desktop builds were left to the parent integration workflow as instructed.
