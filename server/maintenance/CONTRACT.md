# SSH maintenance candidate contract

## Status: implementation candidate, NOT a verified existing-host release

This implements a real delta file writer and the in-app admission/controller/UI.
It is **not** evidence that the user's existing launcher is supported, nor a
completed real-native old-host upgrade. Do not advertise the latter from the
unit or SSH transport tests.

## Authority and separation

- The existing Settings → Server plugins → Group task completion card opens the
  maintenance screen. Plugin installs/toggles continue through `plugins.manage`.
- This is SSH owner maintenance, not a Core-modifying plugin. The existing fresh,
  side-by-side `ManagedServerInstaller` implementation and release pins are unchanged.
- Only typed `stage`, `apply`, `activate`, `rollback`, `receipt` and a v4 action UUID
  can reach SSH exec. There is no RPC command/URL/ref/path override.
- The embedded runner is SHA-256 pinned before connection. dartssh2's actual
  `SSHHostkeyVerifyHandler` receives UTF-8 `SHA256:<unpadded base64>`, not raw key
  bytes in version 4.1.0 (`ssh_transport.dart:38–50`). The reused ASCII comparison
  is correct and was exercised over a real loopback SSH handshake.
- Credentials remain in the existing dialog/connection's memory. Only SSH
  host/port/account/fingerprint, action, operation, source/payload hashes, state
  and uncertainty are saved. No password, private key or gateway bearer is saved.
- Owner generations and the account mutation barrier revoke future transport
  writes on account/server ABA or disposal. An admitted step can finish on its
  original target; it cannot be redirected or silently retried.

## Immutable private delta

`build_candidate.py` reads only immutable Git objects from exact base
`750c82d8c6ea29fe0d431cd71d4baef86692eb64` and fix
`564bda68b45727d59f9aff3aab05787b59f43994`.

The manifest allowlists exactly 17 changed runtime Python files. Each entry has
its old hash (or null for an absent new module), new hash, and reviewed new bytes.
No docs/tests, OAuth client implementation/defaults, credentials, Git history or
user state are redistributed. The MIT licence and its complete Google
credential/fork exception are included unchanged in the payload, staging directory
and separately readable app assets. A dedicated delta audit rejects Google client
and Google AI Ultra component markers in every delivered runtime file. This is a
new bounded delta audit; the canonical full-source publisher and its stricter
Google-default audit were neither edited nor bypassed. The manifest is a private
review candidate, not a claim of publication or final legal/release approval.

The actual existing Git HEAD is never rewritten to pretend it is the fix commit.
`source` means the reviewed origin of the delivered delta. The post-apply proof is
all 17 exact new file hashes, not a fictitious clean checkout at that commit.
Unrelated local provider edits, model/default/fallbacks, config, .env, profiles
and history are not part of the writer's path set.

## Supported remote lifecycle — deliberately narrow

The production runner currently accepts only:

1. POSIX Python on **Linux**; remote macOS and Windows are refused.
2. Existing default `~/.hermes/hermes-agent` with a real owned `.git` directory,
   exact 750 baseline HEAD and clean exact target paths. Unknown baselines,
   worktree `.git` indirection and target conflicts are refused. No downgrade to
   the older managed 2527 distribution is attempted.
3. Existing account-owned `~/.config/systemd/user/hermes-gateway.service`, no
   drop-ins or foreign fragment, exact pinned HERMES_HOME, and a source-bound
   native launcher (or the specific source venv module command). The launcher
   must itself be an owned regular non-symlink file; its exact digest is frozen
   and rechecked along with the effective service policy at every status boundary.
4. `KillSignal=SIGTERM` and **`SendSIGKILL=no` already configured**. The runner
   never writes a unit/drop-in, daemon-reloads it, or changes its stop policy.
5. Exact active/running MainPID, kernel service-cgroup membership, owner UID,
   native gateway.pid home/kind/source-entry argv, and Linux /proc start ticks.
   This is not a substring argv scan. Native `_record_argv` normalisation is
   distinct from kernel argv; the record is validated accordingly.
