# Bundled Local Hermes in the standard iOS app

This supersedes the **build isolation** and release instructions in the historical
[iOS phase-1 report](ios-port.md). The normal `Runner` Debug/Profile/Release
configurations now embed Local Hermes; no `localruntime` flavor or Dart define is
required. The old flavor remains compatible. Android remains opt-in, desktop
keeps its managed-runtime path, and remote connections are unchanged. No locale
catalogues were removed or rewritten.

**Minimum iOS is now 16.4**, matching the locked AresLlama device framework. Do not
lower the app deployment target below its embedded binary's requirement. Local
GGUF inference remains explicitly experimental pending physical-device testing;
a simulator pass is not an iPhone qualification or App Store approval.

## User flow and fixed application policy

- Onboarding and Settings expose the existing Local Hermes screen in standard
  iOS builds. Opening it never downloads a model or starts the interpreter.
- Start/use this device without a model, then configure a cloud provider through
  the authenticated local dashboard. No inference provider/key is fabricated;
  an empty profile needs provider setup. Credentials stay in the app's private
  Hermes profile, not status events. Existing cloud defaults survive restarts.
- A missing/deleted GGUF removes the dead managed provider/default rather than
  routing requests to a nonexistent listener. A present GGUF does not block the
  cloud path on a low-memory device.
- GGUF downloads are opt-in, resumable, size/SHA-256 pinned, and excluded from
  backup. Files import into iOS Application Support (not Android's Documents
  path), with the copied bytes rehashed before publishing their verified marker.
- Local inference requires at least 6 GB physical RAM and 1.6 GB available app
  budget. Context is capped at 2048, not automatically raised to 4096. These are
  conservative admission limits, **not a physical-device Jetsam guarantee**.
- iOS is foreground-only, including cloud turns: no fake audio/location mode or
  background service. Background notification unloads weights after three
  seconds; foreground return reloads only through the memory preflight. Memory
  warnings unload without automatic reload. Startup accounts for visibility
  changing while Python/model initialization is in flight.

`ares_local_runtime/ios_policy.py` is installed before importing the real Hermes
web server. It is an immutable application capability boundary, **not a general
sandbox for executing untrusted Python**. Apple's app sandbox is the outer OS
boundary. This profile accepts no downloaded/user code:

- Agent schema lookup **and dispatch** are restricted to the reviewed built-in
  `web_search`, `web_extract`, `memory`, `todo`, and `clarify` names. Availability
  still depends on the bundled implementation/provider; the small local Qwen
  profile remains zero-tool basic chat. Cloud models use the bounded tool set.
- No terminal, execute-code, file-write, delegation, MCP, dynamic plugin,
  shell/PTY, installer or updater tool can be enabled through configuration.
- Python process audit events deny subprocess/system/spawn/exec/fork; executable
  modules in writable profile data are denied. Plugin discovery is disabled and
  bundled Android phone plugins are not installed on iOS.
- HTTP uses an allowlist for profile/model/provider/session setup and reads;
  desktop file/upload/plugin/skills/install/update/MCP/cron/admin surfaces fail
  closed, even for authenticated callers. WebSocket RPCs have their own fixed
  method allowlist; `command.dispatch` cannot bypass the HTTP boundary.
- Only minimal health is public. Every sensitive HTTP path requires a per-start
  token; WS uses short-lived single-use tickets. The inference server independently
  requires its own bearer. Tokens are not included in evidence/status broadcasts.

Dependencies are the existing locked core closure, not a replacement chat engine:
real `run_agent.AIAgent`, CPython, SQLite/FTS5 persistence, dashboard HTTP/WS,
provider SDKs and in-process llama.cpp. No new GPL/AGPL dependency was adopted.
There is no pip/package/plugin/executable download path in the iOS product.

## Build inputs and archive gate

The source-of-truth inputs are:

- `ios/local-runtime/runtime-artifacts.lock.json`: CPython support archive,
  Hermes fork/base/archive hash, llama source and both binary-slice hashes;
- `requirements-hermes-mobile-ios-314-{sim,device}.lock`: 84 hash-pinned wheels
  per target, including the native PEP 730 closure;
- `tools/local_runtime/ios/{build_ios_wheels.py,build_llama_xcframework.sh}`:
  native dependency recipes; see the historical report for toolchain setup;
- app-owned policy/transport code under
  `android/local-runtime-android/src/main/python/ares_local_runtime/`, shared
  with Android but installed/enforced only for `sys.platform == 'ios'`.

The existing artifact cache defaults to
`/Volumes/Storage/Hermes/workspace/ares-ios-local-cache`. Xcode's
`ARES_IOS_LOCAL_CACHE` build setting selects a different prepared cache. The
embed phase runs `prepare_ios_local_runtime.py stage` itself, into the **current
worktree's** `build/local-runtime/<target>`; it does not rewrite shared staging.
Every wheel, Hermes archive/manifest/commit, CPython archive and its extracted
files, and the selected llama binary are checked before copying. Missing or
changed inputs fail the build, rather than silently producing a remote-only app.
The lock is also included in `Runner.app/hermes/` for artifact provenance.

