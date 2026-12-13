# SSH maintenance integration handoff

## Current result

Existing-server maintenance passed **real isolated macOS manual-daemon and
launchd gateway/dashboard** update, rollback/restart and recovery acceptance
using the original embedded runner (`0447fb471813306c8ed501c33b302bf3ffe4b5d49bc22bbc335350a262d59f30`).
Earlier Linux-only/refusal-only limitations in this handoff are superseded by
the current implementation and recorded proof.

A subsequent read-side attribution fix (`817e0530`) updated only the running
backend kernel-argv attribution guard in `server/maintenance/lifecycle.py` and
regenerated `server/maintenance/embedded-runner.py` (new SHA-256
`43c5990131629091a7aab0c36b9cc93ce58fa933da8bd2062df69876f9a3686e`, 398,033 bytes)
plus its compiled Dart constant. Commit `6548702a` added the read-only operator
readiness preview (`server/maintenance/operator_readiness.py`). The 17-file Core
delta, baseline (`750c82d8...`), reviewed source (`564bda68...`), payload SHA-256
(`9133acad...`), and MIT/fork-notice licences are unchanged.

Parent independently verified 63 maintenance Python tests plus 25 operator
readiness preview tests (88 PASS total) and live read-only recognition of the
installed macOS launcher. Neither the new guard's live read-only preview nor
mock/unit tests constitutes live stop/apply/start evidence, and the original
manual + launchd synthetic lifecycle proofs were executed with runner `0447fb...`,
not `43c599...`.

The user's live server was not updated or restarted. No GitHub/store publication,
APK signing or video generation is implied by this result. Native Linux service
acceptance and final cross-platform release builds are separate gates.

## Immutable implementation

- Maintenance product commit: `18540f15ae30c3a374a5d970090ea4b7d9c4506a`.
- Subsequent fixture-only repairs culminate in `006607b6`: internal owned fixture
  storage, real native web-dist location, retained startup logs, faithful console
  launcher argv and read-only inspection/regression helpers.
- Post-integration read-side guard and preview commits: `df67af7e` (Apple-safe
  compiled Dart constant transport), `817e0530` (kernel-argv attribution guard
  for running backends; read-side guard only, payload/delta/licences unchanged),
  and `6548702a` (read-only operator readiness preview helper).
