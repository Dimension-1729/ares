# Discover Review Fix Pass Handoff (`h1/discover-fix`)

Branch: `h1/discover-fix` (branched from `a682ad87`)
Worktree: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/discover-fix`

## Summary of Fixes (All 5 Review Findings)

### 1. HIGH — End-to-End Dispatch Fencing Across Preinstall Scan, Auth Refresh, and Reconnect
- **Transport / RPC layer**:
  - Added `CapabilityMaySend`, `CapabilityGuardedRest`, `CapabilityGuardedRpc`, and `CapabilityException.superseded()` in `lib/core/capabilities/capability_admin.dart`.
  - Updated `DashboardClient.apiRequest` in `lib/core/services/connection_manager.dart` to enforce `maySend()` both before `_authHeaders()` acquisition and immediately after auth/401 refresh retries before socket dispatch.
  - Added `WsClient.sendGuarded` in `lib/core/services/ws_client.dart` (enforcing `maySend()` before and after `_sendAfterHandshake` await and inside `_sendCanonical`), while leaving `WsClient.send` untouched so existing test subclasses remain compatible.
  - Added `NextGenGateway.callGuarded` and `NextGenGateway.capabilityAdmin({maySend})` in `lib/nextgen/data/nextgen_gateway.dart`, binding an immutable snapshot of `connection`, `profile`, and `_draftAccount` `ConnectionMutationBarrier` epoch and re-checking `maySend()` after `await connected()` before physical write. Preserved `call()` compatibility for test subclasses overriding `call`.
  - Wired `NgDiscoverPage` (`lib/nextgen/ui/discover_page.dart`), `NgMorePage` (`lib/nextgen/ui/more_page.dart`), and `NgCapabilitiesPage` (`lib/nextgen/ui/capabilities_page.dart`) through `gateway.capabilityAdmin()` + `DiscoverOwnerSnapshot.fromConnection(...)`.
- **Controller / UI layer**:
  - Updated `DiscoverController` (`lib/core/capabilities/discover_controller.dart`) and `CapabilityAdmin.installHubSkill` (`beforeMutation` callback) so owner invalidation, barrier epoch change, profile/account switch, or controller disposal aborts cleanly before physical mutation bytes are written.
  - Preserved `outcomeUnknown` reconciliation for mutations that were already dispatched on the wire before a timeout/disconnect.
  - `CapabilityAdmin`'s HTTP fallback (`_send`) refuses mutation execution if the `maySend` gate is invalidated.

### 2. MEDIUM — Durable Owner-Scoped Pending / Unknown Install Registry & Honest Spawn Reconciliation
- **Durable Identity & Fail-Closed Store**:
  - Updated `DiscoverOwnerSnapshot` in `lib/core/capabilities/discover_models.dart` to compute a deterministic SHA-256 `durableOwnerKey` incorporating gateway ID, normalized host URL, profile, credentials/deployment token, browser sign-in email/subject, custom + vault headers, and mTLS `ClientCertificateConfig` fields (`certificatePemPath`, `privateKeyPemPath`, `label`). Fallback owners capture barrier epoch too.
  - Added `lib/core/capabilities/discover_install_registry.dart` (`DiscoverInstallRegistryStore`, `DiscoverInstallPersistenceException`, `SharedPreferencesDiscoverInstallStore` serialized via `_tail`, and `InMemoryDiscoverInstallStore`). Durable write failure throws `DiscoverInstallPersistenceException` BEFORE any HTTP or RPC mutation bytes leave the client.
- **Async Skill Spawn vs Plugin Sync**:
  - Distinguished skill async route reply `{ok: true, pid, name}` (`HubInstallResult.spawned`) from terminal install (`DiscoverInstallStatus.spawned` vs `outcomeUnknown` vs `installed` vs `failed`).
  - Polled `GET /api/actions/{name}/status` (`CapabilityAdmin.actionStatus`) during refresh/load:
    - Authoritative skill row present OR (`exit_code == 0` with installed row) -> transitions cleanly to installed.
    - `exit_code != 0` -> transitions to terminal failure with output lines (`parseSkillInstallBlockedLines`), clearing the active block while preserving truthful failure visibility.
    - HTTP 404 or null `exit_code` with empty inventory -> transitions/stays in `outcomeUnknown` / `spawned` and continues blocking duplicate spawns across empty inventory refreshes and route close/reopen.
  - **Server Limitation Documented**: Because the gateway's `/api/skills/hub/install` only spawns a fire-and-forget CLI child and `/api/actions/{name}/status` does not persist logs/exit codes once the process handle leaves memory or the server restarts (returning 404), terminal failure after log eviction cannot be distinguished from lost outcome; the client surfaces `outcomeUnknown` + manual host/refresh guidance instead of falsely succeeding or allowing duplicate spawn retries. Manual diagnostic state clear (`clearUncertainInstallState` / explicit confirmation) does not silently pretend the host finished cleanly.

### 3. MEDIUM — Remove Unsupported Skill Caution Force Override
- **Verified Backend Contract**:
  - `hermes_cli/web_models.py:488-490` (`SkillInstallRequest`) accepts only `identifier` and `profile` (no `force` field).
  - `hermes_cli/web_routers/skills.py:99-106` (`install_skill_hub`) spawns `["skills", "install", identifier, "--yes"]` (never `--force`).
  - `tools/skills_guard.py:1119-1132` (`should_allow_install`) and `hermes_cli/skills_hub.py:967-972` refuse non-allowed `caution` scans when `force=False` (`--yes` does not override `should_allow_install`).
- **Fixes**:
  - Removed `'force': true` request payload and gateway caution force-override flow from `CapabilityAdmin.installHubSkill` (`capability_admin.dart`), `DiscoverCatalogueView` (`discover_view.dart`), and `_SkillsTab` (`capability_pages.dart`).
  - Caution scans now present `ng_discover_skill_caution_unavailable` explaining that remote install passes `--yes` without `--force`, listing findings and explicit read-only host CLI instructions (`hermes skills install <identifier> --force`), with only a Close action (never executing CLI remotely).
  - Kept hard-blocked (`dangerous` / blocked) scans blocking.

### 4. MEDIUM — Pin Confirmed Plugin Source (`repo#subdir`) & Full 40-Char SHA + Drift/Kill-List Enforcement
- **Verified Backend Contract**:
  - `hermes_cli/plugins_cmd_install.py:947-952` dynamically overwrites `identifier = entry.install_identifier` whenever `catalog_name` is supplied, even when `ref` pins a 40-char SHA (allowing monorepo `repo#safe` -> `repo#other` drift at the same commit).
