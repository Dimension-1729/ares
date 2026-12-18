# Ares privacy policy

**Effective: 13 December 2026 (Ares 5.3.1)**

Ares (formerly Hermes Android) is a free, open-source client for a Hermes Agent server chosen by you or your organisation across Android, iOS, macOS, Windows and Linux. The app developer does not operate your server and does not receive your chats by default.

For privacy questions or requests, email <sam@samrusselltech.net> or open an issue at <https://github.com/rusty4444/ares/issues>. Do not post passwords, access tokens, private chats or other sensitive material in a public issue.

## Information stored on your device

Ares stores the settings and connection details needed to provide the app, including gateway addresses, usernames, SSH host key trust records, display preferences, chat drafts and cached files. Passwords, tokens and private keys are stored using platform-provided secure storage (such as Android Keystore, Apple Keychain on iOS and macOS, or OS credential storage on Windows and Linux) where the platform supports it. Configuration backups can contain sensitive connection material and are encrypted with the passphrase you choose.

When client-direct speech features are used, gateway-supplied speech provider credentials may be held temporarily in client memory only; they are not written to disk or logged, and the in-memory cache is cleared when the app is backgrounded, when the connection changes, or on sign-out.

When you use the verified SSH dialog (for the verified SSH terminal, in-app SSH server maintenance or the optional managed-server installer), the SSH password you enter is used in memory for the requested operation and is not saved to device storage or borrowed from gateway credentials. The SSH connection handler drops its local password reference once supplied for authentication; this is not a guarantee that all Dart or library memory copies are zeroised in RAM. In-app SSH server maintenance and the optional managed-server installer store a non-secret local action ledger in app preferences (`SharedPreferences`) recording the target SSH host, port, username and pinned host-key fingerprint, action ID, operation, state, uncertainty flag and (for maintenance) release/payload hashes—never passwords, private keys or bearer tokens. The maintenance ledger is removed after a verified terminal action renewal or when local app data is cleared.

If you opt into the Free Models public catalogue monitor, Ares also stores your catalogue-consent flag, active connection scope key, cached public-catalogue baselines and bounded notification-dispatch IDs in local app preferences (`SharedPreferences`), scoped per connection and profile.

You can remove local app data by clearing the app's storage or uninstalling it. Removing the app does not delete data held by your Hermes server, peer gateways, Cloud providers, third-party speech or live-voice providers, or any public catalogue or Tailnet control service you chose to contact.

## Information sent to your Hermes server

When you use Ares, the app sends your chosen Hermes server the information needed to perform your requests. This can include:

- prompts, chat content, session identifiers and recent conversation or delegation context used to seed live or delegated sessions;
- photos, audio, video, documents and other files you attach or download, including user-initiated desktop screen or window captures (which become an attachment draft and are not auto-sent);
- microphone audio when you explicitly use dictation or voice features;
- authentication details, SSH connection details and client certificates needed to connect;
- optional in-window presence metadata (runtime session IDs, recent-input age and alert eligibility) when enabled and acknowledged—no keystroke contents or other applications' input are collected;
- model, approval, scheduled-job, project, memory, Kanban and settings actions you choose;
- peer Hermes gateway requests when you explicitly configure cross-machine rooms or bot relays: Ares opens isolated, short-lived connections to your chosen peer gateways (over `https://`, or `http://` on loopback only) using only each peer's own saved credentials and custom headers, without copying tokens across hosts;
- Hermes Cloud machine actions routed through your connected gateway's `/api/cloud/*` endpoints (listing, refresh, start and agent-token minting). When you choose to connect to a running Cloud machine, Ares stores the minted machine-scoped bearer token isolated under that machine's validated dashboard URL (`https://`, or `http://` on loopback only) without copying custom gateway headers or tokens across hosts.

Ares supports both HTTPS and user-selected HTTP endpoints; transport encryption depends on the endpoint you configure. The server operator (and, for Cloud machines or peer gateways, the relevant operator or Cloud service provider) controls server retention, logging, model providers and onward disclosures. Ares does not select or operate those model providers for you. Review your server and provider privacy arrangements.

## Shared inline bot turns (opt-in)

By default, inline bot turns run in local/text-only mode. When connected to a compatible Hermes server, you can explicitly opt into server-shared inline bot turns in **Bot context & sync** by granting consent and selecting a target bot allowlist.

When server-shared mode is enabled, your connected Hermes server copies attributed public user and assistant conversation history from the source session, together with eligible uploaded attachments (images and UTF-8 text, Markdown, CSV or JSON documents within server limits), into the allowlisted target bot/model contexts, and synchronises server-owned job status and child-session links across your devices connected to that server. Those target bots/models may send forwarded history and eligible attachment content onward to the model providers configured on your server. Editing the target allowlist requires fresh confirmation. You can disable server-shared mode or switch back to local/text-only mode in **Bot context & sync** at any time; disabling stops future server-shared turns but does not delete history already copied on your server or sent to onward model providers.

