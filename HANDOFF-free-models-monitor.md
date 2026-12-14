# Free models monitor — local handoff

## Intake and commit

- Feature commit: **`040f06f2006761502b461d53319d3f8ba48e8683`** on `h1/free-models-monitor`, based on `99363ec5`.
- Continued the existing dirty implementation; did not replace the lane with an older snapshot or modify INTEGRATION. The feature commit contains the preserved partial work and the subsequent corrections/tests/evidence.
- `pubspec.yaml` remains **5.2.4+6031**; no dependency, version, release-signing, tag, push or publication changes. Only a debug APK was installed, on the owned read-only AresShowcase35 emulator. No physical phone was used.
- All **91 feature-commit files** are enumerated in `artifacts/free-models/changed-files.txt`. This handoff and that manifest are a following documentation-only commit.

## Implemented and corrected

More → Free models, shared native Flutter catalogue/details/search/filter page; mirrored opt-in notification kinds in Free models and Settings; source/pricing links; permission/master-off explanations; existing notification history/provenance; account-fenced Free models notification routing, including Windows' local toast-ticket ledger. The parked Settings notification-panel guard is retained to match the parent's independently found fix.

Public catalogue adapters share a pure pricing/diff engine. All reported billable dimensions must be finite zero; missing/dynamic/negative pricing is not free or proven paid. Media token zeros alone do not establish media generation pricing. Empty, malformed, filtered, truncated, authentication-error, 429 and failed fetches cannot authorise removals. OpenRouter pagination checks totals, duplicate identities and changed totals. Removal requires two complete checks separated by five minutes, or explicit retirement; assigned paid transitions require actual positive pricing. Initial/re-enabled/cleared-history checks seed silently. Public rate limits do not mean retirement.

The original failing regression was a genuine implementation bug: an explicitly retired row with zero pricing entered the `currentFree` set and bypassed retirement processing. Retirement now takes precedence, including over an unknown-price branch. The assertion was preserved, not weakened.

Further corrections include native cross-engine commit ownership, stale-check ordering, durable write-ahead dedup/cleanup IDs, fail-closed persistence errors, enrolment revisions across off/on cycles, final persisted preference/account/active-scope checks after notification-plugin initialisation, deleted-account rejection, named-profile override isolation, credential-free endpoint-origin projection, and retained terminal identity generations. A headless worker cannot overwrite the selected foreground enrolment. Repeated binds do not replace their own running Android periodic job. The real Settings ↔ catalogue/reload test caught and fixed a SharedPreferences reload-versus-save race.

Android uses a persisted network-constrained JobScheduler job and an isolated Flutter engine running the real `freeModelsBackgroundMain`. It reuses existing engine-scoped approved account storage, has a 45-second native watchdog, and destroys the engine on completion/stop/opt-out. Shared Dart work has a 35-second budget. iOS registers BGAppRefreshTask in AppDelegate, schedules through the scene channel, has permitted identifiers/background mode/project references, expiration cancellation and a 25-second native watchdog. Existing SceneDelegate keyboard/viewport bridges remain intact. Desktop polling is app-open only.

## Source contracts and capture

Bounded anonymous GET capture: **2026-12-11T01:21:56.378823+00:00**. No inference requests, account keys, cookies or saved custom headers were sent to these sources.

| Source | Captured rows | Pages | Strictly free under production classifier |
|---|---:|---:|---:|
| OpenRouter | 764 | 2 | 12 |
| Nous | 414 | 1 | 1 |
| Vercel AI Gateway | 537 | 1 | 6 |
| Kilo | 472 | 1 | 13 |

URLs:
- `https://openrouter.ai/api/v1/models?limit=500&offset=0&output_modalities=all`
- `https://inference-api.nousresearch.com/v1/models`
- `https://ai-gateway.vercel.sh/v1/models`
- `https://api.kilo.ai/api/gateway/models`

`source-contracts.json` records original response hashes and checked totals; `public-catalogs.json` retains safe public metadata from the complete capture; `classified-source-report.json` is produced by the real Dart adapters. The merged capture's classifier test is **not** described as a transport-pagination test: separate regression fixtures exercise real adapter pagination. The observed Nous free row is `upstage/solar-mini-4-5:free`; the rest of its catalogue is not assumed free. Subscription inclusion/credits are not zero pricing. Other providers without a validated public pricing adapter remain unsupported.

