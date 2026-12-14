# More search, Tailscale discovery and history-line position

## Intake / scope

- Sole worktree: `/Volumes/Storage/Hermes/workspace/ares-h1-parity/lanes/more-search-tailnet`.
- Branch: `fix/more-search-tailnet-discovery`, based on `16844f28cb0157f769a375586d90d6e37fdbdc20`.
- Implementation and evidence commit: **`1416fe42efcb2a1b9113fc9fd42e05348a6b4006`**. A following handoff-only commit adds this document.
- Covers all three UI requests: searchable More, findable Tailscale settings, and Right / Left / Off history line.
- Native Tailscale packaging/activation and the all-feature release audit remain with the parent's separate lanes. This lane did not change native flags, profiles, scripts, transport, signing, release identity, dependencies or versions; it does not claim that a native-enabled APK has been built or exercised here.
- Previous loader lane, integration and native lanes were not edited. Discover loading, sidebar ordering, Free Models production code, and protected `test/model_management_screen_test.dart` are unchanged.

## More

A visible labelled search field is pinned above the menu. Search is synchronous/local, trimmed, case-insensitive and multiword; all words must match the entry's localised title, subtitle, section and/or its small alias field. No network request or destination widget is created by typing. There was no existing diacritic-folding utility, so no new dependency or ad-hoc accent transliteration table was added.

The original 38 NgRow construction sites are now 38 structured entry descriptors, retaining all original callbacks, conditional gates, ordering and section/card grouping (the provider loop remains a loop). Empty query restores the complete original menu beneath the new field. Filtering removes empty headings; clearing restores the menu and scrolls back to the top; unmatched queries show translated empty-state text and a clear action. Sections are lazily rendered, and only small menu metadata/closures are prepared—not catalogues or destination screens.

Existing CLI secure-origin admission, parked Discover exclusion, Free Models admission and the owner-keyed ParallelWorkspaceEntryHost are retained. Entry callbacks also check the captured gateway identity and profile before acting. The query survives gateway/profile replacement; a saved stale callback cannot navigate against the previous owner. Tests switch the same connection ID from work to personal and verify that the real Config page uses only the replacement gateway. Escape clears the query/unfocuses; Back clears a non-empty query and normal navigation remains available afterwards.

## Tailscale discovery

Remote connections have their own **Settings → Connections & models → Embedded Tailscale** item (`ng.tailscale`). Searching **Tailscale**, **tailnet** or **VPN** finds it. It is absent for the local-device account.

- Native build capability or runtime native support: original full `TailnetConnectionCard` and management callback.
- Restored `tailnetEnabled` marker without native support: still the original full card, preserving the ability to disable it.
- Standard/unsupported and not enabled: compact informational card using existing translated `tailnet_title` / `tailnet_unavailable`. No fake enable control or invented launch URL.
- The search result itself displays the availability summary without mounting the live card, reading its credentials or starting a native node. Settings listens to runtime availability changes as well as theme changes; the explanation updates while search remains open.

`SettingsItem.showSummaryInSearch` is opt-in metadata, default false, so other search results retain their prior presentation. The real full-card controls and credential/transport implementation were not changed. Native-present tests use a fake backend explicitly; they do not claim real Tailscale registration. The existing actual opt-out/reload widget test also passes.

## History line

**Settings → Chat → History line** provides **Right (default), Left, Off** via the existing preference-store pattern.

- Canonical key: `NextGenPreferences.historyLinePositionKey`, stored as `nextgen_history_line_position` with `right` / `left` / `off`.
- Startup load restores it; absent, wrong-type and unknown values safely fall back to Right. One `nextGenHistoryLinePosition` notifier updates an already mounted chat in both directions without replacing its chat view/controller.
- The chat passes an explicit physical side. The rail's actual 44px hit target, marker orientation and preview label all move. A shared inset helper accounts for physical safe-area and system-gesture insets; transcript padding reserves the matching edge. Off unmounts the interactive overlay, semantics and drag preview, and restores ordinary transcript padding. It does not delete or hide history messages.
- The original three-prompt threshold, sticky prompt inspection, timeline loading/jump callbacks, loading-row state and prompt semantics are unchanged. Other scrubber callers keep the prior directional behaviour when the optional `onLeft` argument is omitted.
- The mounted test turns Off during an active drag, then releases it: no stale jump, error or invisible hit target survives. Re-enabling restores the rail. The same NgChatView element survives the changes.
- No TranscriptReader API rewrite was required. `chat_view.dart` has only 36 changed lines; the unrelated formatter changes to its keyboard/footer region were reverted to the exact base block. Composer/keyboard/parallel regressions pass.

Five new labels (two More, history title and left/right labels) are actually translated across all 14 ARBs and regenerated. Off reuses the existing translated label. ARB metadata/order was retained through textual insertion. The history item is appended after existing Chat items in catalogue order so the new control does not displace established controls near the top.

## Verified output

All reported runs are real local Flutter widget/unit runs, not phone traces:

| Final log | Passed | Failed |
| --- | ---: | ---: |
| `targeted.log` | 41 | 0 |
| `regression-163.log` | 163 | 0 |
| `menu-settings-keyboard.log` | 168 | 0 |
| `parked.log` | 1 | 0 |
| `play.log` | 1 | 0 |

**372 default-build test passes plus two flavour-gate passes.** No warnings in these final test logs. `flutter analyze --no-pub --fatal-infos`: **No issues found**. `git diff --check`: clean. `flutter pub get --offline` and `flutter gen-l10n` succeeded; `l10n.log` retains the pre-existing Russian/Ukrainian plural warnings. The full suite was deliberately not run in this lane; the parent owns final integration/full-suite/native checks.

