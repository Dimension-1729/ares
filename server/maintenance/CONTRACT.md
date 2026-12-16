# SSH maintenance contract

## Acceptance status

### Preserved immutable prior-release proofs (`750 -> 564`)

Real isolated macOS manual-daemon **and dual-consumer launchd** stop/apply/restart,
rollback/restart and new-action recovery passed with the original embedded
runner (`0447fb471813306c8ed501c33b302bf3ffe4b5d49bc22bbc335350a262d59f30`).
See the preserved immutable proofs `native-manual-proof.json` and
`native-launchd-proof.json`. The latter is the byte-identical retained output of
the human-run external launchd fixture. Its legacy status spelling is
`passed_manual_apply_start`; the proof discriminator
`real_native_launchd_unique_fixture_not_live_services` and nine milestones
identify its actual mode. Both uniquely named test jobs were confirmed unloaded
afterwards.

Commit `817e0530` subsequently fixed a read-side kernel-argv attribution
regression for running backends (`running_backend_process` in `lifecycle.py`)
and regenerated `embedded-runner.py` to SHA-256
`43c5990131629091a7aab0c36b9cc93ce58fa933da8bd2062df69876f9a3686e` (398,033
bytes). Commit `6548702a` added the read-only operator readiness preview
(`operator_readiness.py`). That prior 17-file Core delta
(`750c82d8... -> 564bda68...`, payload SHA-256
`9133acad2d22a08d6eb438c6b4e4ce87fdc3e5d3548d9c1cffb70054791b0a1c`) was applied
to the existing installation (completed action
`46b6d44f-fc74-49ae-b6c2-a9381aa009be`), leaving Git HEAD at `750c82d8...` with
those exact 17 files overlaid.

### Incremental overlay successor (`750 + authenticated 564 overlay -> 3495ad50`)

This successor supports **only** the reviewed existing-Core upgrade path from a
verified `750c82d8...` checkout carrying the authenticated `564bda68...`
overlay (`9133acad...`), proven by an immutable completed prior receipt under
`~/.hermes/.ares-maintenance/<prior-action-uuid>/{receipt.json,manifest.json}`.
Pristine `750` checkouts without the verified `564` overlay refuse fail-closed
without creating `.ares-maintenance/` or stopping services.

The reviewed target Core is `3495ad50f2a15193cc81de0ad2e77ff4ead62062`, a
descendant of the reviewed worker-link Core
`7ea0a0119ba4102da3e38a081320c6c21e54ebab`. All 14 prior `7ea0a011` worker-link
runtime files are retained byte-for-byte unchanged, and the 3 added runtime
changes (`hermes_cli/kanban_db.py`, `plugins/kanban/dashboard/plugin_api.py`,
and `plugins/kanban/dashboard/attachment_stream.py`) separate the 256 MiB
disk-streamed kanban attachment upload and completion artifact staging cap
(`KANBAN_STREAM_ATTACHMENT_MAX_BYTES`) from the preserved 25 MiB
in-memory/inline/URL/CLI cap (`KANBAN_ATTACHMENT_MAX_BYTES`), with cancel-safe
file handle ownership, bounded per-event parsing/flushes, and full multipart
completion checks.

- Checkout base (real Git HEAD & running gateway `code_sha`):
  `750c82d8c6ea29fe0d431cd71d4baef86692eb64`
- File baseline source (authenticated prior overlay & rollback target):
  `564bda68b45727d59f9aff3aab05787b59f43994`
- Prior payload SHA-256:
  `9133acad2d22a08d6eb438c6b4e4ce87fdc3e5d3548d9c1cffb70054791b0a1c`
- Prior reviewed worker-link ancestor:
  `7ea0a0119ba4102da3e38a081320c6c21e54ebab`
- Target source:
  `3495ad50f2a15193cc81de0ad2e77ff4ead62062`
- Payload SHA-256 (`schema: 2`, canonical manifest 1,079,119 bytes):
  `b6ecd3bf7daaa6e6be92c014b9f49b7be60a7b89e0d027e97ab76587ce8555f6`
