# Ares Local Hermes on iOS / iPadOS — Phase 1 Port Report

> **Historical report.** Standard iOS builds now bundle the runtime. Follow
> [bundled-ios.md](bundled-ios.md) for the current policy, release/update procedure,
> deployment floor and fresh verification. Default-build isolation claims below
> describe phase 1 only; they are not the current product configuration.

> [!IMPORTANT]
> **Scope & Honesty Note:** Phase 1 is an experimental, build-flagged proof of concept verified **only in the arm64 iOS Simulator** (`iPhone 17`, iOS 27.2 SDK). Every timing, throughput, and memory measurement in this document is **simulator-only** and must not be extrapolated to physical iPhone/iPad hardware or treated as App Store–ready.

---

## 1. Architecture

Ares on iOS ports the Android on-device "Local Hermes" stack in-process behind the exact same Flutter platform-channel contract (`com.hermesagent.ares/local_runtime` MethodChannel + `com.hermesagent.ares/local_runtime_events` EventChannel). Because iOS forbids `fork`/`exec` and runtime code downloads, embedded CPython 3.14, all Python packages (pure + native PEP 730 extensions wrapped as signed `.framework`s), the pinned Hermes runtime snapshot, and `llama.cpp` all ship inside the app bundle and execute in-process.

The Dart UI (`NgConnectScreen`, `NgLocalRuntimeScreen`, `NgChatView`, Settings card) required **zero iOS-specific changes** — `lib/core/services/local_runtime_platform.dart` was already gated solely by `--dart-define=ARES_LOCAL_RUNTIME=true`.

```mermaid
flowchart TD
    UI["Flutter UI (NgConnectScreen / NgLocalRuntimeScreen / NgChatView)"]
    MC["MethodChannel + EventChannel\ncom.hermesagent.ares/local_runtime(_events)"]
    HOST["AresLocalRuntimeHost.swift\n(#ifdef ARES_LOCAL_RUNTIME in SceneDelegate)"]
    BRIDGE["AresLocalRuntimeBridge.swift\n(single-flight start, generation fencing, 3s bg unload)"]
    DL["AresLocalModelDownloader.swift\n(Range resume, CryptoKit SHA-256, isExcludedFromBackup)"]
    PYHOST["AresPythonHost.c\n(Py_InitializeFromConfig, GIL-safe JSON RPC)"]
    CPY["BeeWare Python.xcframework\n(CPython 3.14.10 + OpenSSL 3.5.9 + sqlite3 3.54 FTS5)"]
    PKG["ares_local_runtime + 84 iOS wheels\n(native .so wrapped as Frameworks/*.framework + .fwork)"]
    HERMES["Pinned Hermes ASGI App\n(uvicorn on 127.0.0.1:ephemeral, per-launch token)"]
    LLAMASRV["LocalLlamaHttpServer\n(OpenAI /v1 on 127.0.0.1, Bearer auth, 409 busy)"]
    CTYPES["CtypesLlamaBackend\n(Python ctypes; Android stays on JniLlamaBackend)"]
    XCFW["AresLlama.xcframework\n(llama.cpp 1579b025, 11 C ABI symbols, Metal + Accelerate)"]

    UI <--> MC <--> HOST
    HOST --> BRIDGE
    BRIDGE --> DL
    BRIDGE --> PYHOST --> CPY --> PKG
    PKG --> HERMES
    HERMES <-->|"Bearer + SSE"| LLAMASRV
    LLAMASRV --> CTYPES --> XCFW
    UI <-->|"HTTP / WS + ws-ticket"| HERMES
```

### Key Design Decisions

- **Build-flag isolation (zero default-build impact):**
  - Default `Debug`, `Profile`, and `Release` configurations exclude all `ios/Runner/LocalRuntime/*` Swift/C sources via `EXCLUDED_SOURCE_FILE_NAMES`, omit `ARES_LOCAL_RUNTIME`, skip `xcode_embed_local_runtime.sh` (`ARES_LOCAL_RUNTIME_ENABLED != 1`), and do not link `Python.framework` or `AresLlama.framework`.
  - Dedicated `Debug-localruntime`, `Profile-localruntime`, and `Release-localruntime` configurations (`ios/Flutter/LocalRuntime-*.xcconfig`, `ios/Runner.xcodeproj/xcshareddata/xcschemes/localruntime.xcscheme`, `ios/Podfile`) enable `ARES_LOCAL_RUNTIME=1`, link `Python.framework`, and embed the runtime payload via `tools/local_runtime/ios/xcode_embed_local_runtime.sh`.
