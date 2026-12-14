# Discover responsiveness, starfield loading and sidebar order

## Intake

- Worktree: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/discover-responsive-loader`.
- Branch: `fix/discover-responsive-starfield`, based on `b3d367c8e0f606b87753f8f65b382451433a15cf`.
- Implementation/captures commit: `76e9717098f527b959700fea13b7491a4ab6a38f`. A following documentation/proof commit adds this handoff and the explicitly tracked logs.
- No dependencies, versions, identities, signing, store settings, pushes or publication changed. No physical phone or emulator was used. Parent still owns full-suite intake, native smoke and the parity.3 signed APK.

## Root cause and fix

The reachable NextGen path is `NgMorePage` / sidebar destination → `NgDiscoverPage` → `DiscoverCatalogueScreen` → shared `DiscoverCatalogueView`. The Classic Capabilities Discover tab uses that same view. NextGen's page supplies the explicit owner snapshot; the existing controller binding/account/profile/consent fences remain in place.

The measured UI-isolate problem was **eager card composition**, not merely waiting for HTTP. `ListView(children:)` lazily mounts elements, but `_buildHomeBody`, `_buildSkillsBody` and `_buildPluginsBody` previously called the expensive card construction methods for every catalogue entry while preparing their children. A hydrated 2,000-entry fixture composed all 2,000 cards on opening and again on an unrelated rebuild. Additionally, repeated plugin getters rebuilt merged metadata and reclassified topic categories.

Changes:

- Card descriptors now defer the full card composition to the sliver child's `Builder`. Only viewport/cache-extent cards compose; **all entries remain available**, including the last fixture entry, verified by scrolling. No first-N truncation, new card design or removed sections.
- Cache the immutable merged plugin snapshot across the multiple section/filter getters and view-only rebuilds. Every controller state publication invalidates it; owner invalidation also clears it before invoking the modal invalidation callback. Filtering remains live and install decisions still use the authoritative controller paths.
- Start owned opening hydration after the first painted frame, with honest initial loading state rather than an empty-results flash. Hydrated content remains visible while refreshing. Owner invalidation releases the original opening flag, so a held old-owner response cannot keep the replacement owner's route loading forever (the existing account/header/barrier regression caught this during implementation).
- No network/client, parser, request authority, timeout, consent or install-mutation code changed. Held/failing inventory and public-directory fixtures demonstrate that primary content, search input and Back remain usable independently of pending requests. Consent-off makes zero public requests; consent-on tests use injected HTTP, with no real external network.

## Measured evidence (synthetic widget host, NOT phone frame timings)

Serial, app-shell-warmed observations; raw output is retained:

| Observation | Baseline `red-warmed.log` | Fixed `green-profile.log` |
| --- | ---: | ---: |
| Cold fixture hydration/parse combined | 27.945 ms | 29.062 ms |
| Warm content first pump | 328.323 ms | 241.193 ms |
| Expensive card compositions on opening | 2,000 | 2 |
| Warm view-only rebuild | 138.912 ms | 30.735 ms |
| Card compositions on rebuild | 2,000 | 2 |

The stable acceptance criterion is bounded card composition, not a machine-dependent millisecond threshold. Hydration/parse includes fixture async setup and was not isolated as the route's dominant hotspot; no speculative isolate/parser rewrite was introduced. Debug-host elapsed times still exceed a device frame budget and **do not prove a zero-jank physical-phone result**. The concurrent regression run was slower (495.835 ms initial / 78.514 ms rebuild), illustrating that limitation. Its 120 repaint-only loader frames consumed 115.172 ms host elapsed collectively; the painter instance stayed identical throughout, so these ticks did not rebuild the catalogue. This is not a GPU/raster benchmark.

## Sliding effort-starfield bar

`lib/nextgen/ui/space_loading_bar.dart` uses the actual `paintSpaceFill` renderer. A 38%-width segment traverses and clips to a 10px pill track on an approximately 1.8s cadence; the stars also change phase. RTL mirrors the segment's direction. This is not NgInstallBar's stationary full-width starfield and is not a fake percentage.

All five Discover linear loading/update-bar sites use it. NextGen uses the effort palette exactly; Classic derives equivalent colours from its active ColorScheme rather than NgColors' dark fallback. Reduced motion displays a stationary centred segment. TickerMode, app inactivity/backgrounding, offscreen sliver removal and disposal stop animation work. RepaintBoundary + CustomPainter(repaint:) avoid per-tick catalogue rebuilds.

Accessibility uses the existing translated `loading` label and no numeric value/range, matching Material indeterminate semantics. Flutter's explicit progressBar role asserts unless a determinate value/min/max is supplied; no fabricated percentage was added to satisfy that assertion.

## Groups / Agents

- Default: existing **Group chats** section above the Agents heading/roster. The underlying groups are the existing gateway rooms, not project/session grouping or a new group system.
- Setting: **Settings → Chat → Sidebar order**, with **Groups first / Agents first**. Available even with the agents feature disabled or one list empty.
- Canonical key: `NextGenPreferences.sidebarGroupsFirstKey`, value `nextgen_sidebar_groups_first`; single live `nextGenSidebarGroupsFirst` notifier. Missing, wrong-type or corrupt values default to true. Startup load restores either explicit boolean choice.
- Keyed section containers preserve the exact agent/room elements on live swaps, with no gateway requests. Existing overall collapse, per-agent folds/show-all, room opening/authority, unread/selection and other sidebar sections retain their existing sources/state. A groups-only roster has no empty Agents heading. Ordinary sessions, Pinned/Recent and Projects were not reordered.
- The Classic sidebar has no corresponding Agents/Group chats roster; no duplicate Classic ordering store/UI was invented. The shared Discover loader applies to both layouts and every Flutter platform.
- Three new labels are genuinely translated in all 14 ARBs and generated with `flutter gen-l10n`. Source ARB formatting/metadata was preserved by textual insertion.

## Verification

Final combined targeted run: **163 passed, 0 failed**, across these 17 files:

```sh
DISCOVER_CAPTURE_STAGE=after flutter test --no-pub \
  test/discover_responsive_test.dart test/space_loading_bar_test.dart \
  test/nextgen_sidebar_agents_test.dart test/sidebar_order_l10n_test.dart \
  test/discover_catalogue_test.dart test/discover_review_fixes_test.dart \
  test/discover_media_consent_revocation_test.dart test/discover_reconcile_test.dart \
  test/discover_page_test.dart test/discover_data_test.dart test/discover_l10n_test.dart \
  test/nextgen_sidebar_agents_l10n_test.dart test/nextgen_docked_sidebar_test.dart \
  test/nextgen_projects_test.dart test/project_sessions_tree_test.dart \
  test/context_usage_bar_test.dart test/nextgen_space_slider_loop_test.dart \
  --reporter expanded