## Free-models public catalogue monitor (opt-in)

Until you accept the public-catalogue consent (`hermes_free_models_monitor.catalog_consent`) in the Free Models screen or by turning on a free-model notification category, Ares makes no requests to public model-catalogue hosts.

Once you opt in, Ares reads configured providers and model assignments from your connected Hermes gateway and sends direct, unauthenticated HTTPS `GET` requests—only for supported providers configured on that gateway—to:

- `openrouter.ai` (OpenRouter);
- `inference-api.nousresearch.com` (Nous Research);
- `ai-gateway.vercel.sh` (Vercel AI Gateway); and
- `api.kilo.ai` (Kilo Gateway).

Only ordinary connection metadata (`User-Agent: Ares-FreeModelsMonitor/1.0`, `Accept: application/json` and your IP address) is sent to those allowlisted hosts. Ares does not send Hermes credentials, bearer tokens, custom gateway headers, client certificates, cookies, session identifiers or chat contents to them. Opening a provider's pricing page from the app opens that external link in your browser.

If both catalogue consent and at least one free-model notification preference (new free models or assigned free model unavailable, with app notifications enabled) are turned on, Ares schedules periodic background polling to refresh those public catalogues and post local notifications: via Android `JobScheduler` (persisted across device reboots; disabled in parked Automotive builds), via iOS `BGAppRefreshTask`, and via an in-app timer while open on desktop. Turning off free-model notifications (or disabling app notifications) cancels scheduled background polling and clears the cached baseline for the active scope; clearing local app storage resets the stored catalogue-consent flag.

## Voice, speech providers and WebRTC live conversation

Depending on how your Hermes gateway is configured, Ares supports:

- **Client-direct speech transcription and synthesis:** audio recordings and text may be sent directly from your device to a gateway-configured speech provider (such as OpenAI, xAI, ElevenLabs or another configured endpoint) rather than only to your Hermes server.
- **Live voice via WebRTC:** microphone media tracks, WebRTC session/SDP connection metadata and optional recent conversation or delegation context are transmitted through your gateway and WebRTC session to the configured live-voice provider.

The app developer does not operate those third-party speech or live-voice providers. Their own privacy policies and retention practices apply to data you send through them.

## Embedded Tailscale on Android

Ares 5.3 Android builds include embedded Tailscale by default, including Google
Play. Packaging the library does not register a device or enable a connection:
you choose to set up a Tailnet connection and supply an auth key. This embedded
transport is not available on iOS, macOS, Windows or Linux in this release.

The node runs inside Ares, one selected connection at a time, using a userspace
network stack and an authenticated device-local loopback proxy. It does not
use Android `VpnService`, create a system VPN, or route other apps' traffic.
Ares restricts its proxy requests to the selected Hermes connection's host and
port. External links, browser sign-in, WebRTC/live voice, radio and unrelated
services do not use this transport. The node keeps running while Ares is in
the background, so a reply still in progress keeps its connection; Android may
still stop it, and Ares restarts it for the selected connection when you
return. It stops when you turn Tailscale off for the connection or close Ares.
It carries only Ares' own requests to that connection and is not an always-on
VPN.

Registration sends your auth key to the selected control service: Tailscale by
default, or a custom control URL such as a Headscale server you configure.
The service and tailnet administrators can process device/node identifiers,
public keys, hostname (default `ares-android`), client/OS information and
network reachability metadata, including public IP addresses. Peers, discovery
services and relays can receive connection metadata needed to establish and
carry traffic. A custom Headscale control server does not by itself guarantee
that all discovery or relay infrastructure is self-hosted. Review your control
operator's policies and configuration; Tailscale's service policy is at
<https://tailscale.com/privacy-policy/>.

Tailnet traffic is encrypted between Tailscale nodes. This does not mean your
Hermes server, a subnet router or an onward model/voice provider cannot read the
content it receives. HTTPS and the destination you configure still matter;
Ares also permits user-selected HTTP gateway and control URLs. Do not treat
all Ares traffic or all control configurations as end-to-end encrypted.

Ares disables Tailscale client log uploads before startup and builds the native
library without the log uploader. This does not disable control-service,
peer, relay or administrator logging, or eliminate operational metadata.
The auth key is stored in platform secure storage for registration; successful
setup clears the stored registration key, and the native server drops its
AuthKey reference after registration. Failed setup can retain the stored key
for retry until you clear it or disable the connection. Auth keys are not
included in connection exports or status. Node state/keys remain in Android
app-private no-backup storage for reuse. Forget node attempts control-plane
logout and clears Ares-held settings/key on success; a failed logout is shown
for retry. Uninstalling is not a guarantee of deleting control-service records:
you or your administrator may also need to revoke keys/remove the device there.

