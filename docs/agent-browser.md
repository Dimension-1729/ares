# Agent browser

The in-app **Agent browser** lets Hermes open a live web page directly inside
Ares — beside the chat on wide screens, or in a collapsible sheet on phones —
and read, navigate, click, type, scroll and annotate it while you watch live
and can take over at any time.

It speaks the stock Hermes gateway `desktop_ui` preview contract with no server
patches or extra plugins. It is separate from the manual credential-free HTML
reader (`lib/core/preview/`); when the Agent browser is open for a chat, it
takes precedence for that session, and when it is closed the existing reader
path runs unchanged.

## How to try it

1. Open **Settings → Device → Agent browser** and switch **Agent browser** on
   (off by default), or let Hermes trigger the one-time in-chat consent card on
   its first `desktop_preview open` call.
2. In a NextGen chat, ask Hermes:
   > open example.com in the preview and click the first link
3. Watch the live page open next to (or over) the chat while Hermes reads and
   acts on it. Tap **Take over** at any time to interact yourself (for example
   to sign in or complete a 2FA check), then tap **Hand back** when ready.
4. You can also open the Agent browser manually from the chat toolbar (or the
   compact tools menu on narrow screens) to pre-sign-in before asking Hermes to
   continue.

## Wire contract mapping

Ares implements the stock Hermes gateway events and server-to-client requests:

| Wire frame | Direction | Behaviour in Ares |
| --- | --- | --- |
| `preview.open` `{url, label}` | Server → client event | Routes explicit gateway-host HTML paths (`.html`, `.htm`, `.xhtml` — POSIX `/…`, home-relative `~/…`, Windows `C:\…`, `file:///…` / `file://localhost/…`, and session-relative paths when the chat has a bound stored session) to the separate sandboxed **Local gateway HTML preview** pane without requiring Agent browser to be switched on. Web URLs (`http:`/`https:` only) continue through Agent browser validation: on Linux, shows a small notice with **Open in system browser**; if Agent browser is off, shows the one-time in-chat consent card; if on, opens/navigates the chat's live WebView. Parked-automotive builds ignore `preview.open`. |
| `preview.close` `{url}` | Server → client event | Closes the chat's Agent browser or local gateway HTML preview when `url` is empty or matches the currently open web URL / local HTML path. |
| `preview.read` `{session_id, start, count}` | Server → client request | Runs the injected reader in the owning chat's WebView and answers `{"value": "<json>"}` with `{kind, url, title, text, start, end, total_chars}` (capped at 24,000 characters per call). Allowed even while the user holds control. |
| `preview.act` `{session_id, action, ref, selector, text, key, submit, full, to, amount, max, allow_shortcut, vault}` | Server → client request | Dispatches `elements`, `click`, `hover`, `type`, `press`, `scroll`, `back`, `forward`, `reload`, `pin`, `hold`, `unpin` and `strobe`, answering `{"value": "<json>"}`. Mutating actions settle briefly and attach a fresh inventory delta (`added`, `changed`, `removed`, `rebound`, `same`). |
| `request.cancel` `{id}` | Server → client event | Withdraws any in-flight `preview.read` / `preview.act` request so no late answer is ever sent. |

### Dispatch precedence & timeouts

1. If the owning chat has an open Agent browser, it takes first refusal and
   answers asynchronously.
2. Otherwise, if the owning chat has a **Local gateway HTML preview** open,
   `preview.act` and `preview.read` answer honestly with
   `{"success": false, "error": "local_html_preview_unsupported", ...}` rather
   than faking interactive browser actions or claiming Agent browser is merely
   switched off.
3. Otherwise, the existing synchronous `PreviewPeers` HTML reader answers if
   the user explicitly shared a reader page. An operation that reader does not
   support (for example `click` or `vault`) stays a `-32601` error.
4. Otherwise, with no reader shared, if the owning chat has Agent browser
   switched off or runs on an
   unsupported platform (such as Linux), Ares answers a clear JSON error
   (`agent_browser_disabled` or `agent_browser_unsupported`) so Hermes stops
   retrying rather than waiting out the bridge timeout.
5. Otherwise (setting on, platform supported, no Agent browser open and no
   reader shared), Ares returns `-32601` (`No shared preview for this
   operation`), preserving existing behaviour.

To survive stock Hermes's 10-second first-action probe deadline (and 45-second
subsequent deadline), Ares enforces an 8-second internal script timeout on the
first answer for a session and a 30-second timeout afterwards, answering a JSON
`timeout` error instead of hanging.

## Foreground and visibility rule for actions