- Parent integrated this branch with the four selected PRs (#507, #506, #504,
  #489) and the tested group fixes, retaining all fifteen locale catalogues.
  Eighteen maintenance messages are explicitly translated in Polish as well as
  the original fourteen ARBs.
- Baseline: `750c82d8c6ea29fe0d431cd71d4baef86692eb64`.
- Reviewed delta origin: `564bda68b45727d59f9aff3aab05787b59f43994`.
- Immutable payload SHA-256:
  `9133acad2d22a08d6eb438c6b4e4ce87fdc3e5d3548d9c1cffb70054791b0a1c` (unchanged).
- Exactly seventeen runtime paths, each old/new hash and reviewed bytes in
  `server/maintenance/source-manifest.json` (unchanged).
- Current candidate remote runner source `server/maintenance/embedded-runner.py`:
  SHA-256 `43c5990131629091a7aab0c36b9cc93ce58fa933da8bd2062df69876f9a3686e`,
  size `398033` bytes (updated by `817e0530` read-side kernel-argv attribution
  fix; matches `server/maintenance/candidate-receipt.json`,
  `server/maintenance/source-manifest.json`, and
  `lib/core/services/server_maintenance_release.dart`).
- Original proof runner SHA-256 (retained immutably in `native-manual-proof.json`
  and `native-launchd-proof.json`):
  `0447fb471813306c8ed501c33b302bf3ffe4b5d49bc22bbc335350a262d59f30`.
- MIT licence with full credential/fork exception and notices retained in both
  server and separately readable app assets. No provider-default audit bypass.
- Apple-safe transport packaging: the exact remote-only Python bytes are compiled
  into a generated Dart constant, not shipped as an executable asset/code object.
  The unchanged Apple export guard, byte/SHA equality and real SSH tests pass;
  the helper is never executed locally. Canonical source remains outside assets.

## Real evidence

### Manual native fixture (original runner `0447fb...`)

`server/maintenance/native-manual-proof.json` is preserved immutably and is
byte-identical to the retained `proof-final.json` from the owned old-native
fixture. It ran with original runner SHA-256
`0447fb471813306c8ed501c33b302bf3ffe4b5d49bc22bbc335350a262d59f30` (not the
current `43c59901...` candidate). It records real public CLI
stop, seventeen exact new hashes, rollback and separately approved old-code
restart, new-action recovery, reapply and separately approved new-code restart.
The authenticated feature was absent after rollback and present after update.
Installation identity and protected configuration/provider-patch hashes matched.

### External launchd fixture (original runner `0447fb...`)

`server/maintenance/native-launchd-proof.json` is preserved immutably and is
byte-identical to the retained human-run output. It ran with original runner
SHA-256 `0447fb471813306c8ed501c33b302bf3ffe4b5d49bc22bbc335350a262d59f30` (not
the current `43c59901...` candidate). It records nine completed milestones,
including old native readiness/idle proof, staged payload, public stop and
applied delta, explicit rollback and old-code restart, renewed action, separate
updated restart, authenticated capability/source preservation and final stopped
cleanup.

The proof discriminator is `real_native_launchd_unique_fixture_not_live_services`.
The helper retained a legacy status spelling `passed_manual_apply_start`; do not
mistake that spelling for the mode. Both uniquely named synthetic gateway and
dashboard launchd jobs were independently confirmed absent after completion.
No live `ai.hermes.gateway` or `ai.hermes.dashboard` job was targeted.

### Automated regressions and read-only preview (current runner `43c599...`)

- Parent independently ran **63 maintenance Python tests + 25 operator readiness
  preview tests = 88 PASS** on the current `43c59901...` candidate (`817e0530` +
  `6548702a`). The kernel-argv attribution regression (`817e0530`) changed only
  the read-side running-backend attribution guard; the 17-file delta, base,
  source, payload SHA and licences did not change.
- Live read-only inspection recognised the actual installed macOS launcher
  without stopping, signalling or mutating the live server.
- Neither the new guard's live read-only preview nor mock/unit tests constitutes
  live stop/apply/start evidence, nor do they replace a fresh synthetic lifecycle
  re-run if full end-to-end execution of `43c59901...` is required.
- Earlier pre-`817e0530` checks retained as historical evidence: 29 Flutter
  maintenance subset tests plus opt-in `ARES_RUN_REAL_SSH=1` loopback dartssh2
  callback/key-refusal verification, and 8,333/17/0 full Flutter on `df67af7e`
  (old private APK `60447`). The final `6548702a` tree requires its own full
  Flutter acceptance run (tracked separately by parent).

## In-app flow

The existing Settings Core card opens owner-approved SSH maintenance. Normal
plugins still use `plugins.manage`; a Core patch is not a plugin. Fresh side-by-side
managed-server installation remains a separate implementation/distribution.

Stage, stop/apply and restart require separate consent. The UI explicitly reports
uncertain outcomes and does not replay them. Applied rollback remains stopped
until its own old-code restart consent. Verified terminal recovery may permit a
new action only after current receipt/files/server revalidation. Owner/account ABA
and disposal fences prevent transport redirection and stale writes.

Passwords, private keys and gateway bearers are not added to durable storage.
Existing server settings, model/default/fallbacks, unrelated provider modifications,
profiles and history are preserved by the bounded writer. Fixed typed operations
and v4 action IDs are the only inputs reaching the pinned SSH runner.

## Support boundaries

Implemented discovery: owned macOS launchd gateway/dashboard, normal Linux
user-systemd and verified manual native gateways. Real acceptance here covers
macOS manual and dual launchd consumers, not a live Linux service. Native busy
checks and supervisor shutdown policy remain unchanged; no force/interrupt option,
SIGKILL fallback, plist/unit modification or global pause claim is introduced.

Only the exact baseline/default source layout and clean target files qualify.
Windows servers, unknown/custom supervisors, worktree indirection, foreign/busy
consumers and unknown baselines refuse. SSH hostname must match the connected
server hostname; aliases/tunnel-to-LAN substitutions are not silently accepted.
See `server/maintenance/CONTRACT.md` for the complete transaction boundaries.

## Remaining release work

1. Finish merge/localisation generation and run the final combined source/policy,
   Flutter/native and actual-package acceptance gates.
2. Verify distribution pins and separate fresh managed-server assets; this embedded
   existing-server delta does not publish that independent installer release.
3. Freeze one version above the delivered Android build floor and package every
   platform, preserving credentials, licence restrictions and store policies.
4. Send the verified APK and publish only under the user's release authority;
   report submitted/in-review separately from live. Live server activation still
   requires explicit in-app consent.
5. After release verification, produce one combined Pantheon anime followed by
   the release trailer. Original energetic electric music with male lead vocals;
   no auto-posting or unapproved purchased credit.
