# Native public-group background push

This extends mobile-push companion **0.2.0**, using the existing `server/mobile-push` Web Push/UnifiedPush handshake and
Android headless service. It does not use a connected Flutter chat monitor and
does not require a member's private session to remain open.

## Setup and compatibility

1. Install/update the optional companion using the existing server guide; updating
   an APK alone does not deploy it. Keep its existing verified-principal and
   vetted-profile-home setup.
2. Add explicit `room_ids` to the existing operator-owned principal entry, for
   example `"room_ids": ["room-a"]`. `session_ids` and `owner_all_sessions` never
   grant room access. Do not copy another profile's grants.
3. Enable ordinary background notifications for the selected saved connection in
   Settings, with Android notification permission and a working distributor.
4. In a group's expanded details, enable **Background group messages**. This is
   explicit opt-in to that exact public room. The separate pass-notification
   switch is **off by default** and applies to all rooms subscribed by this
   installation. **Hide idle/pass entries** only filters the transcript on this
   device; it never changes delivery consent or removes log entries.

Changing room selection or pass notifications performs a new encrypted consent
handshake, retaining the existing ordinary session scope and selected transport.
It revokes the old installation before replacement; old notifications/taps are
not retained. A failed replacement handshake needs the existing Settings retry
or disable controls. Unsupported capabilities or denied read-only room preflight
are rejected before permission/native consent or revocation of the old binding.

The supported core source is **profile-placement native rooms** through public
`gateway.hosted_rooms` and `persistence_assembly.open_persistence_reader` APIs.
The examined core `2527abef2e6afafd396fe144e8ee436dd21dbd39` native service uses
`placement='profile'`. Legacy/shared-placement rooms deliberately fail closed.
`default_db_path(home)` is not used: on secondary profiles it resolves the
install root's shared-state database, not the vetted profile's state.db. Older
cores without the public reader do not advertise `group_push`; ordinary push
remains available. This is not a promise to support historical shared stores.

## Delivery and authority

- Capability negotiation advertises schema 1, profile placement and both typed
  group kinds. `GET /groups/{room_id}` is authenticated read-only preflight.
- Registration carries exact `group_rooms` and Boolean `group_idle`; legacy
  omission means no rooms. Existing monotonic revision, nonce tombstones,
  generation, encrypted proof, confirmed activation and DELETE fences remain.
- Confirmed activation captures each room's latest sequence. Pending/older
  history is not delivered. A worker reads bounded public source pages with
  immutable home and read-only owned handles; it does not create/migrate the
  core database, import private gateway modules or invoke inference.
- Public member messages are typed `message.member`; prose containing “idle” is
  never filtered. Core `_settled_effects` emits no member message for a pass,
  only `turn.settled` with `passed is True` and `message_event_id is None`.
- Source actor membership, room identity/current authority, exact source event
  and sequence are checked. Cursor advancement and outbox insertion share one
  transaction. Admission captures the then-current installation, generation,
  subscription and immutable operator policy before waiting for the outbox
  lock; the commit can narrow that decision, never expand it.
- Operator config revision (including same-value/ABA rewrites) resets room
  baselines conservatively. Queued old-policy group events remain ineligible
  after restoration. This can drop a message concurrent with policy editing;
  it cannot backfill messages from a denied interval.
- Send and reconciliation recheck live room ACL, exact source durability,
  installation generation and consent. Group feeds require installation and
  generation even for legacy explicit ordinary-session scope. Unbound legacy
  feeds do not reveal group events. Replays and multiple workers are fenced by
  cursor compare-and-swap and generation-specific durable dedup.
- Hints contain opaque event IDs, kind and existing registration/expiry fields,
  never room IDs, session IDs or message text. The existing non-exported native
  service checks decrypted delivery, sealed room consent, generation, Android
  permission, master preferences and durable dedup without Flutter or Activity.
- A tap resolves through fresh authenticated event reconciliation, then the
  native group's authorised workspace `roomState`. It opens `BotRoomScreen`
  for that exact connection/profile/room and never encodes a room as a session
  or falls back to a private bot chat. Account mutation and newer-tap fences
  are rechecked after awaits.

## Reproducible local evidence

For the later **unfiltered** companion run on core `2527abef2e`, see the
[host applicability matrix](group-push-host-test-matrix.md). It records
233 passes, one existing opt-in skip, three legacy-fixture failures and 18
legacy-fixture setup errors. The focused results below do not imply a green
full suite or secondary-profile deployment support.

Run `flutter pub get --offline`, focused tests including `test/group_push_test.dart`,
and `flutter analyze --no-pub`. Use the paired core checkout read-only:

```
HERMES_AGENT_SOURCE=/absolute/read-only/core \
  python -m pytest -q server/mobile-push/tests/test_groups.py
```

`group_fixture_writer.py` writes only to the test's isolated HOME/HERMES_HOME
using public core persistence APIs; it never starts a gateway or inference. The
Python suite covers actual native SQLite source reads, activation cutoffs,
ordinary-owner denial, typed pass defaults, config ABA, a real outbox write lock,
source deletion before locked send, principal/profile fences and replay.

The committed `android/app/src/test/resources/group-push-hint.json` was captured
from that actual companion outbox. Regenerate it explicitly with
`GROUP_PUSH_HINT_ARTIFACT=/absolute/path/to/group-push-hint.json` on the source
suite. The real `MobilePushReceiverTest` consumes it through a recreated native
service and sealed-store reload, with no attached Flutter engine. It rebases
expiry, supplies a test AES key and controls connector `decrypted`; those are
fixture seams, **not physical AndroidKeystore, GMS or live transport evidence**.

Native gate: `:app:testDebugUnitTest --tests '*MobilePush*'`. Build the actual
APK as an additional compilation/packaging gate. The existing transport suite
exercises production TLS Web Push and independent subscriber decryption.

No live host was changed and no notification was sent to a real user. Physical
killed-process delivery, Doze/reboot/token-renewal acceptance and live authorised
room tap navigation still require an approved paired-server/device exercise.

### Local validation result

- Offline Flutter dependency resolution succeeded; no version/pubspec/CI edits.
- Focused Dart suites: **114 passed**, including group policy/widget/service and
  existing ordinary push/recovery/settings/room-conversation regressions.
- Focused companion Python suites: **205 passed**, no skips. This includes the
  seven real public-core source tests and the existing transport/security gates.
- Native `*MobilePush*` XML results: **52 tests, zero failures/errors/skips**.
- Flutter analysis: **No issues found**. Ruff and `git diff --check` passed.
- Actual debug APK built: `build/app/outputs/flutter-apk/app-debug.apk`,
  388974666 bytes, SHA-256
  `acf0f061f20b0d07c4b3381a85498907550e266703139cd86a39ea7b1b311104`.
  This is a local debug validation artifact, not a signed release/publication.
- All four new UI strings are populated in all **14** ARB locales; generated
  localizations were refreshed. Existing ICU/plugin migration/build warnings
  and one upstream Starlette/httpx deprecation warning remain.
