# Full Android feature packaging handoff

## Outcome and integration scope

Code source tested/built: **a6344f800dcd49ebcaaa42fc1ae7a71201847105** on `fix/full-feature-candidate-packaging`, based on `16844f28cb0157f769a375586d90d6e37fdbdc20`.

Cherry-pick the lane's commits in order (790858ef, 7061d0b7, a6344f80, then this documentation commit), or merge the lane. No signing, Vault access, publication, version/pubspec change, production-app installation, settings/connect/ARB/chat/history edits, or other-lane edits were made. `lib/full_feature_smoke_main.dart` is a build-only proof entrypoint, not an application UI change.

- Android embedded Tailscale now defaults **on** in native AND Dart configuration, including normal GitHub, Play, F-Droid-template, parked, and local-runtime builds. Explicit opt-out requires both environment and Dart flags false. Removed the unsupported parked/native exclusion: this is userspace tsnet, not VpnService.
- The existing Tailscale engine/version is unchanged. All three native ABIs were rebuilt twice from the pinned Go/NDK sources; identical outputs are locked with source-input hashes. Gradle runs a bounded source preparer for absent native files and rejects stale/corrupt cached binaries. Generated binaries are ignored.
- Named tracked `tools/android_full_candidate_profile.json` + builder enables BOTH completed on-device Hermes and Tailscale. Private candidate: production application id, exact unsplit arm64 code, GitHub-upgrade identity. Proof: existing isolated localdebug id. Play/parked/remote local-runtime policies remain distinct.
- The builder automatically invokes the full APK gate; an environment-only named profile with missing runtime fails Gradle configuration. Unknown profile names and mismatched native/Dart Tailscale settings fail closed.
- Tailscale root and linked dependency notices are now real packaged assets. The existing source-blob release verifier checks 24 assets rather than 22; its fixtures were updated. Existing source-bundle algorithm archives the complete tracked application, so includes these notices without changing its relinking algorithm.

## Actual proof APK — NOT a delivery/release APK

`/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/ares-full-feature-a6344f80-debug-arm64.apk`

- SHA-256: `04f0f1a9f185badd583fc38819c7626a55265a91ccaf16f81298cc56f92971e2`
- Bytes: **203350031**.
- Debug-only isolated `com.hermesagent.ares.localdebug`; unchanged source version/base code, no speculative final version override. Parent must select its next private versionCode after freeze.
- Installed base.apk hash was read back from owned **AresShowcase35 / emulator-5582** and exactly equals the retained artifact hash. emulator-5580/other apps were not touched.
- Actual post-first-frame Dart probe: compiled local-runtime=true, compiled Tailscale=true, Tailscale dlopen + all five c-shared symbols=true, real local-runtime MethodChannel getCapabilities buildEnabled=true/supported=true. This is FFI for Tailscale, not a fictitious Kotlin/JNI Tailscale plugin. The local-runtime bridge and llama JNI are real native registrations.
- Python: CPython **3.14.8**, native module imports, SQLite FTS5, verified locked Hermes source extraction, imports of real run_agent/gateway/hermes_cli.web_server, llama JNI init all passed. The real standalone executable `libhermes_python.so` launched the existing crypto selftest and returned **0**: cffi buffer, RSA PKCS8 sign/verify, Fernet, Google JWT construction, Azure credential construction, rpds operation; **zero network requests**. No mocked providers or fake capability replies.
- No node authentication/registration/connection, GGUF download/inference, notification permission approval, recording consent, or local-runtime FGS activation was performed. Availability is not a connected tailnet or an inference-turn proof.

