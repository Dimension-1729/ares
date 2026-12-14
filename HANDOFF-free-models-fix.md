# Free models fix — scoped handoff

## Commits and ownership

Worktree: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/free-models-fix`
Branch: `h1/free-models-fix`, initial base `71a72ed8`.

- **Fix code/tests:** `174b8c8ec8aa58472768f439e1e11092fc98c2ea`.
- **Existing parent maths fix carried unchanged:** `446404bf`, a cherry-pick of `7633b7d1`. Both have stable patch ID `6a9ca84330abdf8a7213dd3ee32c37b2f0eb7774`. It changes only `lib/core/render/latex_math.dart` and `test/latex_math_theme_test.dart`. INTEGRATION already has the equivalent parent fix; do not mistake this for a different maths implementation.
- This handoff and new evidence follow in a documentation/evidence commit. No application source was changed in the original monitor, integration or review worktrees. Original `artifacts/free-models/` evidence is unchanged.
- Version remains **5.2.4+6031**. No dependencies, licence payloads, signing configuration, release signing, pushes, tags, publication or physical-phone installation changed. Only the owned read-only AresShowcase35 emulator received a debug APK; it was shut down after the smoke.

## Review P1 #1 — aggregate scheduling after a per-kind opt-out

**Finding:** disabling either kind cancelled the native periodic job and desktop timer after a sibling-kind listener had already observed the old schedule. The sibling remained enabled in preferences but no periodic checks remained.

**Fix:** cancellation and scheduling now share a per-service operation queue. After cancellation/notification cleanup and after every platform scheduling await, reconciliation rereads the final aggregate master/per-kind policy and its enrolment revision. A still-enabled sibling gets a periodic job/app-open timer; all-off stays cancelled even after a held schedule acknowledgement. Existing opt-out epochs, account/active-scope fences and before-post eligibility remain in force. Queued cancellation does not grant the disabled kind permission to post.

Tests retain the independent review assertion and add both toggle directions, remaining-on then all-off, overlapping disable/re-enable while cancellation is held, late schedule acknowledgement after all-off, actual fake-clock desktop timer observations, and held catalogue responses which cannot post a disabled kind.

## Review P1 #2 — supported known-bot allocations and deferred decisions

**Finding:** the roster's known profile was read only for its main model. Existing profile-scoped fallback and auxiliary read contracts were skipped, so a bot-only fallback could never be an assigned-unavailable target.

**Fix:** the collector reads each validated known bot profile's main metadata, fallback chain and auxiliary tasks. It uses production `DashboardClient.getFallbackConfig(profile: ...)` and the existing `GET /api/model/auxiliary` contract, exposed through a backward-compatible optional `profile` argument on `getAuxiliaryModels`. Fallback schema/config and auxiliary reads have optional current-owner fences; the monitor supplies its captured binding/enrolment/account fence. Further bot requests stop after cancellation, owner revocation or the bot-read deadline. Only typed provider/model/kind/slot/label projections leave the read; raw configuration and credentials are not persisted or logged.

**Bounds:** at most **8 validated known bot profiles**, **2 workers**, and a shared **10-second roster/profile-read budget** per collection. Concrete unsupported/failed/capped/expired reads remain unknown. A bot with an inherited/empty main model still has its own fallback and auxiliary slots checked. Bot-only configured providers are included from positively read references. A named custom endpoint from the selected profile is not silently borrowed for a same-named bot endpoint.

**Headless versus foreground:** without a live roster reader, headless bot coverage remains unknown; it does not create a private chat UI or workspace socket just to claim coverage. A newly confirmed removed/paid model with an unresolved assignment decision now stores an account-scoped **`unavailableAlertPending` boolean** in its existing model record. The catalogue status can truthfully become Removed/No longer free without consuming the only possible bot alert. On a later complete catalogue check with fresh eligible assignment references, the existing WAL/dedup path delivers once. A replacement monitor/store round-trip is tested. Fresh unassignment clears the pending decision without claiming old bot references are current. Dynamic/unknown prices cannot release a pending paid alert; fresh paid proof is still required.

This is deferral, not a stale-allocation cache or an assertion that every bot-only alert can be sent immediately while the roster is unavailable. Unrelated saved gateways and profiles outside the bounded known roster remain explicitly outside checked coverage. Pre-fix historical terminal records are not replayed as a notification backlog.

## Three compatibility failures from the parent's full suite

1. **Theme source guard:** all seven fixed amber/green/orange Free models fallbacks now use active NextGen semantic tokens, active Hermes semantic tokens where installed, or the active `ColorScheme`. No guard exception or test bypass was added. New widget assertions verify actual Free status ink in both NextGen and a custom Classic `ColorScheme`. The unrelated old LaTeX literal was fixed solely by carrying the parent's existing `7633b7d1` patch.
2. **Settings reopening/mute contract:** the local reproduction showed `tap()` derived **(400, 782.5)** outside the **800×600** render tree after `ensureVisible`, before its new scroll/layout frame. The test now settles that frame and explicitly asserts the keyed control is hit-testable before tapping. All original live preference, persisted JSON, reopen and key-isolation assertions remain. No direct preference setter, skip or weakened expectation replaces the tap.
3. **AppDelegate source pin:** reviewed `99363ec5..71a72ed8`; the only intended source delta is the three-line Free Models BG scheduler registration. AppDelegate itself is unchanged by this fix. Only the expected local source SHA/comment in `third_party_notices_test.dart` was updated. Licence/copy-artifact assertions and all upstream licence bytes remain unchanged.

Verified AppDelegate SHA-256:
`c30f3c5f8e6fc3145467c6eca9210fedbd6ccf43ef2d432dbdfd15cce9dabfe3`

## RED → GREEN and commands

All commands ran in the **new fix worktree**, not the old full-suite worktree. Common log directory: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/logs/`.

