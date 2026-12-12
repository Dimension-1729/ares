# Companion host applicability matrix — public group push

## Current-core verification

Tested against the read-only core checkout
`2527abef2e6afafd396fe144e8ee436dd21dbd39`, with disposable homes and the
scratch `ares-group-push-tests` interpreter. No core security gate was patched,
no production host was contacted, and no new skip/xfail was introduced.

The **unfiltered full companion suite is not green**:

**233 passed, 1 skipped, 3 failed, 18 setup errors** (22.14 seconds).

Command (absolute interpreter and scratch paths may be substituted):

```
HERMES_AGENT_SOURCE=/Volumes/Storage/Hermes/workspace/hermes-group-completion \
TMPDIR=/Users/sam.russell/.hermes/cache/scratch \
/Users/sam.russell/.hermes/cache/scratch/ares-group-push-tests/bin/python \
  -m pytest -q server/mobile-push/tests \
  --basetemp=/Users/sam.russell/.hermes/cache/scratch/group-push-full-compat \
  --junitxml=/Users/sam.russell/.hermes/cache/scratch/group-push-full-compat.xml
```

Captured log: `/Users/sam.russell/.hermes/cache/scratch/group-push-full-compat.log`.
The matrix below is parsed from that single full run, not a claim that a second
curated run or historical core was executed.

| Suite / contract | Result | Meaning on current core |
| --- | --- | --- |
| `test_current_host_default.py` | 2 passed | Actual discovered/enabled launch-profile user plugin, real password-cookie registration/revoke; secondary in-process user plugin denied without sibling writes. Negative matrix now covers all six API routes, including group preflight. |
| `test_current_host_compatibility.py` | 3 passed | Launch password-cookie + independent TLS encrypted challenge/ACK recovery; non-plugin probe denial; actual hosted ASGI admission cannot supply the verified principal. Hosted denial now also covers group preflight. |
| `test_groups.py` | 7 passed | Public native persistence fixtures, read-only source, cutoffs, room ACL/ABA/lock/source/principal/profile fences. Not live deployment or physical Android delivery. |
| `test_host_lifecycle.py` | 3 passed | Per-home manager lifecycle and rollback; unvetted dashboard mount fails closed. Does not establish secondary HTTP-router eligibility. |
| `test_api.py` / `test_authorized_scope.py` | 19 / 80 passed | Companion API and session consent/security contracts. |
| `test_handshake_recovery.py` / `test_registration_fence.py` | 7 / 20 passed | Recovery, revision and revoke fences. |
| `test_inbox_and_config.py` / `test_observer_admission.py` | 13 / 31 passed | Durable admission/configuration fences. |
| `test_outbox.py` / `test_transport.py` | 16 / 32 passed | Outbox and transport contracts, including local encrypted delivery fixtures. |
| `test_dart_contract_smoke.py` | 1 existing skip | Explicit opt-in Dart TCP smoke (`MOBILE_PUSH_DART_SMOKE=1`); not enabled by this Python-only compatibility run. |
| `test_host_profile_scope.py` | 18 setup errors | Historical cross-profile positive fixture is incompatible with the current host's plugin-only scope dependency. See below. |
| `test_mounted_contract.py` | 3 failed | Historical manually mounted cross-profile fixture does not establish current discovery/launch eligibility; `/scope` and plugin requests return 404 instead of its old positive assumptions. |

The applicable rows contain 233 passes and one opt-in smoke skip, with zero
failures. **That is an applicability partition of the raw run, not an all-tests
pass or secondary-profile support claim.**

## What was fixed, and what remains unsupported

The stale five-route assertion in `test_host_profile_scope.py` is fixed to
**exactly six routes**, checking both count and the complete path/method set.
That assertion now passes. The full run advances to its next historical
assumption and exposes the real incompatibility: `/probe-home` returns
`404 {"detail": "Plugin not found"}` rather than entering a plugin secret scope.
The existing current-host diagnostic independently verifies this denial.

Core `hermes_cli/web_server_dashboard.py::_plugin_route_secret_scope` derives
the plugin identity from `/api/plugins/<name>/` and preserves the real
`in_process_router_refused` decision. Core
`hermes_cli/web_server_plugin_profiles.py::in_process_router_refused` explicitly
limits secondary-profile in-process routing to eligible bundled plugins. A
manually mounted user plugin and a bare `/scope` or `/probe-home` endpoint cannot
be used to demonstrate that this boundary is crossed successfully.

The three `test_mounted_contract.py` positives likewise retain old fixture
assumptions; their 404/missing-positive-field failures are not repaired by
weakening the native gate. The modern discovered launch-profile fixture tests
real login and encrypted ACK recovery successfully, while explicitly rejecting
secondary access. The standalone hosted child still lacks a verified policy
principal even when its transport's admission Boolean is true, and fails 401.

The older positive test bodies and their isolation/replay/revocation assertions
are retained unchanged for a compatible historical host. No such historical
host was executed in this verification. They remain visible failures/errors on
current core instead of being automatically skipped, xfailed, replaced with
synthetic success, or reinterpreted as proof of secondary support.

**Supported deployment claim:** verified launch-profile companion plus native
profile-placement public rooms, with the existing explicit operator/session/room
consent requirements. **Not supported by this evidence:** secondary in-process
user-plugin HTTP routes, hosted-child principal propagation, historical shared
room placement, or physical device delivery acceptance. Installing a companion
in another home and proving its manager lifecycle is insufficient to broaden
that claim.
