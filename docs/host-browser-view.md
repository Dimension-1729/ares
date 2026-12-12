# Host browser view

**More → Host browser** shows a live picture of the browser Hermes drives on its own computer, and lets you tap, scroll and type in it when you switch **Control** on.

It is the companion of the [Agent browser](agent-browser.md): that one is a page inside Ares on your device; this one is the browser on the Hermes host, which keeps working when Ares is closed (cron jobs, background runs).

| | Agent browser | Host browser view |
|---|---|---|
| Where the page runs | In Ares, on your device | On the Hermes computer |
| What you see | The real page | A picture refreshed about once a second |
| Logins and IP address | Your device's | The host's |
| Works while Ares is closed | No | Yes (you watch when you open Ares) |
| Server setup | None | The `ares_browser_view` plugin (below) |

## Pointer precision and trackpad (5.3.1 / plugin 1.0.1)

With **Control** enabled, the trackpad below the picture moves a visible local cursor. Drag to position it, then tap the pad or use **Click**. Movement alone sends no browser action. Direct taps and the trackpad share the same zoom/pan coordinate transform. Cancelling a gesture, multiple fingers and leaving the owner/tab do not send a delayed click.

The tap fix requires the updated `ares_browser_view` plugin. The former compatibility fallback clicked an element's centre, which was wrong for canvases and other large elements. The new fallback preserves the actual CSS point. Native coordinate input remains preferred; old Camofox compatibility events are not a substitute for every native pointer capability. Frame points that cannot be reached precisely are refused rather than redirected to the frame centre.

Install the plugin from this APK's pinned revision. For an already installed older copy, use the server's existing plugin management and scan/consent workflow to replace it, then reload/restart only if requested. No scan is bypassed, browser login/data is not migrated or deleted, and this does not create a takeover lease against the agent's own concurrent actions.

The core fix was checked in a task-owned real Camofox instance: a requested `(80, 90)` reached `(340, 160)` before the fix and `(80, 90)` afterwards. Gesture/zoom, cancellation and 320px/2x-text regressions are covered separately. Interaction score: **8/10 before native-device smoke**; remaining checks are device hit-target/latency and the final signed build, not simulated success.

## What you need

- Ares connected to a Hermes server through its dashboard (the usual Ares connection).
- On that server: a **Camofox** browser (`CAMOFOX_URL` set, the Hermes `camofox` plugin), which is the browser the `browser_*` tools drive.
- On that server: the **`ares_browser_view`** plugin from this repository.

Hermes servers that use another browser backend (local Chromium over CDP, Browserbase, Browser Use cloud) are not supported yet; the page says that no browser is configured. On Linux hosts with Bot Desktop, **Agents → Screen** already shows the whole screen, browser included.

## Set up the server

### From Ares

Open **More → Host browser** (or **Settings → Chat → Set up on the server**). When the server has no plugin, tap **Install on this server** and confirm.

- Ares asks the connected Hermes to run its own plugin installer (`plugins.manage` → `install`) for `rusty4444/ares#hermes_plugins/ares_browser_view`, pinned to the exact commit this build of Ares was tested with, and to enable it. Hermes clones the repository, scans the plugin and refuses it if the scan blocks it; Ares shows the reason.
- A current Hermes mounts the plugin at once and the page shows the browser.
- An older Hermes loads plugin pages only when it starts. Ares then says **Installed. Restart to finish** with an **Open Host** button: restart the gateway there (it asks first, and a restart interrupts running chats), then come back and tap **Try again**. If the dashboard runs as its own service, restart that service on the server.
- A Hermes too old to have `plugins.manage` refuses the request; use the manual steps below.

The same install, and the Camofox plugin, are also on **More → Server plugins** ([details](server-plugins.md)).

### By hand

1. Copy the plugin into the Hermes plugins folder of the profile you use:

   ```sh
   git clone https://github.com/rusty4444/ares.git
   mkdir -p ~/.hermes/plugins
   cp -R ares/hermes_plugins/ares_browser_view ~/.hermes/plugins/ares_browser_view
   ```

   For another profile use that profile's home, e.g. `~/.hermes/profiles/work/plugins/ares_browser_view`.

2. Enable it:

   ```sh
   hermes plugins enable ares_browser_view
   ```

   or add it to `~/.hermes/config.yaml`:

   ```yaml
   plugins:
     enabled:
       - ares_browser_view
   ```

3. Restart the dashboard (or the service that runs it), then reopen **More → Host browser** in Ares.

Check it from the server (with a signed-in dashboard session, or on a loopback dashboard):

```sh
curl -s http://127.0.0.1:9119/api/plugins/ares_browser_view/status
```

