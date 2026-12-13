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
OWNERS="$(/usr/sbin/diskutil info -plist "$FIXTURE_BASE" | /usr/bin/plutil -extract GlobalPermissionsEnabled raw -o - -)"
if [[ "$OWNERS" != true ]]; then
  printf '%s\n' 'Fixture filesystem must enforce ownership; no bootstrap attempted.' >&2
  exit 78
fi
exec /Users/sam.russell/.hermes/hermes-agent/venv/bin/python -E -B \
  "$HERE/native_fixture.py" --launchd-external \
  --scratch "$FIXTURE_BASE" \
  --core /Volumes/Storage/Hermes/workspace/hermes-group-completion-wake \
  --python /Users/sam.russell/.hermes/hermes-agent/venv/bin/python \
  --artifact "$REPO/assets/ares-maintenance.py"