## Verification

Working directory for every command:
`/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/free-models-monitor`

Logs live under `/Volumes/Storage/Hermes/workspace/ares-h1-parity/logs/`. Portable result pointers are in `artifacts/free-models/verification-summary.json`.

1. **Whole-project fatal-info analysis clean**:
   `flutter analyze --no-pub --fatal-infos`
   → `No issues found!` (`free-models-analyze.log`).

2. **Focused Flutter/notification/Windows regressions: 194 passed, 1 variant skip, 0 failed**:
   ```sh
   ARES_FREE_MODELS_SCREENSHOTS=1 ARES_FREE_MODELS_LIVE_CAPTURE=1 \
   flutter test --no-pub -j2 \
     test/free_models*test.dart test/notification*test.dart \
     test/turn_notification_service_test.dart test/nextgen_notifications_test.dart \
     test/nextgen_notification_settings_layout_test.dart \
     test/nextgen_notification_settings_platforms_test.dart \
     test/ongoing_chat_notification_test.dart test/linux_notification_approval_test.dart \
     test/server_profile_notification_routing_regression_test.dart \
     test/windows_toast*test.dart
   ```
   `free-models-focused-complete.log`. The skip is the parked-only test, exercised separately below. Includes source fixtures, malformed/filtered catalogues, scope/header/mTLS fingerprints, real selected-profile assignment collector paths, concurrent services, state/ledger/cleanup write rejection, held-response opt-out, held notification initialisation opt-out/scope change, persisted cross-engine enrolment revision, silent seeds, More navigation, details/search/filter, real Settings switch mirroring/reload, 320px/RTL/2x layout, denied-permission policy, Windows destination tickets and existing seven-kind/approval/ongoing/history regressions. It is not the full repository suite.

3. **Parked-only Dart no-op test: 1 passed**:
   `flutter test --no-pub --dart-define=ARES_PARKED_AUTOMOTIVE=true test/free_models_parked_test.dart`
   → stale consent/enrolment cannot trigger inventory, catalogue, headless work or enablement (`free-models-parked.log`).

4. **Android native unit tests: 5 passed in default and 5 passed in parked configuration**, zero failures/skips. Actual XML-derived summaries: `android-default-unit-result.json`, `android-parked-unit-result.json`.
   ```sh
   export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
   export GRADLE_USER_HOME=/Volumes/Storage/Hermes/gradle-home
   cd android
   G=/Volumes/Storage/Hermes/gradle-home/wrapper/dists/gradle-9.9.2-all/8gcrr1xgd8zr4y1n2fg3m4wzh/gradle-9.9.2/bin/gradle
   "$G" --no-daemon :app:testDebugUnitTest --tests '*FreeModelsBackgroundJobTest' :app:compileDebugKotlin
   "$G" --no-daemon "-Pdart-defines=$(python3 -c 'import base64; print(base64.b64encode(b"ARES_PARKED_AUTOMOTIVE=true").decode())')" \
     :app:testDebugUnitTest --tests '*FreeModelsBackgroundJobTest'
   ```
   Logs: `free-models-android-native.log`, `free-models-android-parked-native.log`. Tests cover persisted/network/interval scheduling and cancellation, stale-opt-out native preflight, a real Robolectric service context, sibling-engine lease exclusion and storage-owner detachment. Kotlin deprecation/baseline safe-call warnings are not suppressed.

5. **Android debug build and full iOS simulator build passed**:
   `flutter build apk --debug --no-pub`
   `flutter build ios --simulator --debug --no-pub`
   → `build/app/outputs/flutter-apk/app-debug.apk` and `build/ios/iphonesimulator/Runner.app`.
   Also `sh tool/native_tests/ios_typecheck.sh` passed against the real Flutter.framework, warnings as errors, including the new BG scheduler and existing scene/Apple sources. Logs: `free-models-android-build.log`, `free-models-ios-build.log`, `free-models-ios-typecheck.log`.

