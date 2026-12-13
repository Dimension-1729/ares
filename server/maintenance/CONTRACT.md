# SSH maintenance contract

## Acceptance status

Real isolated macOS manual-daemon **and dual-consumer launchd** stop/apply/restart,
rollback/restart and new-action recovery have passed with the embedded artifact.
See `native-manual-proof.json` and `native-launchd-proof.json`. The latter is the
byte-identical retained output of the human-run external launchd fixture. Its
legacy status spelling is `passed_manual_apply_start`; the proof discriminator
`real_native_launchd_unique_fixture_not_live_services` and nine milestones identify
its actual mode. Both uniquely named test jobs were confirmed unloaded afterwards.

These are isolated acceptance results, not a live update of the user's server,
a native Linux service acceptance result or an all-platform app release receipt.
The combined release still requires its own final tests, builds and signing.

## Authority and separation

- Settings → Server plugins → Group task completion opens existing-server SSH
  maintenance. Ordinary plugin installs/toggles still use `plugins.manage`.
- Core maintenance is not a plugin. The opt-in fresh, side-by-side managed-server
  installer remains a different flow; its distribution pins are independent.
- SSH receives only typed stage/apply/activate/rollback/activateRollback/receipt/
  renew operations and a v4 action UUID. No UI-supplied command, URL, ref or path.
- Before connecting, the embedded runner is checked against its pinned SHA-256.
  The existing SSH dialog and dartssh2 host-key verification are reused. For
  dartssh2 4.1.0 the callback receives UTF-8 `SHA256:<unpadded base64>`, not raw
  host-key bytes. Positive and wrong-key loopback handshakes were exercised.
- Credentials remain in existing connection/dialog memory. The durable ledger
  contains host/port/account/fingerprint, source/payload hashes, action, state
  and uncertainty—not passwords, keys or gateway bearers.
- Owner generations and account mutation fences prevent target/account ABA,
  redirection, stale writes and silent retries. An admitted step may finish only
  on its original target.

## Immutable delta and preservation

`build_candidate.py` reads immutable Git objects from baseline
`750c82d8c6ea29fe0d431cd71d4baef86692eb64` and reviewed delta origin
`564bda68b45727d59f9aff3aab05787b59f43994`. Exactly 17 runtime Python paths are
allowlisted with old/new hashes and new bytes in `source-manifest.json`.

Embedded runner SHA-256:
`0447fb471813306c8ed501c33b302bf3ffe4b5d49bc22bbc335350a262d59f30`.

The writer neither moves Git HEAD nor claims a clean checkout at the delta origin.
Post-apply proof is all 17 new hashes and authenticated feature readback. Unrelated
tracked provider patches, model/default/fallbacks, configuration, `.env`, profile
configuration and history are outside the writer's path set and preserved.

The MIT licence with its complete credential/fork exception is included unchanged
in the payload, staging directory and readable app assets. A bounded delta audit
rejects Google client and Google AI Ultra implementation/default markers. No
credential implementation or user data is redistributed. The canonical full-source
publisher/audit is not modified or bypassed by this separate delta mechanism.

## Supported discovery and fail-closed boundaries

Implemented adapters cover owned macOS launchd gateway/dashboard definitions,
normal Linux user-systemd definitions and verified native manual gateways. The
actual macOS launchd fixture included the osascript gateway supervisor plus the
separate dashboard sharing one Core checkout. Real Linux service acceptance has
not been run here. Windows, custom/unknown supervisors and conflicting consumers
are refused rather than guessed.

The existing account's default `~/.hermes/hermes-agent` must have a real owned
`.git` directory, exact baseline HEAD and unchanged target paths. Unknown
baselines, worktree `.git` indirection, unsafe paths and target conflicts refuse.
There is no automatic downgrade to the older managed-server distribution.