- **Android path unchanged:** `runtime_service.py`'s `_create_llama_backend()` unconditionally keeps Android (`ANDROID_ROOT` / `ANDROID_DATA` or `sys.platform == "android"`) on `JniLlamaBackend`. Non-Android hosts with `ARES_LLAMA_LIBRARY` (or `sys.platform == "ios"`) use `CtypesLlamaBackend` backed by `tools/local_runtime/ios/llama/ares_llama_c.cpp`.
- **In-process, foreground-only lifecycle:** iOS reports `backgroundSupported: false` and `setBackgroundEnabled` returns `errorCode: "unavailable"` (matching `LocalCloudBackgroundController`). When the app enters the background (`UIApplication.didEnterBackgroundNotification`), weights unload after a 3-second debounce (or immediately on `UIApplication.didReceiveMemoryWarningNotification`) and reload on return to foreground.
- **Model storage (data only):** GGUF files are downloaded via `AresLocalModelDownloader.swift` (resumable HTTP `Range` requests, `CryptoKit` SHA-256 verification, `.verified.sha256` sidecar) into `Application Support/local-models/` with `URLResourceValues.isExcludedFromBackup = true`. No executable code is ever downloaded at runtime.
- **No `subprocess` / `fork`:** `prepare_mobile_environment()` sets `ARES_MOBILE_NO_SUBPROCESS=1` on iOS and skips Android's `libhermes_python.so` launcher check; `read_proc_memory_kb()` falls back to Darwin `resource.getrusage(RUSAGE_SELF).ru_maxrss // 1024`.
- **Simulator Metal vs. CPU default:** `AresLlama.framework` compiles and embeds the Metal shader library (`GGML_METAL=ON`, `GGML_METAL_EMBED_LIBRARY=ON`) for both slices. However, in the iOS Simulator, Apple's simulated Metal layer causes Qwen3 0.6B Q8_0 logits to degenerate into a repetition loop (see §4). `AresLocalRuntimeBridge.defaultGpuLayers()` therefore defaults to `0` (CPU + Accelerate) under `#if targetEnvironment(simulator)` and `-1` (full Metal offload) on physical `iphoneos` builds, overrideable via `ARES_LLAMA_GPU_LAYERS`.

---

## 2. Artifact Manifest

Canonical machine-readable lockfiles live in the repository:
- [`ios/local-runtime/runtime-artifacts.lock.json`](../../ios/local-runtime/runtime-artifacts.lock.json)
- [`ios/local-runtime/requirements-hermes-mobile-ios-314-sim.lock`](../../ios/local-runtime/requirements-hermes-mobile-ios-314-sim.lock) (84 locked wheels for `ios_13_0_arm64_iphonesimulator`)
- [`ios/local-runtime/requirements-hermes-mobile-ios-314-device.lock`](../../ios/local-runtime/requirements-hermes-mobile-ios-314-device.lock) (84 locked wheels for `ios_13_0_arm64_iphoneos`)

**Copyleft audit:** `tools/local_runtime/ios/prepare_ios_local_runtime.py` inspects `METADATA` of all 84 wheels for both targets and fails closed on any `GPL`, `LGPL`, or `AGPL` license token. **Zero GPL/LGPL/AGPL dependencies are present** (`pillow-heif` and other Android-excluded packages are likewise excluded on iOS).

### Core Runtime & Model Artifacts

