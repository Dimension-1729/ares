# Discover update-check investigation and hardening

## Intake and certainty

- Worktree: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/discover-update-crash`.
- Branch: `fix/discover-update-check-crash`, base `be907d5c76d8925bfedc8fa02a6027f2e152b0a3`.
- Implementation/evidence commit: **`4a6c4c2edc639599cc3087fdb46a63c968f4a59a`**. A following handoff-only commit adds this document.

**The particular phone termination is not diagnosed.** No phone crash log was available, no device/emulator was used, and the adversarial widget fixtures did not reproduce a real process exit, ANR or native crash. Do not describe the findings below as a confirmed native/OOM crash fix. This branch fixes independently reproduced update-check defects and preserves a regression for the older delivered build's expensive check/rebuild path.

The last delivered `b3d367c8` really composes **2,000 cards** during a held plugin check in the large fixture, failing the bounded-composition regression. The current lazy renderer, already delivered to the parent in the earlier lane, passes with **fewer than 30 pending-check card compositions**, no catalogue rebuild on animation ticks, fewer than 60 across check completion/refresh, and all 2,000 response entries retained. This proves avoidable UI-isolate work in the old delivered code, **not** an Android ANR/OOM diagnosis.

No real gateway update/check/install was invoked. All test traffic used injected protocol fixtures or existing loopback fixture servers; the tests reject update/apply RPC actions and skill POSTs. No signing, version/dependency change, push, tag, store operation, native flag, live-server restart or device installation was performed.

## Contracts inspected before changing validation

Read-only source inspection under `/Users/sam.russell/.hermes/hermes-agent`:

- `hermes_cli/web_routers/skills.py:127–144`: GET `/api/skills/hub/updates` returns `{updates: [{name, identifier, source}]}`; separate POST `/api/skills/hub/update` applies changes.
- `tui_gateway/methods_tools.py:1875–1880`: `plugins.manage`, `action: check` records metadata and returns `check_results` plus refreshed `plugins`; separate `update` / `update_all` actions apply changes.
- `hermes_cli/plugins_updates.py:47–67`: nullable `update_available` explicitly means unknown/uncheckable.
- Desktop `src/api/skills.ts:130–135`: the skill check uses the same route and 120s timeout.
- Desktop `src/store/agent-plugins.ts:757–817` and `app/capabilities/plugins/plugin-update-all.tsx:28–50`: check is read-only with owner/profile fencing; older/optional inventory answers and unsupported RPC codes `4017` / `-32601` are recognised.

The fix keeps a legacy bare-list skill response and the Desktop-style plugins-only inventory fallback. An absent availability value remains unknown; it is not coerced to false. Explicit check rows take precedence when present. Generic catalogue parsing is unchanged.

## Confirmed defects and changes

1. **False successful checks from malformed envelopes.** Generic `_rows` extraction silently returned an empty list for missing/null/wrong-type update payloads, causing “Everything is up to date.” Update-specific parsing now validates the result container, named row maps and availability types, returning a recoverable check error instead. Optional legacy text fields remain compatible.
2. **Plugin check lost its single-flight fence before inventory refresh finished.** A second click could start another per-plugin check in that gap; the baseline fixture recorded **two checks**, expected one. Busy state now spans the complete check + inventory refresh and is released in an owner-fenced `finally`.
3. **Callbacks could dispatch after controller disposal or disconnection.** Both check entry points now test current owner/epoch/connection admission before work, pass that admission to the admin request and fence replies. Both injected-controller and actual owned-view disposal paths are tested. A stale response cannot replace a newer profile's result or clear that profile's busy flag.
4. **All's toolbar observed the plugin busy flag while dispatching a skill check.** The actual All button remained enabled while its check was pending. It now observes the matching skill flag; the original check routing is otherwise preserved.
5. **Unknown plugin results were described as fully current.** Null availability now produces an explicit partial-check warning and Retry. Mixed results can show both a real available-update count and the partial warning; no automatic update is applied.
6. **Failure feedback lacked direct retry and could expose backend detail.** Error banners now offer Retry when supported/connected. Messages use translated safe copy plus HTTP/RPC code, never a remote traceback, private URL or response body. Unexpected programmer `Error`s are reported to Flutter diagnostics with a sanitised type-only exception instead of being silently swallowed; busy state still releases and inline failure remains visible.

The installed-data source, source SHA/install registry, owner/barrier rules, consent fences, mutation/update-all methods, restart/unknown-outcome warnings, categories/Tools/For You/media and the shared starfield painter were not rewritten. Search text and selected filters survive a failed check and retry. Public-directory consent remains independent: a user-initiated own-gateway metadata check adds no app-side public-directory requests, including during revocation/pop.

## RED / GREEN evidence

All evidence is under `artifacts/discover-update-crash/`. Logs retain real tool output with trailing whitespace normalised.

- `red.log`: first baseline run before production edits; **4 pass / 5 fail**. Reproduced malformed-success, duplicate check, disposed dispatch, unknown-result success and private failure-text defects.
- `red-all-busy.log`: focused All toolbar reproduction: expected disabled callback, actual live closure.
- `red-final-baseline.log`: final 47-test file against the untouched base production files: **23 pass / 24 fail**. New test/localisation scaffolding was retained so failures were semantic assertions, not compilation failures.
- `red-delivered-b3-large-check.log`: temporarily restored the original delivered `b3d367c8` controller/view in this lane only: expected fewer than 30 compositions, actual **2,000**. Both source restores and stashes were immediately undone.
- `green-targeted.log`: **47 passed, 0 failed**.
- `regression-163.log`: the earlier Discover/loader/sidebar/project regression set: **163 passed, 0 failed**.
- `capability-regression-clean.log`: admin, review blockers, localisation reasons, server plugins, theme guard and existing native-settings/card tests: **53 passed, 0 failed**.
- `analyze.log`: `flutter analyze --no-pub --fatal-infos` — **No issues found**.
- `git diff --check` passes. The full suite was not run here; parent owns final integration/full-suite/native verification.

**263 focused test passes.** Cases include the real toolbar in All / Plugins / Tools / Skills, 2,000 installed/catalogue/update entries, malformed/mixed/legacy response shapes, HTTP 401/403/404/405/500/504, RPC unsupported/denied codes, timeout, disconnect, rapid click, old/new owner/profile, actual owned disposal, consent/no-consent/revocation, privacy, honest unknown status, retry, RTL 320px / 2x text and preserved search/filter state. The intentional programmer-error diagnostic case is consumed/asserted by its test, not an unhandled test failure.

### Known inherited intake test failure — not hidden

`test/capability_navigation_test.dart`, “NextGen More opens capability controls”, fails on the untouched `be907` baseline as well as with this patch. It taps “Capabilities” at **y=1214.5 in a 1200px viewport** without ensuring visibility after More gained its pinned search field. `baseline-capability-navigation.log` proves this with all three Discover production changes stashed. That existing test is unchanged under this lane's “new tests only” scope; parent was notified to ensure the row is visible before tapping. Its fixture never enters the intended capabilities route, so this is not an update-check regression. Do not claim that every existing test passed.

### Reproduction / verification commands

```sh
DISCOVER_UPDATE_CAPTURE=1 flutter test --no-pub \
  test/discover_update_check_test.dart --reporter expanded

