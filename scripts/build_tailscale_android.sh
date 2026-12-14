#!/bin/sh
# Build Ares' embedded userspace Tailscale library for Android.
# No VpnService, TUN, LocalAPI listener, or unauthenticated proxy is produced.
set -eu

usage() {
  echo "usage: $0 --ndk ANDROID_NDK_HOME [--output DIR] [--verify]" >&2
  exit 2
}

NDK=${ANDROID_NDK_HOME:-}
OUT=$PWD/build/tailscale-android
VERIFY=false
while [ "$#" -gt 0 ]; do
  case "$1" in
    --ndk) NDK=$2; shift 2 ;;
    --output) OUT=$2; shift 2 ;;
    --verify) VERIFY=true; shift ;;
    *) usage ;;
  esac
done
[ -n "$NDK" ] || usage
[ -d "$NDK/toolchains/llvm/prebuilt" ] || {
  echo "Android NDK not found at $NDK" >&2; exit 1;
}
EXPECTED_NDK=28.2.13676358
NDK_REVISION=$(awk -F'= ' '/^Pkg.Revision/{print $2}' "$NDK/source.properties")
[ "$NDK_REVISION" = "$EXPECTED_NDK" ] || {
  echo "Android NDK $EXPECTED_NDK is required; found ${NDK_REVISION:-unknown}" >&2; exit 1;
}
[ "$(go env GOVERSION)" = "go1.27.4" ] || {
  echo "Go 1.27.4 is required; found $(go env GOVERSION)" >&2; exit 1;
}

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
MODULE=$ROOT/native/tailscale
PIN=$(cd "$MODULE" && go list -m -f '{{.Version}}' tailscale.com)
case "$PIN" in *-dcbe4b848c05) ;; *) echo "unexpected Tailscale pin: $PIN" >&2; exit 1 ;; esac
# The immutable pseudo-version names the reviewed commit; go.sum authenticates
# the complete source archive and every transitive module.

PREBUILT=$(find "$NDK/toolchains/llvm/prebuilt" -mindepth 1 -maxdepth 1 -type d | LC_ALL=C sort | head -n 1)
[ -n "$PREBUILT" ] || { echo "NDK LLVM prebuilt toolchain missing" >&2; exit 1; }
case "$OUT" in /*) ;; *) OUT=$PWD/$OUT ;; esac
mkdir -p "$OUT"

build_abi() {
  ABI=$1; GOARCH=$2; GOARM_VALUE=$3; TRIPLE=$4
  DEST=$OUT/$ABI
  mkdir -p "$DEST"
  if [ "$GOARCH" = "arm" ]; then
    CC=$PREBUILT/bin/${TRIPLE}24-clang
    export GOARM=$GOARM_VALUE
  else
    CC=$PREBUILT/bin/${TRIPLE}24-clang
    unset GOARM || true
  fi
  [ -x "$CC" ] || { echo "NDK compiler missing: $CC" >&2; exit 1; }
  (
    cd "$MODULE"
    CGO_ENABLED=1 GOOS=android GOARCH=$GOARCH CC="$CC" \
      go build -buildmode=c-shared -trimpath -buildvcs=false \
      -tags=ts_omit_logtail \
      -ldflags='-s -w -buildid= -extldflags=-Wl,--build-id=none,-z,max-page-size=16384' \
      -o "$DEST/libares_tailscale.so" .
  )
  rm -f "$DEST/libares_tailscale.h"
}

build_all() {
  build_abi arm64-v8a arm64 "" aarch64-linux-android
  build_abi armeabi-v7a arm 7 armv7a-linux-androideabi
  build_abi x86_64 amd64 "" x86_64-linux-android
}

build_all
if $VERIFY; then
  FIRST=$(mktemp -d)
  trap 'rm -rf "$FIRST"' EXIT HUP INT TERM
  cp -R "$OUT" "$FIRST/first"
  rm -rf "$OUT"
  build_all
  for ABI in arm64-v8a armeabi-v7a x86_64; do
    cmp "$FIRST/first/$ABI/libares_tailscale.so" "$OUT/$ABI/libares_tailscale.so" || {
      echo "non-reproducible $ABI library" >&2; exit 1;
    }
  done
fi

echo "Built pinned embedded Tailscale Android artifacts under $OUT"
echo "Inclusion is enabled by default; node registration and connection remain user opt-in."