- Embedded runner SHA-256 (`server/maintenance/embedded-runner.py`, 616,833 bytes):
  `3bc4f0987bf412e58427af094e60573c2ff5c4879a2a74d1b5de085ea5108b5b`
- Frozen embedded readiness checker (`server/maintenance/operator_readiness.py`):
  `eca144ff452fd5c10d7f0c262b432c3888feb312fdf7ab68f757daee1b84305e`

**Evidence boundary:** the immutable manual and launchd synthetic lifecycle
proofs (`native-manual-proof.json`, `native-launchd-proof.json`) remain
unchanged from runner `0447fb...`. Maintenance Python tests use real immutable
file bytes, Git repositories and `flock` locks, with **explicit lifecycle
doubles** (`LifecycleDouble`, mock `launchctl`/`systemctl`, offline mocked
`-p voice gateway stop/start` CLI), NOT a new native 3-service stop/apply/start
proof. The worker tests use isolated native daemons and loopback FakeLLM
inference, not a real user group or paid model. No live Core install/restart or
application publication is implied by these receipts.

## Authority and separation

- More -> Server plugins -> Group task completion opens existing-server SSH
  maintenance. Ordinary plugin installs/toggles still use `plugins.manage`.
- Core maintenance is not a plugin. The opt-in fresh, side-by-side managed-server
  installer remains a different flow; its distribution pins are independent.
- SSH receives only typed `inspect`/`stage`/`stageWithVoice`/`apply`/`activate`/
  `rollback`/`activateRollback`/`restoreVoice`/`reconcileVoice`/`receipt`/`renew`/
  `queueWhenIdle`/`queueWhenIdleWithVoice`/`cancelQueue` operations and
  a v4 action UUID. No UI-supplied command, profile, URL, ref, PID, or path.
  The normal no-Voice path remains the exact 7 original operations; optional
  Voice cooperation requires read-only `inspect` proving known idle `voice`,
  explicit checkbox + confirmation (`stageWithVoice` or `queueWhenIdleWithVoice`),
  and separate typed `restoreVoice` after verified activation, rollback, or cancel.
  Queued idle execution runs via ONE per-user scheduler job
  (`ai.hermes.ares-maintenance-queue`, 5-minute interval, 7-day expiry) that
  invokes the hash-verified copied runner with internal `queueTick <uuid> --scheduled`
  (rejected over SSH / `OPERATIONS`), executes the unchanged canonical
  `stage`/`stageWithVoice` -> `apply` -> `activate` (-> `restoreVoice`) path
  (or consented `rollback` -> `activateRollback` on activation failure), and
  uninstalls itself on every terminal outcome (`done`, `failed`, `expired`,
  `cancelled`).
- Before connecting, the embedded runner is checked against its pinned SHA-256.
  The existing SSH dialog and dartssh2 host-key verification are reused. For
  dartssh2 4.1.0 the callback receives UTF-8 `SHA256:<unpadded base64>`, not raw
  host-key bytes.
- Credentials remain in existing connection/dialog memory. The durable ledger
  contains host/port/account/fingerprint, source/payload hashes, action, state
  and uncertainty—not passwords, keys or gateway bearers.
- Owner generations and account mutation fences prevent target/account ABA,
  redirection, stale writes and silent retries. An admitted step may finish only
  on its original target.

## Incremental prior-overlay chain format (`schema: 2` manifest)

`build_candidate.py` reads immutable Git objects from a read-only baseline
repository (`750c82d8...` and `564bda68...`) and a read-only target donor
repository whose `HEAD` MUST equal the exact reviewed 40-hex literal `TARGET`
(arbitrary refs, branches, short SHAs, unreviewed SHAs, or donor HEAD drift all
refuse). The builder cryptographically reconstructs the prior `750 -> 564`
schema-1 manifest and requires its SHA-256 to equal `9133acad...`.

The compressed embedded manifest uses `schema: 2`:

- `base` / `checkout_base`: `750c82d8c6ea29fe0d431cd71d4baef86692eb64` (actual Git HEAD)
- `file_baseline_source`: `564bda68b45727d59f9aff3aab05787b59f43994` (overlaid disk baseline & rollback target)
- `source`: reviewed target commit SHA (`3495ad50...`, descending from `7ea0a011...`)
- `prior_overlay`:
  - `checkout_base`: `750c82d8...`
  - `source`: `564bda68...`
  - `payload_sha256`: `9133acad...`
  - `files`: all 17 prior overlay paths with `{checkout_old, expected}` hashes
- `files`: exact 17 runtime Python paths changed between `564bda68...` and
  `3495ad50...` (`{old, new, bytes}` where `old` is the exact `564` SHA-256 or
  `null` for new modules `gateway/hosted_room_observation.py`,
  `gateway/hosted_room_kanban_workers.py`,
  `hermes_cli/kanban_source_provenance.py`, and
  `plugins/kanban/dashboard/attachment_stream.py`, including updated
  `hermes_cli/kanban_db.py` and `plugins/kanban/dashboard/plugin_api.py`).
- Union allowlist (`ALLOWED`): 28 paths = 17 prior + 11 new (`6` overlapping
  prior+delta including `hermes_cli/kanban_db.py`, `11` unchanged prior-17
  pinned preconditions, `7` tracked new targets including
  `plugins/kanban/dashboard/plugin_api.py`, `4` absent new targets including
  `plugins/kanban/dashboard/attachment_stream.py`).

The on-disk receipt (`receipt.json`) preserves `schema: 1` for compatibility
with the unmodified Flutter receipt parser while recording `checkout_base`,
`file_baseline_source`, `prior_action`, `prior_source`, and `prior_payload`.
In `lib/core/services/server_maintenance_release.dart`, `maintenanceBase` is
set to `maintenancePriorSource` (`564bda68...`) because rollback restores the
`564` overlay (`active_source == FILE_BASELINE_SOURCE`), while
`maintenanceCheckoutBase` explicitly pins `750c82d8...`.

The MIT licence with its complete credential/fork exception is included unchanged
in the payload, staging directory and readable app assets. The conservative
delta audit rejects Google client and Google AI Ultra markers
(`apps.googleusercontent.com`, `gocsp-`, `google-ai-ultra`). Protected
provider files (`hermes_cli/auth.py`), configs (`config.yaml`, `.env`,
`profile.yaml`, `SOUL.md`), profiles and history are outside the writer's path
set and preserved.

## Supported discovery and fail-closed boundaries

- Prior receipt proof: `verify_prior_receipt()` scans `~/.hermes/.ares-maintenance/`
  (the actual canonical store path) read-only and requires exactly one
  completed prior `564` action (`state == "activated_awaiting_feature"`,
  `active_source == 564...`, `source == 564...`, `payload == 9133acad...`,
  exact owned `manifest.json` digest `9133acad...`, matching `uid`, `home`,
  `core`, `device`, `inode`, `base == 750...`, and `supervisor == host.identity()`).
  Wrong source/payload/UID/binding/supervisor, uncompleted or rolled-back-only
  receipts, tampered manifests, symlinks, or ambiguous duplicates all refuse.
  The prior action directory is strictly immutable.
- Exact Git status & hash proof: `baseline()` requires an owned real `.git`
  directory, `HEAD == 750c82d8...`, and exact NUL-delimited
  `git status --porcelain -z --untracked-files=all -- <28 union paths>` where
  the 12 tracked prior-17 files have `" M"`, the 5 untracked prior-17 files
  have `"??"`, and the 11 new paths are clean/absent. Any staged conflict
  (`M `, `MM`, `A `), 1-byte drift on any of the 28 files (including the 11
  unchanged prior-17 preconditions), symlink, or foreign pre-existing file at a
  new path refuses before any stop or write.
- Running lifecycle attribution: Git HEAD remains `750c82d8...` even with the
  `564` overlay active, so `lifecycle.py` and `operator_readiness.py` retain
  the exact `code_sha == 750c82d8...` check without relaxation.
- Producer-race fence: `apply` re-runs full `baseline()` (including prior
  receipt, Git status, and all 28 hashes) and `preserved()` inside
  `stopped_lock` (holding both `maintenance.lock` and `gateway.lock` after
  proving every consumer stopped) before transitioning to `applying` or writing
  any Core file.