APK inspection passed:
- required CPython/runtime archive/launcher/llama/Tailscale payload, compiled executable feature-path canaries, bridge/JNI class registration, correct isolated package and local worker service manifest;
- locked Hermes archive hash, six custom native wheel hashes/modules/licence files, all **84** packaged requirement versions;
- all **92** ELF objects (including nested IMY native Python modules) have correct arm64 DYN headers and 16KB-compatible PT_LOADs;
- `zipalign -c -P 16 4` passed;
- source/packaged JNI differences reproduced with pinned NDK `llvm-strip --strip-unneeded` rather than assuming stripped bytes equal source. Packaged Tailscale: `e352138eae4925e8db965f3d767e3af6bd92196fb0860dc063952d6aaff9bc75`; llama: `ebd4603e92fba9b02f311aa121f56da092c6f56a870d114426f5458d464cd464`.

The old remote-only `ares-h1-16844f28-release-arm64.apk` was really inspected and **rejected** for missing Tailscale, llama, launcher, CPython, runtime archive and contract asset. It was not overwritten.

## Commands / parent signer integration

From the frozen merged repository:

```sh
# Debug-only proof (allowlisted environment; no production signing credentials):
python3 tools/build_full_android_candidate.py --proof-debug \
  --runtime-cache /Volumes/Storage/Hermes/workspace/ares-nextgen-local-tailscale-ab/build/runtime-cache

# Both native modules with the profile's matching encoded Dart flags:
python3 -m tools.test_full_android_native \
  --runtime-cache /Volumes/Storage/Hermes/workspace/ares-nextgen-local-tailscale-ab/build/runtime-cache

# Final production candidate payload check, after parent builds/signs its NEW APK:
ANDROID_HOME=/Users/sam.russell/Library/Android/sdk \
python3 -m tools.verify_full_android_candidate --apk /absolute/path/to/new-final.apk
```

Use **the existing secured VaultAuthority signer**, not the historical 5.2.4 broker. It should obtain the command/environment from:

```python
from tools.build_full_android_candidate import build_configuration
build_env, command = build_configuration(
    proof=False,
    cache=Path('/Volumes/Storage/Hermes/workspace/ares-nextgen-local-tailscale-ab/build/runtime-cache'),
    build_number=parent_selected_exact_code,
)
# Add the existing secure broker's signing fields to build_env; never log values.
# Run command against the latest frozen merged More/history/onboarding source.
# Then run the payload checker AND existing production cert/nondebug/version gates.
```

If importing from Hermes' own Python collides with its unrelated `tools` package, load this helper by importlib file location or run from the project's standalone Python. CLI is credential-free; it refuses key.properties and never inherits signing environment variables. Do not replace it with a remote-only default command.

Actual full candidate environment: `ARES_BUILD_PROFILE=full-private-candidate`, `ARES_LOCAL_RUNTIME=true`, `ARES_EMBEDDED_TAILSCALE=true`, `ARES_GITHUB_UPGRADE=true`, `ARES_PLAY_BUILD=false`, `ARES_PARKED_AUTOMOTIVE=false`; both feature Dart defines=true and Play/parked defines=false. Proof overrides ONLY GitHub-upgrade=false and debug/proof target. Java 17, SDK build-tools 36.0.0, NDK 28.2.13676358; two Gradle workers. No `--split-per-abi`. Builder accepts a parent-chosen exact `--build-number`, not a made-up delivery identity.

Fresh worktrees may rebuild Tailscale from source using Go 1.27.4 + NDK 28.2.13676358 or copy the existing **ABI directories** then run `python3 tools/prepare_tailscale_android.py --ndk ...`. Do not flatten or trust old caches without verification. Runtime cache is read-only input: the preparer verifies every custom wheel, llama library and Hermes archive against the CURRENT tracked runtime lock. See `full-feature-runtime-inputs.json` for exact paths/size/hashes and launcher provenance; no stale runtime documentation was used as the lock authority.

## Verification and evidence