- **Fixes**:
  - Introduced `DiscoverConfirmedPluginSource` binding immutable `(catalogName, repo, subdir, identifier, sha)` from catalogue/inspect through confirm to dispatch.
  - Added `CapabilityAdmin.lookupCatalogPlugin` (`plugins.catalog.lookup` RPC with fallback to `dashboardPluginCatalog` on `-32601`/unsupported) and `DiscoverController.verifyCatalogSourceBeforeDispatch` checking both `findRemovedMatch` (normalized repo/name kill-list) and live source/SHA parity immediately before `plugins.manage install`.
  - When an exact confirmed `identifier` (`repo#subdir` / normalized repo) is present in `CapabilityAdmin.installPluginDetailed`, `catalog_name` is intentionally omitted on `plugins.manage install` so `dashboard_install_plugin` clones the exact confirmed unit at the pinned 40-char `ref`, while still running `catalog.raise_if_removed(...)` and full unreviewed `_scan_merged_tree` security scans (never bypassing kill-list checks).

### 5. MEDIUM — Preserve Disable Restart Warning & Parse Update Activation Details
- **Fixes**:
  - Stopped `DiscoverController.togglePlugin` from clearing `_pendingRestartKeys` when `!enable` (`disable` in `plugins_cmd.py:1071-1105` is config-only and returns `restart_required: true` with handlers still running in memory). Added `_disabledPendingRestartKeys` + `DiscoverPluginItem.disabledStillRunning` so the UI renders `ng_discover_disabled_still_running_note` alongside the `Disabled` and `Restart required` pills without auto-restarting the gateway.
  - Extracted shared `_parsePluginActivation` in `CapabilityAdmin`, expanded `PluginMutation` with `name`, `sha`, `warnings`, `pythonDependencies`, `restartRequired`, `gatewayReloaded`, `unchanged`, `missingDependencies`, `missingIn`, `loadError`, `liveSkills`, `liveMcpServers`, `deferredKinds`, and surfaced `missing_dependencies`, `load_error`, setup, and manual restart guidance cleanly in `DiscoverController`, `DiscoverCatalogueView`, and `_DiscoverPluginDetailSheet` (`discover_detail_sheet.dart`) instead of inferring active runtime status from a new on-disk version.

