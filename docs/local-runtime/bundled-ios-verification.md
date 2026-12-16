# Bundled iOS Local Hermes — fresh verification

Machine-readable, secret-free results:
[`bundled-ios-verification.json`](bundled-ios-verification.json).
These results were rerun in the fresh `feat/ios-bundled-hermes` worktree based on
`origin/main` `3a32f209`; the old phase-1 report was not accepted as proof.
No store upload, submission, tag, push or version bump was performed.

## Artifacts

Workspace: `/Volumes/Storage/Hermes/workspace/ares-ios-bundled-hermes`.

- **Distribution-signed standard Runner archive:**
  `build/ios-evidence/Ares-signed.xcarchive`.
- **Actually exercised simulator app:**
  `build/ios-derived/Build/Products/Debug-iphonesimulator/Runner.app`.
- **Native test results:** `build/ios-evidence/e2e-policy.xcresult` and
  `build/ios-evidence/persistence-policy.xcresult`.
- **Native full report/readback:** `build/ios-evidence/native-e2e.json` and
  `native-e2e.json.persistence.json`.
- **Archive provenance:** `build/ios-evidence/archive-provenance.json` and
  its local `verify_artifact.py` verifier.
- **Raw logs:** `test-ios-e2e-policy.log`, `test-ios-persistence-policy.log`,
  `archive-ios-bundled-fixed.log`, `test-python-ios-final.log`,
  `test-flutter-local-final.log`, `analyze-ios-local.log`.

Archive remains **5.2.4 (6031)**. Minimum iOS is **16.4** to match AresLlama.
The app contains **89 frameworks**, **82 PEP 730 extension markers**, and no
unwrapped `.so`. Runner links Python. Every nested framework is distribution
signed by team `V4M429Z587`, not ad-hoc; nested and outer deep/strict signature
checks passed. The embedded App Store profile matches the bundle ID and has
`get-task-allow=false`, with no provisioned-device list. Root required-reason
privacy categories are present. This is local archive inspection, not Apple
server validation.

All **10** app-owned runtime Python source files in the signed archive match
this checkout. The signed Runner executable SHA-256 is:

```text
5c2fa2a469c341defd6e2669d50dcd97bc95e46c79d91738bcbe4813f874d92a
```

The bundled Hermes source remains the locked real fork revision
`dc723f2eb5654229d6c9c0cbd9a4ce9f709bfcc9`; archive SHA-256:

```text
c4f7eb3e75c77bce8a9c1bb98839596127c1b086ac5bceac84d6ba76307c6ccc
```

The refresh tool was also actually run against that exact git object into
`build/ios-runtime-refresh`, without updating the release pins. It produced a
new 3,397-file, phone-plugin-free archive with digest
`5e499d93026b460619d3126977072079cc7fd589c0d3349d4ed2873db0de5561`.
That regeneration output is **not** the archive used by this verified app.
The fork checkout's current HEAD was older than the pinned object; no blind
HEAD upgrade or dependency removal was made.

## Executed checks

All builds/tests used `env -u PYTHONPATH`. Later native invocations additionally
set `TMPDIR=/Users/sam.russell/.hermes/cache/scratch`.

| Check | Result |
| --- | --- |
| `flutter build ios --simulator --debug --no-pub` (no flavor/define) | exit 0, standard app built |
| `flutter analyze --no-pub lib/core/services/local_runtime_platform.dart lib/nextgen/ui/local_runtime_screen.dart test/local_runtime_ios_gating_test.dart` | exit 0, no issues |
| `flutter test --no-pub test/local_runtime_*_test.dart test/local_full_*_test.dart` | exit 0, 56 passed |
| `python3.14 -m unittest python_tests.test_ios_bundled_release python_tests.test_ios_local_runtime python_tests.test_ares_local_runtime python_tests.test_local_llama_server python_tests.test_local_hermes_no_model -v` | exit 0, 33 passed |
| Native Runner contract/full-agent/no-model suite | 8 passed, 1 intentionally skipped, 0 failed |
| Separate-process native persistence test | 1 passed, 0 failed/skipped |
| Signed standard Runner Release archive + bundle gate | exit 0, `ARCHIVE SUCCEEDED`, distribution audit passed |
| Independent archive gate, framework-team/profile/source readback | exit 0 |
| `plutil -lint ios/Runner/PrivacyInfo.xcprivacy`, shell syntax, `git diff --check` | exit 0 |

The skipped test in the first native invocation is the persistence test, which
requires the report from the completed conversation and a **new host process**.
It was run successfully in the second invocation, not left untested.

Native commands (dedicated existing iPhone 17 simulator):

