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

The initial framework pass did not use a live gateway, emulator or native/profile
build. The bounded native addendum below supersedes its emulator qualification;
no live gateway was used. The existing real-font debug widget benchmark reported **1,613 ms** first pump and **208 ms** rebuild on this shared host,
although only two cards were built. This is not a demonstrated 60-fps render
budget. Native profiling with the user's real catalogue remains the integration
check, especially for cold font/layout, For-you ranking and transport queueing.
Earlier runs encountered fake-async worker joins and host-load timing failures;
those are not counted as passes. No version, dependency, localization, backend,
release or live-gateway state was changed.

## Bounded Android PROFILE probe

Built a **probe**, not a delivery APK, using `tools/discover_profile_main.dart`
with `flutter build apk --profile --no-pub --target-platform android-arm64`.
`ARES_LOCAL_RUNTIME=false` and `ARES_EMBEDDED_TAILSCALE=false` were paired in the
native environment and Dart defines. Gradle used two workers, no parallel build.
No version/dependency/native configuration was edited. Runtime reports
`kProfileMode=true`. Only task-owned `AresShowcase35`, port **5584**, was booted
with `-read-only -no-snapshot -no-window -gpu swiftshader_indirect`.

The actual NextGen page and production controllers read a 2,393,001-byte,
3,000-entry fixture from the process's loopback HTTP server. One installed
plugin and skill exercise real For-you ranking; public consent is false.
The fixture is generated from the regression shape rather than downloaded.
No installs/model requests/live gateway writes occurred.

Native measurements exposed a second, bounded UI cost: unchanged For-you
getters retokenized/sorted every entry, **60,986 / 45,370 µs** on consecutive
calls. A single targeted fix caches ranked **names**, keyed by the controller's
catalogue/plugin-inventory/skill-inventory identities. Filters and current
setup/action overlays are still applied afterward; owner invalidation clears
it. Its runtime counting-list regression failed **6 expected / 12 actual reads**
before the fix, then passed with inventory invalidation preserved. The same
native probe measured **422 / 352 µs** afterward. New route owners still perform
one initial ranking; no global account-shared ranking cache was introduced.

Final receipt: `artifacts/discover-profile/ranking-fixed/receipt.json`, raw
logcat and native real-font screenshot alongside it. APK SHA-256:
`5ca45655e7163efa34cac24c8efeec814ac237d8775148a95263696b71798bca`.
The APK remains under `build/app/outputs/flutter-apk/app-profile.apk`, not Git.

- Physical Android Back popped while metadata was held (**236.85 ms** host
  input-to-pop) and after release while catalogue processing was still pending
  (**79.11 ms**, 16 heartbeat ticks, largest interval **68 ms** in that phase).
- All 3,000 entries rendered; each of the five metadata reads occurred once,
  including across in-flight re-entry. Warm re-entry had **zero** additional
  metadata calls, a route frame in **115 ms**, then cached catalogue paint.
- Warm-phase maximum Dart build was **113,450 µs**; accepting-catalogue maximum
  was **192,079 µs**. Software-emulator raster remained variable (up to
  **411,912 µs** in the accepting phase). These are **not 60-fps acceptance** or
  proof that all native rendering jank is gone. Phase tags denote timing callback
  delivery, so batches spanning a route transition may overlap adjacent phases.
- Screenshot was inspected with vision: real Geist text/icons and For-you cards,
  no missing glyphs or blocking/error overlay.
- First attempt was obstructed by an unrelated Android System UI ANR dialog
  before catalogue release; its failed receipt and screenshot are retained.
  The read-only emulator's inherited older Ares install also required removal
  from that disposable overlay before installing the probe. Neither altered the
  default AVD. Successful probe records are separate, not substituted for it.
- Owned emulator stopped; subsequent `adb devices` was empty.

The native pass demonstrates processing-time input liveness and scoped cache
re-entry, not a live-user gateway fix. Real hardware/live-catalogue profiling
remains a qualification, not grounds for another speculative rendering rewrite.

## Install and Update feedback

Install/Update now show preparation, dispatched work and fresh-inventory verification in a pinned route panel, the item's row and an open detail sheet. The bar is indeterminate: the gateway does not provide byte or percentage progress. Update has an explicit confirmation naming the target, source, version/ref, permissions and setup requirements. Success distinguishes ready, disabled/setup-required, restart-required and activation failure; a transport timeout remains outcome-unknown, not a fabricated success or an automatic retry.

Owner/account/epoch-scoped operation leases suppress duplicate mutations across overlapping controllers. Already dispatched work outlives route teardown; its sanitized local journal restores feedback on re-entry/application restart. It is not server-wide cross-device operation tracking. A read-only Check action reconciles inventory; uncertain updates require the requested installed SHA before clearing the hold. Existing scan, immutable install-ref, owner invalidation and consent fences remain authoritative. No automatic restart, permission acceptance or setup-secret collection was introduced. Terminal display history is bounded without discarding uncertain acceptance.

The parent finished the initial uncommitted implementation, fixed an actual ExpansionTile/Material assertion, and migrated legacy widget fixtures to wait for confirmation and real isolate work instead of settling an indefinite progress animation. Existing end-to-end browse/install/remove, account fencing, lost reply, journal hydration, simultaneous controller, activation-error, read-only update-check and lazy-card assertions remain exercised. The parent verified **133 tests across 14 focused files**, clean fatal-info analysis and complete localization placeholder/ICU checks. Headless Arabic captures use an optional host font fallback; screenshots are fixture evidence, not live installs. Native PROFILE evidence above covers catalogue responsiveness only, not these installation UI changes.
