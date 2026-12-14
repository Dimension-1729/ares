# Reviewed host-specific Android Tailscale artifacts

This changes no Go source, module version, NDK version, compiler flags, signing
policy, or packaged-library verification. Schema 2 selects a complete three-ABI
set by build host; unknown hosts, missing ABIs, mixed sets, changed source, wrong
hash/size/ABI, and non-16KB ELF load segments fail closed. Existing macOS binary
hashes remain unchanged. No bytes or compiler strings are normalized or ignored.
`verify_inputs` returns the selected `libraries` plus `artifact_profile`; the full
APK verifier continues comparing packaged bytes to these verified local inputs
(or their exact pinned-NDK strip output). This is not a signing waiver.

## Evidence

- Base: `478c4302bc5f31f684eadb2aac4276f8acb1def9`.
- Diagnostic revision: `0b585a6966291bd9ff91669c9f5d26cb8ab086de` (only the
  diagnostic branch's Release workflow differs from base).
- Run: https://github.com/rusty4444/ares/actions/runs/48814081825
- Raw artifact ID: `16536824189`, name `tailnet-linux53-evidence`.
- Download API: https://api.github.com/repos/rusty4444/ares/actions/artifacts/16536824189/zip
- API-reported archive SHA-256: `13a8a5f7100de83d6cdbb740decc432a25041f9772232a585c32483d611be6b3`.
- Go `go1.27.4`; NDK `28.2.13676358`; Tailscale
  `v1.107.0-pre.0.20261207033324-dcbe4b848c05`.
- `go mod verify`: `all modules verified`. Source hashes exactly match the
  original lock. All dependency/build-info lines and entire `llvm-readelf -a`
  reports match the known macOS outputs.
- The unchanged build script's `--verify` builds every ABI twice and `cmp`
  succeeds for all three; run step 8 succeeded. Step 10 intentionally failed
  against the old macOS-only production lock. **This run is failed, not a green
  native/release CI result.** Artifact collection succeeding is not approval.

## Byte-level cause

Every Linux library has exactly the same size as its macOS counterpart, and
exactly **two bytes** differ. Both bytes are in the non-allocated `.comment`
section (flags `0x30`, no `SHF_ALLOC`). All other bytes, including ELF/program
headers and all loadable segments, are identical. NDK host compiler build
metadata says `-bolt`/`-mlgo` on macOS and `+bolt`/`+mlgo` on Linux. Both identify
Clang 19.0.1, build 13624864, LLVM commit
`97a699bf4812a18fb657c2779f5296a4ab2694d2`, and LLD 19.0.1. This is host-specific
compiler self-identification, not changed application code or ABI behavior.

| ABI | Bytes | Differing file offsets (decimal) |
| --- | ---: | --- |
| arm64-v8a | 21787080 | 21784602, 21784615 |
| armeabi-v7a | 20964452 | 20962658, 20962671 |
| x86_64 | 23413416 | 23410938, 23410951 |

All six full-file hashes are preserved in `android-artifacts.lock.json`.
The Linux additions are based on twice-built artifacts and complete byte-level
comparison, not merely copying hashes from a first failing build.

## Revalidation boundary

This artifact-set extension still requires parent review of the raw artifact
and separate production fix commit. Never merge the diagnostic workflow
replacement. Fresh actual APK/AAB source builds and their existing packaged
bytes, signer, notices and ABI verifiers must run before publication. Historical
Dart-tree results and the already delivered macOS-native APK are not invalidated
by this compiler-comment difference. No store or release publication is done by
this diagnostic work.