6. **Real Android OS → headless Dart → local notification smoke passed**:
   `python3 tool/smoke_free_models_emulator.py`
   Owned AresShowcase35, `emulator-5582`, read-only, no-window/no-snapshot. The script verifies the installed APK's SHA-256 equals the local debug build, uses a no-auth loopback gateway-metadata fixture, clears any earlier automatic seed after the process is gone, forces JobScheduler job 47291, verifies the real Dart entrypoint and engine cleanup, reads back a newly seeded real public catalogue, applies an explicitly controlled fixture-baseline delta, and verifies an actual OS local notification. It then changes the fixture to master-off and verifies native preflight cancels stale scheduled work. The local fixture server/reverse port are cleaned up; the owned emulator was subsequently shut down.

   Tested debug APK SHA-256:
   `b443a72d653dbba44d95dd9c98ecedf8f53d805bf6c2acb6401dbe02874d9a4b`
   Evidence: `android-smoke-result.json`, both `android-*-logcat.txt`, seeded state, scheduled-job/notification extracts, cropped actual alert PNG. **This is forced OS scheduling plus a controlled baseline delta, not a claim that a real new model was listed during testing or that natural closed-app timing/force-stop delivery was proved.**

7. `flutter gen-l10n` completed. All **58** `ng_free_models_` keys exist in **14 ARB files**, with actual translated values rather than bulk English placeholders (shared arrow/technical terms are legitimate). Existing unrelated Russian/Ukrainian plural warnings remain. No l10n/version files from INTEGRATION were copied over the lane.

## Actual screenshots

All under `artifacts/free-models/`:
- `more-entry.png`, `dashboard.png`, `catalogue.png`
- `assigned-removed.png`, `model-detail.png`
- `settings-switches.png`, `rtl-320-text2.png`
- `android-actual-local-alert.png`

The first seven are actual Flutter-rendered production widgets with clearly labelled demonstration model/gateway data and loaded real fonts, not drawn mock-ups. The last is a crop of the actual emulator OS notification, excluding sibling applications' shade content. Visual inspection confirmed readable labels and no unrelated app/private content in the retained alert crop.

## Coverage and remaining acceptance limits

- **Assignment coverage is deliberately partial, not claimed exhaustive.** The real collector reads the selected connection/profile's main route, fallback chain, auxiliary slots, available bot main-model metadata and scoped saved chat overrides/current-chat metadata. Other saved gateways, unselected profiles and agents' own separate fallback/auxiliary configuration are explicitly unknown. Headless checks do not create a private chat UI or workspace socket solely to enumerate bots; unavailable bot coverage stays unknown. Only fresh, positively read assignment references can produce assigned-unavailable alerts. This is a supported-scope monitor, not proof that every allocation throughout every Ares account was audited.
- iOS scheduler registration/project/scene code compiled in a full simulator build and type-check, but **physical iOS background execution, expiration and local-notification acceptance were not exercised**. No physical-phone installation was authorised. Natural Android scheduling, OEM/Doze/reboot behaviour and physical force-stop delivery are also not established by the forced-job smoke. iOS force-quit/Android force-stop can prevent background delivery; mobile periodic checks are best effort, not instant.
- Dedup uses fail-closed **at-most-once** reservations. A crash after reservation or an OS rejection may lose an alert; no exactly-once delivery guarantee is made. Catalogues remain browsable without alerts. Desktop polling requires the app to remain running.
- Windows Dart ticket/routing and existing toast regressions passed; this lane did not run a Windows-native binary or OS-toast acceptance session. An actual Android notification body-tap interaction was not driven by the native smoke; destination/provenance and real More navigation are covered separately by Dart/widget tests.
- The parent's full integration suite and final multi-platform/release builds remain the parent's gates. Do not merge an older snapshot of main/settings/More/ARB files over newer gap ports, root inset/keyboard fixes or the parked notification-panel guard. No full-suite or signed-release claim is made here.

## Issues encountered and resolved

- The existing retirement regression failed because zero pricing incorrectly outranked explicit retirement.
- The original native opted-out service test constructed an unattached Android Service; it now uses Robolectric's attached service context.
- A real mirrored-switch regression exposed the shared preference cache reload/save race; the final test passes through both pages and reload.
- An added smoke assertion showed an automatic initial seed can happen before a forced job. The harness now explicitly clears the fixture baseline after the app process is gone, then proves the forced cold headless seed, rather than mislabelling that earlier seed.
- One build invocation omitted JAVA_HOME and failed immediately; rerunning with the supplied JDK/Gradle environment passed. No fabricated build/runtime output was substituted.
