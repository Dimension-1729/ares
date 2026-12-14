# Discover

Discover lets you browse, search and install Hermes plugins, tools and skills directly from Ares. It lives in the sessions sidebar grid (where **Agents** previously sat; **Agents** remains in the sidebar Agents section header and under **More**), as a row in **More**, as a tab in **Capabilities**, in the command palette, and via `/discover` and `/catalog` deep links. Discover is hidden and disabled in parked-automotive builds (`!isParkedAutomotive`).

## Directories and privacy consent

Before Ares contacts any public directory—including `plugins.json` fallback on gateway HTTP 404/405/501, remote artwork/screenshots, or demo videos—Discover displays a one-time notice naming every external host it uses (`nextgen_discover_notice_accepted`). No direct external request is sent until you choose **Continue**. You can review, disable, or reset this preference at any time under **Settings → Security & Privacy**; declining or revoking consent immediately cancels/ignores in-flight external callbacks and prevents remote artwork/video loading.

Gateway-owned reads (`/api/skills`, `/api/skills/hub/*`, `/api/dashboard/plugins/catalog`, `plugins.manage`) communicate only with your connected Hermes gateway.

| Directory | Host | What it provides |
| --- | --- | --- |
| Official Hermes plugin catalogue | `hermes-agent.nousresearch.com` (redirects allowed only to `nousresearch.github.io`) and `nousresearch.github.io/hermes-agent/docs/api/plugins.json` | Curated official, verified and community plugins and tools, pinned to exact 40-character commit SHAs, with capability disclosures, docs links and GitHub-hosted artwork/screenshots. |
| ClawHub | `clawhub.ai` | Community skills with download counts (`sort=downloads`), newest additions (`sort=newest`), and keyword search. |
| browse.sh | `browse.sh` | Site-specific browser-automation skills with install counts, verification flags and screenshots. |
| Hermes Skills Hub | Connected Hermes gateway (`skills.manage` / `/api/skills/hub/*`) | Browsing, searching, previewing (`SKILL.md` & file manifest), updating and installing across Hermes's configured skill sources. |
| Artwork and screenshots | GitHub (`raw.githubusercontent.com` / `github.com`) and HTTPS hosts published by directories | Lazy-loaded raster images (PNG, JPEG, WebP and animated GIF), loaded only after directory consent. SVG URLs are skipped. |

### What the plugin catalogue does not publish today

The official Hermes plugin catalogue (`plugin-catalog.json` / `plugins.json`) does not publish popularity counts, publication dates or demo video URLs today:

- **Official and verified**: plugins and tools are headed honestly as *Official and verified* rather than *Popular*.
- **New since your last visit**: calculated locally by comparing the freshly fetched catalogue against the entry names stored in the previous cache snapshot for the current namespace. On a first run, this row is omitted.
- **Demo videos**: if an entry carries a streamable HTTPS `.mp4`, `.webm` or `.mov` URL, its detail view shows a **Play demo** control that streams the video only on user tap inside Ares in a locked-down HTML5 `<video controls playsinline>` WebView with JavaScript disabled, strict CSP, and navigation prevention (Android, iOS, macOS and Windows) or opens it externally on Linux. YouTube links open in your external browser.

## What is sent to public directories

Ares sends plain HTTPS `GET` requests carrying only `User-Agent: Ares`, `Accept: application/json`, and (for conditional plugin-catalogue refreshes) `If-None-Match` with the cached `ETag`. When you search, only your search query is sent. Ares never sends Hermes credentials, bearer tokens, custom gateway headers, client certificates, cookies, session identifiers, chat contents or device identifiers to any public directory.

## How installs work and where they go

All installs, toggles, updates and removals go through `DiscoverController`, `CapabilityAdmin`, and `DiscoverInstallRegistry` to the Hermes instance Ares is currently connected to — either your remote Hermes server or Local Hermes on the device.

- **Owner fencing & durable pending state**: every operation is bound to an immutable `DiscoverOwnerSnapshot` (connection ID, host, profile, auth/header/mTLS fingerprint) and `ConnectionMutationBarrier` epoch. Account/profile/header/reconnect changes abort pre-send mutations and close open confirmation modals cleanly. Pending, spawned, and uncertain-outcome installs are persisted per-owner in `DiscoverInstallRegistry` across route close/reopen so duplicates cannot be spawned until reconciled to a true terminal status.
- **Plugins and tools**: Ares pins the exact `repo#subdir` identifier and 40-character commit SHA (`DiscoverConfirmedPluginSource`), re-verifies against `plugins.catalog.lookup` / gateway catalogue drift and the `removed` kill-list immediately before dispatch, omits `catalog_name` when an exact identifier is confirmed so the server cannot drift subdirs, and reports `missing_env`, `missing_dependencies`, `load_error`, `disabledStillRunning`, and `restart_required` vs `gateway_reloaded` honestly without auto-restarting.
- **Skills**: Ares installs via `/api/skills/hub/install` (or `skills.manage`), mapping `clawhub/<slug>` for ClawHub skills, `browse-sh/<slug>` for browse.sh skills, or the hub identifier returned by Hermes, and polls `/api/actions/{name}/status` for async spawns.
- **Security scanning & caution guidance**: Hermes runs its security scanner before installing plugins or skills. Hard-blocked scans (`scan_blocked` / `5031`) display the server's scan findings. Because remote skill installs pass `--yes` without `--force`, `caution` scans display read-only host CLI guidance (`hermes skills install <identifier> --force`) rather than attempting an unsupported `--force` override.
- **Disconnected browsing**: when Hermes is not connected (and directory consent is accepted), browsing and searching public directories still work, while Install actions are disabled with an explanation.

## Personalisation and categories

- **For you**: shown only when the connected Hermes reports installed plugins or skills. Catalogue entries are scored locally by shared category, capability and keyword overlap with what you already have installed, and (when directory consent is accepted) top keywords query ClawHub for matching skills. Already-installed items are excluded. When no installs are known, the section is hidden.
- **Category chips**: fourteen chips (Browser, Writing, Design, Coding, Research, Data, Productivity, Media, Voice, Memory, Automation, Models, Messaging, Desktop) are assigned by one deterministic rule table over directory categories, tags, titles, descriptions and declared tool names.

## Limits and caching

- **Plugin catalogue**: cached in the app cache directory for 6 hours (with `If-None-Match` ETag `304 Not Modified`), capped at 16 MiB, parsed off the UI isolate via `compute()`, and scoped per namespace (`public` vs gateway owner namespace, never caching secret configs or credentials). Redirects are followed over HTTPS only to `hermes-agent.nousresearch.com` and `nousresearch.github.io`. When offline, a stale cached copy is reused with an *Offline copy* indicator (never on HTTP `401`/`403` permission denied).
- **Community directories**: HTTPS only, with response size caps, redirect caps, item limits and timeouts. A failure in one directory is isolated to its own section with a **Retry** action and does not blank the rest of Discover.
- **Tools**: tools ship as catalogue plugins and are classified as **Tools** when `category == 'tools'` or `capabilities.provides_tools` is non-empty, using the same pinned plugin installer without inventing a separate backend.
