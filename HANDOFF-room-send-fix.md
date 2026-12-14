# Room Send fix handoff

## Outcome and release status

Client implementation commit: `8f9f165ce426aa8006e8f749ca6f470151b506c6` on `fix/room-send-diagnostics-recovery`, based on `16844f28cb0157f769a375586d90d6e37fdbdc20`.
Worktree: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/room-send-fix`.

**Include this client fix in the parent's next APK. This lane did not build/sign/version/publish an APK. Parent still owns integration, translations, full-suite verification and release.**

The original gateway rejection remains unknown: the installed APK discarded it. Do not describe this as proof that Sam's original message will now execute. No original draft was sent, no agents launched, and no live room mutation, service restart, configuration/model/fallback change or backend edit was performed.

## Confirmed client defects fixed

- `roomSend` used `_rpcLaunch`, collapsing gateway refusals other than auth/method-not-found into generic `WorkspaceFailure.unavailable`. It now uses room RPC handling and retains typed numeric code, allowlisted reason and tri-state `data.admitted`, choosing fixed safe explanations rather than displaying untrusted server diagnostics.
- `RoomSendResult` treated a missing `accepted` flag as success. It now requires positive acceptance, and `roomSend` requires the receipt to echo the requested `client_event_id` before the screen clears anything.
- Every Send tap previously minted a new event ID. One ID now belongs to one logical payload; explicit retries reuse it unchanged. Unknown timeout/disconnect does not become a new message because a log page lacks the message. No automatic resend or polling-triggered mutation was added.
- Send failures were short-lived opaque snackbars. They are now persistent inline explanations with read-only Refresh/Recheck and explicit Retry. A typed refusal requires rechecking first. Only explicit `admitted: false` says this attempt posted nothing; unknown transport or a code/reason without that proof says delivery is unconfirmed.
- Text/file editing is locked while pending or unknown; drafts and attachment manifests are retained until exact positive receipt. Completion also compares captured text/manifests to guard programmatic changes.
- Success, failure and finally callbacks are fenced by captured current owner/target, room and intent ID; old completions do not clear a replacement draft or launch a replacement room refresh. Disposal is harmless.
- Existing room capabilities are used to block Send with inline guidance if `driver` is definitively false or `groups.send` is absent. Capabilities are not fetched per keystroke. Control status alone is not treated as execution readiness.
- Room list/state/log/capabilities now use typed room refusal handling rather than the launch RPC error masker. Attachment methods already used `_rpcRoom`; their wire manifests are unchanged.
- Raw `driver.lastError` is no longer interpolated in the room header: a fixed safe explanation is used. Send text never includes raw error message/detail, exception objects, private URLs, terminal control characters or tracebacks.

## Authoritative source contract (read-only upstream)

Sources inspected under `/Users/sam.russell/.hermes/hermes-agent` (not edited):

- `tui_gateway/methods_groups.py:202-237`: legacy envelope; service absence on admitting methods sets `data.admitted: false`; only errors explicitly carrying that fact propagate it.
- `tui_gateway/methods_groups.py:484-496`: `groups.send` takes `room_id`, client `event_id`, and `payload`, namespaces the user event ID, and returns `event`, the exact `client_event_id`, `accepted: true`, `driver_started: true`. Legacy worker absence is code 4123 with the documented worker-unavailable message.
- `tui_gateway/methods_groups.py:243-279`: capabilities `driver` reflects running service readiness, unlike a room control/header status.
- `gateway/session_group_controls.py:65-117,135-169,186-197,327-334`: canonical actor/profile checks remain authoritative; absent worker refuses `runtime_coordination_required`, with `admitted: false` for Send; canonical capabilities report actual driver service availability. Canonical reasons can be in `error.message`, not only `data.reason`; fixed allowlisting handles both.
- `tui_gateway/hosted_room_service.py:1011-1040`: validate/commit the inert user event first; pre-commit ValueError carries `admitted=False`; later driver preparation failures do not unpost the accepted user message. Acceptance is not a promise that each member will execute successfully.
- `tui_gateway/methods_groups_forward.py:124-183`: forwarded owner RPC 5124 may be an unknown outcome; only pre-forward refusals explicitly establish non-admission. Never route a refused room Send through `bot.send` or change the roster to work around it.
- `apps/desktop/src/plugins/hermes-bots/canonical-group-workspace.tsx:72-99`: Desktop distinguishes explicit `admitted:false` and validates the receipt against the exact intent ID. The mobile implementation follows this boundary; current server always emits an explicit positive `accepted` flag.

No payload/protocol mismatch was reproduced. Existing `includeProfile:false` behaviour was not changed or bypassed.

## Narrow live read-only evidence

`artifacts/room-send/read_only_owner_probe.py` used existing local owner discovery and normal authenticated `connect_owner`, without `ensure`, start/restart, login/Vault retrieval or any Send. Only `groups.capabilities`, `groups.list`, `groups.state` and `groups.log` were called. The report deliberately excludes endpoint strings, ticket/token contents, room IDs, actor/account identifiers and message/context text.

Actual output in `artifacts/room-send/read-only-owner.json`:

- Ready root owner discovered; capabilities `driver:true`, `persistent_process:true`, protocol 2, `groups.send` advertised.
- One name-matched Pantheon room: revision 1, five members, driver running, not working/blocked, zero pending actions.
- Its complete returned log contained only `room.context_set`; `has_more:false`.

This confirms **current root-owner room-worker readiness**, not the historical mobile refusal, not readiness of every route/forwarder the old APK used, and not a successful Send or successful agent turn. Parent's gateway-status finding is separate: supervisor/profile registration alone is not worker readiness. A backend restart is neither established as necessary nor authorised. To diagnose any remaining failure, capture the new safe typed error from Sam's explicit attempt on the same authenticated route; do not resend his draft as a probe.

## Regression evidence

Dependencies were absent in this fresh worktree; `flutter pub get` was run locally (no tracked dependency/version changes).

Baseline production source, before implementation:

```
flutter test --no-pub test/room_send_recovery_test.dart --reporter expanded
```

`artifacts/room-send/baseline-red.log`: **0 passed, 3 failed** on real production assertions: typed worker refusal instead threw `Remote workspace: unavailable`; missing accepted was treated as true; persistent inline recovery UI was absent. Initial test-harness compilation/setup attempts were corrected before retaining this baseline.

After implementation, same original assertions plus broader cases:

```
flutter test --no-pub test/room_send_recovery_test.dart --reporter expanded
```

`artifacts/room-send/green.log`: **24 passed, 0 failed**. Isolated fixtures cover legacy worker refusal, canonical `runtime_coordination_required`/permission/profile reason handling, unsupported/denied/unsafe diagnostics, pending approval state, malformed/mismatched receipts, lost reply after admission with same-ID replay and one committed event, attachment-manifest retention, disabled editing, new programmatic draft protection, room/owner/account replacement and disposal, normal exact receipt and history refresh. These fixtures are not fabricated live acceptance evidence.

```
flutter test --no-pub --concurrency=16 \
  test/cross_machine_rooms_and_relay_test.dart test/group_chat_actions_test.dart \
  test/room_settings_and_create_test.dart test/room_migration_completion_test.dart \
  test/bots_room_member_target_test.dart test/remote_workspace_wire_test.dart \
  test/android_prompt_admission_test.dart test/voice_rpc_admission_test.dart \
  test/room_send_recovery_test.dart --reporter expanded
