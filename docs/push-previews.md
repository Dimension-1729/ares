# Message previews in push notifications

Status: implemented for Ares 5.4.0 on Android (issue #260). **On by default; the lock-screen switch is off by default.**
The API-only half is a proposal only; see the last section.

Ares has two optional server-push paths. Both go back to activity-only when the user
switches previews off, and this is an extension of those paths, not a third push
system:

| Path | Server side | Phone side |
|---|---|---|
| Companion | `server/mobile-push/` (this repo) | `MobilePushService`, `MobilePushBridge.kt` |
| Connector | Nous's `hermes-mobile-app-connector` + `server/ares-push-relay/` | `ConnectorPush` (Dart + Kotlin) |

## What the user controls

Settings → Notifications → Server push (Android, remote connections):

| Switch | Default | Stored in | Effect |
|---|---|---|---|
| Show message previews in notifications | on | `hermes_notification_prefs` → `pushPreviews` | Off: generic "new activity" text only. On: up to 240 characters of a finished reply. |
| Show previews on the lock screen | off | `hermes_notification_prefs` → `pushPreviewsLockScreen` | Only effective while previews are on. Off: Android `VISIBILITY_PRIVATE` with a redacted public version (the lock screen shows "new activity" only). On: `VISIBILITY_PUBLIC`. |

Both live in the device's existing notification-preferences JSON, so the
headless Android receivers read the same values as the Flutter UI. Each key is
written only when it differs from its default (`pushPreviews: false`,
`pushPreviewsLockScreen: true`), so an untouched install stores exactly what it
stored before.

The subtitle under each switch changes with the switch, so the app never says
"activity only" while text is included, or the reverse.

The previews switch can only be turned **on** when this connection has server
push that can carry a preview:

* the connector is paired with this connection (the connector always seals a
  preview), or
* the companion is enabled for this connection and its `capabilities` response
  advertises `previews` (below).

Otherwise the switch is disabled and a short note says previews need paired
server push from a server that supports them. Turning either switch **off** is
always allowed, and also takes down already visible server-push notifications.

iOS, macOS and desktop have no server-push path in Ares, so the switches are
Android-only.

## Who can read what

### Companion path (`server/mobile-push`)

The companion delivers standard Web Push (RFC 8291 `aes128gcm`, VAPID RFC 8292)
straight to the phone's push endpoint. The payload is encrypted to the
subscription key that the phone's UnifiedPush connector generated and
registered (`keys.p256dh`, `keys.auth`). The preview rides **inside** that
encrypted hint; there is no second encryption layer, because none is needed:

* **Hermes server / companion operator:** can read the preview (it produced the
  reply).
* **Push service / distributor (Google FCM via the embedded distributor, ntfy,
  …):** sees only ciphertext, size and timing.
* **This phone:** decrypts it (the UnifiedPush connector holds the private key).
* **Nobody else.** Other installations of the same user only get text if they
  opted in themselves; the choice is per installation and per generation.

Payload (plaintext of the encrypted Web Push message):

```json
{"schema":1,"event_id":"opaque","kind":"turn_done","generation":7,
 "registration_nonce":"client-nonce","expires_at":1800003600,
 "preview":"Done: all 18 tests pass."}
```

* `preview` is present only when **all** hold: the installation opted in at
  this exact generation, the event is `turn_done` (finished reply), and the
  turn's reply text was captured. Errors, questions, approvals and group events
  never carry text.
* Bounded on the server to 240 Unicode code points: control and format
  characters (including bidi overrides) removed, whitespace collapsed, an
  ellipsis when clipped. Worst case stays well under the 4096-byte record.
* The phone accepts it only as plain text of at most 240 code points, strips
  control/format characters again, and only when its own previews switch is on.
  Otherwise it shows the same generic notice as before.
* **Stable message id:** `event_id` (unchanged; durable native dedup window).
* **Conversation target:** deliberately **not** in the hint. A tap still
  resolves the session only through the authenticated `GET /events` feed
  (unchanged), so a preview can never redirect navigation.
* **Dedup key:** unchanged `["turn_done", session_id, turn_id]`. Interactive
  replies and scheduled/background (cron) turns end through the same
  `on_session_end` hook, so they share one policy; a duplicate hook call queues
  nothing new.

Capability flag (`GET /api/plugins/mobile-push/capabilities`):

```json
"previews": {"schema": 1, "max_chars": 240, "kinds": ["turn_done"]}
```

Old servers omit it: the client never calls the new endpoint and shows the
"needs a server update" note. Old clients never opt in, so a new server sends
them exactly the hints it sent before.

Opt-in (authenticated, same profile/principal rules as every other route):

```
POST /api/plugins/mobile-push/registrations/{installation_id}/previews
{"generation": 7, "previews": true}  ->  {"generation": 7, "previews": true}
```

* Must match the active generation (409 otherwise) and the owning principal
  (404 otherwise). Turning on needs an enabled, admitted policy (503/403);
  turning off works even after the operator disabled push.
* Opting out also strips `preview` from hints already queued in the outbox.

Server capture: the companion registers `post_llm_call`, which carries the
turn's `assistant_response`. While at least one active registration has
previews on, it keeps the bounded text in a 64-entry, memory-only map keyed by
`(session_id, turn_id)`. `on_session_end` always removes the entry (also for
interrupted turns). If none of the installations targeted by an event opted in,
the text is dropped before the durable inbox/outbox write. When it is queued,
it can sit briefly in the hook inbox (while a send holds the outbox lock; removed
once drained, bounded by the event TTL) and then only in opted-in installations'
outbox rows, erased (`payload=''`) once sent, exhausted or revoked. The `events`
table never stores it. It is never logged (the worker logs fixed
strings only) and never returned by `GET /events`.

### Connector path (Nous connector + Ares relay)

The connector seals each preview with AES-256-GCM using a per-pairing preview
key that only the phone holds (wrapped by an Android Keystore key, AAD
`hermes-preview-v1:<install_id>`). The relay forwards the sealed envelope and
cannot read it. That is unchanged and outside this repository. What changed is
on the phone: the text is shown only when the previews switch is on. Otherwise
the phone still opens the envelope **for routing only** (session id, profile)
and posts the generic "New activity" notice. Before 5.4.0 this path always
showed the text; it still does by default, and now follows the switch.

## Key rotation, revocation and logout

* **Companion rotation:** every endpoint change, recovery or renewal creates a
  new server generation, which starts with previews off. The client re-applies
  the user's choice once that generation is active. Subscription keys come from
  the UnifiedPush connector and rotate with the endpoint.
* **Companion disable / account edit / removal:** native consent, endpoint
  keys, queued hints, taps and visible notifications are cleared before the
  authenticated DELETE (unchanged). The server revocation sets `previews=0`
  and deletes queued hints. Previews are never stored on the phone, so there is
  nothing else to clear.
* **Connector unpair:** clears the wrapped preview key and visible
  notifications (unchanged).
* The two switches are device preferences, not credentials. They stay as set,
  and apply again only after a new opt-in/pairing that also supports previews.

## Tap routing and reconciliation

Unchanged, cold and warm: the companion tap carries only locally issued
authority and resolves the chat from the authenticated event feed. The
connector tap carries the session id from the sealed envelope. Both open the
saved chat and load it from the server. Notifications are not a chat store; the
preview text never reaches Dart, app state, logs or the diagnostics/recent
notifications list.

## Acceptance coverage

| Check | Where |
|---|---|
| Default (previews on, lock screen off), switching off, payload unchanged while off | `server/mobile-push/tests/test_previews.py`, `test/push_previews_test.dart`, `PushPreviewTest.kt` |
| On: bounded text, completed replies only | `test_previews.py`, `PushPreviewTest.kt` |
| Lock screen PRIVATE + redacted public vs PUBLIC | `PushPreviewTest.kt` |
| Duplicate turn end → one hint | `test_previews.py` |
| Opt-out strips queued text; per-installation choice | `test_previews.py` |
| New generation / revocation resets | `test_previews.py` |
| Old server → no call, update note | `test/push_previews_test.dart` |
| Settings on/off, persistence, wording, 320 px at 2× text | `test/push_previews_test.dart` |
| Tap routing, disconnected device, denied permission | existing mobile-push suites (unchanged paths) |

Not verified here: real device delivery through a distributor, the Kotlin
tests themselves (Gradle not run in this lane), and a live Hermes host.

## API-only connections (proposed, not implemented)

API-only connections have no dashboard login, and the companion authenticates
**only** through the dashboard session (`request.state.session`). There is no
agreed public server contract for registering push from an API key, so nothing
was built. In particular, no bearer-key fallback was added to the companion.
A proposed contract for the server maintainers:

1. **Registration auth:** a dedicated, revocable *push installation token*
   minted by the gateway for an authenticated API principal (never the raw API
   key), scoped to `push:register` for one profile, short-lived for enrolment.
2. **Scope:** the server, not the client, decides which conversations the
   installation may receive (the same `authorized` mode the companion already
   uses). The token carries no session list.
3. **Keys:** the device registers its Web Push subscription (`p256dh`, `auth`)
   exactly as today. Previews ride in the RFC 8291 payload. Rotation =
   re-registration with a fresh nonce and a strictly higher revision
   (existing fence).
4. **Revocation:** `DELETE` with the installation token. The operator can list
   and revoke installations per principal. Rotating or deleting the API key
   revokes every installation minted from it.
5. **Capability:** advertised by the gateway (e.g. `push.api_only: 1`) so
   clients never guess.

Until a server ships such an interface, API-only connections keep local
notifications only.
