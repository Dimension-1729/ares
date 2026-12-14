# Handoff: Discover Skills & Plugins Catalogue (`h1/discover-catalogue`)

- **Branch**: `h1/discover-catalogue` (base `217980702e84765cadbac67a8e27eefb5665ba94`)
- **Worktree**: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/discover-catalogue`
- **Truth basis**: `parity-root/hermes-agent` and `~/.hermes/hermes-agent` gateway/Desktop sources; `/Users/sam.russell/.hermes/skills/software-development/hermes-android-app/references/multi-lane-features.md`

---

## 1. Verified Authoritative Contracts & Sources

No catalogue rows, download counts, popularity/date sorts, or unpinned defaults were fabricated.

### Skills Catalogue & Management (`hermes_cli/web_routers/skills.py`)
- `GET /api/skills` — installed skills inventory for the selected profile.
- `GET /api/skills/hub/official` — curated built-in official optional skills (`skills`).
- `GET /api/skills/hub/sources` — configured hub sources (`official`, `hermes-index`, etc.), `featured` list, `installed` identifiers map, and source rate-limit/searchability flags.
- `GET /api/skills/hub/search` — remote hub search (`q`, `source`, `limit`) with per-source `timed_out` reporting.
- `GET /api/skills/hub/preview` — untrusted remote `SKILL.md` and `files` manifest without installing.
- `GET /api/skills/hub/updates` & `POST /api/skills/hub/update` — check and apply hub skill updates (distinct error vs empty/up-to-date states).
- `POST /api/skills/hub/install`, `POST /api/skills/hub/uninstall`, `PUT /api/skills/toggle` — install (with `scan` caution/block handling), uninstall, enable/disable.

### Plugins Catalogue & Lifecycle (`hermes_cli/web_routers/dashboard_ui.py`, `hermes_cli/plugin_catalog.py`, `tui_gateway/methods_tools.py`, `tui_gateway/contracts/tools_mcp_plugins.py`, Desktop `apps/desktop/src/lib/plugin-catalog.ts`)
- **Primary plugin discovery**: `GET /api/dashboard/plugins/catalog` returning `entries`, `removed` kill-list, and server-merged status.
- **Desktop client-side canonical fallback**: `https://nousresearch.github.io/hermes-agent/docs/api/plugins.json` fetched via unauthenticated `http.Client` (no gateway cookies, bearer keys, client certs, or custom headers forwarded), triggered **only** when the gateway route returns unsupported (`404`/`405`/`501`) — never on `401`/`403` permission denied. When both are unavailable, Discover renders an explicit unsupported notice while keeping installed plugin management (`plugins.manage list`) and manual Git install usable.
- **Installed inventory & lifecycle (`plugins.manage` JSON-RPC, 120s timeout)**:
  - `list`, `inspect`, `install`, `toggle`, `remove`, `update`, `update_all`, `check`.
  - Git installs validate/pin full 40-character hex commit SHAs (`isFullCommitSha`), reject branch/tag refs locally (`CapabilityFailure.pluginRefMustBeFullSha`), inspect remote/catalog sources via `plugins.manage inspect`, and pass exact `ref`, `inspected_sha`, `catalog_name`, and `profile` parameters without altering the profile.
  - Install/enable/update responses distinguish installed/enabled vs `missing_required_settings`/`missing_env` setup caveats vs `restart_required` / `!gateway_reloaded` (surfaces honest manual `Open Host` / restart guidance without triggering auto-restart or claiming installed == running).

---

## 2. Implemented Architecture & Entry Points

- `lib/core/capabilities/capability_admin.dart`
  - Extended `CapabilityAdmin` with `dashboardPluginCatalog()`, `parsePublicPluginsJson()`, `lookupCatalogPlugin()`, `inspectPlugin()`, `installPluginDetailed()`, `togglePluginDetailed()`, `checkPluginUpdates()`, full 40-char SHA & insecure-source validators (`isFullCommitSha`, `isInsecurePluginSource`), `CapabilityException.permissionDenied` / `pluginActionUnsupported` / `outcomeUnknown`, and `_looksLikeLostReply` classification on REST & WebSocket RPC transports.
- `lib/core/capabilities/discover_models.dart`
  - `DiscoverOwnerSnapshot` capturing connection ID, label, profile, auth/header/origin fingerprint, `ConnectionMutationBarrier` epoch, and gateway identity; `DiscoverSkillItem`, `DiscoverPluginItem`, `DiscoverPostInstallNote`, `parseDiscoverPublicPluginsBody`.
- `lib/core/capabilities/discover_controller.dart`
  - Shared `ChangeNotifier` state/controller handling parallel inventory+catalogue loading, Desktop canonical fallback, real source/tier/status/search filters, update checks, single-flight `_inFlightKeys` mutation guard, lost-reply `_uncertainItems` ("outcome unknown; refresh first" + non-retry read-only inventory reconciliation), `_pendingRestartKeys`, and automatic owner/barrier invalidation.
- `lib/core/capabilities/discover_detail_sheet.dart`
  - Read-only `DiscoverSkillDetailSheet` (`MarkdownFilePreview` + files manifest), `DiscoverPluginDetailSheet` (pinned 40-char SHA, components, docs link, `missing_env` / `known_issues`, code-execution warning), explicit target/source/SHA install & remove confirmation dialogs, and `DiscoverGitPluginInstallSheet` with 40-char SHA enforcement and `plugins.manage inspect` preview.