flutter test --no-pub \
  test/discover_responsive_test.dart test/space_loading_bar_test.dart \
  test/nextgen_sidebar_agents_test.dart test/sidebar_order_l10n_test.dart \
  test/discover_catalogue_test.dart test/discover_review_fixes_test.dart \
  test/discover_media_consent_revocation_test.dart test/discover_reconcile_test.dart \
  test/discover_page_test.dart test/discover_data_test.dart test/discover_l10n_test.dart \
  test/nextgen_sidebar_agents_l10n_test.dart test/nextgen_docked_sidebar_test.dart \
  test/nextgen_projects_test.dart test/project_sessions_tree_test.dart \
  test/context_usage_bar_test.dart test/nextgen_space_slider_loop_test.dart \
  --reporter expanded

flutter test --no-pub \
  test/capability_admin_test.dart test/capability_review_blockers_test.dart \
  test/capability_localisation_reason_test.dart test/server_plugins_test.dart \
  test/theme_source_guard_test.dart test/nextgen_settings_tailnet_card_test.dart \
  test/tailnet_connection_card_test.dart --reporter expanded
flutter analyze --no-pub --fatal-infos

# Original delivered-build comparison, with only its controller/view restored:
flutter test --no-pub test/discover_update_check_test.dart \
  --plain-name 'actual plugins toolbar checks are read-only and keep cards lazy' \
  --reporter expanded
