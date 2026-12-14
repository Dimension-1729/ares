# Handoff: Reconciled Discover Feature (`h1/discover-reconcile`)

## Summary
Reconciled the original `feat/530-discover` (`e3c98435` + `e74736b1`) Discover catalogue, directory clients, privacy consent gate, 14 topic categories, ranking, artwork/media, and navigation entry points with the newer `h1/discover-catalogue` (`a682ad87`) + `h1/discover-fix` (`1e60e7ce`, merged at `1a55532d`) single install/mutation safety architecture.

- Branch: `h1/discover-reconcile` (branched from `1a55532d`)
- Worktree: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/discover-reconcile`
- Single mutation/install authority preserved: `lib/core/capabilities/capability_admin.dart`, `lib/core/capabilities/discover_controller.dart`, and `lib/core/capabilities/discover_install_registry.dart` remain the sole install, scan, pin, epoch/owner-fencing, and durable pending/unknown reconciliation authority.

---

## Feature Preservation Matrix (`e3c98435` + `e74736b1` + `1a55532d` → Reconciled)

| Original / H1 Feature | Source Origin | Reconciled Implementation | Verification |
| --- | --- | --- | --- |
| Tools kind alongside All, Plugins & Skills | `e74736b1` `discover_models.dart` / `discover_page.dart` | `DiscoverKindFilter { all, plugins, tools, skills }` in `lib/core/capabilities/discover_models.dart`; `Tools` chip filters `item.isTool` (tool-providing plugins via `provides_tools` or `category == 'tools'`) while `Plugins` shows full plugin catalogue | `test/discover_page_test.dart`, `test/discover_reconcile_test.dart` |
| 14 category chips (`Browser`..`Desktop`) & classifier rules | `e74736b1` `lib/nextgen/data/discover/discover_categories.dart` | Ported intact in `lib/nextgen/data/discover/discover_categories.dart`; exposed as `DiscoverTopicCategory` in `lib/core/capabilities/discover_models.dart`; horizontal chip strip `discover-category-chips` (`discover-cat-*`) in `lib/core/capabilities/discover_view.dart` | `test/discover_data_test.dart`, `test/discover_page_test.dart` |
| For-you ranking, New since last visit, Official & verified, Popular, New | `e74736b1` `lib/nextgen/data/discover/discover_ranking.dart` | Ported intact in `lib/nextgen/data/discover/discover_ranking.dart`; integrated into `DiscoverController` (`forYouRecommendations`, `newCataloguePluginItems`, `officialAndVerifiedPluginItems`, `popularSkillsItems`, `newSkillsItems`, `browseShSkillItems`) and `_buildHomeBody` in `discover_view.dart` | `test/discover_data_test.dart`, `test/discover_page_test.dart` |
| Real ClawHub (`clawhub.ai`) & browse.sh (`browse.sh`) directory clients & failure isolation | `e74736b1` `lib/nextgen/data/discover/directory_clients.dart` | Ported in `lib/nextgen/data/discover/directory_clients.dart` (with `BrowseShClient.clearCache()`); minimal headers (`Accept`, `User-Agent: Ares`, no cookies/credentials); routes `clawhub/<slug>` and `browse-sh/<slug>` installs through `DiscoverController.installSkill` + `DiscoverInstallRegistry` | `test/discover_data_test.dart`, `test/discover_reconcile_test.dart` |
| Public catalogue client, 6h ETag cache, 16 MiB cap, `compute()` parse, offline stale fallback & `plugins.json` Desktop fallback | `e74736b1` `plugin_catalog_client.dart` + `1e60e7ce` | Ported & enhanced in `lib/nextgen/data/discover/plugin_catalog_client.dart` (`RemovedCatalogEntry`, `desktopPluginsJsonUrl`, `cacheNamespace`, `recordSanitizedCatalog`, `readCachedSnapshot`); owner-namespaced secret-free gateway cache (`gw_<shortKey>`) + stale pill `discover-stale-pill` in `discover_controller.dart` & `discover_view.dart` | `test/discover_data_test.dart`, `test/discover_reconcile_test.dart`, `test/discover_catalogue_test.dart` |
| Privacy gate (`nextgen_discover_notice_accepted`) + disclosures + Settings toggle/revoke | `e74736b1` `PRIVACY.md`, `nextgen_preferences.dart`, `settings_screen.dart` | Restored `NextGenPreferences.discoverNoticeAccepted` / `setDiscoverNoticeAccepted` & `nextGenDiscoverNoticeAccepted` notifier; `PRIVACY.md` (`## Discover directories`); `SettingsScreen` security toggle `settings-discover-directories-switch` (hidden when `isParkedAutomotive`); zero external calls (including 404 fallback, remote images, and video) before consent; decline/revoke cancels/drops in-flight callbacks and clears external items & media | `test/discover_page_test.dart`, `test/discover_reconcile_test.dart`, `test/discover_catalogue_test.dart` |
| Raster-only artwork, screenshots strip, lightbox, docs/YouTube link, strict-CSP video player | `e74736b1` `discover_detail_page.dart`, `discover_video_player.dart` | Ported `lib/nextgen/ui/discover_video_player.dart` intact; extracted shared `lib/core/capabilities/discover_artwork.dart` (`DiscoverMonogram` using pure `NgColors`, consent-gated `DiscoverArtwork`, `DiscoverScreenshotsStrip`, user-triggered `DiscoverDemoVideoSection`); wired into both `discover_detail_sheet.dart` and `lib/nextgen/ui/discover_detail_page.dart` | `test/discover_data_test.dart`, `test/discover_page_test.dart`, `test/discover_catalogue_screenshots_test.dart`, `test/theme_source_guard_test.dart` |
| Rich Discover navigation & `!isParkedAutomotive` gating | `e3c98435` `sessions_sidebar.dart`, `more_page.dart`, `main_page.dart`, `capability_pages.dart` | Restored Discover tile in sidebar grid (`Icons.explore_outlined` -> `NgDestination.discover`) while keeping `Agents` header link & `More` row; gated sidebar tile, `More` row, command palette, `/discover` & `/catalog` deep links, `CapabilityAdminScreen` Discover tab (`skills-open-discover`, `plugins-open-discover`, `cap-tab-discover`), `SettingsScreen` toggle, and `DiscoverCatalogueView` by `!isParkedAutomotive` | `test/nextgen_sidebar_agents_test.dart`, `test/discover_reconcile_test.dart`, `test/capability_navigation_test.dart` |
| Epoch/owner/barrier dispatch fencing, durable `DiscoverInstallRegistry`, caution-no-force CLI guidance, 40-char SHA/drift/kill-list check, honest `disabledStillRunning` & activation metadata | `1e60e7ce` `capability_admin.dart`, `discover_controller.dart`, `discover_install_registry.dart` | Preserved verbatim and extended to all community/external skill & plugin flows (`DiscoverController` single authority across `NgDiscoverPage`, `NgDiscoverDetailPage`, and `CapabilityAdminScreen`) | `test/discover_catalogue_test.dart`, `test/discover_review_fixes_test.dart`, `python_tests/test_discover_review_contracts.py` |
| All 14 ARB localizations + Play-policy safe copy | `e3c98435` + `1a55532d` | Merged all `ng_discover_*` UI, category, notice, tier, and Settings keys into `lib/l10n/app_en.arb` and all 13 localized ARBs without duplicating `@ng_discover_*` metadata; updated `docs/discover.md` & `PRIVACY.md` | `flutter gen-l10n`, `tool/check_l10n_placeholders.dart`, `test/discover_l10n_test.dart`, `test/l10n_*` |