## Distribution, update services and optional server tooling

Ares 5.0 and later do not check for app updates or download APK or app self-updates in-app. App updates are delivered only by the store or distribution channel you installed Ares from (such as Google Play, the Apple App Store, Microsoft Store, F-Droid or GitHub Releases). That service's own privacy terms apply to how it operates.

Versions up to 4.0.17 that were not installed from Google Play checked GitHub Releases when the app opened, which sent ordinary connection metadata such as your IP address and user agent to GitHub, and could download an update from GitHub. Later versions do not.

Separately from app updates, Ares provides optional, user-initiated server tooling:

- **Optional managed-server installer:** if you explicitly open the managed-server installer and confirm installation for a remote server you administer, Ares downloads a pinned Python server installer (`installer.py`) over HTTPS from GitHub Releases (`github.com/rusty4444/ares/releases/download/...`), verifies its SHA-256 digest and transfers it to your chosen server over a host-key-verified SSH session. GitHub receives ordinary HTTP connection metadata (such as your IP address and HTTP client headers); no Hermes credentials or chat contents are sent to GitHub. This installs or stages a separate remote server component and never downloads or installs an Ares app/APK update. By contrast, in-app SSH server maintenance for an existing server uses a maintenance payload compiled into the app and makes no external HTTP download.
- **Desktop Local Hermes (optional, desktop builds where Local Hermes is used):** if you explicitly use desktop Local Hermes setup or check for a Hermes Agent release update, Ares contacts GitHub (`raw.githubusercontent.com` and `api.github.com/repos/NousResearch/hermes-agent/releases/latest`) for the Hermes Agent server installer or latest Hermes Agent release metadata. This does not check for or install Ares app updates, and local runtime installers are not included in Google Play or Apple App Store builds.

## Optional notifications and push

Notifications can be disabled in your operating system settings (Android, iOS, macOS, Windows or Linux) or in the app. Optional push delivery requires the separately installed and authorised mobile-push server companion. Depending on your choices, the service may process session identifiers, registration tokens, endpoint addresses and encrypted challenge material. Notification text is kept minimal by design.

A compatible UnifiedPush distributor, Google Play Services, Apple Push Notification service (APNs) or Windows Notification Service (WNS) may process registration and delivery data. The relevant provider's privacy terms apply. Background delivery is best-effort.

## Analytics, advertising and marketing

Ares contains no advertising SDK and no developer-operated analytics service. It does not sell personal information or use chat content for advertising. Because Ares connects to user-chosen servers and optional third-party services, libraries or OS push/store platforms, "no developer-operated backend" does not mean zero off-device network transmission or zero third-party/SDK processing; review the policies of the services and platforms you choose to use.

## AI output reports

The **Report AI output** action opens a new public GitHub issue in your browser. Ares does not automatically attach the reply, chat history, credentials or attachment paths. You choose what to submit. Remove sensitive material before posting. Where possible, report safety concerns without publishing personal data.

## Discover directories

When you open **Discover** and accept its one-time notice (`nextgen_discover_notice_accepted`, which you can also toggle or reset in **Settings → Security & Privacy**), Ares fetches public plugin, tool and skill listings over HTTPS from:

- `hermes-agent.nousresearch.com` and `nousresearch.github.io` for the official Hermes plugin catalogue (`plugin-catalog.json` and the `plugins.json` fallback when a connected gateway does not expose `/api/dashboard/plugins/catalog`);
- `clawhub.ai` for community skills;
- `browse.sh` for site-specific browser skills; and
- GitHub (`raw.githubusercontent.com` and `github.com`) or HTTPS media hosts listed by those directories to display artwork, screenshots and user-initiated demo videos.

Only ordinary connection metadata (`User-Agent: Ares`, your IP address and, when searching, your search query) is sent to those public directories. Ares never sends Hermes credentials, bearer tokens, custom gateway headers, client certificates, cookies, session identifiers, chat contents or device identifiers to them. Until you accept the notice—or after you decline or turn it off in Settings—Ares makes no requests to any public directory, public fallback feed, artwork URL or video host. Requests to your already-connected Hermes gateway (`/api/skills`, `/api/skills/hub/*`, `/api/dashboard/plugins/catalog`, `plugins.manage`) go only to your chosen Hermes server or Local Hermes instance. Installing an item sends the install request only to your connected Hermes server or Local Hermes instance.

## External links and user-selected services

Ares can open links in your browser and can share files only when you choose the relevant action. Those destinations are governed by their own privacy policies. A link or file is not sent to a third party by the app unless you request that action.

## Changes

Material changes to this policy will be committed to this repository with the app release that contains them. The effective date above will be updated.