State-changing `preview.act` requests (everything except read-only `elements`
and `preview.read`) are allowed **only while the owning chat view is mounted on
the current route and Ares is in the foreground**:

- **Wide windows (≥ 850 px):** the Agent browser sits in a side pane beside the
  chat; actions run while the chat route is active and Ares is foreground.
- **Narrow screens (< 850 px / phones):** the Agent browser opens as a
  full-height sheet with a collapse handle. Collapsing it parks the WebView in
  an `Offstage` layer and shows a persistent **Agent browser** chip above the
  composer so Hermes can keep working while you watch the chat. Leaving the
  chat route or backgrounding Ares (`paused` / `hidden` / `detached`) refuses
  actions with `{"success": false, "error": "app_backgrounded", ...}`.

## Local gateway HTML previews

When Hermes calls `desktop_preview(action="open", url=...)` with an HTML file on
the Hermes host (such as `/path/to/template.html`, `~/reports/out.html`,
`C:\work\page.html`, `file:///path/to/template.html`, or a session-relative
path like `./template.html` when the chat is bound to a stored session), Ares
opens a dedicated **sandboxed HTML preview pane** (beside the chat on wide
windows ≥ 850 px, or a collapsible sheet with a chip on narrow screens):

- **Authenticated host fetch, never phone-local:** Ares downloads the file from
  the owning gateway's stock `/api/fs/download` endpoint scoped to the captured
  connection, profile and stored `session_id`, preserving exact path characters
  (including literal `%20`/`%25` in raw paths) and streaming under a strict
  256 KiB byte cap. No backend patches or companion services are required, and
  chat history is never scanned or downloaded eagerly.
- **No Agent browser toggle required:** Because the document renders in Ares's
  existing credential-free HTML sandbox (`DocumentFilePreview` /
  `SandboxHtmlDocumentView`) with no live browsing, no network access and no
  agent automation, viewing it does not require turning on **Agent browser**.
  Parked-automotive builds still suppress `preview.open`.
- **Sandbox and script boundaries:** Self-contained HTML templates with inline
  CSS, inline JavaScript, SVG and `data:` images render visually inside the
  sandboxed WebView (`default-src 'none'; style-src 'unsafe-inline';
  script-src 'unsafe-inline'; img-src data:; connect-src 'none';
  frame-src 'none'`), with external `<script src>`, `<iframe>`, external URLs
  and inline `on*` attributes stripped and no gateway/credential/chat bridge.
  On platforms without an inline WebView (such as Linux), Ares falls back to
  sanitised text, raw **Source**, and **Open in browser** (which opens a
  standalone sandboxed frame).
- **Honest distinction from Agent browser:** The live Agent browser WebView
  still strictly enforces `http:`/`https:` URLs only and never loads `file://`
  or arbitrary host paths. `javascript:`, `data:`, `intent:` and other custom
  schemes are never reinterpreted as filenames. While a local HTML preview is
  open, `preview.act` and `preview.read` return
  `local_html_preview_unsupported` rather than faking interactive actions.
- **Refresh, errors and lifecycle fences:** Re-sending `preview.open` for a
  regenerated same-path template or tapping **Reload** re-fetches fresh bytes.
  Denied (401/403), missing (404), oversize (> 256 KiB), unreadable/binary and
  network errors surface retryable localised messages. Active downloads are
  cancelled and fenced across close (matching target or empty `url`), target
  replacement, disposal, session/runtime rebinding (including A→B→A) and
  account mutations.

## Safety model

- **Explicit takeover:** touching or clicking the page while Hermes is driving
  is absorbed with a brief *"Take over to interact"* hint and never silently
  steals control. When you tap **Take over**, state-changing actions are
  refused with `user_control` (reads and `elements` continue to work) until you
  tap **Hand back**.
- **Secret fields are never read or filled by the agent:** inputs with
  `type="password"` or `autocomplete` tokens `current-password`,
  `new-password`, `one-time-code`, `cc-number`, `cc-csc` or `cc-exp*` are
  reported in the inventory as `{"value": null, "secret": true}` and `type`
  into them is refused with `secret_field`. The internal `vault` operation is
  refused with `vault_unsupported` in v1; the user enters credentials directly
  after taking over.
- **Activity log hygiene:** the bounded per-chat activity log records the
  action verb and short target ref/label, never typed text.
- **Web URLs only:** only `http:` and `https:` top-level URLs with a host are
  accepted. `file:`, `javascript:`, `data:`, `intent:`, custom schemes and
  local file paths are refused on open and blocked in the WebView navigation
  delegate.