---

## Security & Privacy Contracts Preserved

1. **Zero external network leakage prior to opt-in**: Neither 404/405/501 gateway fallback (`nousresearch.github.io/hermes-agent/docs/api/plugins.json`, `hermes-agent.nousresearch.com/docs/api/plugin-catalog.json`), community skill directories (`clawhub.ai`, `browse.sh`), remote raster images/screenshots, nor video previews make any request until `nextgen_discover_notice_accepted == true`.
2. **Gateway 401/403 isolation**: Permission denied from the gateway renders `discover-permission-denied` and NEVER falls back to the public Desktop feed or any stale disk cache.
3. **Owner-namespaced, secret-free disk cache**: Gateway catalog cache writes only sanitized public catalogue fields + kill-list entries under `gw_<shortKey>`, never persisting tokens, credentials, custom headers, or secret config keys, and isolating profiles/owners completely.
4. **Revocation/epoch fencing**: `_externalConsentEpoch` and `_epoch` + `ConnectionMutationBarrier` immediately invalidate in-flight external searches, directory fetches, scans, and installs upon consent revocation or gateway/profile/credential/mTLS changes.
5. **Single mutation authority**: Community installs (`clawhub/<slug>`, `browse-sh/<slug>`) and plugin installs (`repo#subdir` + 40-char SHA + kill-list/drift check) share `DiscoverController` + `DiscoverInstallRegistry`, blocking duplicate submissions across reopen while `pendingDispatch`/`spawned`/`outcomeUnknown`.

