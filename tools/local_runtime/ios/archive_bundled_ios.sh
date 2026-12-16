#!/usr/bin/env bash
# Official Runner iOS archive with bundled Hermes. No version bump or upload.
set -euo pipefail
cd "$(dirname "$0")/../../.."
: "${DEVELOPMENT_TEAM:?Set the established Apple signing team}"
: "${CODE_SIGN_IDENTITY:?Set the established distribution signing identity}"
: "${PROVISIONING_PROFILE_SPECIFIER:?Set the existing Ares App Store profile name}"
PROFILE="${PROVISIONING_PROFILE_SPECIFIER}"
# Provision only Runner, not Pods/SPM resource bundles.
unset PROVISIONING_PROFILE_SPECIFIER
export TMPDIR="${TMPDIR:-${HOME}/.hermes/cache/scratch}"
unset PYTHONPATH
if [[ -n "${ARES_IOS_LOCAL_RUNTIME_CACHE:-}" ]]; then
  : "${XCODE_XCCONFIG_FILE:=}"
  if [[ -n "${XCODE_XCCONFIG_FILE}" ]]; then
    echo 'Set either XCODE_XCCONFIG_FILE or ARES_IOS_LOCAL_RUNTIME_CACHE, not both.' >&2
    exit 1
  fi
  CACHE="$(cd "${ARES_IOS_LOCAL_RUNTIME_CACHE}" && pwd)"
  mkdir -p build/local-runtime
  export XCODE_XCCONFIG_FILE="${PWD}/build/local-runtime/cache-override.xcconfig"
  printf 'ARES_IOS_LOCAL_CACHE = %s\n' "${CACHE}" > "${XCODE_XCCONFIG_FILE}"
fi
ARCHIVE="${1:-${PWD}/build/ios-evidence/Ares.xcarchive}"
# Standard scheme and Release config are intentional: no experimental flavor or
# Dart define is necessary. Build inputs are reverified by Xcode's embed phase.
flutter build ios --release --no-codesign --no-pub
xcodebuild archive -workspace ios/Runner.xcworkspace -scheme Runner \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath "${ARCHIVE}" -derivedDataPath "${PWD}/build/ios-archive-derived" \
  "DEVELOPMENT_TEAM=${DEVELOPMENT_TEAM}" "CODE_SIGN_IDENTITY=${CODE_SIGN_IDENTITY}" \
  "ARES_IOS_PROVISIONING_PROFILE=${PROFILE}" \
  CODE_SIGN_STYLE=Manual ARCHS=arm64 ONLY_ACTIVE_ARCH=YES
python3 tools/local_runtime/ios/audit_bundle.py "${ARCHIVE}" --platform IOS --require-distribution