## Localisation
- Appended 10 new `ng_discover_*` keys and `@ng_discover_*` metadata cleanly to all 14 ARB files (`lib/l10n/app_*.arb`) and regenerated Dart localisations via `flutter gen-l10n`.

## RED / GREEN Evidence (`a682ad87` Detached Sibling vs `h1/discover-fix`)
- Final `test/discover_review_fixes_test.dart` bytes copied verbatim into a detached `a682ad87` worktree (`/tmp/ares-discover-red`) with `env -u PYTHONPATH flutter pub get --offline` and `env -u PYTHONPATH flutter test --no-pub test/discover_review_fixes_test.dart`:
  - **`a682ad87` (RED, exit 1)**: `+1 -11` — zero compile errors; baseline `already-dispatched mutation timeout preserves outcomeUnknown reconciliation` passed (`+1`), and all **11 review-fix regression tests failed semantically** (`-11`: scan/auth/reconnect fencing leaked mutations, duplicate spawn/lost reply/404/mTLS/fail-closed write leaked spawns, `discover-skill-caution-confirm` was rendered, `plugins.manage install` sent `catalog_name: 'mono-plug'` despite drift, and disable erased `Restart required`).
  - **`h1/discover-fix` (GREEN, exit 0)**: `+12 -0` (`All tests passed!`).
- **Python Backend Contract Probes (`python_tests/test_discover_review_contracts.py`)** against `../hermes-agent` using isolated `tempfile.TemporaryDirectory()` `HERMES_HOME`:
  - Command: `/Users/sam.russell/.hermes/hermes-agent/venv/bin/python3 -m unittest -v python_tests/test_discover_review_contracts.py`
  - Result: `Ran 4 tests in 0.254s` -> `OK` (Finding 2 `/api/actions/{name}/status` running/exit_code/404, Finding 3 `SkillInstallRequest` + `install_skill_hub` argv `--yes` without `--force` + `skills_guard.should_allow_install`, Finding 4 RED `catalog_name` drift `#safe -> #other` vs GREEN pinned `identifier` without `catalog_name` + `raise_if_removed`, Finding 5 `dashboard_set_agent_plugin_enabled(..., enabled=False)` + `methods_tools._plugins_update` activation wire payload).

## Final Verification Commands & Counts (All Run After Final Edit)
1. `env -u PYTHONPATH flutter gen-l10n && dart run tool/check_l10n_placeholders.dart`
   - Exit 0: `All 13 locales: complete source-ordered keys and matching placeholders/ICU structure.`
2. `env -u PYTHONPATH flutter analyze --no-pub --fatal-infos`
   - Exit 0: `No issues found! (ran in 4.8s)`
3. `env -u PYTHONPATH flutter test --no-pub test/discover_review_fixes_test.dart test/discover_catalogue_test.dart test/discover_catalogue_screenshots_test.dart test/capability_navigation_test.dart test/skills_hub_admin_test.dart test/capability_admin_test.dart test/capability_review_blockers_test.dart test/mcp_server_admin_test.dart test/toolset_admin_test.dart test/desktop_os_both_layouts_test.dart test/l10n_placeholders_test.dart test/l10n_locales_smoke_test.dart test/l10n_locale_resolution_test.dart test/l10n_de_ng_regression_test.dart test/l10n_ja_smoke_test.dart test/theme_source_guard_test.dart test/theme_app_integration_test.dart`
   - Exit 0: `+130: All tests passed!` (15s across all 17 files, 0 failures, 0 skipped).
4. `/Users/sam.russell/.hermes/hermes-agent/venv/bin/python3 -m unittest -v python_tests/test_discover_review_contracts.py`
   - Exit 0: `Ran 4 tests in 0.254s OK`.

## Screenshots (`artifacts/discover-fixed/`)
Generated by `test/discover_catalogue_screenshots_test.dart` and visually inspected:
- `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/discover-fixed/01_mobile_dark_discover_skills.png`
- `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/discover-fixed/02_mobile_light_skill_detail_markdown.png`
- `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/discover-fixed/03_mobile_dark_plugin_confirm.png`
- `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/discover-fixed/04_desktop_dark_plugins_installed_restart.png`
- `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/discover-fixed/05_mobile_dark_caution_unavailable_cli.png`
- `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/discover-fixed/06_desktop_dark_disable_still_running_missing_deps.png`