PEP 730 extensions are wrapped as frameworks with `FMWK` (not the BeeWare
source template's `APPL`), correct platform metadata, checked install-name
rewrites, `.fwork` origin markers and the actual archive signing identity. Old
Ares-generated extension frameworks are removed before embedding a refreshed
closure. Signed device archives cannot silently fall back to ad-hoc framework
signing. The archive wrapper scopes the provisioning profile to Runner through
`ARES_IOS_PROVISIONING_PROFILE`; passing it globally breaks Pods/SPM resource
bundles, which do not accept provisioning profiles.

The app-root `PrivacyInfo.xcprivacy` declares known runtime API reasons: app
container file metadata (`C617.1`), displayed disk capacity and download-space
admission (`85F4.1`, `E174.1`), elapsed-time/timer operations (`35F9.1`), and
app-owned preferences (`CA92.1`). The declarations follow Apple's
[required-reason API documentation](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons).
They are not a replacement for the release owner's full App Privacy review or
Apple's validation of the complete dependency bundle.

Build/test with `env -u PYTHONPATH`; use the external volume for DerivedData and
`TMPDIR=$HOME/.hermes/cache/scratch` on this workstation. Do not run two native
builds in one worktree simultaneously.

```bash
# Standard app: no --flavor or --dart-define.
env -u PYTHONPATH flutter pub get
env -u PYTHONPATH flutter build ios --simulator --debug --no-pub

# Established signing identity/profile, no version bump and no upload:
export DEVELOPMENT_TEAM=<existing-team>
export CODE_SIGN_IDENTITY=<existing-distribution-identity>
export PROVISIONING_PROFILE_SPECIFIER='Ares iOS App Store'
# Optional refreshed cache; wrapper supplies an Xcode override to BOTH builds:
# export ARES_IOS_LOCAL_RUNTIME_CACHE=/path/to/new-release-cache
env -u PYTHONPATH bash tools/local_runtime/ios/archive_bundled_ios.sh

# Independently audit an official app-parity Runner archive before export:
env -u PYTHONPATH python3 tools/local_runtime/ios/audit_bundle.py \
  /path/to/Ares.xcarchive --platform IOS --require-distribution
```

`archive_bundled_ios.sh` uses normal `flutter build ios --release --no-codesign`
then `xcodebuild archive -scheme Runner -configuration Release`, and finally the
bundle gate. The existing external `app-parity/release_apple.py` uses the same
standard scheme/configuration, so it inherits bundling without flavor changes.
That external checkout was not modified. Its normal release-source sync and
signing patch remain prerequisites; do not archive an old `ares-apple` checkout
and assume this worktree's changes are present.

The audit checks required runtime presence, packaged Hermes digest, unique
framework IDs, package/version/minimum-OS metadata, ARM64 load commands/platforms,
all extension markers, no leftover `.so`, and nested/outer strict signatures.
It is offline inspection, **not** Apple's server-side validation. Neither the
wrapper nor the audit uploads/submits anything.

## Update Hermes with each Ares release

Do not fetch or install a new runtime on an iPhone. Ship every runtime update in
a new signed Ares release:

1. Select/review an exact committed Hermes mobile-fork revision and compare its
   upstream requirements/native closure to the iOS locks. Do not substitute the
   fork worktree's HEAD for the release pin: the on-disk source checkout can be
   older than an already bundled commit.
2. Build a **new cache overlay**, leaving shared caches and other worktrees
   untouched:

   ```bash
   env -u PYTHONPATH TMPDIR="$HOME/.hermes/cache/scratch" python3.14 \
     -m tools.local_runtime.ios.refresh_runtime \
     --fork-repo /path/to/reviewed-hermes-fork --commit <reviewed-full-sha> \
     --native-cache /path/to/existing-native-cache \
     --output-cache /path/to/new-release-cache --update-pins
   ```

   The command uses `git archive` of the commit, builds the filtered runtime
   archive without Android phone plugins, records source/archive hashes, and
   updates only iOS's lock and Swift provenance constants. It never modifies
   Android's pins. If the reviewed fork revision is intentionally unchanged,
   rebuild/retest it and explicitly record that decision for the Ares release.
3. Re-resolve/rebuild changed dependencies with the documented iOS wheel/llama
   recipes; audit licenses and flag new GPL/AGPL adoption before accepting it.
   Regenerate both wheel locks only after reviewing the exact input closure.
   Never remove genuine core dependencies merely to make imports pass.
4. Stage both targets using the new cache and run the focused Python/Dart suites,
   real simulator agent conversation, separate-process history readback, and
   signed device archive gate. Point Xcode at that cache. Commit updated pins,
   provenance and evidence with the app release. No model or provider token
   belongs in the source archive or evidence.
5. Keep physical-device Metal/Jetsam/lifecycle testing and Apple validation as
   separate release qualifications. A successful simulator or local signature
   audit is not evidence of those gates.

## Re-running native proof

Use a dedicated normal simulator. The proof stages the pinned GGUF from a local
cache, so set `TEST_RUNNER_ARES_E2E_GGUF_SOURCE` if it is not at the historical
`ares-native-feasibility/Qwen3-0.6B-Q8_0.gguf` path. The downloader itself is also
exercised against real HTTPS bytes before pause/cancel.

```bash
export TEST_RUNNER_ARES_E2E_REPORT_PATH="$PWD/build/ios-evidence/native-e2e.json"
env -u PYTHONPATH TEST_RUNNER_ARES_RUN_IOS_E2E=1 xcodebuild test \
  -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination 'id=<dedicated-simulator>' -derivedDataPath build/ios-derived \
  -only-testing:RunnerTests/AresLocalRuntimeContractTests \
  -parallel-testing-enabled NO CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=

# A separate invocation creates a new test-host process. It uses the durable
# stored_session_id, NOT the short live WebSocket session_id.
env -u PYTHONPATH TEST_RUNNER_ARES_RUN_IOS_PERSISTENCE=1 xcodebuild test \
  -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination 'id=<dedicated-simulator>' -derivedDataPath build/ios-derived \
  -only-testing:RunnerTests/AresLocalRuntimeContractTests/testPersistedConversationAfterProcessRestart \
  -parallel-testing-enabled NO CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=
```

Evidence and exact results from this implementation are recorded separately in
[bundled-ios-verification.md](bundled-ios-verification.md). Do not reuse the
historical phase-1 metrics as current proof.
