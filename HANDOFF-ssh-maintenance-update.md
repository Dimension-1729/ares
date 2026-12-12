# SSH maintenance implementation candidate — parent handoff

## Outcome / release gate

A working delta file writer, embedded immutable candidate, typed real-SSH
transport, durable Ares controller and existing-Settings entry point are
implemented. **The full requested real-native old-host maintenance acceptance
is NOT complete. Do not publish this as a verified upgrade for the user's
current server.** No successful native gateway stop/apply/start is claimed.

This supersedes the implementation status (not historical evidence) in
`HANDOFF-settings-server-handoff-update.md`. The earlier limitation was not
answered by wrapping `hermes update --yes`: this is a separate, explicitly
approved stop/apply/restart path.

## Owned scope and commits

- Worktree: `/Volumes/Storage/Hermes/workspace/ares-server-maintenance-update`
- Branch: `feat/ares-server-maintenance-update`
- Input: `8bbd687494879b27d3046a57ee188a00e10bd97c`
- Initial implementation increment: `f99079344e67358eea3ce2d2b4f8edf6e965b295`.
  The later hardening/docs commit is the branch HEAD returned with this handoff.
- No remote push/publication/comment, live SSH target, live stop/restart,
  Vault/profile/default/provider configuration, version/signing or APK build.
- Source repositories and canonical `ares-server-distribution` publisher were
  read-only. No full-source audit was weakened; no Google provider was removed.

## Implemented files and behaviour

- `lib/core/services/server_maintenance.dart`: typed operation enum; reuse of
  `ManagedServerSsh.connect`; SHA-256 asset verification; pinned SDK host key;
  durable action/uncertainty ledger; frozen host/account/fingerprint; account and
  owner/disposal fences; no automatic uncertain mutation replay. Source/payload
  receipts and matching connected gateway PID are checked. Ready additionally
  requires authenticated exact Core feature/driver readback.
- `lib/core/screens/server_maintenance_screen.dart`: existing SSH credential
  dialog, explicit stage consent, distinct offline stop/apply consent, separate
  restart consent and explicit stopped rollback. Same Settings Core card opens
  this flow in `lib/nextgen/ui/server_plugins_page.dart`.
- Existing plugin installation/toggle API and fresh side-by-side managed-server
  installer/release pins are unchanged (verified empty diff). Existing server,
  room and selected account are never silently replaced/switched.
- `server/maintenance/runner.py`: exact baseline and target-file proof, allowlisted
  delta only, owned/no-symlink checks, old snapshots, fsynced atomic file replacements,
  frozen unit/launcher hashes, strict native PID/start-time/home/cgroup identity,
  fresh idle state, other profile PID/held-lock refusal, actual supervisor STOP
  proof and post-stop runtime lock before file writes; distinct activation.
  Partial/transitional/unknown states remain fenced, without automatic rollback
  or restart. All rollback snapshots/current target hashes are preflighted before
  any rollback write. Startup readback polls without reissuing start.
- `build_candidate.py`, `source-manifest.json`, `candidate-receipt.json`, MIT
  `LICENSE`/`NOTICE`, and `CONTRACT.md` describe the separate delta licence/audit
  and exact support/proof limits.
- Twelve new strings translated in all 14 source ARBs, generated with
  `flutter gen-l10n`. Existing Core-update copy now points to maintenance without
  claiming plugin installation adds Core support. Polish remains parent/other-PR
  reconciliation. Only pre-existing RU/UK ICU warnings appeared.

## Actual immutable private candidate

Source baseline `750c82d8c6ea29fe0d431cd71d4baef86692eb64` → reviewed delta
origin `564bda68b45727d59f9aff3aab05787b59f43994`. Exactly 17 runtime files;
old/new hashes are in `server/maintenance/source-manifest.json`.

- Private generation directory:
  `/Volumes/Storage/Hermes/scratch/ares-maintenance-750-564-private-candidate-v7`
- Embedded app runner: `assets/ares-maintenance.py`
- Runner SHA-256:
  `88ad7836fb04e372294b1ddff7c95121e82c34e6527e17694069881d41da1416`
- Canonical full manifest/payload SHA-256:
  `9133acad2d22a08d6eb438c6b4e4ce87fdc3e5d3548d9c1cffb70054791b0a1c`
- Separate readable bundled notices:
  `assets/ares-maintenance-LICENSE.txt`, `assets/ares-maintenance-NOTICE.txt`.
- `published: false`. There is no fictional release URL/hash. The app loads these
  actual embedded bytes, not a nonexistent download. Final publication is parent-owned.