- **Isolation:** the page receives no Ares bridge object, no JavaScript
  channels, no app credentials or gateway handles, and no file/universal-access
  flags. Annotate mode uses the same pull-only `runJavaScriptReturningResult`
  boundary (`drain()`), ignores all messages while Annotate is off, accepts
  only the fixed `pick-element`, `pick-area`, and `end` shapes, caps pins at
  20, and never lets page script trigger **Add to chat** or send a turn. It
  uses the platform WebView's own storage, which can be wiped from
  **Settings → Device → Agent browser → Clear browsing data**.
- **Annotate mode & secret redaction:** while Annotate mode is on (only while
  the owning chat view is mounted and Ares is in the foreground), tapping an
  element or dragging a box adds a numbered pin (up to 20) recording the CSS
  selector, tag, bounded visible text, bounded redacted HTML, bounding box,
  recorded page URL/origin, and Hermes Desktop's 27 computed styles. Values of
  detected password, hidden, OTP, card, `data-secret`, and secret-named fields
  or attributes are redacted to `[redacted]` on a clone in the page and
  re-checked with a bounded linear scanner in Dart. On Windows WebView2, region
  screenshots fail closed (and report the omission in the pin and prompt)
  whenever the padded capture rectangle overlaps a detected visible sensitive
  control, an embedded surface (`<iframe>`, `<frame>`, `<embed>`, `<object>`), a
  custom element, or a shadow DOM host/tree, or when page zoom, visual viewport
  scaling/offset, or paint readiness is ambiguous. This is best-effort
  heuristic and structural protection, not blanket leak prevention: arbitrary
  plaintext secrets rendered in ordinary text nodes, unlabelled inputs, images,
  or `<canvas>` cannot be detected automatically and must be reviewed by the
  user before sending. Pin markers are synced only into pages matching the pin's
  recorded `http:`/`https:` origin (never across origins, and invalid/opaque
  origins fail closed). **Add to chat** freezes annotation, re-validates live
  composer draft count and byte caps before commit, stages the Desktop-format
  prompt (preserving per-pin page attribution) and `Comment_<N>.png` crops into
  the composer, and exits Annotate mode without submitting the turn.
- **Popups, downloads & permissions:** popups/new windows are denied, external
  apps are never auto-launched, and page permission requests (camera,
  microphone, geolocation) are unconditionally denied.
- **Wire fences:** only the chat whose active `runtimeId` matches `session_id`
  answers; replayed state-changing requests are refused
  (`replayed_not_executed`); every `await` re-checks that the request is still
  open on the same socket generation and the same runtime session, so a late
  future can never answer onto a replacement socket or session.
- **A page that navigates mid-request is answered, not dropped:** the old
  page's inventory is never passed on; Hermes gets `page_navigated` (or the
  completed action with a note) and is told to call `elements` again.

## Platform matrix

| Platform | Engine | Status | Annotate region screenshot |
| --- | --- | --- | --- |
| Android | `webview_flutter` (Android WebView) | Supported (Google Play build compatible; hidden in parked-automotive builds) | Degrades honestly to selector + text + box + styles (`webview_flutter` 4.x PlatformView has no region snapshot API) |
| iOS | `webview_flutter` (WKWebView) | Supported (respects existing ATS configuration; blocked `http:` loads surface the WebView error) | Degrades honestly to selector + text + box + styles |
| macOS | `webview_flutter` (WKWebView) | Supported (`com.apple.security.network.client` present in Debug and Release entitlements) | Degrades honestly to selector + text + box + styles |
| Windows | `webview_windows` (WebView2) | Supported | Supported (cropped PNG captured from Texture-backed WebView2, skipped for secret regions) |
| Linux | None | Unsupported — Settings shows *"Not available on Linux"*, `preview.open` shows a notice with **Open in system browser**, and `preview.act`/`preview.read` answer `agent_browser_unsupported`. | Hidden (no WebView) |

## Current limits

- **Single tab per chat:** v1 hosts one live page per chat.
- **No cross-origin iframe access:** the injected script runs in the top-level
  document only and cannot inspect or act inside cross-origin `<iframe>`s.
- **JS injection, not CDP:** clicks, hovers and keystrokes are dispatched via
  DOM/pointer/mouse/keyboard events rather than Chromium DevTools Protocol
  trusted OS input. Some sites that require `event.isTrusted === true` or
  block embedded WebViews (such as certain OAuth providers or anti-bot gates)
  will require the user to tap **Take over** or use **Open in system browser**.
- **No automatic vault fill:** `vault` requests are refused in v1 so secrets
  remain strictly user-entered.
