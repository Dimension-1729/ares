# Functional Tailscale first setup — handoff

- Root: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/tailscale-initial-setup`
- Branch: `feat/tailscale-initial-setup`
- Production/test/capture source commit: `b3eec71f2f9bd0fd841eac4fa031ed33bc98d31d`
- RED baseline commit: `62347a268c3e884539c6e374c929b3013011a033`, production base `16844f28cb0157f769a375586d90d6e37fdbdc20`

## Delivered

Fresh ConnectScreen now presents Embedded Tailscale immediately beside Cloudflare at the same pill hierarchy. Selecting it performs no enrollment or credential work. Actual native availability controls whether it shows the real registration fields or the existing translated unavailable explanation. Fields include obscured auth key, optional Headscale URL, hostname, ephemeral setting, and ACL guidance. Explicit Connect registers the native node **before** the existing gateway status probe; password, deployment-token, and no-auth gateway completion use the existing sign-in implementation through the same scoped authenticated SOCKS transport. No global proxy, production HttpOverrides, duplicate auth backend, or direct fallback was added.

`TailnetOnboarding` owns one unsaved random `tailnet-<uuid>` identity and its HTTP clients. `ConnectionManager` stages settings/key in its existing credential store, not connection metadata, and only commits the reserved ID after gateway authentication. URL collision, live-owner, transport, key-cleared and callback fences are checked through secure writes and verified metadata acknowledgement. Atomic handoff is published at the verified commit point before best-effort certificate cleanup, so disposal cannot delete an already committed node while that cleanup awaits I/O. Subsequent profile saves preserve the marker, ID, native identity, and proxy allowlist.

New reserved IDs use `<existing-noBackup-root>/owners/<reserved-id>`. Legacy IDs keep the exact common legacy directory; no migration, logout, deletion or restart of another configured node was introduced. A different active/suspended owner or pending lifecycle transition yields a recoverable translated busy error instead of being stopped. Cancellation invalidates immediately, closes request clients, revokes staged commitment and drains the old native start/close before deleting **only** its unsaved isolated directory. Native start cannot resume after a cancelled held key read. Suspended and suspending owners are fenced to prevent background/resume resurrection.

Back, Cancel, Cloudflare/direct/discovery/local-device switching, gateway edits and disposal revoke the provisional operation. The key controller is cleared on submission; secure key staging is cleared after registration or discarded on failure. Native registration remains on the existing FFI helper isolate. Probe failure/timeout cleans the provisional transport and never reports completion. Browser/WebView sign-in is honestly excluded from embedded setup; a browser-only gateway shows existing ACL/browser-routing guidance and the deployment-token alternative. Ordinary direct/Cloudflare/browser flows retain their default direct factory and caller-owned injected-client behavior.

All user-facing copy reuses existing translated keys; **no ARBs, generated localization files, Settings/More/preferences/history code, native packaging/Gradle/CI files, versions, signing or publishing changed**. The protected model-management test was untouched.

## Verification

- `flutter analyze --no-pub --fatal-infos`: **No issues found**, final source; `artifacts/tailscale-onboarding/analyze.log`.
- Focused suite: **356 passed, 0 failed**, final source; `artifacts/tailscale-onboarding/focused-tests.log`. No skips reported. Command below includes all tailnet tests, storage/transaction/manager fences, real setup routes, direct/browser sign-in, local-runtime UI, mTLS/deployment-token/integrated transport regressions.
- Actual ConnectScreen onboarding suite alone: **18 passed**. Contract service suite also runs in the focused batch, covering real loopback SOCKS HTTP, held native activation, held key/credential writes, namespace collision, legacy-owner isolation, host/port/scheme rejection, timeout/client close ownership and lifecycle cancellation.
- Screenshot generation test: **1 passed** with `--dart-define=TAILNET_SETUP_CAPTURES=true`; `artifacts/tailscale-onboarding/captures.log`.
- `git diff --check`: clean.
- Exact initial-setup acceptance bytes moved unchanged into `test/tailnet_initial_setup_visibility_test.dart`: RED on baseline (missing Tailscale option), GREEN in final suite. Both original and moved SHA-256: `84c61a9689d878bc03d2f0d2e50f8c7db63a955f45fc43ec9f4aa1f20e870a7b`.

```sh
flutter test --no-pub test/*tailnet*test.dart \
  test/connection_manager_test.dart test/secure_connection_storage_test.dart \
  test/connection_mutation_observer_transaction_test.dart test/connection_reset_storage_test.dart \
  test/saved_connection_transaction_order_test.dart test/connection_mutation_barrier_test.dart \
  test/connection_list_transactions_test.dart test/connection_prerequisite_read_failure_test.dart \
  test/hermes_sign_in_test.dart test/in_app_browser_sign_in_test.dart \
  test/connect_screen_sign_in_again_test.dart test/nextgen_profile_step_back_test.dart \
  test/desktop_os_network_settings_test.dart test/local_runtime_integration_test.dart \
  test/local_full_runtime_ui_test.dart test/desktop_local_runtime_ui_test.dart \
  test/setup_onboarding_screenshots_test.dart test/deployment_token_transport_test.dart \
  test/rc_integrated_transports_test.dart test/mtls_independent_transports_test.dart \
  --reporter expanded
```

## Captures and evidence boundaries

Six actual ConnectScreen PNG viewports are in `artifacts/tailscale-onboarding/`: light fresh choices, light form, light recoverable error, dark held-native pending, and Arabic RTL narrow 2x form top/actions. Metadata and hashes are in `capture-metadata.json`. Real application fonts and a test-only Arabic fallback replace Flutter's Ahem glyph blocks for readable captures. Long 2x content intentionally scrolls vertically; top and action viewports document both portions, with the Cancel control exercised at 320px. URL/auth-key hints are ordinary horizontally scrollable single-line inputs, not missing controls. Visual inspection confirmed readable choices, obscured/cleared key, recoverable error and Connecting/Cancel, plus no Arabic horizontal overflow.

All gateway responses and enrollment backends are explicitly synthetic **test fixtures**. HTTP/SOCKS tests exercise production dialer/client/auth code against an authenticated loopback fixture and an unresolvable `.invalid` gateway name; they are not live Tailscale registration evidence. New tests use a scoped test-only HttpOverrides zone to bypass Flutter's fake-400 HTTP client, never a global override or production bypass.

No authorized real tailnet key was available or requested; no account was enrolled and no physical device changed. Native availability/default packaging on actual APKs remains the native writer's separate gate. This lane does not claim a signed build, full project-suite run, real remote gateway login, or live control-plane enrollment. Parent must merge the native/default-capability lane and run final integrated suite/build/signing gates.

## Correction to the superseded intake

The intake's claim that `this._client` could not be injected publicly was wrong for this Dart SDK: callers already use the public `client:` name, proven by existing tests. That compatibility is preserved. The actual added API is an optional owned per-operation `clientFactory` plus a cancellation callback, avoiding leaked temporary clients while retaining unchanged default/direct behavior. The original RED commit remains historical evidence; this handoff supersedes its blocker-only report.