```bash
export TEST_RUNNER_ARES_E2E_REPORT_PATH="$PWD/build/ios-evidence/native-e2e.json"
env -u PYTHONPATH TMPDIR=/Users/sam.russell/.hermes/cache/scratch \
  TEST_RUNNER_ARES_RUN_IOS_E2E=1 xcodebuild test \
  -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination 'id=F41B16C0-0D9D-419C-8923-252DD100D180' \
  -derivedDataPath build/ios-derived \
  -resultBundlePath build/ios-evidence/e2e-policy.xcresult \
  -only-testing:RunnerTests/AresLocalRuntimeContractTests \
  -parallel-testing-enabled NO CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=

env -u PYTHONPATH TMPDIR=/Users/sam.russell/.hermes/cache/scratch \
  TEST_RUNNER_ARES_RUN_IOS_PERSISTENCE=1 xcodebuild test \
  -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination 'id=F41B16C0-0D9D-419C-8923-252DD100D180' \
  -derivedDataPath build/ios-derived \
  -resultBundlePath build/ios-evidence/persistence-policy.xcresult \
  -only-testing:RunnerTests/AresLocalRuntimeContractTests/testPersistedConversationAfterProcessRestart \
  -parallel-testing-enabled NO CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=
```

Archive command (the SHA-1 identifies an existing **public signing certificate**,
not key material):

```bash
env -u PYTHONPATH TMPDIR=/Users/sam.russell/.hermes/cache/scratch \
  ARES_IOS_LOCAL_RUNTIME_CACHE=/Volumes/Storage/Hermes/workspace/ares-ios-local-cache \
  DEVELOPMENT_TEAM=V4M429Z587 \
  CODE_SIGN_IDENTITY=47234BE789A03BC1688B984DB604B51758E62642 \
  PROVISIONING_PROFILE_SPECIFIER='Ares iOS App Store' \
  bash tools/local_runtime/ios/archive_bundled_ios.sh \
  "$PWD/build/ios-evidence/Ares-signed.xcarchive"

env -u PYTHONPATH python3 tools/local_runtime/ios/audit_bundle.py \
  build/ios-evidence/Ares-signed.xcarchive --platform IOS --require-distribution
```

## Real agent and security evidence

This is **native XCTest driving the actual bundled runtime**, not a mocked
OpenAI transport or fake chat service. It exercises the real Hermes dashboard,
`run_agent.AIAgent`, CPython 3.14.10, SQLite 3.54/FTS5 and in-process llama.cpp
with the checksum-pinned Qwen3 0.6B Q8_0 model. Seventeen runtime modules,
including native pydantic-core/jiter/cryptography/cffi/rpds/psutil, imported.

- A genuine WebSocket agent turn streamed **PINEAPPLE**, three deltas, in
  **3,827 ms**, using the declared 2,048-token context.
- The turn ran in PID **91510**. A separate test-host PID **96227** restarted the
  runtime and read the durable session `20261212_010633_72381c` through the
  authenticated history endpoint: HTTP **200**, persisted reply present.
- Real no-model startup passed without loading llama weights. The core runtime
  remained available for provider setup.
- Sensitive readiness without a token returned **401**; authenticated readiness
  and ticket minting returned **200**. Authenticated installer/file/MCP/terminal
  HTTP probes returned **403**; unauthenticated equivalents returned **401**.
- Authenticated `command.dispatch` was denied at the WS RPC boundary, while a
  subsequent normal agent turn still succeeded.
- Actual runtime dispatch refused execute-code, the visible schemas were
  allowlisted, and process execution was denied.
- Background notification unloaded weights, foreground notification reloaded
  them, and a memory-warning notification unloaded them again. These are
  **notification-observer tests, not physical OS suspension tests**.
- Downloader received **2,730 real HTTPS bytes**, then paused/cancelled; model
  verification and backup exclusion passed. No model was fetched implicitly by
  merely inspecting capabilities.

The peak simulator Debug/XCTest RSS was **2,862,022,656 bytes**. It is not a
release-device memory measurement or a Jetsam guarantee; physical qualification
remains necessary despite admission limits.

## Corrected failures and remaining limits

Corrected during this pass:

- BeeWare extension template used `APPL`; embedded extensions now use `FMWK` and
  correct platform metadata.
- An initial global provisioning-profile archive failed because Pods/SPM
  resource bundles do not accept profiles. The wrapper now scopes the profile
  to Runner, and the subsequent signed archive passed.
- The process-denial probe originally expected only `PermissionError`; iOS
  CPython raises `OSError(ENOTSUP)` before spawn. The probe now accepts that
  genuine native denial.
- The first cold-history test used a live short WS ID and received 404. It now
  uses the canonical `stored_session_id`; actual durable messages were present
  and the independent-process HTTP readback passed.

Still **not verified**:

- Physical iPhone/iPad Metal correctness, performance, thermal/Jetsam limits and
  actual suspension/socket behavior. No physical device was connected.
- Live credentialed cloud-provider inference. Real no-model startup and the
  authenticated provider-setup/key-routing contract were tested, but no paid
  provider request or private credential was used in native proof.
- Live Flutter UI automation against the simulator in this pass. Flutter
  widget/controller/loopback fixtures and the real native runtime were tested
  separately; the old report's UI screenshots were not reused as fresh proof.
- Apple server validation, TestFlight/App Store review and complete release
  privacy review. Local signatures/provisioning/manifest inspection passed;
  nothing was uploaded.
