# Connected-server delivery: supported plugins, blocked Core update

## Outcome and boundary

The existing **Server plugins** Settings surface remains the primary connected-server setup route. Its confirmed buttons still call the existing typed `GatewayServerPluginHost` → `plugins.manage` installer with the existing pinned plugin specifications. No second installer, arbitrary command, custom update URL, private RPC, SSH operation, server activation or automatic account/server switch was added.

This change adds a separate, read-only **Group task completion** status on that same surface. It reads `groups.capabilities` on the current authenticated/profile-scoped gateway, independently of plugin inventory. Only an exact `kanban_completion_handoff_v1` feature and boolean `driver: true` prove support. Missing feature/driver false requires Core support; malformed/failed/denied reads remain unknown. Installing a plugin cannot satisfy this status. Refresh and post-install readback query the current server again; a listing alone never means Core-ready.

The UI explicitly says **Ares cannot safely update this existing server yet** when Core support is missing. This is a truthful blocked operation, **not a delivered existing-server updater**. Existing groups remain on their existing server. The feature status is not a guarantee of model execution, retroactive subscriptions or completion of historical work.

## Exact native-source audit and blocker

Inspected read-only Core source for `564bda68b45727d59f9aff3aab05787b59f43994`. The source worktree later advanced to `395622d66d0d4db441e1d13ab13b1bcd750e3bea`; `git diff 564bda68... --` across all audited files below was empty, establishing that these exact inspected contracts also belong to the requested revision.

- `gateway/session_group_controls.py:186–198`: native capabilities expose the feature only when the hosted coordination service exists.
- `apps/docs/content/en/developer-guide/hosted-kanban-handoff.md`: this is an ordinary Core change, not a plugin. Private native admission provenance is required. HTTP/CLI-created and historical cards do not gain room authority automatically.
- `hermes_cli/AGENTS.md:126–143`: native `hermes update` does have plan/snapshot/apply/restart/verify stages, fleet/home ownership and receipts. Its existence must not be dismissed.
- **Actual parser** `hermes_cli/subcommands/update.py`: public `--plan`, `--check`, `--backup`, `--branch`, channel selection, `--no-gateway-restart`, `--force` etc. There is **no public `--commit` / pinned local-artifact apply option** here. `--branch` is not an immutable artifact pin. `--yes` accepts migration prompts and is not consent to preserve all configuration byte-for-byte.
- **Critical safety distinction** `hermes_cli/update_cmd_posix_pause.py:597–618,703–710`: live work can be left pending while the update continues unpaused; `pause_at_commit_point` explicitly says the pause is protection, not a gate, and ordinarily never refuses the update. Wrapping this CLI with an idle precheck cannot atomically freeze intake and close that race.
- `gateway/run_bootstrap.py:362–401`: native local control-socket `pause-for-update` exists and returns pausing/waiting state. An acknowledgement is not proof that all groups/unknown operations drained. This does not provide an Ares artifact-apply transaction, owner-bound remote authority or a separate activation consent boundary. No private functions are imported into a plugin here.

**Missing prerequisite:** a sanctioned native, publicly usable update transaction that binds the owning installation/profile/account and reviewed immutable artifact, atomically freezes new intake, fails closed without code/config/data writes while active groups or unknown operations remain, returns durable idempotent stage/apply receipts, preserves profiles/config/history/keys, and requires distinct activation/restart consent plus exact running capability/artifact readback. A preliminary status/idle check plus `hermes update --yes` is not that contract. `--force` and `--no-gateway-restart` do not repair it.

This prerequisite must exist on the **old server** before it can safely install the new code. Merely backporting group handoff to the new package does not supply an old-host update seam. Parent/Core lane should coordinate this interface, not retrofit an arbitrary-exec plugin or silently install another server.

## Existing managed installer: intentionally unchanged

`lib/core/services/managed_server_installer.dart`, its screen and release pins are unchanged. Publisher source remains read-only under `/Volumes/Storage/Hermes/workspace/ares-server-distribution/server/shared-context` at `66cada527e522d7026da97b2216cea6a4fee878e`. Its `installer.py` supports fresh isolated stage and separately consented authenticated loopback start, not in-place updates/migration. Existing/partial versions and unknown/busy state are refused and retained. `HANDOFF-managed-server-installer.md` documents the earlier real bootstrap/SSH proofs; those are historical baseline evidence, not a new proof of this Core fix.

No final source SHA, runner digest, client manifest or plugin pin changed. The publisher already accepts `package.py --core PATH --commit EXACT40 --output NEWDIR`; parent must supply and verify the audited compatible backport, then deterministic `pin_client.py` readback. Do not package modern Google OAuth defaults by deleting providers, notices or audit checks. Do not publish old baseline bytes as this fix.

## Ownership and verification

- Page owner generations invalidate held reads, confirmations and results on gateway A→B→A, even with the identical prior host object.
- The existing account mutation epoch fences A→B→A credential replacement; stale status is cleared. The production host additionally uses the gateway's public `callGuarded(... maySend:)` at the physical socket-write boundary. Disposal revokes the page-owned host. An already admitted plugin operation can finish on its original server; it is not redirected, retried or rolled back by the app.
- Plugin success now requires installed/enabled inventory readback before its success toast. Core capability readback remains separate.
- New strings are translated in all 14 source ARBs, in source order; generated Dart comes from `flutter gen-l10n`, not hand edits. Generation reports only the existing Russian/Ukrainian ICU plural warnings.
- `test/server_core_handoff_settings_test.dart`: exact capability/unknown/refused cases, ordinary typed installer, acknowledgement-without-readback refusal, before/after capability read, cancellation, owner/account ABA fencing and all-locale source coverage. Gateway fixtures are synthetic typed-contract tests, **not native deployment evidence**.
- Final combined gate: `flutter test --no-pub` across plugin/Core-status, managed installer, native-wire room, migration, send recovery, room settings, cross-machine rooms, shared bridge UI/l10n/service/edges, mobile push setup, onboarding and setup-beat suites: **150 tests passed**. `flutter analyze --no-pub --fatal-infos`: **No issues found**. `dart format` on all three functional/test Dart files: no changes.
- Canonical publisher `test_installer.py`: 19 tests passed with `PYTHONDONTWRITEBYTECODE=1 ARES_TEST_TMPDIR="$TMPDIR" python3 -m unittest discover -s /Volumes/Storage/Hermes/workspace/ares-server-distribution/server/shared-context -p test_installer.py -v`. This includes existing/partial/busy retention, separate activation, wrong digest/source, exact revision validation and Google OAuth refusal. No publisher files were written.

No live server, SSH host, installed Core/profile, provider/default/fallback, APK/version/signing, immutable release artifact, remote Git or gateway restart was touched. No new real-loopback installation claim is made: there is deliberately no new update operation to exercise, and the final approved Core package is parent-owned.