`{"engine": "camofox", "configured": true, "reachable": true, ...}` means Ares can show the browser. `404` means the plugin is not mounted (not enabled, or the dashboard was not restarted).

## Using it

- The page lists what the profile's browser has open. Ask Hermes to open a page with its browser tools and it appears within a few seconds.
- **Watching** is the default: nothing you do on the picture reaches the browser.
- **Control** on: a tap clicks, a vertical drag (or the mouse wheel) scrolls, and the panel under the picture has an address bar, a text box that types into whatever has focus in the page, Back / Forward / Reload and a few keys (Enter, Tab, Escape, Backspace, arrows).
- Ares stops asking for pictures when the page is covered, the app is in the background or you leave the page. An unchanged page costs a few bytes per check.

## In a chat

While Hermes uses its browser in a chat you have open, a **Host browser** row appears in the bar above the message box, beside the goal and subagent rows, with the last thing Hermes did. Tap it and the live view slides up over the chat; swipe it down to go back.

- The row shows after a `browser_*` tool starts in that chat (not `browser_exec` or `browser_vault`, which drive a different browser), and only when the server has the plugin and its browser is reachable. Ares asks the server once per connection; a "no" is asked again after a minute.
- It stays until your next message, so you can look at where Hermes ended up.
- **Settings → Chat → Show the host browser in chats** turns it off (on by default). Off, Ares asks the server nothing.
- Opening a chat that was already mid-turn does not show the row until the next browser step.

## How it works

```
Ares  ── GET  /api/plugins/ares_browser_view/status ─────────▶ dashboard (its own sign-in)
      ── GET  …/tabs                                            └─ plugin router ─▶ Camofox REST (CAMOFOX_URL)
      ── GET  …/tabs/<id>/frame?owner=…&w=…  (ETag → 304)            GET /tabs, /tabs/<id>/screenshot
      ── POST …/tabs/<id>/input  {type, x, y, text, key, dy, url}    POST /tabs/<id>/click|type|press|scroll|navigate|back|forward|refresh
```

- `hermes_plugins/ares_browser_view/dashboard/plugin_api.py` is a FastAPI router the Hermes dashboard mounts at `/api/plugins/ares_browser_view/` for an enabled plugin, behind the dashboard's authentication and profile scope. It adds no tools and changes nothing for the model.
- Frames are Camofox screenshots (PNG), shrunk to a JPEG of the width Ares asks for when Pillow is available on the server. Nothing is written to disk. The `ETag` is a hash of the screenshot, so an unchanged page answers `304`.
- Pointer positions travel as fractions of the picture; the plugin reads the page's viewport size and converts.
- Ares side: `lib/core/services/browser_view_dashboard_transport.dart` (a closed transport: typed requests only) and `lib/nextgen/ui/host_browser_page.dart`.

## Safety

- **The dashboard's sign-in is the gate.** Whoever can use the Hermes dashboard can already ask Hermes to drive this browser; the plugin gives the same person a direct view of it. It is not reachable without dashboard access.
- **No browser user can be named by the client.** Ares sends back an opaque `owner` token from `/tabs`; the plugin maps it to the profile's own Camofox identity (the same derivation as the `camofox` plugin, or `CAMOFOX_USER_ID`). There is no route for JavaScript evaluation, cookies, closing tabs or reading other users' sessions.
- **Only web addresses.** The address bar opens `http` and `https` only; `file:`, `javascript:`, `data:` and the like are refused by the plugin.
- **Keys are a fixed list**; typed text is capped per call.
- **Watch-only by default.** Camofox has no takeover lease, so with Control on your input can interleave with Hermes' own actions on the same page. Use it to help (sign in, solve a CAPTCHA, dismiss a dialog), then switch it off.
- **Pictures show what the page shows**, including anything sensitive on screen. They travel over your dashboard connection (use HTTPS or a private network, as for everything else in Ares) and are kept only in memory while the page is open.

## Limits

- Camofox only, and only the profile's own browser identity. Cron jobs that run with `browser.camofox.durable_agent_identity` have browsers of their own and are not listed.
- A picture, not a video: about one frame a second at best, slower over a slow link. There is no audio.
- A tap clicks the element under it (its centre, on Camofox builds that click by selector), so precise positions inside a canvas, a map or an embedded frame are not reproduced.
- Text goes to the element that has focus in the page: tap the field first.
- Verified against camofox-browser 1.10 on macOS with the plugin's router and a throwaway browser profile; the Ares page is covered by widget tests with a fake server. End-to-end through a real dashboard on a phone is a manual check.

## Tests

```sh
flutter test test/host_browser_transport_test.dart test/host_browser_page_test.dart
~/.hermes/hermes-agent/venv/bin/python -m unittest python_tests/test_ares_browser_view_plugin.py
```