- Rollback restores exact `564` overlay bytes (using verified `backup-*`
  snapshots and unlinking the 4 new files), never pristine `750`.
- `renew` verifies both schema-1 prior actions (allowing the successor runner
  to retire completed 43c action `46b6d44f-...` read-only) and schema-2
  successor actions.

## Explicit Voice observation after a lost response

`reconcileVoice` is a separately consented typed operation. It observes durable
`pausing_voice`/`stopping` or `restoring_voice`/`restoring` intent; it never
invokes stop, start, apply, or retries the original CLI command. Original
action/binding/UID/profile, pinned CLI plan, protected state, authenticated
prior receipt and full OLD/NEW Core hashes must still verify. Pending stop
requires positive original-process absence, a free Voice lock and verified
root with no unaccounted consumers. It records only `voice_stopped_staging`:
apply stays blocked; explicit restore/cancel is a distinct next action.
Pending restore requires a fresh canonical same-UID Voice tuple, held lock,
fresh valid state with code SHA 750, matching CLI plan and root running with
ONLY that verified Voice via the existing helper. It records the original
whitelisted target and actual restored tuple. Missing processes, unknown or
negative counts and changed evidence refuse without altering the pending
receipt or clearing the local ledger. Reconciliation never issues a start.

Core feature verification while originally-running Voice is still paused is
locally `coreVerifiedAwaitingVoiceRestore`, not overall Ready. Restore remains
explicitly enabled and renew disabled. Restored Voice evidence plus
authenticated runtime feature evidence permits Ready. Existing account,
source and owner revocation fences apply across every await. Offline tests
use real built runners, receipts, Git preimages and flock locks, but mocked
kernel probes/public CLI; they are NOT new native three-service proof.
Immutable manual/launchd proof JSON files remain unchanged.

## Parent finalization steps for final Core commit

When the parallel Core writer returns its final reviewed worker-link commit SHA
`<FINAL_SHA>` in a frozen read-only donor checkout `<FINAL_CORE>`:

1. Inspect `git -C <FINAL_CORE> diff --name-only 564bda68b45727d59f9aff3aab05787b59f43994 <FINAL_SHA>`
   and review every changed runtime Python path (rejecting any provider/config/
   credential/Google markers).
2. Update `TARGET` and `DELTA_PATHS` (and `FEATURES` / `ALLOWED_NEW_DIRS` if
   applicable) in both `server/maintenance/build_candidate.py` and
   `server/maintenance/runner.py`.
3. Build twice into two temp directories and assert byte-identical outputs:
   ```bash
   env -u PYTHONPATH ~/.hermes/cache/scratch/ares-managed-43413-parent-test-env/bin/python \
     server/maintenance/build_candidate.py \
     --core <FINAL_CORE> \
     --baseline-core ~/.hermes/cache/scratch/hermes-group-links-seed \
     --target-sha <FINAL_SHA> \
     --output /tmp/ares-final-1
   ```
   Copy `maintenance.py -> server/maintenance/embedded-runner.py`,
   `source-manifest.json -> server/maintenance/source-manifest.json`,
   `receipt.json -> server/maintenance/candidate-receipt.json`, `LICENSE`, and
   `NOTICE`.
4. Update `maintenanceSource`, `maintenancePayloadSha256`, and
   `maintenanceRunnerSha256` in
   `lib/core/services/server_maintenance_release.dart`, then run:
   ```bash
   dart run tool/embed_maintenance_runner.dart
   ```
5. Re-run offline verification:
   ```bash
   env -u PYTHONPATH ARES_MAINTENANCE_TARGET_CORE=<FINAL_CORE> \
     ~/.hermes/cache/scratch/ares-managed-43413-parent-test-env/bin/python \
     -m unittest discover -s server/maintenance -p 'test_*.py' -v
   flutter test test/server_maintenance_test.dart
   ```
6. If full native isolated launchd proof is desired on macOS, invoke from an
   outside human Terminal (never from an agent turn, never against live
   `ai.hermes.*` jobs) and retain its output as a separately named proof file
   (keeping `native-manual-proof.json` and `native-launchd-proof.json`
   immutable).