- Git HEAD on an updated installation intentionally remains the real old HEAD;
  the receipt identifies the delta origin and all resulting file hashes, not a
  fabricated clean full-source checkout at the fix SHA. Unrelated dirty provider
  source files are preserved, not reset/stashed/deleted.

## Verification actually run

From the owned worktree:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s server/maintenance -p test_runner.py -q
uv run --isolated --with ruff==0.14.10 ruff check server/maintenance
uv run --isolated --with ruff==0.14.10 ruff format --check server/maintenance
ARES_RUN_REAL_SSH=1 flutter test --no-pub test/server_maintenance_test.dart test/maintenance_ssh_loopback_test.dart test/server_core_handoff_settings_test.dart test/managed_server_installer_test.dart test/server_plugins_test.dart
flutter analyze --no-pub --fatal-infos
git diff --check
```

- Python: **32 passed**. Actual old/new Git file bytes are installed/verified and
  rolled back on real synthetic filesystem checkouts. The unrelated provider
  patch is in a genuinely tracked `hermes_cli/auth.py`; config/profile/.env/history
  sentinels are hashed before and after every test. Lifecycle/systemctl replies
  in these tests are clearly labelled doubles, not native proof.
- Flutter focused combined gate: **46 passed**, including real loopback SSH with
  generated memory-only host key and no use of `~/.ssh` or user hosts. Correct
  dartssh2 pin authenticates and executes the real runner; wrong pin refuses;
  stale caller refuses. Actual receipt on this macOS execution host:
  `state=refused`, `reason=unsupported_supervisor`.
- `dartssh2` 4.1.0 fingerprint comparison was verified against both installed
  source (`ssh_transport.dart:38–50`) and that real handshake. No fingerprint
  implementation change was needed in the existing helper.
- `flutter analyze`: **No issues found**. Ruff check/format and diff check pass.
- Cross-platform native app builds were **not** performed; analysis and Flutter
  test compilation are not claims of Play/iOS/macOS/Windows build acceptance.

## Outstanding acceptance / support limits (material)

1. **No real isolated old-native Linux service stop → apply → separate start →
   authenticated feature/source preservation proof yet.** The real SSH test
   proves transport and an honest production refusal on macOS, not successful
   native maintenance. Inherited delegated markers were preserved; no marker or
   live privilege gate was bypassed to fabricate this missing result.
2. The production adapter supports only an existing owned default-home **Linux
   user-systemd** service with an already configured **`SendSIGKILL=no`** and
   SIGTERM policy. Native generated defaults do not explicitly disable SIGKILL,
   so an ordinary default unit will be refused. The current user's exact
   launcher/policy has not been proven compatible. No config/drop-in write is
   authorised here to make that pass. Custom launchers, system units, s6,
   launchd/macOS, remote Windows, worktree indirection and unknown source roots
   remain unsupported. This is narrower than the overall requested deployment.
3. Native source audit confirms public stop/status/start contracts, but does not
   establish the user's actual running supervisor topology. An isolated fixture
   must establish all consumers of the same checkout; the profile PID/lock checks
   are scoped to this owned home, not a proof about arbitrary custom consumers
   elsewhere. Unknown topology must remain blocked.
4. Full applied rollback works and stays stopped; an in-app restart of rolled-back
   old code is not implemented. Partial/uncertain apply rollback is intentionally
   refused rather than overwriting later changes.
5. One durable action per account/server scope has no reset/new-action recovery UI.
   Receipt reads never retry. The hostname must exactly match the connected gateway;
   HTTPS-tunnel-to-LAN SSH aliases are not adopted. An older 2527→434 delta is not
   included and unknown baselines are not dynamically selected.
6. No new app SDK/dependency/permission/credential-storage change was made.
   New behaviour is owner-authorised SSH execution of pinned maintenance bytes,
   source-file/service maintenance, and a non-secret local operation ledger.
   Parent must still review this new data flow and existing SSH SDK in the full
   5.2.4→release privacy/export/compliance delta before all-platform publication.

The existing native Core fix's parent-owned completion fixture remains separate
proof of the fix itself. It does not fill item 1. Do not present the private delta
as a successfully installable upgrade of the current host until that item and
actual launcher compatibility are resolved.

## Local execution issue

The Storage volume filled during editing. Only this owned worktree's disposable,
non-symlink `build/` cache was removed (about 2.4 GiB); no tracked file or other
worktree was deleted. No APK/signing/version step was run. No global skill,
profile or configuration was modified; the scoped reusable procedure is retained
in `server/maintenance/CONTRACT.md` for parent review.