### Independent review regressions

Copied the two scratch regressions to tracked names, changing the review-worktree support import to the local support import before the initial run. Their independent assertions were retained.

```sh
flutter test --no-pub --reporter expanded \
  test/free_models_scheduler_regression_test.dart \
  test/free_models_bot_assignments_regression_test.dart
```

- **Initial RED:** 0 passed, **2 failed** on the original production baseline: `free-models-fix-red.log`, copied verbatim to `artifacts/free-models-fix/review-red.txt`.
- **Final GREEN:** **28 passed, 0 failed** after expanding coverage: `free-models-fix-review-green.log`, copied to `artifacts/free-models-fix/review-green.txt`.
- The local exact Settings miss is retained as `free-models-fix-settings-red.log` / `artifacts/free-models-fix/settings-red.txt`.

### Analysis and focused compatibility/API regressions

`flutter analyze --no-pub --fatal-infos` → **No issues found** (`free-models-fix-analyze.log`).

```sh
ARES_FREE_MODELS_LIVE_CAPTURE=1 flutter test --no-pub -j2 \
  test/free_models*test.dart test/notification*test.dart \
  test/turn_notification_service_test.dart test/nextgen_notifications_test.dart \
  test/nextgen_notification_settings_layout_test.dart \
  test/nextgen_notification_settings_platforms_test.dart \
  test/ongoing_chat_notification_test.dart test/linux_notification_approval_test.dart \
  test/server_profile_notification_routing_regression_test.dart test/windows_toast*test.dart \
  test/settings_redesign_test.dart test/theme_source_guard_test.dart \
  test/third_party_notices_test.dart test/latex_math_theme_test.dart \
  test/provider_review_test.dart test/bot_fallbacks_test.dart \
  test/fallback*test.dart test/selected_profile_model_routing_test.dart
```

**383 passed, 1 parked-only skip, 0 failed** (`free-models-fix-focused.log`). This includes all original Free models/notifications/Windows targeted cases, the new blockers, the three compatibility failures, and existing fallback/profile/provider contracts affected by the optional API arguments. It is **not** a full repository or integration suite.

```sh
flutter test --no-pub --dart-define=ARES_PARKED_AUTOMOTIVE=true \
  test/free_models_parked_test.dart
```

**1 passed** (`free-models-fix-parked.log`), including stale enrolment/consent no-op behaviour.

### Native tests and compilation

```sh
export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
export GRADLE_USER_HOME=/Volumes/Storage/Hermes/gradle-home
flutter build apk --debug --no-pub
cd android
G=/Volumes/Storage/Hermes/gradle-home/wrapper/dists/gradle-9.9.2-all/8gcrr1xgd8zr4y1n2fg3m4wzh/gradle-9.9.2/bin/gradle
"$G" --no-daemon :app:testDebugUnitTest --tests '*FreeModelsBackgroundJobTest' :app:compileDebugKotlin
"$G" --no-daemon "-Pdart-defines=$(python3 -c 'import base64; print(base64.b64encode(b"ARES_PARKED_AUTOMOTIVE=true").decode())')" \
  :app:testDebugUnitTest --tests '*FreeModelsBackgroundJobTest'
cd ..
flutter build apk --debug --no-pub  # restore default variant after parked native tests
flutter build ios --simulator --debug --no-pub
```