| Component | Version / Pin | Size (bytes) | SHA-256 | Source URL | Licence |
| --- | --- | ---: | --- | --- | --- |
| BeeWare `Python-Apple-support` | `3.14.10` (`3.14-b14`) | 37,299,470 | `703ff822529f46edcbcd8b88096b2544f6990f3109ad38b4b4b61bb489a7c1ee` | https://github.com/beeware/Python-Apple-support/releases/download/3.14-b14/Python-3.14-iOS-support.b14.tar.gz | PSF-2.0 (CPython); OpenSSL Apache-2.0; libFFI MIT; BZip2 bzip2-1.0.6; XZ 0BSD; Zstandard BSD-3-Clause; mpdecimal BSD-2-Clause |
| Hermes runtime snapshot (`hermes-mobile-runtime.tgz`, 3,400 files) | Fork `dc723f2e` (`feat/ares-mobile-full`, base `13bed071`) | 17,568,899 | `c4f7eb3e75c77bce8a9c1bb98839596127c1b086ac5bceac84d6ba76307c6ccc` | Local fork `/Volumes/Storage/Hermes/workspace/hermes-ares-runtime` (upstream https://github.com/NousResearch/hermes-agent) | MIT |
| `llama.cpp` source tarball | `1579b02545274244eb159d204218d8dfab37baf0` | — | `4dbb399c78926173db017bf6305c2293193d6701def327ecb886790ec8016862` | https://codeload.github.com/ggml-org/llama.cpp/tar.gz/1579b02545274244eb159d204218d8dfab37baf0 | MIT |
| `AresLlama.xcframework` (`ios-arm64-simulator` binary) | `1579b025` + `ares_llama_c.cpp` | 12,124,200 | `5979c3c15caced15beff15154c88f17f73cec3bc9095ad7350e47137fea59ca5` | Built via `tools/local_runtime/ios/build_llama_xcframework.sh` | MIT |
| `AresLlama.xcframework` (`ios-arm64` device binary) | `1579b025` + `ares_llama_c.cpp` | 11,980,856 | `149065181aa3e06d6f767d65902cbba3f1ee8edcf9b875f3d75b408239098c80` | Built via `tools/local_runtime/ios/build_llama_xcframework.sh` | MIT |
| Qwen3 0.6B Q8_0 GGUF (downloaded on demand, not bundled) | rev `23749fef` | 639,446,688 | `9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031` | https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/resolve/23749fefcc72300e3a2ad315e1317431b06b590a/Qwen3-0.6B-Q8_0.gguf | Apache-2.0 |

### Native iOS `cp314` Python Wheels (10 of 84 total wheels)

All 10 compiled extension wheels were audited with `file` (`arm64`), `xcrun vtool -show` (`platform IOSSIMULATOR` / `platform IOS`), and `otool -L` (no host paths; only `Python.framework` and iOS system libraries). The remaining 74 wheels are pure-Python (`py3-none-any.whl`) locked with SHA-256 hashes in the two `requirements-hermes-mobile-ios-314-*.lock` files.

| Package | Version | Origin | Simulator Wheel SHA-256 (`ios_13_0_arm64_iphonesimulator`) | Device Wheel SHA-256 (`ios_13_0_arm64_iphoneos`) | Source URL (sdist / index) | Licence |
| --- | --- | --- | --- | --- | --- | --- |
| `aiohttp` | `3.14.5` | PyPI PEP 730 | `755933b107ea...5550c` (`529,682 B`) | `1b438b73c381...46738` (`522,613 B`) | https://pypi.org/project/aiohttp/3.14.5/ | Apache-2.0 AND MIT |
| `cffi` | `2.1.1` | PyPI PEP 730 | `f24fb43132a4...c32cb` (`196,720 B`) | `7dbb61fe3a76...55e1c` (`194,064 B`) | https://pypi.org/project/cffi/2.1.1/ | MIT-0 |
| `charset-normalizer` | `3.5.3` | PyPI PEP 730 | `581d6e7df9b5...ba1e4` (`227,968 B`) | `5f86753952f7...c3897` (`224,040 B`) | https://pypi.org/project/charset-normalizer/3.5.3/ | MIT |
| `MarkupSafe` | `3.0.4` | PyPI PEP 730 | `971a3bbb75d9...4f80b` (`11,801 B`) | `8781a792a070...42453` (`11,589 B`) | https://pypi.org/project/markupsafe/3.0.4/ | BSD-3-Clause |
| `multidict` | `7.2.1` | PyPI PEP 730 | `a9cc121b5ee2...8c349` (`103,677 B`) | `1d369ed297e7...ac843` (`101,581 B`) | https://pypi.org/project/multidict/7.2.1/ | Apache-2.0 |
| `cryptography` | `47.0.0` (`cp313-abi3`) | BeeWare Anaconda | `3d9650d49dfd...f8262` (`3,005,115 B`) | `e62eec905671...ee948` (`2,945,408 B`) | https://pypi.anaconda.org/beeware/simple/cryptography/ | Apache-2.0 OR BSD-3-Clause |
| `pydantic_core` | `2.50.1` | Built locally (Rust/PyO3) | `e8194a3976ff...1b070` (`1,961,584 B`) | `1eda1e4190f4...2e8ce6` (`1,928,225 B`) | sdist `e50d7b94...5a6e09` (PyPI `pydantic_core-2.50.1.tar.gz`) | MIT |
| `jiter` | `0.17.0` | Built locally (Rust/PyO3) | `4e03bcf3b7e2...c0b94` (`271,418 B`) | `e547b4ff64e6...6d764` (`266,151 B`) | sdist `03e432f2...e0c12` (PyPI `jiter-0.17.0.tar.gz`) | MIT |
| `rpds-py` | `2026.9.1` | Built locally (Rust/PyO3) | `64cd5d6a54e0...f3443` (`332,245 B`) | `9285072d9335...1985e` (`324,599 B`) | sdist `4793ef7f...25a12` (PyPI `rpds_py-2026.9.1.tar.gz`) | MIT |
| `psutil` | `8.0.0` | Built locally (public-SDK iOS backend) | `e4970fc7118c...7712e` (`105,904 B`) | `62a1584c49f5...a6ad4` (`105,628 B`) | commit `380bd2b5` (`81edb4d4...1ddc8`) + `tools/local_runtime/ios/psutil_ios/` | BSD-3-Clause |

*(Full 64-character SHA-256 digests and exact URLs for every wheel are recorded in [`ios/local-runtime/runtime-artifacts.lock.json`](../../ios/local-runtime/runtime-artifacts.lock.json).)*

> [!NOTE]
> **Why `psutil` needed a minimal public-SDK iOS backend:** Upstream `psutil` raises `NotImplementedError` on `sys.platform == "ios"`, and its macOS C extension depends on `<libproc.h>` and IOKit headers that are absent from the iOS SDK. `tools/local_runtime/ios/psutil_ios/{_psutil_ios.c, _psios.py}` implements the small subset Hermes/Ares calls (`virtual_memory`, `disk_usage`, `cpu_count`, `boot_time`, `Process(os.getpid()).memory_info()` / `cpu_times()`) strictly using public iOS Darwin APIs (`mach_task_self`, `task_info`, `host_statistics64`, `statvfs`, `sysctl`).

---

## 3. Reproducible Build Steps

All large caches live outside git under `/Volumes/Storage/Hermes/workspace/ares-ios-local-cache/` (overrideable via `ARES_IOS_LOCAL_RUNTIME_CACHE`).

### Prerequisites
- macOS arm64 with Xcode (iOS Simulator SDK), CMake, Ninja, Flutter SDK, Homebrew Python 3.14 (`/opt/homebrew/bin/python3.14`), and an isolated Rust toolchain (`aarch64-apple-ios-sim` + `aarch64-apple-ios` targets + `maturin` in the cache directory).
- Check free disk space first (`df -h /Volumes/Storage`; ~5 GB needed for caches and builds).

### Step-by-Step Build

```bash
export CACHE=/Volumes/Storage/Hermes/workspace/ares-ios-local-cache
export SSL_CERT_FILE=/etc/ssl/cert.pem

# 1. Build AresLlama.xcframework (ios-arm64-simulator + ios-arm64, Metal embedded, Accelerate BLAS)
bash tools/local_runtime/ios/build_llama_xcframework.sh

# 2. Cross-compile the 4 missing cp314 iOS wheels (pydantic-core, jiter, rpds-py, psutil)
python3 tools/local_runtime/ios/build_ios_wheels.py --cache-dir "$CACHE"

# 3. Audit all 84 wheels for both targets, verify zero GPL/AGPL deps, and regenerate lockfiles
python3 tools/local_runtime/ios/prepare_ios_local_runtime.py lock --cache-dir "$CACHE"

# 4. Stage target slice for the Simulator (or --target iphoneos for device)
python3 tools/local_runtime/ios/prepare_ios_local_runtime.py stage --target iphonesimulator --cache-dir "$CACHE"

# 5. Build the local-runtime iOS Simulator app (opt-in flavor + dart-define)
flutter build ios --simulator --debug --no-pub \
  --flavor localruntime \
  --dart-define=ARES_LOCAL_RUNTIME=true

# 6. Verify the default App Store iOS build is completely unchanged
flutter build ios --simulator --debug --no-pub
```

During step 5, Xcode's `Embed Local Runtime` run-script phase (`tools/local_runtime/ios/xcode_embed_local_runtime.sh`) copies the thinned `Python.framework`, `AresLlama.framework`, pruned CPython 3.14 stdlib (`python/`), `ares_local_runtime` (`app/`), `hermes-mobile-runtime.tgz` (`hermes/`), and `app_packages/`, then converts every `.so` under `python/` and `app_packages/` into a valid iOS framework under `Frameworks/*.framework` paired with a `.fwork` origin marker (per PEP 730 / BeeWare `Python-Apple-support` rules) and ad-hoc signs all embedded frameworks.

---

## 4. Verification, Evidence & Simulator-Only Measurements

> [!WARNING]
> **All timing and memory figures below are simulator-only** (Apple Silicon host running `iPhone 17` iOS 27.2 Simulator). Host CPU, host unified memory, Simulator Metal translation, and Debug/XCTest instrumentation do **not** reflect physical iPhone/iPad behavior.

### Automated Test Suites (Actual Runs)

| Suite | Command | Result |
| --- | --- | --- |
| Dart static analysis | `flutter analyze --no-pub --fatal-infos test/local_runtime_ios_gating_test.dart` | **0 issues** |
| Dart local runtime unit & widget tests | `flutter test --no-pub test/local_runtime_*_test.dart test/local_full_*_test.dart` | **55 / 55 passed** |
| Python runtime, llama server, iOS backend & live macOS Metal tests | `env -u PYTHONPATH /opt/homebrew/bin/python3.14 -m unittest python_tests.test_ios_local_runtime python_tests.test_ares_local_runtime python_tests.test_local_llama_server python_tests.test_local_hermes_no_model -v` | **27 / 27 passed** |
| Swift contract XCTests | `xcodebuild test -workspace ios/Runner.xcworkspace -scheme localruntime -configuration Debug-localruntime -destination 'id=<SIM_UDID>' -only-testing:RunnerTests/AresLocalRuntimeContractTests -parallel-testing-enabled NO` | **6 passed, 1 opt-in E2E skipped, 0 failures** |
| Swift in-simulator full runtime E2E | Same with `TEST_RUNNER_ARES_RUN_IOS_E2E=1` | **1 / 1 passed** (10.8s) |
| Live Flutter app UI E2E in Simulator | End-to-end driver driving `HermesApp` through Connect -> Local Hermes -> Download/Pause/Cancel -> Verified GGUF -> Use this device -> Cloud skip -> New chat -> Prompt -> Streamed reply | **Passed** (`port=60054`, reply `"PINEAPPLE"`, 3 tokens) |

### Bundle Size Report (iOS Simulator Debug, arm64)

| Build | `Runner.app` Size (KB) | Size (MiB) | Delta vs. Baseline | Runtime Frameworks / Symbols |
| --- | ---: | ---: | ---: | --- |
| Baseline (`origin/main`, default build) | 220,048 KB | 214.9 MiB | — | None |
| Post-changes default build (`flutter build ios --simulator --debug`) | **220,048 KB** | **214.9 MiB** | **0 KB (exact match)** | **0 diff** in `Frameworks/`, `entitlements`, `otool -L`, zero `ares_py_` / `AresLocalRuntime` symbols |
| Local-runtime build (`--flavor localruntime --dart-define=ARES_LOCAL_RUNTIME=true`) | **398,172 KB** | **388.8 MiB** | **+178,124 KB (+173.9 MiB)** | `Python.framework` (5.7 MB), `AresLlama.framework` (12 MB), 82 PEP 730 extension `.framework`s (0 leftover `.so`), `app_packages` (91 MB, of which ~70 MB is `botocore` service JSON), `hermes` (17 MB), `python` stdlib (11 MB) |

### In-Simulator Runtime Measurements (Simulator-Only)

| Metric | Simulator CPU + Accelerate (`n_gpu_layers=0`, default in Sim) | Simulator Metal (`n_gpu_layers=-1`, diagnostic run) |
| --- | --- | --- |
| Embedded CPython init | ~20 ms (`CPython 3.14.10`, `OpenSSL 3.5.9`, `sqlite3 3.54.0` FTS5) | ~20 ms |
| Probed Python modules (`aiohttp`, `cffi`, `cryptography`, `fastapi`, `jiter`, `openai`, `psutil`, `pydantic`, `pydantic_core`, `rpds`, `ruamel.yaml`, `starlette`, `uvicorn`, etc.) | **17 / 17 imported cleanly** | **17 / 17 imported cleanly** |
| Cold runtime start (CPython + Hermes extract + uvicorn + model load) | `4,644 ms` (warm snapshot) | `5,523 ms` |
| GGUF model load (`Qwen3-0.6B-Q8_0.gguf`, `n_ctx=4096`, `n_threads=4`) | `465 ms` (XCTest) / `655 ms` (live Flutter UI) | `448 ms` |
| Loopback auth check (`/api/local/ready` unauth vs. Bearer) | `401` unauth, `200` with session token, `200` `/api/ws-ticket` | `401` / `200` / `200` |
| Prefill (`887` prompt tokens / `996` tokens) | **`1,198 ms`** (~740 tok/s prompt eval) | `4,452 ms` (~224 tok/s) |
| Decode (`3` completion tokens / `512` max) | **`36 ms` (`83.3 tok/s`)**, `finish_reason: "stop"` | `66,509 ms` (`7.70 tok/s`), `finish_reason: "length"` |
| Reply to `"Reply with exactly one word: PINEAPPLE"` | Exact **`PINEAPPLE`** (`first_delta_ms: 3467`, `total_turn_ms: 3485`) | Degenerated repetition loop under Simulator's emulated Metal (Hermes repetition detector stopped turn) |
| Peak process RSS (simulator-only) | `3.63 GB` in XCTest host (`ru_maxrss`); **`2.66 GiB`** (`2,791,568 KB`) in live Debug Flutter `Runner` post-inference (`1.49 GiB` immediately after model load) | `3.04 GB` in XCTest host |
| In-app download probe (Hugging Face HTTPS) | Streamed `14,505 B`, paused cleanly, verified `isExcludedFromBackup = true` on `.part`, cancelled cleanly | Streamed `9,622 B`, paused/cancelled cleanly |

### Captured Evidence Paths

All evidence artifacts are stored under `/Volumes/Storage/Hermes/workspace/ares-ios-local-cache/evidence/`:
- **Baseline & default build parity:** `evidence/baseline/{app-size-kb.txt,frameworks.txt,runner-otool-L.txt,entitlements.plist}` vs. `evidence/default-post/{app-size-kb-final.txt,frameworks.txt,runner-otool-L.txt,entitlements.plist}`
- **Local-runtime bundle audit:** `evidence/localruntime-build/{app-size-kb-final.txt,top-dirs.txt,framework-count.txt,fwork-count.txt,leftover-so-count.txt}`
- **Native in-simulator E2E JSON reports:** `evidence/sim-e2e/native-e2e-cpu-report.json` (passing CPU run) and `evidence/sim-e2e/native-e2e-report.json` (Simulator Metal comparison)
- **Live Flutter UI Simulator screenshots (`xcrun simctl io screenshot`) & logs:**
  - `evidence/sim-e2e/ui-01-connect-screen.png` — Connect screen with "Run Hermes on this device" card
  - `evidence/sim-e2e/ui-02-local-runtime-setup.png` — Local Hermes setup screen (`dc723f2e`, Qwen3 0.6B)
  - `evidence/sim-e2e/ui-03-downloading-progress.png` — Live in-app download progress (`2.3 MB / 609.8 MB`, Pause/Cancel)
  - `evidence/sim-e2e/ui-04-download-paused.png` — Paused download state
  - `evidence/sim-e2e/ui-05-model-ready.png` — Verified Qwen3 0.6B on device ("Use this device")
  - `evidence/sim-e2e/ui-05b-cloud-onboarding.png` — Optional cloud provider onboarding step
  - `evidence/sim-e2e/ui-05c-brand-landing.png` — Brand landing connected to Local Hermes
  - `evidence/sim-e2e/ui-06-chat-connected.png` — New chat connected to `qwen3-0.6b-q8_0` (foreground-only text notice)
  - `evidence/sim-e2e/ui-07-chat-streamed-reply.png` — Prompt `"Reply with exactly one word: PINEAPPLE"` and streamed reply **`PINEAPPLE`** (`3 tokens`, `Context 37%`)
  - `evidence/sim-e2e/simulator-oslog.txt`, `evidence/sim-e2e/flutter-ui-e2e.log`, `evidence/sim-e2e/flutter-ui-rss.txt`

---

## 5. What Was NOT Verified

Phase 1 intentionally stopped at an arm64 iOS Simulator proof. The following remain **unverified**:

1. **Physical iPhone / iPad hardware:** Nothing has been installed or executed on a real arm64 iOS device (`iphoneos` slices were compiled, Mach-O audited, and locked, but never booted on hardware).
2. **Real-device Metal inference correctness & speed:** While macOS Metal works cleanly (`LiveCtypesLlamaTests`) and `AresLlama.xcframework`'s `iphoneos` slice embeds Metal, physical iPhone/iPad Metal execution (logit accuracy, shader compilation/warmup, prefill/decode tok/s, thermal throttling) has not been tested.
3. **iOS Jetsam & memory pressure on 4–8 GB devices:** Live Flutter Debug Simulator RSS reached `1.49 GiB` at model load and `2.66 GiB` post-inference (with Debug Dart JIT/VM overhead + Python + Hermes + 639 MB Q8_0 GGUF + 4096 KV cache). On physical iPhones (where per-app Jetsam limits are ~1.4–2.0 GB on 4 GB devices and ~2.8–4.0 GB on 6–8 GB devices without the `com.apple.developer.kernel.increased-memory-limit` entitlement), this may trigger Jetsam termination until Profile/Release RSS is measured and tuned (e.g., Q4_K_M quantization, `n_ctx=2048`, pruning unused `botocore` / Python packages, requesting the increased-memory-limit entitlement).
4. **Real iOS background suspension / resume & socket teardown:** iOS suspends apps shortly after backgrounding and reclaims loopback listening sockets; rebinding uvicorn or cleanly stopping/restarting on foreground return has not been stress-tested on a real device.
5. **Provisioning, real-device code signing of 82+ embedded extension frameworks, TestFlight upload, and App Store Connect validation (`ITMS-*` checks):** Xcode / App Store Connect strictly validates bundle IDs, `Info.plist` keys, Mach-O load commands, `MinimumOSVersion`, and signatures for every `.framework` inside `Frameworks/`.
6. **App Store Review outcome:** No submission or review has been attempted.

---

## 6. App Store Review Risks & Mitigations

Shipping an embedded Python interpreter + local LLM runtime to the iOS App Store carries concrete App Store Review Guideline risks that must be addressed before any public release:

### 6.1 Guideline 2.5.2 (Self-Contained Apps / Executable Code)
- **Risk:** Apps may not download, install, or execute code that introduces or changes features or functionality. Bundling a full CPython interpreter (`Python.framework` + `hermes-agent`) can trigger automated binary scans or human reviewer scrutiny around dynamic code execution (`eval`/`exec`, `pip`, plugin loading, or user-supplied Python tools).
- **Mitigations:**
  1. **Zero runtime code download:** Every `.py`, `.so`/`.framework`, and Hermes source file is bundled inside the signed app archive and verified at build time. Only inert GGUF model weight data files are downloaded at runtime into `Application Support` (with `isExcludedFromBackup = true`).
  2. **Disable dynamic code execution / plugin installation on iOS:** Strip or gate `pip`, arbitrary plugin installation from URLs, and Hermes's `execute_code` / `terminal` tools in the iOS mobile profile so the interpreter executes only the fixed, bundled Hermes application code.
  3. **Document clearly in App Review notes:** Explain that Python is a static, bundled application runtime (identical in spirit to BeeWare/Briefcase iOS apps) with no REPL, no package installer, and no downloadable scripts, and that GGUF files are static neural-network weights.
  4. **Consider TestFlight / internal beta first** before attempting full App Store distribution of the local-runtime flavor, and keep the default App Store flavor cleanly separated until review succeeds.

### 6.2 Guideline 4.2 (Minimum Functionality & User Experience)
- **Risk:** Reviewers testing on a device with limited RAM or without downloading the ~640 MB model may see a confusing empty state, long cold start, or an OOM crash (which causes immediate 2.1 rejection).
- **Mitigations:**
  1. **Graceful cloud-first & no-model flow:** Ares already allows starting Local Hermes with a cloud provider without downloading a GGUF, and clearly communicates model size, device RAM/storage check, and text-only/foreground-only constraints before download.
  2. **Strict device RAM preflight:** Enforce conservative physical-device RAM thresholds (e.g., require 6 GB+ RAM devices for Q8_0, or ship a smaller Q4_K_M default) and never allow loading a model that risks Jetsam on that hardware class.
  3. **Shrink app bundle size:** Prune unused `botocore` service models (~70 MB in `app_packages`!) and unused stdlib/test artifacts so the local-runtime build stays well under Apple's cellular download / app thinning comfort zone (easily cut by 70–90 MB before compression).

### 6.3 Background Execution & Network/Socket Lifecycle (Guideline 2.5.4)
- **Risk:** Attempting to keep a local HTTP/WebSocket server alive in the background with fake `UIBackgroundModes` (audio, location, VoIP) is an instant App Store rejection.
- **Mitigations:**
  1. **Honest foreground-only design:** Declare **no** extra `UIBackgroundModes` for Local Hermes, report `backgroundSupported: false` in the contract, display the foreground-only notice in the UI, and unload GGUF weights 3 seconds after entering the background.
  2. **Clean suspend/resume:** On real devices, cleanly stop or pause the loopback listener before suspension (or handle `ECONNRESET` / socket reclaim on resume) rather than holding background assertions.

---

## 7. Next Steps: Real Device, iPad & Bundled Mac App Store Variant

1. **Physical iPhone / iPad bring-up (Phase 2):**
   - Run `prepare_ios_local_runtime.py stage --target iphoneos`, configure team signing, and run `flutter run --release --flavor localruntime --dart-define=ARES_LOCAL_RUNTIME=true` on a real arm64 iPhone (e.g., 6 GB and 8 GB RAM models) and iPad.
   - Verify real-device Metal inference (`n_gpu_layers = -1`) for logit accuracy, prefill/decode tok/s, thermal stability, and Release-mode RSS via Xcode Instruments / Allocations & VM Tracker.
   - Add the `com.apple.developer.kernel.increased-memory-limit` entitlement to the `localruntime` flavor only (never to the default build) and verify Jetsam headroom.
   - Validate all 82+ `.framework` bundles against `xcrun altool` / App Store Connect validation (`CFBundleIdentifier`, `MinimumOSVersion`, code-sign nesting, no `.so` outside `Frameworks/`).
2. **Bundle-size & memory optimization:**
   - Trim unused `botocore` service JSON files (~70 MB) and compile `.pyc`-only or zip-imported stdlib to cut uncompressed overhead by >75 MB.
   - Evaluate a Q4_K_M quantization option (or Qwen3 0.6B Q4_K_M ~400 MB) for lower-RAM iPhones alongside higher-RAM iPad Pro models (8–16 GB RAM, where larger tool-capable models become viable).
3. **iPad support:**
   - Ares's Flutter UI already adapts to iPad layouts (`NgSessionsSidebar` docked pane). Ensure `AresLocalRuntimeCatalog` / preflight scales `n_ctx` and model eligibility cleanly for 8–16 GB M-series iPads.
4. **Bundled Mac App Store variant (shared stack):**
   - The exact same architecture generalizes directly to macOS (`arm64` + `x86_64` or Apple Silicon):
     - Reuse BeeWare `Python-Apple-support` (`macOS` slice) + the same `AresPythonHost.c` embedded CPython host.
     - Add a `macos-arm64` slice to `tools/local_runtime/ios/build_llama_xcframework.sh` (Metal already verified on macOS host in `python_tests/test_ios_local_runtime.py`!).
     - Reuse `CtypesLlamaBackend`, `ios_entrypoint.py` (generalized to `apple_entrypoint.py`), and the Swift `AresLocalRuntimeContract` / `AresLocalRuntimeBridge` / `AresLocalModelDownloader` with App Sandbox–compatible `Application Support` paths and `com.apple.security.network.server` + `com.apple.security.network.client` entitlements for loopback `127.0.0.1` + model download.