```

## Localisation coordination

Before the ownership handover to the browser-zoom writer, one atomic write completed actual translations in all **14 ARBs** and generated Dart for exactly:

- `ng_discover_update_check_unavailable`: “The check could not finish. Check the connection and try again.”
- `ng_discover_update_check_partial`: “Some installed plugins could not be checked. Try again later.”

No further ARB edits or `gen-l10n` runs occurred after that steering message. Both completed keys are in implementation commit `4a6c4c2e`; `l10n-request.json` records the handover. Parent should semantically merge them with the zoom labels and regenerate once at integration. Existing Retry/error/count copy is reused. `l10n.log` contains only the pre-existing Russian/Ukrainian plural warnings.

## Captures and source changes

Actual production-widget renders with synthetic protocol fixtures, **not phone screenshots**:

- `pending.png`: indeterminate shared starfield feedback with existing catalogue cards retained.
- `failure-retry.png`: safe HTTP 503 explanation and actionable Retry.
- `retry-success.png`, `zero-updates.png`: real positive and explicit-empty metadata responses.
- `rtl-320-text2-failure.png`: narrow Arabic / 2x text failure state.
- `capture-sha256.txt`: actual PNG hashes. Captures are opt-in via `DISCOVER_UPDATE_CAPTURE=1`.

Production files: `capability_admin.dart`, `discover_controller.dart`, `discover_view.dart`; the two completed localisation keys and generated output. New tests/helper: `test/discover_update_check_test.dart`, `test/support/discover_update_capture.dart`. No More/history/settings, onboarding, room, native, connection-manager, dependency/identity or protected-test source was changed.

## Safe phone-crash follow-up for the parent/device coordinator

Do this only with the explicitly coordinated physical phone serial. Do not borrow the emulator/device from another writer, clear logs, reinstall, update skills/plugins or restart the gateway just to collect evidence.

1. Record the exact APK/version and tap time. Derive the installed package from the actual delivered APK/identity gate; do not assume the remote, `.dev` and `.localdebug` IDs are interchangeable. The base Gradle source uses `com.hermesagent.hermes_android` for the normal release, but the actual artefact must decide.
2. Keep evidence private on the host, not in the repository or chat:

   ```sh
   umask 077
   PRIVATE_DIR="$HOME/.hermes/cache/scratch/discover-device-evidence"
   mkdir -p "$PRIVATE_DIR"
   # Set SERIAL and PKG from the coordinated phone and verified APK identity.
   adb -s "$SERIAL" shell dumpsys activity exit-info "$PKG" \
     > "$PRIVATE_DIR/ares-exit-info.txt"
   # Read the matching historical PID/reason/time from that package's exit entry.
   adb -s "$SERIAL" logcat -b crash -d --pid="$CRASH_PID" -v threadtime \
     > "$PRIVATE_DIR/ares-package-crash.txt"
   ```

3. On Android versions supporting exit-info, distinguish low-memory/ANR, native crash and Java crash using that matching record. A missing Dart/Java crash stack is not proof of a native crash. For a nonfatal Flutter error, capture only that running app PID and error tags during a single **Check for updates** tap, then stop capture; do not tap Update all.
4. Review/sanitise locally before sharing: retain build, time, exit reason, exception type and relevant code frames; remove gateway URLs, headers, cookies, tokens, keys, account names, response bodies and chat text. Do not ask Sam to upload a full raw logcat or bugreport. Match PID and timestamp to avoid attributing another process/reused PID to this report.

Until that evidence or a matching device reproduction exists, the honest conclusion is: **the check flow is materially hardened and fixture-verified; the particular phone termination remains unconfirmed.** Parent should merge this with current native/onboarding/room/browser work, resolve the inherited navigation-test setup and run final integration before issuing the next APK.