flutter analyze --no-pub --fatal-infos
# No issues found.
git diff --check
```

`green-regression.log` contains the final result. `green-profile.log` is the serial three-test performance/held-request run. `rtl.log` is the focused 320px / 2x / Arabic check; the same coverage also passes in the final combined run. New tests also cover both docked/drawer ordering, missing/corrupt/saved startup values, live swapping both directions, exact row-element preservation, groups-only/disabled configurations, Settings menu interaction, lifecycle/ticker/reduced-motion/offscreen/disposal, RTL movement, light/dark Classic/NextGen palettes, unknown-progress semantics and actual different pixel frames. Existing controller/media/owner/installation regressions remain unchanged and pass.

Actual baseline RED proof was obtained by temporarily stashing only the relevant implementation files, running the new tests against baseline view/controller or sidebar, then popping the stash. Commands:

```sh
# View/controller baseline; new test and harness left installed
DISCOVER_CAPTURE_STAGE=before flutter test --no-pub test/discover_responsive_test.dart \
  --plain-name 'large warm catalogue constructs only viewport cards' --reporter expanded
# red-warmed.log: expected <25 compositions, actual 2000

# Sidebar source baseline; new preference/test scaffolding left installed
DISCOVER_CAPTURE_STAGE=before flutter test --no-pub test/nextgen_sidebar_agents_test.dart \
  --plain-name 'sidebar order swaps live without resetting rows docked=false' --reporter expanded
# red-sidebar.log: Groups y=481 below Agents y=279, fails Groups-first expectation
```

`flutter pub get --offline` succeeded. `flutter gen-l10n` succeeded with the pre-existing Russian/Ukrainian plural warnings (retained in `l10n.log`). No full-suite or native-build claim is made. `test/model_management_screen_test.dart`, dependency manifests/lockfile and Free Models were not changed.

## Captures and changed files

All evidence is under `artifacts/discover-responsive/`:

- `before-discover.png`, `after-discover.png`: real large-catalogue widget renders, with loaded local fonts.
- `discover-held-inventory-consent-{false,true}.png`: useful content while loading is still pending.
- `loader-frame-250.png`, `loader-frame-900.png`: different actual production-bar frames; both segment bounds and starfield phase are asserted, and in-memory PNG bytes differ.
- `loader-{light,dark}-classic-{false,true}.png`: narrow RTL / 2x theme captures.
- `before-sidebar-default-docked-false.png`, `after-sidebar-default-docked-{false,true}.png`, `sidebar-agents-first-docked-{false,true}.png`.
- `capture-sha256.txt`: actual capture checksums. These are widget captures, not device screenshots. PNG disk writes are opt-in via `DISCOVER_CAPTURE_STAGE`; normal tests compare rendered frames in memory without rewriting artefacts.

Production changes: `discover_view.dart`, `discover_controller.dart`, new `space_loading_bar.dart`, `nextgen_preferences.dart`, `sessions_sidebar.dart`, `settings_page.dart`; three labels in all 14 ARBs plus generated localisation Dart. Tests: new `discover_responsive_test.dart`, `space_loading_bar_test.dart`, `sidebar_order_l10n_test.dart`, shared `support/discover_responsive_capture.dart`, and extended `nextgen_sidebar_agents_test.dart`.

Full-suite reconciliation, signed parity.3 APK and native iOS/macOS smoke remain with the parent. No physical-phone trace, emulator trace or all-platform shipment is claimed.