6. Fresh actual native gateway_state.json with the same PID, home, code SHA,
   running state, numeric zero active_agents and an empty active_work list.
   ISO UTC timestamps emitted by 750 are parsed. Busy/unknown/stale states refuse.
   Other live profile PID records, malformed records, and independently held
   profile runtime locks also refuse; they are never stopped automatically.

**Important:** the audited native generated systemd unit does not explicitly
set `SendSIGKILL=no`. Systemd normally defaults it to yes. Thus this candidate
will refuse an ordinary default unit unless its existing policy is independently
proven compatible. It must not be described as supporting the user's present
service without that evidence. This restriction avoids disguising the native
supervisor's eventual forced termination as a no-force graceful stop.

Native 750's public gateway stop/start/status contracts were read from exact Git
objects. `gateway stop` has live-session guards but may proceed when work is
unknown; service shutdown/restart paths can escalate. `gateway status` is human
text on this baseline, not an invented JSON CLI. The candidate therefore uses
supported user-systemd lifecycle verbs on an explicitly validated service and
independently proves its stopped state. It does not wrap `hermes update --yes`,
use a private control RPC, or claim that pause-for-update is an atomic freeze.

## Operation boundaries

1. **Stage consent:** verify baseline/targets and live idle evidence; retain the
   immutable manifest/licence/notice and old-file backups in an action directory.
   No server stop, Core/config/provider write or automatic activation occurs.
   The app requires the connected gateway's actual status PID to match the staged
   service PID. This first candidate also requires the SSH hostname to equal the
   connected gateway's hostname; aliases/tunnel-to-LAN substitutions are unsupported.
2. **Separate Stop/Apply consent:** repeat source/work/binding checks; durably
   record stopping; call the exact user-systemd stop. Busy or unknown state never
   admits it. Require inactive/dead and zero MainPID/ControlPID. Acquire the normal
   POSIX runtime lock only after STOP proof, then recheck the exact service and
   old file hashes. Normal shutdown may remove gateway.lock; only at this approved
   stopped boundary may maintenance create/acquire that inode. This is not a live
   native pause primitive.
3. Record applying before any source replacement. Each file uses a fsynced
   exclusive temporary, atomic replace and directory fsync. Verify all new hashes.
   Record applied_awaiting_activation. The server stays offline.
4. **Distinct restart consent:** require the same source/binding/unit and all new
   hashes; record activating before starting that service. Verify its actual new
   PID and all file hashes. The app then reads connected-gateway status PID and
   authenticated `groups.capabilities`; only the exact feature plus driver true
   can produce a durable local ready receipt. Missing readback never restarts again.
5. **Explicit rollback consent:** allowed only from a fully applied, stopped
   state. Verify every current new hash and every old snapshot before restoring
   any file; changed targets/snapshots and partial/unknown apply states refuse.
   The successful rollback remains stopped. This candidate does **not** implement
   an app restart of rolled-back old code; that is an outstanding limitation.

The read-receipt operation only reads. It cannot re-stage, apply, stop, activate,
roll back or repair. Transitional stopping/applying/activating/rolling_back states
are uncertainty fences, never success. Interrupted operations require owner
review, not automatic replay. A final refusal is durable in the app ledger;
this first one-action-per-scope UI deliberately has no reset/new-action recovery.

## Threat/proof limits

The implementation is an owner-authorised local file transaction under a pinned
SSH channel, not a hostile same-UID/root containment boundary. It does not claim
protection against arbitrary privileged concurrent filesystem replacement. It
checks existing ownership, no symlink ancestry/targets, no linked target files,
source/service identity and current hashes; later ordinary target changes between
operations are preserved by refusal. It does not change native code or service
policy to invent a stronger admission primitive.

`test_runner.py` performs **real file installation/rollback of actual old/new
Git bytes**, Git baseline checks and synthetic config/profile/.env/history hash
preservation. Its lifecycle is explicitly a unit double, not a native gateway.
`ssh_fixture.py` uses a real generated-key loopback SSHD and the actual production
runner on a synthetic old checkout. The verified macOS result is a genuine
unsupported-supervisor refusal; no successful native Linux maintenance is claimed.
A real isolated old-native Linux stop/apply/start/feature/source preservation
proof is still required before this can pass the full requested acceptance gate.