Existing definition, launcher, ownership, native source/home, kernel PID/start-time
and service ancestry are bound and rechecked. A supervisor PID is not assumed to
be the native gateway's PID. Fresh running/idle metadata is mandatory. Held profile
locks can be attributed only to the exact known multiplexer PID/birth/home;
malformed, foreign, independently held or busy/unknown state refuses.

Normal native supervisor termination policy is retained; the updater does not
require rewriting units to add `SendSIGKILL=no`, modify a plist/drop-in or
configure a new shutdown policy. It never supplies interrupt/force approval or
sends its own SIGKILL fallback. The supervisor's configured policy is not claimed
to be a provider-enforced no-force guarantee. Exact stopped proof remains required
before writing any source file. Native busy guards are retained.

Native `gateway status` on this baseline is human text, not an invented JSON CLI.
The adapter uses scoped native metadata and fixed public CLI/supervisor commands;
there is no private control-RPC update or wrapper around `hermes update --yes`.
No atomic global pause primitive or hostile same-UID/root containment is claimed.

## Operation boundaries

1. **Stage consent:** verify baseline, target hashes and live idle evidence;
   retain immutable manifest/notices and old-file backups. No stop or Core write.
   The app binds the connected gateway PID and requires the SSH hostname to equal
   that connection's hostname. Tunnel-to-LAN/SSH aliases are not silently adopted.
2. **Separate stop/apply consent:** repeat source/work/binding checks, durably
   record stopping, use fixed scoped native/supervisor stop commands, then prove
   every known consumer stopped. Acquire the normal runtime lock only afterwards;
   recheck source, definition and old hashes. Unknown/partial stop never permits
   source writes or a second automatic physical stop.
3. Record applying before replacements. Use exclusive temporaries, fsync, atomic
   replace and directory fsync. Verify every new hash; record
   `applied_awaiting_activation`. Leave the server offline.
4. **Distinct restart consent:** require the same source/binding and exact new
   files, record activating, start the same owned services and observe actual
   process identities without repeating start. Authenticated `groups.capabilities`
   must report driver=true and `kanban_completion_handoff_v1` before local ready.
5. **Explicit rollback consent:** only a fully applied, stopped state qualifies.
   Preflight all current new hashes and old snapshots before restoring anything.
   Partial/unknown operations or later edits refuse. Successful rollback remains
   stopped until a separate `activateRollback` consent. Verify exact old hashes,
   actual old-code process and absence of the new feature; do not label old Core
   ready for the new capability.
6. **New action/recovery:** `renew` rechecks a verified terminal receipt, current
   files and running server before retiring that completed action. It performs no
   stop/apply/start. Unfinished/unknown operations remain fenced; a new mutation
   still needs its own consent.

Receipt reads never mutate, repair, resume or retry. Transitional states are
uncertainty fences, not success. No automatic rollback or restart occurs.

## Evidence and limits

- Python tests use real immutable file bytes and filesystem transactions; their
  supervisor replies are explicitly doubles, not native acceptance evidence.
- `native-manual-proof.json` records real old-Core stop, apply, old-code rollback
  restart, subsequent new action, new-code restart and authenticated readback.
- `native-launchd-proof.json` records the corresponding real external-Terminal
  test with unique synthetic gateway/dashboard launchd labels, exact file hashes,
  unchanged installation identity, protected-file hashes and final stopped cleanup.
- Native fixture UI assets are explicitly synthetic static pages used only to
  exercise the real backend lifecycle. They are not app screenshots/trailer media.
- `ARES_RUN_REAL_SSH=1` enables the separate actual dartssh2/SSHD transport test.
  That transport fixture's refusal is not itself native lifecycle proof.
- Unknown/custom consumers outside the discoverable topology remain unsupported;
  isolated acceptance is not permission to stop or update any live installation.

Real launchd fixture bootstrap must be invoked by a human from external Terminal,
not from an agent turn. Never remove delegation markers, bypass a refusal, use an
alternate scheduler or auto-load a plist to evade that restriction.