```

`artifacts/room-send/regressions.log`: **99 passed, 0 failed**.

```
flutter test --no-pub --concurrency=16 test/bots_*_test.dart \
  test/local_full_runtime_ui_test.dart test/local_runtime_resume_recovery_test.dart \
  test/local_runtime_resume_loopback_test.dart test/gateway_turn_recovery_owner_detach_test.dart \
  --reporter expanded
```

`artifacts/room-send/owner-runtime-regressions.log`: **135 passed, 0 failed**. Counts describe separate runs; they are not a unique combined-suite total.

`flutter analyze --no-pub --fatal-infos`: **No issues found**, `artifacts/room-send/analyze.log`. `git diff --check` passed. Only the edited Dart files were autoformatted; unrelated pre-existing formatting hunks were restored to avoid touching other components. Protected `test/model_management_screen_test.dart` was not edited. Parent must run the complete integrated suite.

## Capture, privacy and localisation

`artifacts/room-send/worker-refusal-fixture.png` is an actual Flutter widget raster capture of **isolated fixture data**, with readable Roboto/Geist fonts. Visual inspection confirmed the RPC 4123 worker explanation, no-admission/draft-kept text, enabled Refresh, retained `fixture draft`, disabled Retry, and no private endpoint/traceback text. It is not a screenshot of Sam's room or proof of a real send. Test view is 900×1600; integration should additionally check phone layouts with translated copy.

`artifacts/room-send/l10n-request.json` contains the exact new English fallbacks and presentation wiring instructions. Existing translated Send/Retry/Refresh labels are reused. **ARB owner must translate and wire new explanations before release**; this lane intentionally did not edit any ARB. Do not reintroduce raw server text while localising.

## Files and final integration gate

Owned source edits: `lib/core/services/remote_bots.dart` room RPC/result/refusal handling and `lib/core/screens/bots_screen.dart` room Send component/header diagnostic. New normal regression test: `test/room_send_recovery_test.dart`. Evidence and localisation request: `artifacts/room-send/`. No pubspec, signing, build/CI, onboarding, native or other lane edits; no pushes/tags/store actions.

A following documentation/evidence commit records this handoff and retained logs. Final commit SHA and clean status are reported by the lane's final `git rev-parse HEAD` / `git status --short` output; implementation SHA above is immutable. Pending release gates: parent integration and full suite, ARB wiring/translations, next APK build, and any remaining actual authenticated-route refusal diagnosed without assuming or fabricating its cause.