- **5 default + 5 parked native tests passed**, no failures/skips; results parsed from actual Gradle XML into `android-default-unit-result.json` and `android-parked-unit-result.json` in the new evidence directory.
- Final default debug APK and full iOS simulator app built successfully. Logs: `free-models-fix-android-default.log`, `free-models-fix-android-parked.log`, `free-models-fix-android-build.log`, `free-models-fix-ios-build.log`.
- The built Dart kernel was checked for the new deferred-alert and aggregate-reconciliation implementation before the runtime test.

### Actual Android production-entrypoint smoke

```sh
# Only the owned read-only AresShowcase35 emulator, serial emulator-5582.
adb -s emulator-5582 install -r build/app/outputs/flutter-apk/app-debug.apk
ARES_FREE_MODELS_SMOKE_DIR=artifacts/free-models-fix \
  python3 tool/smoke_free_models_emulator.py
```

**PASS** (`free-models-fix-emulator-smoke.log`). This run used clean tracked application source, records source commit **174b8c8ec8aa58472768f439e1e11092fc98c2ea**, and verifies the installed APK's hash matches the local final debug build:

`1af9edca95a2f47b9c3b65fc70e2d1442f352b79fb2d7bb247771acc683da71c`

Proved: forced real JobScheduler invocation → production headless Dart → silent public-catalogue seed → actual local OS notification from an explicitly controlled baseline delta → native stale-enrolment cancellation after master-off → engine cleanup. The gateway metadata is an isolated no-auth loopback fixture; public catalogue GETs are real, with no paid inference calls. This does not claim a real new provider listing, natural scheduling timing, physical-device force-stop delivery or live production bot-account enumeration. New evidence is separate under `artifacts/free-models-fix/`; the original evidence directory is byte-unchanged. The new retained alert crop contains only Ares Dev, not sibling notifications. Server/reverse-port cleanup completed and emulator-5582 was shut down; emulator-5580 was untouched.

## Changed application/test files

Fix commit `174b8c8e` changes exactly these 14 files:

- `lib/core/free_models/free_models_assignments.dart`
- `lib/core/free_models/free_models_diff.dart`
- `lib/core/free_models/free_models_models.dart`
- `lib/core/free_models/free_models_monitor_service.dart`
- `lib/core/free_models/free_models_page.dart`
- `lib/core/services/connection_manager.dart`
- `test/free_models_bot_assignments_regression_test.dart`
- `test/free_models_scheduler_regression_test.dart`
- `test/free_models_domain_edges_test.dart` — now asserts both exact selected and bot profile read sets.
- `test/free_models_page_test.dart` — active Classic/NextGen ink assertions.
- `test/provider_review_test.dart` — fake method signature accepts the new optional arguments; assertions unchanged.
- `test/settings_redesign_test.dart` — settle layout and assert hit-testability; original persistence assertions retained.
- `test/third_party_notices_test.dart` — reviewed source SHA/comment only.
- `tool/smoke_free_models_emulator.py` — separate optional evidence directory and clean-source commit provenance.

The protected model-management test was not edited. No ARB, generated localisation, pubspec/version, native Kotlin/Swift implementation or existing licence artifact was changed by the fix commit.

## Remaining boundaries

- Only bounded known bot profiles on the selected gateway are enumerated. Caps, failed reads, missing live roster and unrelated accounts/profiles remain explicit unknown coverage, never a blanket claim of exhaustive allocation coverage.
- A pending bot decision waits for genuinely fresh eligible allocations plus current complete catalogue proof. No stale assignment projection is treated as current. Existing fail-closed at-most-once WAL semantics remain: a crash after reservation can lose an alert, not duplicate it.
- Native job watchdogs and shared headless budget are unchanged. Desktop polling remains app-open only. Physical iOS BG execution, natural Android Doze/reboot/force-stop delivery, actual notification-tap device interaction and Windows-native acceptance were not claimed by this pass.
- Parent owns the one final integration reconciliation/full suite and production APK gates. No full suite was launched here, and no extra review agents were started.