The focused cases cover all shipped locales, 320px RTL / 2x text and desktop More, metadata-only search with zero HTTP work, title/subtitle/section/alias matching, clear/empty states, actual route navigation, same-ID profile replacement, unavailable CLI and parked gates, supported/unsupported/restored/local Tailscale, inert credential/native handling on search, dynamic availability, preference persistence/default/corruption, physical rail hit/preview geometry on Android/iOS/macOS in both LTR and RTL, reserved-space reclamation, and disabling mid-drag.

Two existing More interaction tests needed their Scrollable selector scoped to `ng-more-list`: the new pinned TextField adds an internal horizontal Scrollable, so `.byType(Scrollable).first` no longer means the menu. The Free Models test also settles/ensures visibility after lazy section measurement. All original route, provider, alert and side-effect assertions remain intact. No protected test was edited or assertion weakened.

### Commands

```sh
MORE_CAPTURE=1 flutter test --no-pub \
  test/more_search_tailnet_test.dart test/nextgen_timeline_scrubber_test.dart \
  test/tailnet_settings_discovery_test.dart test/nextgen_settings_tailnet_card_test.dart \
  test/tailnet_connection_card_test.dart --reporter expanded

flutter test --no-pub \
  test/discover_responsive_test.dart test/space_loading_bar_test.dart \
  test/nextgen_sidebar_agents_test.dart test/sidebar_order_l10n_test.dart \
  test/discover_catalogue_test.dart test/discover_review_fixes_test.dart \
  test/discover_media_consent_revocation_test.dart test/discover_reconcile_test.dart \
  test/discover_page_test.dart test/discover_data_test.dart test/discover_l10n_test.dart \
  test/nextgen_sidebar_agents_l10n_test.dart test/nextgen_docked_sidebar_test.dart \
  test/nextgen_projects_test.dart test/project_sessions_tree_test.dart \
  test/context_usage_bar_test.dart test/nextgen_space_slider_loop_test.dart \
  --reporter expanded

flutter test --no-pub \
  test/nextgen_gap_b_parity_test.dart test/nextgen_dashboard_link_test.dart \
  test/free_models_page_test.dart test/fleet_navigation_test.dart \
  test/bots_kanban_l10n_test.dart test/parallel_workspace_entry_host_test.dart \
  test/parallel_workspace_entrypoints_test.dart test/settings_redesign_test.dart \
  test/settings_platform_gating_test.dart test/theme_source_guard_test.dart \
  test/composer_keyboard_matrix_test.dart test/keyboard_resume_insets_test.dart \
  test/nextgen_dock_keyboard_test.dart test/nextgen_parallel_keyboard_test.dart \
  test/nextgen_server_timeline_test.dart test/transcript_timeline_ownership_test.dart \
  --reporter expanded

# Run once with each actual policy define:
flutter test --no-pub --dart-define=ARES_PARKED_AUTOMOTIVE=true \
  test/more_search_tailnet_test.dart \
  --plain-name 'search keeps unavailable CLI disabled and does not bypass parked gates' \
  --reporter expanded
flutter test --no-pub --dart-define=ARES_PLAY_BUILD=true \
  test/more_search_tailnet_test.dart \
  --plain-name 'search keeps unavailable CLI disabled and does not bypass parked gates' \
  --reporter expanded
flutter analyze --no-pub --fatal-infos
```

### Actual RED baseline evidence

Final test bytes were left in place while only `more_page.dart`, `settings_page.dart` and `chat_view.dart` were temporarily stashed to base 168; all were restored immediately afterwards. New preference/test scaffolding remained available so tests could exercise the old UI rather than fail compilation.

- `red-more-final.log`: final More test expects `ng-more-search`; baseline has none.
- `red-tailnet-final.log`: final Tailscale test expects `settings-result-ng.tailscale`; baseline has none.
- `red-history-final.log`: mounted history test expects reserved transcript space for the rail; baseline remains 14px. The original Settings-history search regression also failed before the control was added.

These use `flutter test --no-pub ... --plain-name '<full test name>' --reporter expanded`; names and assertion output are in each log. Logs are preserved with trailing whitespace normalised, not reconstructed output.

## Artefacts and files

`artifacts/more-search-tailnet/` contains actual production-widget PNGs with local fonts:

- `more-initial.png`, `more-filtered.png`, `more-empty.png`.
- `more-rtl-2x-phone.png`, `more-rtl-2x-desktop.png`.
- `settings-tailnet-search-unavailable.png`, `settings-tailnet-information-unavailable.png` (explicit standard-build fixtures, **not** evidence that the upcoming native-enabled package is unavailable).
- `history-right.png`, `history-left.png`, `history-off.png` (real NgChatView with synthetic loaded/server timeline prompts).
- SHA-256 checksums, final test/analyser/localisation logs and RED evidence.

PNG writes are opt-in via `MORE_CAPTURE=1`; ordinary runs do not rewrite them. Capture helpers wait for Material label animations to settle; this is test-only, not a runtime delay.

Production changes: `more_page.dart`, `settings_page.dart`, opt-in Settings search-summary metadata, `nextgen_preferences.dart`, `chat_view.dart`, `timeline_scrubber.dart`, five keys in all ARBs and generated localisation output. Tests: new More/Tailscale discovery fixtures/cases and capture helper, expanded timeline test, and the two narrowly retargeted More regression interactions.

No emulator/physical-phone capture, real native registration, signing, version bump, push, tag, store publication or all-platform shipment was performed here. Parent should intake this branch together with the native-packaging lane and its feature audit before delivering the next APK.