---

## Verification & Artifacts

### Visual Verification (`artifacts/discover-reconciled/`)
Generated via `test/discover_catalogue_screenshots_test.dart` using synthetic HTTP responses and bundled `assets/icon/icon.png` raster bytes served strictly via local `HttpOverrides` (zero external network access) and visually inspected:
- `01_mobile_dark_consent_gate.png` — Unconsented Discover home (`390x844` dark) showing external host disclosure card, monogram tiles, kind chips, and 14 category chips
- `02_mobile_dark_home_rich.png` — Consented rich Discover home (`390x844` dark) showing `For you`, `Popular`, kind/topic filters
- `03_mobile_light_tools_filter.png` — `Tools` kind filter (`390x844` light) with raster artwork
- `04_mobile_light_details_media_fixture.png` — Plugin detail sheet (`390x844` light) showing docs link, demo video trigger, and bundled raster screenshot strip
- `05_mobile_dark_install_confirmation.png` — Install confirmation modal (`390x844` dark) showing target gateway, 40-char SHA pin, community & code-execution warnings
- `06_desktop_dark_disable_still_running_missing_deps.png` — Desktop (`1280x800` dark) showing `disabledStillRunning`, missing dependencies, and manual gateway restart guidance

### Automated Checks Executed After Final Edits
- `env -u PYTHONPATH flutter pub get --offline`: exit 0
- `env -u PYTHONPATH flutter gen-l10n`: exit 0
- `dart run tool/check_l10n_placeholders.dart`: exit 0 (`All 13 locales: complete source-ordered keys and matching placeholders/ICU structure.`)
- `env -u PYTHONPATH flutter analyze --no-pub --fatal-infos`: exit 0 (`No issues found!`)
- `env -u PYTHONPATH flutter test --no-pub test/discover_reconcile_test.dart`: `+5 All tests passed!`
- `/Users/sam.russell/.hermes/hermes-agent/venv/bin/python3 -m unittest -v python_tests/test_discover_review_contracts.py`: `Ran 4 tests in 0.363s — OK`
- Full focused suite (`discover_data_test.dart`, `discover_l10n_test.dart`, `discover_page_test.dart`, `discover_reconcile_test.dart`, `discover_catalogue_test.dart`, `discover_review_fixes_test.dart`, `discover_catalogue_screenshots_test.dart`, `nextgen_sidebar_agents_test.dart`, `capability_navigation_test.dart`, `skills_hub_admin_test.dart`, `capability_admin_test.dart`, `capability_review_blockers_test.dart`, `mcp_server_admin_test.dart`, `toolset_admin_test.dart`, `desktop_os_both_layouts_test.dart`, `l10n_placeholders_test.dart`, `l10n_locales_smoke_test.dart`, `l10n_locale_resolution_test.dart`, `l10n_de_ng_regression_test.dart`, `l10n_ja_smoke_test.dart`, `theme_source_guard_test.dart`, `theme_app_integration_test.dart`): `+166 All tests passed!` (ran in 17s after final edit)

## Known Caveats & Parallel-Lane Notes
- Localized strings newly added for reconciled Discover keys across the 13 non-English ARBs currently use clean English fallback strings inherited or ported without inventing unreviewed idioms and pass all placeholder, ICU structure, and Play-policy checks.
- Parallel lane files (`lib/nextgen/ui/chat_view.dart`, model wheel sheets, keyboard files, `lib/main.dart`, `pubspec.yaml`) were left untouched; only the small `!isParkedAutomotive` Discover nav guard touches `lib/nextgen/ui/main_page.dart`.
