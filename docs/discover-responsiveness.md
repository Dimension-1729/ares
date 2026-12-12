# Discover responsiveness

## Reachable path and cause

NextGen mounts `NgDiscoverPage` → `DiscoverCatalogueScreen` →
`DiscoverCatalogueView` → `DiscoverController`. The gateway catalogue goes
through `CapabilityAdmin.dashboardPluginCatalog`, not the public-directory
client's existing off-isolate parser.

The gateway path decoded and validated JSON on the UI isolate, encoded a
second sanitized copy there, and classified every plugin description against
the topic keyword rules in `_mergePluginItems`. That projection was discarded
on notifications and rebuilt on route re-entry even when metadata was cached.
An empty prepared category set was also treated as *not yet classified*.
Awaiting HTTP alone was not the cause demonstrated by the fixtures: held reads
allowed navigation; synchronous response/projection processing blocked Dart
input delivery. No live transport trace was obtained, so this does not rule out
an additional gateway request-lane delay on the reported device.

## Change

- Large gateway bodies use Flutter `compute` with a static, data-only parser.
  JSON validation, media normalization and category classification stay in that
  worker. Small responses retain a bounded 32 Ki-character inline fast path.
- Catalogue entries carry their prepared categories through the existing
  owner/account/profile-scoped, bounded memory snapshots. Rebuild/re-entry
  consumes those sets rather than rescanning descriptions. Empty is distinct
  from unprepared. Public/disk conversions preserve prepared categories too.
- Large sanitized-cache encoding is also off-isolate; the owner epoch is checked
  after the worker returns and before cache admission. No gateway closures are
  captured by a worker. Existing cache TTL, coalescing and mutation fences remain.
- The list uses a builder delegate; heavy card composition remains viewport-only.
  Dropdown categories are sorted once per catalogue identity, not per rebuild.
- Typing filters locally. Explicit Search submits the gateway/community search,
  retaining the existing stale-query and consent fences. Loading does not install
  anything. No catalogue entry cap or new cross-account cache was added.

## Executed evidence

`test/discover_processing_responsiveness_test.dart` uses 3,000 strict gateway
entries with descriptions, immutable commit IDs, tools, categories and raster
media URLs. It tests real parsing, event-queue delivery, reuse of every prepared
classification, complete last-entry search, held A→B→A response rejection and
actual NextGen Back navigation while the large response is being processed.

- Original implementation: UI-turn assertion failed. The original longer
  description stress fixture took **6,836 ms** synchronously in the projection.
- Counterfactual restoring only per-rebuild classification: final reuse assertion
  failed; projection **572 ms**. Restoring the fix makes that same assertion pass.
- Final focused run: gateway worker wall **1,714 ms**, **586** UI heartbeat ticks,
  observed largest heartbeat gap **37 ms**; warm projection **8 ms / 3,000 rows**.
  These are macOS Flutter-test/debug observations, not Android frame guarantees.
- Existing 2,000-entry route test: only **2** cards composed; real owned-route
  reopen painted cached content and made **zero** new metadata requests.
- Final processing/responsive/cache/data batch: **37 tests passed**.
- Page/review/reconciliation batch: **22 existing tests passed** (26 with the
  then-current four processing tests). Consent, details, Tools/category filters,
  layout, lost replies, cache isolation and mutation dispatch remain covered.
- Focused `flutter analyze --no-pub --fatal-infos`: **no issues**;
  `git diff --check`: clean. `flutter pub get` succeeded without dependency changes.

All Flutter commands used `env -u PYTHONPATH` and
`TMPDIR=/Users/sam.russell/.hermes/cache/scratch`. Compute-aware widget tests
join real I/O turns *and* pump fake-async microtasks; `pumpAndSettle` alone cannot
wait for a worker. The join deadlines are cleanup bounds, not performance gates.
The reuse and event-order assertions fail behaviorally, without source scanning
or increasing a timing threshold to obtain green.

## Limitations / integration gate

No live gateway, emulator or native/profile build was used; do not call the live
bug verified fixed yet. The existing real-font debug widget benchmark still
reported **1,613 ms** first pump and **208 ms** rebuild on this shared host,
although only two cards were built. This is not a demonstrated 60-fps render
budget. Native profiling with the user's real catalogue remains the integration
check, especially for cold font/layout, For-you ranking and transport queueing.
Earlier runs encountered fake-async worker joins and host-load timing failures;
those are not counted as passes. No version, dependency, localization, backend,
release or live-gateway state was changed.
