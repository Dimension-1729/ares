# Frozen private Android candidate prerequisites

This is initialization/configuration, not permission to build or sign. The parent
serial coordinator owns the frozen worktree and secured signer. Never copy
`.dart_tool`, `.flutter-plugins-dependencies`, `local.properties`, or signing
properties from another worktree. No version/lock/CI edits are needed.

## Failure and repair

The 60444 build log failed at `android/build.gradle.kts:37` applying
`flutter-tts-patch.gradle`: `Project with path ':flutter_tts' could not be found`.
The Flutter SDK's native plugin loader reads the source root's generated
`.flutter-plugins-dependencies`; absent metadata returns an empty plugin list.
The candidate command used `--no-pub`, so it did not ensure that metadata existed
before Gradle. The native worktree now has valid metadata, so the historical
missing-file state cannot be independently reconstructed from its current disk.

Keep the unconditional TTS source substitution. Do not guard it with
`findProject` and silently omit speech. `tools.android_dependency_preflight`
regenerates locked metadata offline, verifies the app package points to THIS
worktree, verifies Android plugin paths against actual package metadata, and
requires production/native flutter_tts registration plus both pinned source
hashes. Both the private builder CLI and native regression runner prepare first;
`build_configuration()` validates without running pub/Gradle or accessing Vault.
The file-imported helper resolves its preflight from its own frozen sibling,
not the caller's potentially archived `tools` package.

## Parent-owned initialization commands

Set `FROZEN` to the exact final merged 40-hex SHA containing this repair. Run only
when the coordinator has released the native worktree for initialization:

```sh
export WT=/Volumes/Storage/Hermes/workspace/ares-60444-native-build
export CACHE=/Volumes/Storage/Hermes/workspace/ares-nextgen-local-tailscale-ab/build/runtime-cache
export TMPDIR=/Users/sam.russell/.hermes/cache/scratch
export ANDROID_HOME=/Users/sam.russell/Library/Android/sdk
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
export PATH="$JAVA_HOME/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export GRADLE_USER_HOME=/Volumes/Storage/Hermes/gradle-home
: "${FROZEN:?Set the exact final merged 40-hex SHA}"
test -z "$(git -C "$WT" status --porcelain)" || exit 1
git -C "$WT" checkout --detach "$FROZEN"
test "$(git -C "$WT" rev-parse HEAD)" = "$FROZEN" || exit 1
cd "$WT"
python3 -m tools.android_dependency_preflight --prepare
# Copy ABI directories, never flatten them. Verification below rejects drift.
rsync -a /Volumes/Storage/Hermes/workspace/ares-531-integration/native/tailscale/build/android/ native/tailscale/build/android/
python3 -c 'from tools.prepare_tailscale_android import verify_inputs; print(verify_inputs()["artifact_profile"])'
# Stage cached inputs; this also compiles the small Python launcher with the
# already installed pinned NDK, but does NOT build the Android application.
/opt/homebrew/bin/python3.14 -m tools.local_runtime.prepare_local_runtime_inputs \
  --cache-dir "$CACHE" --output build/local-runtime/staged
python3 -m unittest tools.test_full_android_candidate scripts.test_store_policy_sources scripts.test_native_ci_config -v
python3 -m tools.android_dependency_preflight
python3 - <<'PY'
import os
from pathlib import Path
from tools.build_full_android_candidate import ROOT, build_configuration
for rel in ('key.properties', 'android/key.properties'):
    p = ROOT / rel
    assert not p.exists() and not p.is_symlink(), 'Refuse inherited signing material'
env, command = build_configuration(proof=False, cache=Path(os.environ['CACHE']), build_number='60444')
assert env['ARES_BUILD_PROFILE'] == 'full-private-candidate'
assert env['ARES_LOCAL_RUNTIME'] == env['ARES_EMBEDDED_TAILSCALE'] == 'true'
assert env['ARES_PLAY_BUILD'] == env['ARES_PARKED_AUTOMOTIVE'] == 'false'
assert '--split-per-abi' not in command
print('Full arm64 unsplit candidate prerequisites ready; no build performed')
PY
test -z "$(git status --porcelain)"
```

All three ABI directories are required even for the arm64 private APK. The
read-only donor verification passed for `darwin-arm64`. NDK
`28.2.13676358`, Java 17, Flutter `/opt/homebrew/share/flutter`, and host Python
3.14 are installed. The runtime cache was independently hash/size checked against
the current lock: six native wheels, llama JNI, and
`probe-assets/hermes-mobile-runtime.tgz` (locked file count **3400**).
Do not substitute an old archive or hard-coded historical count.

If the coordinator authorizes a configuration-only proof, with no signing
material present, run this separately (not executed for this repair):

```sh
cd /Volumes/Storage/Hermes/workspace/ares-60444-native-build
python3 - <<'PY'
import os
from pathlib import Path
import subprocess
from tools.build_full_android_candidate import ROOT, build_configuration
for rel in ('key.properties', 'android/key.properties'):
    p = ROOT / rel
    assert not p.exists() and not p.is_symlink()
env, _ = build_configuration(proof=False, cache=Path(os.environ['CACHE']), build_number='60444')
subprocess.run(['./gradlew', 'projects', '--offline', '--no-daemon', '--max-workers=2'],
               cwd=ROOT / 'android', env=env, check=True)
PY
```

Require `:flutter_tts` and `:local-runtime-android` in the project graph. An offline
cache miss is a blocker; do not enable downloads or switch off required features.
Afterward the parent must still execute native/app suites and signed payload,
identity, signer, source-link, device-smoke and acceptance gates. These were not
performed by this repair. Play/parked flags and vendored TTS policy are unchanged.

## Minimal out-of-tree secured-builder change (parent only)

Immediately after `profile_spec.loader.exec_module(profile)` and **before**
`profile.build_configuration(...)` or importing/using the Vault broker:

```python
if profile.ROOT.resolve() != WT.resolve():
    raise RuntimeError('Candidate profile is not from the frozen worktree')
profile.prepare_dependencies(root=WT)
```

Retain the verified runtime-cache path above, source `5.3.1+6044`, private
build number **60444**, exact final SHA, unsplit arm64 target, and overwrite/signer
protections. Do not replace or touch delivered **60434**. The full candidate
unittest entrypoint now runs **25** tests; the combined command above runs **37**.
Refresh any exact tooling-count receipts instead of reusing old receipts. Read
archive/file-count expectations from the current runtime lock (**3400**) rather
than a prior generation. The signing helper itself was not modified or executed.
