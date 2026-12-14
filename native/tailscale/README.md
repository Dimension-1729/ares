# Embedded Tailscale native foundation (#409)

Android builds include this module **by default**, including GitHub, Play,
F-Droid and parked profiles. Inclusion does not start a node: account consent
and connection selection remain opt-in. Both environment and Dart flags default
true; an explicit opt-out requires BOTH to be false. Other platforms remain
unavailable because they have no packaged native library/private-state bridge.

## Security boundary

- `tsnet.Server.Tun` remains nil. Networking uses gVisor userspace netstack;
  there is no `VpnService`, system VPN, TUN, exit-node, subnet-route, Taildrop,
  Funnel, or inbound-listener support.
- Android builds blank-import `feature/androidbin` for synthetic interface
  reporting and Android DNS on app UIDs where netlink `/proc/net` access is
  denied.
- `envknob.SetNoLogsNoSupport()` runs before tsnet starts. Release builds also
  use `ts_omit_logtail`, and all shim log functions discard output.
- The shim implements its own username/password SOCKS5 listener on random
  IPv4 loopback. It does **not** call `tsnet.Server.Loopback`, so no LocalAPI
  TCP endpoint is created. A cryptographically random 256-bit password is
  returned once to the Dart node service and is not persisted or logged.
- Dart must allow-list exactly the selected `SavedConnection.host:port` before
  every SOCKS CONNECT. This second, client-side boundary is essential because
  Android apps share loopback and the native listener itself is a general tsnet
  dialer. Do not expose the proxy credentials to other services.
- Auth keys are accepted only through the start call and cleared from
  `tsnet.Server.AuthKey` after `Up`. Returned errors are fixed codes, not Go
  errors that could quote configuration. Status JSON contains only backend
  state and Tailscale IPs.
- The caller supplies `Dir` under Android `noBackupFilesDir`. Node state is not
  an exportable preference. The manifest already sets `allowBackup="false"`.

## Reproducible source and build

The module pins Tailscale commit
`dcbe4b848c05bef8d16f1fe2e140247f3c444e7c` through the immutable Go module
version and `go.sum`. Go **1.27.4** and Android NDK **28.2.13676358** (the
repository's existing native-runtime NDK pin) with API-24 clang wrappers are
required.

```sh
scripts/build_tailscale_android.sh --ndk "$ANDROID_NDK_HOME" \
  --output native/tailscale/build/android --verify
ARES_EMBEDDED_TAILSCALE=true flutter build apk \
  --dart-define=ARES_EMBEDDED_TAILSCALE=true
```

`tools/prepare_tailscale_android.py --ndk "$ANDROID_NDK_HOME"` is the
bounded default Gradle preparer (20-minute subprocess deadline; no prebuilt
binary downloads). Install Go 1.27.4 and NDK 28.2.13676358 first. CI and the
F-Droid template pin those tools. The F-Droid metadata still names a historical
release; this is not a new F-Droid submission.

The script builds arm64-v8a, armeabi-v7a, and x86_64 with `-trimpath`, empty
Go/linker build IDs, and 16 KiB maximum page alignment. `--verify` performs two
clean builds and byte-compares every library. Gradle prepares missing native inputs using the pinned toolchain and verifies
all generated ABI hashes against `android-artifacts.lock.json`, including source
input hashes. It rejects stale/corrupt caches. Explicitly disabling both matching
build flags excludes the library and makes capability probing unavailable.

## Locally verified build results

With the pinned Go 1.27.4 and NDK 28.2.13676358 toolchain, the script completed
`--verify`: two clean builds were byte-identical for arm64-v8a, armeabi-v7a,
and x86_64. `llvm-readelf` showed `0x4000` alignment on every `LOAD` segment,
no GNU build ID, and Android API 24 in the NDK ident note. Stripped library
sizes were 21,787,080 bytes (arm64), 20,964,452 bytes (armv7), and 23,413,416
bytes (x86_64). These are compile/link/reproducibility results only, not device
or control-plane validation.

## Remaining device and distribution work

1. Reproduce c-shared and Gradle packaging checks in CI and on F-Droid, then
   measure per-ABI APK size on the actual packaging path.
2. Run Headscale integration tests and manual arm64/armv7 tests on Android 7
   and 16, including network handover, Doze/resume, key expiry, state reuse
   without the auth key, ephemeral removal, and Forget node.
3. Validate MagicDNS, mTLS, WebSocket reconnect, account switching, and logout
   against real control-plane and gateway deployments.

The node lives in Ares' process and cannot defeat Doze. No battery, reconnect,
MagicDNS, direct-path handover, or OEM behaviour is claimed as verified.
