# Live widgets

A Hermes agent shows an inline HTML widget by writing
`::preview{file="/abs/path.html"}` (or a fenced HTML preview block) in a
reply. Ares parses and sanitises the document and renders it live inside a
locked-down platform WebView (`SandboxWebView` in
`lib/core/render/sandbox_webview.dart`), falling back to extracted text
controls (`parseSandboxedHtml` in `lib/core/render/rich_blocks.dart`) or an
external browser tab (`openWidgetInBrowser`) where inline WebViews are
unavailable.

## What runs

1. `SandboxPreviewCard` (`lib/core/render/rich_transcript.dart`) displays the
   widget card and waits for the user to tap **Load widget** (or reads via
   `WidgetHtmlReader`).
2. `NgChatView._readWidgetHtml` (`lib/nextgen/ui/chat_view.dart`) reads the
   HTML via the files client's `readText` endpoint (ignoring binary results and
   marking truncated reads).
3. `readSandboxedPage` / `parseSandboxedPage` (`lib/core/render/rich_transcript.dart`)
   parses the HTML (off the UI thread via `compute` when larger than
   `sandboxInlineParseChars` = 8,192 chars) using `parseSandboxedHtml`, producing
   a `SandboxDocument` with both text fallback (`text`, `controls`) and
   sanitised WebView HTML (`renderHtml`).
4. `_WidgetPreview` renders `SandboxWebView` when `SandboxWebView.inlineSupported`
   is true (Android, iOS, macOS, and Windows outside `flutter test` / web).
   Inline views start at 160 px and resize smoothly between 40 px and
   `maxHeight` (1,200 px by default; `directiveFrameHeight` clamps directive
   heights between `minFrameHeight` = 120 and `maxFrameHeight` = 1,200).

Platforms:

- **Android, iOS, macOS**: `webview_flutter` 4.14.1 (`webview_flutter_android`
  4.14.1, `webview_flutter_wkwebview` 3.26.2; BSD-3-Clause).
- **Windows**: `webview_windows` 0.4.0 (WebView2, BSD-3-Clause), hosting the
  sanitised widget inside a sandboxed `<iframe>` (`hostWidgetHtml`).
- **Linux / Web / fallback**: `parseSandboxedHtml` text/control fallback, plus
  `openWidgetInBrowser` on Linux and when WebView2 is missing on Windows.

## The sandbox

### 1. Document sanitisation (`lib/core/render/rich_blocks.dart`)

- `_buildRenderHtml` inserts an explicit Content Security Policy `<meta>` as the
  first element of `<head>`:

  ```text
  default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline';
  img-src data:; font-src data:; connect-src 'none'; media-src data:;
  object-src 'none'; frame-src 'none'; base-uri 'none'; form-action 'none';
  manifest-src 'none'
  ```

- Removed tags: `<iframe>`, `<frame>`, `<frameset>`, `<object>`, `<embed>`,
  `<link>`, `<base>`, `<portal>`, `<script src=...>`, and `<meta>` tags other
  than `charset="utf-8"` or `name="viewport"`.
- Removed attributes: `on*` inline event handlers, `href`, `formaction`,
  `srcdoc`, `xlink:href`, `srcset`, `imagesrcset`, and any `src` / `poster` not
  starting with `data:`.
- `_sanitizeCss` strips `@import`, `expression(`, `-moz-binding`, `behavior`,
  non-`data:` `url(...)`, and `javascript:` references from inline styles.
- `frameWidgetHtml` injects the Flutter theme's CSS custom properties
  (`--foreground`, `--muted-foreground`, `--accent`, `--border`, `--card`,
  `color-scheme`) and `_widgetBridgeScript` before the widget's own styles so
  widget styles remain overridable.

### 2. WebView & host framing (`lib/core/render/sandbox_webview.dart`)

- **Android, iOS, macOS (`_SystemSandboxView`)**:
  - Loads via `WebViewController.loadHtmlString` (no app-origin file URL).
  - `NavigationDelegate.onNavigationRequest` allows only `data:` and `about:`
    URLs and returns `NavigationDecision.prevent` for all other schemes/hosts.
  - Inline views pass `gestureRecognizers: const {}` so vertical scroll gestures
    remain with the chat transcript; full-screen viewer mode (`fill: true`)
    claims gestures with `EagerGestureRecognizer`.
- **Windows (`_WindowsSandboxView`)**:
  - Initializes a single process-wide WebView2 user-data directory under
    `<ApplicationSupport>/webview2`.
  - Denies popups (`WebviewPopupWindowPolicy.deny`).
  - Wraps the framed document inside `hostWidgetHtml`, which places it inside an
    `<iframe sandbox="allow-scripts">` with `srcdoc` and enforces `_widgetCsp` on
    both the host page and inner document.

### 3. The bridge and intents (`lib/core/render/render_contract.dart`)

- The page communicates with Dart over the single JavaScript channel
  `widgetBridgeChannel` (`AresWidget`), or via `window.parent.postMessage` on
  Windows `hostWidgetHtml`.
- `_widgetBridgeScript` exposes `window.hermes.send(prompt)` and intercepts
  clicks on `[data-hermes-send]`, plus observes document height via
  `ResizeObserver`.
- `_readBridge` rejects non-strings and payloads over 20,000 characters, and
  extracts only numeric finite `height` and non-empty string `send`.
- A `Listener` around the WebView stamps `_lastTouch` (`_gestureWindow` =
  2 seconds, one prompt per touch).
- `SandboxPreviewCard._send` gates every prompt through `evaluateWidgetIntent`:
  - requires matching per-card `token` and `expectedOrigin` (`opaque://widget/<id>`);
  - requires `userGesture == true` (`no_gesture` otherwise);
  - rejects empty prompts (`invalid`) and prompts over `maxIntentLength` = 500
    chars (`too_long`);
  - enforces `intentThrottleMs` = 1,000 ms cooldown and single in-flight send
    (`throttled`);
  - delivers through `onIntent` (`undelivered` on missing handler or error).

## Third-party dependencies

- `webview_flutter` 4.14.1 (`webview_flutter_android`,
  `webview_flutter_wkwebview`, `webview_flutter_platform_interface`):
  BSD-3-Clause, Copyright 2013 The Flutter Authors.
- `webview_windows` 0.4.0: BSD-3-Clause, Copyright (c) 2021 Niklas Schulze
  (Windows CMake fetches Microsoft.Web.WebView2 1.0.1210.39 and
  Microsoft.Windows.ImplementationLibrary 1.0.220914.1 via `nuget.exe` pinned
  by SHA-256).
- Note: this codebase uses `webview_flutter` and `webview_windows` rather than
  `flutter_inappwebview`; the `OrderedSet` CocoaPod referenced by the earlier
  `feat/live-widgets` branch is not used or present in `pubspec.lock`,
  `ios/Podfile.lock`, or `macos/Podfile.lock`. See `NOTICE.md`.
