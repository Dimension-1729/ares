# Host browser viewer zoom + Room translations handoff

## Integration

Worktree: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/browser-viewer-zoom`
Branch: `feat/agent-browser-viewer-zoom`, base `a6fadb8826dba17b9c014567e920737b06f533b2`.
Verified code commit: **2186b2323ca457fd904785e7413d83927c41a70a** (this documentation is a subsequent commit).

Merge this branch, preserving ancestry:
- `9e9b27d7`: atomic working Host browser zoom, three translated keys, widget regressions.
- `0b39c2ef`: conflict-free merge of completed `fix/room-send-diagnostics-recovery`, preserving original `8f9f165ce426aa8006e8f749ca6f470151b506c6` and `69166cf94dd9380760f5f3fcbc899a9733208f13`. Parent already has those original commits via its Room merge; do not duplicate them with new cherry-picks.
- `79ecab9365cc90cf905debc752b5eae40bde995e`: Room presentation localisation, 13 keys in all 14 ARBs, typed outcomes, additional locale/layout and stale-input regressions.
- `2186b2323ca457fd904785e7413d83927c41a70a`: visually distinguish selected local Move/remote Control, avoid duplicate screen-reader percentage announcements.

**Parent semantic-merge requirement:** this lane intentionally did NOT merge Discover or native follow-ups. Preserve parent's `ng_discover_update_check_unavailable` and `ng_discover_update_check_partial` in every ARB along with our 3 Zoom + 13 Room keys; regenerate localisation Dart once from the union, rather than replacing generated files with this lane's versions. Keep parent's native/R8 fix. Only newly inserted ar/de keys were moved to the English source-order anchor; no pre-existing translations were reordered or reformatted wholesale.

No version/pubspec/dependency/native/build/signing/settings/More/onboarding/Discover edits, no live browser interaction or plugin setup, no real Room sends, no gateway restarts/configuration changes, no emulator/phone installation, no signing/push/tag/publication.

## Working viewer behaviour

Primary production path: `NgHostBrowserPage` → new `HostBrowserImageViewer`. Both the normal page and existing chat sheet instantiate this same path. The separate on-device `agent_browser_pane.dart` WebView and its capture/crop protocol were not modified.

- Local pinch/pan, 1x–4x bounded zoom, double-tap 2x/reset, Zoom in/out/Reset-to-fit buttons, locale-formatted percentage, 48px hit targets and accessible tooltips.
- Watch-only never sends input. With explicit server-permitted Control enabled, a selected **Move** hand mode pans locally; selected **Control** pointer mode preserves host clicks and one-finger host scrolling. The selected mode is visibly highlighted. The existing interleaving-with-Hermes warning and consent/capability gate remain.
- Pinch, stationary two-finger sequences, trackpad pan/zoom, Ctrl/Meta+wheel, zoom buttons and reset are always local. Ordinary wheel in Control-pointer mode preserves batched host scrolling; wheel in Move/watch mode pans locally.
- No remote action on pointer-down. A single host click waits the standard double-tap interval; a second finger cancels pending taps/wheel batches, with multi-pointer cancellation sticky until every finger lifts. Local controls and disposal cancel pending work too. Legacy click tests now wait for that intentional disambiguation delay; assertions were retained.
- One controller owns painting and inverse mapping. Incoming logical viewport coordinates are mapped by `T^-1` **once**, then `(scenePoint - imageRect.topLeft) / imageRect.size`. Outside-image/letterbox touches are rejected, not clamped into clicks. `Transform.transformHitTests=false` prevents applying another inverse before the outer listener receives the event. The server already converts these fractions to its current CSS viewport; no DPR/CSS multiplier is added on the client.
- Bounds centre images smaller than the viewport and constrain larger ones so they cannot be lost. Reset restores identity/fit and centre.
- Fresh frame bytes/etags for the same source/tab/viewport preserve transform. Actual source/gateway, opaque tab owner, selected tab, remote dimensions or fitted layout changes reset it. Controllers/timers are disposed with that scene.
- Late frame results/errors are fenced to their requested owner/tab. Queued visual inputs also recheck owner, tab, Control, lifecycle and captured remote geometry before execution, so old coordinates cannot target a replacement view.
- Zoom animation/repaint is confined to this viewer. Existing polling cadence, conditional frame requests and bounded width contract (320–1600) are unchanged; gestures cause no capture-request burst. This enlarges existing raster pixels, **not a new resolution or remote browser zoom**.

An eager image gesture-arena claim is deliberate: a standard deferred scale recognizer lost one-finger movement to the surrounding ListView. Claiming the image's arena does not send input; routing remains deferred until gesture classification completes. The surrounding page still scrolls outside the image.

## Room presentation-only localisation

`lib/core/l10n/room_send_l10n.dart` maps numeric code + exact allowlisted canonical reason to generated translations. It never accepts raw server message/detail as display text.

`BotRoomScreen` now retains a typed `RoomSendFailurePresentation` (code/reason/tri-state admitted), formats it at build time, and uses the generated `{explanation:String, code:int}` RPC formatter. A visible refusal follows a locale change without another Send. The capability banner and fixed execution-problem header are translated too. Numeric RPC code remains visible.

The service's English `RoomRefusal.sendExplanation` diagnostic API is untouched. No changes to Send wire payloads, admitted tri-state, exact receipt validation, intent IDs/retry idempotency, unknown-outcome locking, attachment retention, worker controls or server dispatch were made. Existing refusal/privacy assertions remain. This is a client fix/localisation, **not evidence that the historical gateway cause is known or a real message now executes**.

## Actual verification

Evidence root: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/`.

