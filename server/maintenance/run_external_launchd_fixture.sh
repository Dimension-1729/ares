#!/bin/bash
# PREPARED/LINTED ONLY by the agent. Run from a human's external Terminal.
# Unique task-owned fixture labels only; never the live ai.hermes.* jobs.
set -euo pipefail
if [[ -n "${HERMES_DELEGATED_CHILD_CONTEXT:-}" ]]; then
  printf '%s\n' 'External human Terminal required; no bootstrap attempted.' >&2
  exit 78
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# launchd rejects plists on the external APFS volume with Owners Disabled,
# even when stat shows uid 501 and mode 0644. Keep this task-owned service
# fixture on the internal, ownership-enforcing disk, outside auto-load folders.
# Never enable volume ownership or alter the real user's LaunchAgents.
FIXTURE_BASE="$HOME/.hermes/scripts/ares-launchd-fixtures"
if [[ -L "$FIXTURE_BASE" ]]; then
  printf '%s\n' 'Refusing a symlinked fixture directory.' >&2
  exit 78
fi
umask 077
mkdir -p "$FIXTURE_BASE"
# diskutil accepts a device/volume, not an arbitrary directory. Resolve the
# directory's filesystem first; only consume df's device field (mounts may
# contain spaces). This preflight is read-only and never starts a service.
FIXTURE_DEVICE=""
while read -r device rest; do
  case "$device" in
    /dev/*) FIXTURE_DEVICE="$device" ;;
  esac
done < <(/bin/df -P "$FIXTURE_BASE")
if [[ -z "$FIXTURE_DEVICE" ]]; then
  printf '%s\n' 'Cannot identify fixture filesystem; no bootstrap attempted.' >&2
  exit 78
fi
if ! OWNERS="$(/usr/sbin/diskutil info -plist "$FIXTURE_DEVICE" | /usr/bin/plutil -extract GlobalPermissionsEnabled raw -o - - 2>/dev/null)"; then
  printf '%s\n' 'Cannot verify fixture filesystem ownership; no bootstrap attempted.' >&2
  exit 78
fi
if [[ "$OWNERS" != true ]]; then
  printf '%s\n' 'Fixture filesystem must enforce ownership; no bootstrap attempted.' >&2
  exit 78
fi
exec /Users/sam.russell/.hermes/hermes-agent/venv/bin/python -E -B \
  "$HERE/native_fixture.py" --launchd-external \
  --scratch "$FIXTURE_BASE" \
  --core /Volumes/Storage/Hermes/workspace/hermes-group-completion-wake \
  --python /Users/sam.russell/.hermes/hermes-agent/venv/bin/python \
  --artifact "$REPO/server/maintenance/embedded-runner.py"
