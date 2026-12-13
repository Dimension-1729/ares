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
exec /Users/sam.russell/.hermes/hermes-agent/venv/bin/python -E -B \
  "$HERE/native_fixture.py" --launchd-external \
  --scratch /Volumes/Storage/Hermes/scratch \
  --core /Volumes/Storage/Hermes/workspace/hermes-group-completion-wake \
  --python /Users/sam.russell/.hermes/hermes-agent/venv/bin/python \
  --artifact "$REPO/assets/ares-maintenance.py"