- `browser-zoom-final-bytes-red.log`: final unchanged widget-test bytes against the original page actually failed: visible image scale **1.0**, expected >1.5. Baseline source was swapped only in the owned page and restored exactly in `finally`.
- `browser-zoom-final-bytes-green.log`: those identical final test bytes passed against the production implementation. Exact test SHA and baseline source in `browser-zoom-red-green-test-sha.json`.
- `browser-zoom-focused.log`: **99 passed**, browser viewer/transport/dock plus on-device browser controller and crop/security regressions. New cases include clamp/pan/reset, recurring frames, letterboxing and known-source coordinate mapping after zoom/pan, Control pinch/double tap/stationary multi-touch, wheel/trackpad routing, geometry/rotation, tabs/source changes, stale queued input, late old-tab errors, disposal and narrow RTL/2x hit targets.
- `browser-zoom-room-99.log`: **99 passed**, original 24 Room recovery tests plus the requested Room/admission cohort.
- `browser-zoom-room-locales.log`: **43 passed**, new Room locale/privacy/locale-change/320px-2x tests plus existing full placeholder/order, locale smoke and theme-source guards.
- `browser-zoom-combined.log`: **241 passed, zero failed**, one final combined run of all these unique test files after the final source changes. Individual cohort counts are not additional unique tests.
- `browser-zoom-analyze.log`: `flutter analyze --no-pub --fatal-infos`, **no issues**.
- `browser-zoom-verification.json`: exact source commit, parsed counts and PNG hashes/dimensions. Fit and reset PNGs are byte-identical.

Reproduction commands (normal locked dependencies, no live services required):

```sh
flutter pub get --enforce-lockfile
flutter gen-l10n
flutter analyze --no-pub --fatal-infos

ARES_BROWSER_ZOOM_CAPTURE=/absolute/path/to/fixture-captures \
flutter test --no-pub \
  test/host_browser_zoom_test.dart test/host_browser_page_test.dart \
  test/host_browser_transport_test.dart test/nextgen_host_browser_dock_test.dart \
  test/agent_browser_controller_test.dart test/agent_browser_annotate_pack_test.dart \
  test/agent_browser_annotate_platform_security_test.dart test/agent_browser_annotate_redaction_test.dart \
  test/room_send_recovery_test.dart test/cross_machine_rooms_and_relay_test.dart \
  test/group_chat_actions_test.dart test/room_settings_and_create_test.dart \
  test/room_migration_completion_test.dart test/bots_room_member_target_test.dart \
  test/remote_workspace_wire_test.dart test/android_prompt_admission_test.dart \
  test/voice_rpc_admission_test.dart test/room_send_l10n_test.dart \
  test/l10n_placeholders_test.dart test/l10n_locales_smoke_test.dart \
  test/theme_source_guard_test.dart
```

## Captures inspected

Eight actual Flutter widget PNGs under `artifacts/browser-zoom-captures/` (external evidence root above), all labelled synthetic, never live browser/Room content:
- `01-fit-synthetic.png`, `02-zoom-synthetic.png`, `03-pan-synthetic.png`, `04-reset-synthetic.png`: decoded numbered grid, real fonts, 100%/400%, bounded clipping and reset.
- `narrow-ar-synthetic.png`, `narrow-de-synthetic.png`: 320 logical px, 2x text, separated 48px controls, highlighted pointer mode, RTL and safe image clipping.
- `room-error-ar-320-2x-synthetic.png`, `room-error-de-320-2x-synthetic.png`: real translated inline worker guidance, numeric RPC 4123, kept draft, no private server diagnostic text. The long German message continues vertically in its scrollable page; no horizontal overflow/overlap. Regression tests scroll lazy controls into view and assert the Refresh action lays out after the full message and remains enabled.

Real fonts/image decoding are awaited before capture; `toImage/toByteData` runs inside `tester.runAsync`. Arabic captures use an installed test-only fallback font where available, not a new bundled font/dependency. Early Ahem/blank-image capture attempts were corrected before retaining final evidence.

Remaining integration: parent merges latest onboarding/Discover/native work, preserves all locale key unions, regenerates once, then runs its frozen-source full/native APK release gates. This lane intentionally did not build an APK or diagnose a physical-device crash. Readability self-check: 8/10; the next maintainability improvement would separate the explicit pointer router from its widget without weakening the audited ownership/input fences.