- `lib/core/capabilities/discover_view.dart`
  - Shared `DiscoverCatalogueView` and `DiscoverCatalogueScreen` with dark/light NextGen theme tokens, RTL/320px@2x wrap/scroll safety, permission-denied/unsupported/error/empty banners, and modal closer registration on owner changes.
- Navigation wiring (shared across mobile & desktop layouts):
  - `lib/nextgen/ui/discover_page.dart` (`NgDiscoverPage`)
  - `lib/nextgen/ui/more_page.dart` (`ValueKey('ng-more-discover')` placed below `Browser vault` & `Host browser` so the 1200px `Capabilities` / `Browser vault` navigation test fixture stays aligned)
  - `lib/core/capabilities/capability_pages.dart` (`CapabilityAdminScreen` keeps 5 tabs with Skills at index 0 and adds the `Discover` tab `cap-tab-discover` plus `Open Discover` actions on `_SkillsTab` and `_PluginsTab`, plus 120s `plugins.manage` RPC timeout in `more_page.dart` & `capabilities_page.dart`)
  - `lib/nextgen/ui/sessions_sidebar.dart` & `lib/nextgen/ui/main_page.dart` (`NgDestination.discover`, CommandPalette `nav-discover`, `/discover` and `/catalog` deep links).
- Localization: appended 86 `ng_discover_*` keys across all 14 ARB files (`lib/l10n/app_*.arb`) and regenerated `app_localizations*.dart`.

---

## 3. Verification & Test Evidence

All verification commands below were executed locally after the final edit using synthetic HTTP/WebSocket gateway fixtures (no real remote device/server installs, restarts, or paid calls were performed):

1. Localization generation & placeholder integrity:
   - `env -u PYTHONPATH flutter gen-l10n && dart run tool/check_l10n_placeholders.dart`
   - Result: **exit 0** — `All 13 locales: complete source-ordered keys and matching placeholders/ICU structure.`
2. Static analysis:
   - `env -u PYTHONPATH flutter analyze --no-pub --fatal-infos`
   - Result: **exit 0** — `No issues found!`
3. Scoped widget & unit verification suite (15 test files, **109 passed, 0 failed**):
   - Command:
     `env -u PYTHONPATH flutter test test/discover_catalogue_test.dart test/discover_catalogue_screenshots_test.dart test/capability_navigation_test.dart test/skills_hub_admin_test.dart test/capability_review_blockers_test.dart test/mcp_server_admin_test.dart test/toolset_admin_test.dart test/desktop_os_both_layouts_test.dart test/l10n_placeholders_test.dart test/l10n_locales_smoke_test.dart test/l10n_locale_resolution_test.dart test/l10n_de_ng_regression_test.dart test/l10n_ja_smoke_test.dart test/theme_source_guard_test.dart test/theme_app_integration_test.dart`
   - Covered in `test/discover_catalogue_test.dart` (6 tests) and `test/discover_catalogue_screenshots_test.dart` (1 test):
     - Full NextGen `NgMorePage -> NgDiscoverPage` skills & plugins browse, preview markdown/files, confirm/cancel (0 requests on cancel), install + inventory refresh (no duplicate install), reopen persistence, hub search, skill updates empty vs error, plugin setup/restart banners, remove confirm/cancel & remove.
     - Git plugin 40-char SHA enforcement, local rejection of branch refs, `plugins.manage inspect` resolution, and installed-disabled -> enable -> restart-required state.
     - Desktop canonical feed fallback exclusively on gateway 404 (never 403), plus unsupported banner with usable local plugin management when both fail.
     - Same-ID account/header/barrier epoch fencing closing open confirmation dialogs, ignoring stale async responses, single-flight concurrency guard, and lost-reply non-retry inventory reconciliation.
     - 320px@2x RTL (`ar`) overflow check + Settings zero eager `/api/models` check.
     - Classic `CapabilityAdminScreen` preservation of Skills, Connectors (MCP servers), Plugins, and Discover tab integration.

---

## 4. Widget Screenshots (`RenderRepaintBoundary` PNGs, Visually Inspected)

Generated via `test/discover_catalogue_screenshots_test.dart` under `/Volumes/Storage/Hermes/workspace/ares-h1-parity/artifacts/discover-catalogue/`:
- `01_mobile_dark_discover_skills.png` (`390x844` dark: skills catalogue browse, filters, installed vs available actions)
- `02_mobile_light_skill_detail_markdown.png` (`390x844` light: skill detail sheet with origin, file manifest, read-only `MarkdownFilePreview` + inline monospace)
- `03_mobile_dark_plugin_confirm.png` (`390x844` dark: install confirmation naming `Fixture Gateway · work`, source repo, 40-char SHA, setup env, code-execution warning)
- `04_desktop_dark_plugins_installed_restart.png` (`1280x800` dark: installed `Enabled` plugin, `Needs setup` `KANBAN_TOKEN` callout, `Update available`, and `Gateway restart required` banner with `Open Host`)

---

## 5. Gaps / Parent Ownership Boundaries

- Full repository test suite, APK build/signing/release, and real hardware/gateway end-to-end verification are intentionally left to the parent coordinator (`pubspec.yaml` and `test/model_management_screen_test.dart` were untouched).
- Plugin `plugins.catalog.lookup` RPC helper (`lookupCatalogPlugin`) is implemented in `CapabilityAdmin` for contract completeness; Discover browsing uses `GET /api/dashboard/plugins/catalog` with Desktop's static JSON feed fallback, consistent with Desktop's plugins tab.