Evidence root: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/`.

- `full-feature-analyze.log`: full Flutter analyze, `--fatal-infos`, no issues.
- `full-feature-flutter-tests.log`: **68 passed**, both flags true (tailnet node/transport/wiring/recovery and local runtime integration/full UI/resume recovery).
- `full-feature-native-tests.log`, `full-feature-native-test-counts.json`: app **160** + local runtime **30**, zero failed/errors/skipped, both features enabled. Final rerun BUILD SUCCESSFUL.
- `full-feature-tool-tests.log`: **57 passed** (new profile/ELF/flags/licences, Tailscale foundation, release-APK and CI guards).
- `full-feature-material-tests.log`: **9 passed** via embedded-push discovery.
- `full-feature-python-tests.log`: **15 passed** (runtime ASGI/security/preparer and lock tests).
- `full-feature-debug-build.log`, `full-feature-apk-inspection.json`, `full-feature-installed-proof.json`: actual final build, inspection and installed hash/native smoke binding.
- `full-feature-native-smoke.log`, `full-feature-python-cli-proof.json`: safe parsed output from the exact installed final APK. Long Flutter log messages truncate: the proof also writes bounded JSON under the isolated app, retrieved using `adb -s emulator-5582 exec-out run-as com.hermesagent.ares.localdebug cat files/full-feature-proof/proof-result.json`.
- `full-feature-runtime-inputs.json`: current staged source/native/wheel/launcher provenance.
- `full-feature-tailscale-build.log`, `full-feature-tailscale-exports.txt`, tracked `native/tailscale/android-artifacts.lock.json`: fresh two-build reproducibility, actual dynamic exports, all ABI/source pins.
- `full-feature-remote-negative.log`: real prior remote APK rejection.
- `full-feature-profile-checks.json`, `full-feature-profile-*.log`: actual Gradle packaging tasks passed for standard default, Play, parked+Play; mismatched Tailscale flags and named full profile missing runtime were correctly rejected.

## Broader platform feasibility / limitations

- **Android arm64, armv7, x86_64:** native build recipe and all three real libraries exist and were rebuilt. Default/Play/parked inclusion configuration passed actual Gradle packaging gates. Local runtime intentionally remains arm64-only. Only the full arm64 debug APK was assembled, installed and capability-tested here; do NOT describe public Play/F-Droid/parked binaries as newly built or approved.
- **Play/parked:** no VpnService/TUN/exit-node implementation or permission is used, so the old native parked exclusion was not justified by that mechanism. No account node is started at install. Store review/automotive acceptance is separate, not claimed. Existing parked interaction policy remains owned by its UI.
- **F-Droid:** pinned Go tarball SHA-256 and NDK were added to the repository's historical build template. That metadata still names v2.0.1; no submission/current-version rewrite or F-Droid server build occurred. CI pins Go+NDK for Android release/native/automotive jobs; actual GitHub/Linux-host hash reproducibility remains a CI run, not a locally claimed result.
- **macOS/Windows/Linux/iOS:** there is no shipped Tailscale native artifact/build/package/private-state bridge in these targets, and TailnetRuntime truthfully gates native initialization to Android. Generic Go tsnet source is not a completed platform integration. Desktop .so/dylib/DLL packaging, platform-safe node-state lifecycle and capability integration are required. iOS additionally requires a supported static/framework bridge (its app cannot use this Android c-shared .so path). No fake availability switch or alias to the separate Tailscale app was added.
- **Final release:** parent must merge latest onboarding/More/history UI, rebuild release AOT with the named full profile, verify exact versionCode/package/nondebuggable/production certificate and rerun the final APK payload/native smoke gates. This debug result is not a signed candidate and no old green build covers the forthcoming artifact.
- Legal evidence is real, not legal clearance: 27 linked Go dependency root notices + Go runtime licence retained, six custom wheel licence files verified inside APK; no new GPL/AGPL adoption, no codec wheel/new dependencies added. Existing LGPL embedded-push source/relink obligations remain.
- Tooling readability self-assessment: 7/10; further decomposition of the offline verifier would improve maintainability, but no core gate is stubbed.
