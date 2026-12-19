<p align="center">
  <img src="assets/icon/icon.png" alt="Ares app icon" width="144">
</p>

<h1 align="center">Ares</h1>

<p align="center">
  <strong>One Hermes Agent app on Android, iPhone, iPad, Mac and Windows.</strong><br>
  Free and open source. Formerly Hermes Android.
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=com.hermesagent.hermes_android&amp;utm_source=github&amp;utm_campaign=ares_readme"><img src="https://play.google.com/intl/en_us/badges/static/images/badges/en_badge_web_generic.png" alt="Get it on Google Play" height="60"></a>
  <a href="https://f-droid.org/packages/com.hermesagent.hermes_android/"><img src="https://fdroid.gitlab.io/artwork/badge/get-it-on.png" alt="Get it on F-Droid" height="60"></a>
</p>
<p align="center">
  <a href="https://apps.apple.com/app/ares-hermes-client/id6838264591"><img src="docs/images/badges/app-store.svg" alt="Download on the App Store" height="44"></a>
  &nbsp;
  <a href="https://apps.apple.com/app/ares-hermes-client/id6838264591?platform=mac"><img src="docs/images/badges/mac-app-store.svg" alt="Download on the Mac App Store" height="44"></a>
  &nbsp;
  <a href="https://apps.microsoft.com/detail/9nc2ds1m30dd"><img src="https://get.microsoft.com/images/en-us%20dark.svg" alt="Get it from Microsoft" height="44"></a>
</p>

<p align="center">
  <a href="https://samrusselltech.net/apps/ares/"><strong>Website</strong></a> ·
  <a href="https://github.com/rusty4444/ares/releases/latest"><strong>Downloads</strong></a> ·
  <a href="docs/video/ares-5.0-announcement.mp4"><strong>5.0 video</strong></a> ·
  <a href="CHANGELOG.md"><strong>Changelog</strong></a> ·
  <a href="PRIVACY.md"><strong>Privacy</strong></a>
</p>

[![Watch the Ares 5.0 announcement video](docs/video/ares-5.0-poster.jpg)](docs/video/ares-5.0-announcement.mp4)

**[Watch the Ares 5.0 announcement](docs/video/ares-5.0-announcement.mp4)** (1 min 36 s, with sound; also on [the website](https://samrusselltech.net/apps/ares/)). Ares and Hermes fight the bugs in a black-and-white anime opening, then the film tours what is new in 5.0. The anime was made with Adobe Firefly, the song is an original written for the film, and the app screens are rendered from the real app with sample data.

## One app, every screen

Ares is a client for [Hermes Agent](https://hermes-agent.nousresearch.com/), the open-source agent from [Nous Research](https://nousresearch.com/). You run Hermes on your own machine; Ares connects to it over your home network, Tailscale or HTTPS.

**Ares 5.0 is one app on every platform.** Android, iPhone, iPad, Mac and Windows run the same Flutter code, with the same Classic and NextGen layouts, the same parallel workspace, Kanban board, live voice, terminals and gateway tools. Your chats live on your Hermes server, so a session you start at your desk is there when you open Ares on your phone. Each platform adds what makes sense there: background push on Android, Keychain sign-in and Approve/Deny notifications on Apple devices, and a tray icon, global hotkey and native toasts on Windows.

| Platform | Get it | Requires |
| --- | --- | --- |
| Android | [Google Play](https://play.google.com/store/apps/details?id=com.hermesagent.hermes_android&amp;utm_source=github&amp;utm_campaign=ares_readme) · [F-Droid](https://f-droid.org/packages/com.hermesagent.hermes_android/) · [APK](https://github.com/rusty4444/ares/releases/latest) | Android 7.0 or later |
| iPhone and iPad | [App Store](https://apps.apple.com/app/ares-hermes-client/id6838264591) · [IPA for sideloading](https://github.com/rusty4444/ares/releases/latest) | iOS / iPadOS 15.0 or later |
| Mac | [Mac App Store](https://apps.apple.com/app/ares-hermes-client/id6838264591?platform=mac) · [DMG](https://github.com/rusty4444/ares/releases/latest) | macOS 13.0 or later, Apple silicon |
| Windows | [Microsoft Store](https://apps.microsoft.com/detail/9nc2ds1m30dd) · [Installer](https://github.com/rusty4444/ares/releases/latest) | Windows 10 (1809) or 11, x64 |
| Linux | Planned for a later release | |

The App Store listing is one free download for iPhone, iPad and Mac. F-Droid builds from source and can lag the other stores.

## Screenshots

Ares 5.0 rendered from the production Flutter widgets with fictional sample data ([provenance](docs/screenshots/5.0.0/README.md)). The same app on every screen:

### Phone

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/5.0.0/iphone-03-parallel-workspaces.webp" width="200" alt="Parallel workspace on a phone"><br><sub>Parallel workspace</sub></td>
    <td align="center"><img src="docs/screenshots/5.0.0/iphone-04-kanban-board.webp" width="200" alt="Kanban board on a phone"><br><sub>Kanban board</sub></td>
    <td align="center"><img src="docs/screenshots/5.0.0/iphone-08-kanban-dock.webp" width="200" alt="Kanban cards in a chat on a phone"><br><sub>Kanban in the chat</sub></td>
    <td align="center"><img src="docs/screenshots/5.0.0/iphone-01-nextgen-chat.webp" width="200" alt="NextGen chat on a phone"><br><sub>NextGen chat</sub></td>
  </tr>
</table>

### iPad

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/5.0.0/ipad-03-parallel-workspaces.webp" width="380" alt="Two chats side by side on iPad"><br><sub>Two chats side by side</sub></td>
    <td align="center"><img src="docs/screenshots/5.0.0/ipad-04-kanban-board.webp" width="380" alt="Kanban board on iPad"><br><sub>Kanban board</sub></td>
  </tr>
</table>

### Mac

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/5.0.0/mac-03-parallel-workspaces.webp" width="420" alt="Parallel workspace on a Mac"><br><sub>Parallel workspace</sub></td>
    <td align="center"><img src="docs/screenshots/5.0.0/mac-04-kanban-board.webp" width="420" alt="Kanban board on a Mac"><br><sub>Kanban board</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/5.0.0/mac-08-kanban-dock.webp" width="420" alt="Kanban cards in a chat on a Mac"><br><sub>Kanban in the chat</sub></td>
    <td align="center"><img src="docs/screenshots/5.0.0/mac-00-home.webp" width="420" alt="Ares home screen on a Mac"><br><sub>Home</sub></td>
  </tr>
</table>

### Windows

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/5.0.0/windows-03-parallel-workspaces.webp" width="420" alt="Parallel workspace on Windows"><br><sub>Parallel workspace</sub></td>
    <td align="center"><img src="docs/screenshots/5.0.0/windows-04-kanban-board.webp" width="420" alt="Kanban board on Windows"><br><sub>Kanban board</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/5.0.0/windows-08-kanban-dock.webp" width="420" alt="Kanban cards in a chat on Windows"><br><sub>Kanban in the chat</sub></td>
    <td align="center"><img src="docs/screenshots/5.0.0/windows-06-settings-nextgen.webp" width="420" alt="NextGen settings on Windows"><br><sub>Settings, regrouped</sub></td>
  </tr>
</table>

<details>
<summary>Earlier galleries (Ares 4.0 on Android)</summary>

Emulator captures of production-signed **4.0.0-rc.7** (version code 30432). Each Classic shot uses a different palette and each NextGen shot a different accent. The chats, jobs and insight figures are illustrative fixture data. See [capture details](docs/screenshots/4.0.0-rc.7/README.md). The [3.0.0 gallery](docs/screenshots/3.0.0/README.md) stays on disk for history. The [4.0 showcase film](docs/video/ares-4.0-showcase.mp4) is kept too.

### Classic

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/01-chats-gold.png" width="280" alt="Classic chats, Gold dark"><br><sub>Chats · Gold · dark</sub></td>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/02-conversation-teal.png" width="280" alt="Classic conversation, Teal dark"><br><sub>Conversation · Teal · dark</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/03-crons-purple.png" width="280" alt="Classic crons, Purple dark"><br><sub>Crons · Purple · dark</sub></td>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/04-projects-orange.png" width="280" alt="Classic projects, Orange light"><br><sub>Projects · Orange · light</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/05-activity-green.png" width="280" alt="Classic activity, Green dark"><br><sub>Activity · Green · dark</sub></td>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/06-more-blue.png" width="280" alt="Classic More, Blue dark"><br><sub>More · Blue · dark</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/07-settings-red.png" width="280" alt="Classic Settings with the NextGen switch, Red light"><br><sub>Settings · Red · light</sub></td>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/08-appearance-pink.png" width="280" alt="Classic appearance palettes, Pink light"><br><sub>Appearance · Pink · light</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/09-archived-indigo.png" width="280" alt="Classic archived chats, Indigo light"><br><sub>Archived chats · Indigo · light</sub></td>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/classic/10-assets-cyan.png" width="280" alt="Classic assets, Cyan dark"><br><sub>Assets · Cyan · dark</sub></td>
  </tr>
</table>

### NextGen

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/nextgen/01-sidebar-blue.png" width="280" alt="NextGen sidebar, blue accent, dark"><br><sub>Sidebar · blue · dark</sub></td>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/nextgen/02-live-violet.png" width="280" alt="NextGen live chat with plan and subagents, violet accent, dark"><br><sub>Live chat · violet · dark</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/nextgen/03-approval-green.png" width="280" alt="NextGen inline approval, green accent, light"><br><sub>Approval · green · light</sub></td>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/nextgen/04-insights-orange.png" width="280" alt="NextGen insights, orange accent, light"><br><sub>Insights · orange · light</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/nextgen/05-scheduled-pink.png" width="280" alt="NextGen scheduled jobs, pink accent, dark"><br><sub>Scheduled · pink · dark</sub></td>
    <td align="center"><img src="docs/screenshots/4.0.0-rc.7/nextgen/06-settings-teal.png" width="280" alt="NextGen settings, teal accent, dark"><br><sub>Settings · teal · dark</sub></td>
  </tr>
</table>

</details>

<p align="center">
  Ares is free and open source. If it is useful to you, you can
  <a href="https://buymeacoffee.com/rusty4">buy me a coffee</a>. It is entirely optional
  and never gates a feature.<br>
  <a href="https://buymeacoffee.com/rusty4"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="40"></a>
</p>

## Current release

**5.5.5** (base build **6066**) is prepared for every platform, pending CI,
signed builds and store gates. It retains the full published **5.5.4** ancestry
and every prior feature, including slash-command recovery, guided setup,
group work and built-in Tailscale where supported.

- **Composer handoff and recovery:** accepted sends hand off immediately while you can prepare the next draft; definite refusals restore only the draft they still own. Queue retries reuse the same submission ID.
- **Quiet and Verbose chat:** runtime process batches are hidden with Verbose off and start collapsed with Verbose on. Reasoning, plain table cells and incremental artifact-history scans avoid repeated work without changing saved content.
- **Photos, backups and models:** photo sanitising and backup encryption run in workers. Lost photo picks are recovered only into their stable draft; bubble avatars are bounded. Local model downloads are verified before atomic publication, and wake-word work is reduced.
- **Connections and background work:** edited connections are checked over the tailnet without losing LAN results on timeout. Ongoing notifications are deduplicated, background context polling pauses, and notification bindings use a per-install HMAC. Open legacy dashboards are refused and credential checks cover more paths.
- **Desktop and shared chats:** native tools end process trees, voice tools are bounded, cron edits are fenced and bad Windows resizes keep the shell open. Shared rosters are read once per refresh, mention bots are cached and Fleet SSH output is cleaned incrementally. Slavic plurals and booster token handling are corrected.
- **Server update required for mobile push:** transaction and outcome-consent checks, sending outside the write lock, idle backoff, targeted wakes, safe pruning, parallel relay fan-out and failover require the compatible mobile-push plugin/server update. Upgrading Ares alone does not update an existing server or broaden notification consent.

Reserved Android codes are splits `60661`/`60662`/`60663`, full-runtime ARM64
**60664**, Play phone **60669** and Automotive `1000006066`. These exceed the
previous matching channel codes, including the private full build `60645`
and reserved Play code `60649`. Never ship unsplit installed code `6066`.
Apple uses build `6066`; Windows uses `5.5.5.0`.
See [5.5.5 release notes](docs/releases/5.5.5.md),
[5.5.4 release notes](docs/releases/5.5.4.md) and
[5.5.3 release notes](docs/releases/5.5.3.md).

Pack-of-Pups is **not added**. The audit is **not all complete**. No benchmark speed-up is claimed. Full integrated tests, native/device checks, signed builds and store submission remain release-owner gates; these notes are not evidence that those gates passed.

Preparation is not publication. Use the stores above or the
[published releases page](https://github.com/rusty4444/ares/releases) for files
that actually exist.

The earlier private 5.3.1 recut added the [optional separate Ares-managed server installer](docs/managed-server-installer.md)
from shared bot setup and Host operations. It uses verified SSH, pinned full source,
separate install/start consent and authenticated native readbacks. Existing servers,
provider credentials and history are not migrated or upgraded. V1 is loopback-only,
with no automatic connection, in-place update, public listener or service registration.
Server artefacts are published separately from client delivery by the parent.

The Android package `com.hermesagent.hermes_android` and its signing key are unchanged since Hermes Android, so every update installs over the existing app. Do not uninstall or clear app data first.

Debug builds use the separate `com.hermesagent.hermes_android.dev` package and Android debug certificate. Older production APKs have lower version codes; downgrading can require uninstalling and restoring a backup.

### Before updating

- Updating the APK does not install or configure Hermes host software or the optional mobile-push server companion.
- Quiet mode requires completion metadata for each reply. If an older gateway's saved answers are missing in quiet mode, enable **Verbose Mode**. Saved/live duplicate handover also needs the gateway's optional complete `persisted_turn` receipt and fresh history; older gateways can retain both sources.
- Assets is partial discovery of shared files, not a complete attachment or filesystem catalogue. Classic downloads are limited to 25 MiB per file. NextGen Save and Share stream delivered files up to 1 GiB; previews retain the 25 MiB budget.
- Protect encrypted backups and their passwords. Backups can contain connection secrets and imported client private keys. See the [upgrade notes and compatibility limits](docs/releases/3.0.3.md#compatibility-and-delivery-limits).

### Updates

Ares does not check for updates and cannot install them. Update through the store you installed it from (Google Play, F-Droid, the App Store or the Microsoft Store), or download the new file for your device from the [GitHub releases page](https://github.com/rusty4444/ares/releases) and install it over the existing app. Builds up to 4.0.17 not installed from Google Play checked GitHub Releases on launch; later versions have no update check, no installer and no Android permission to install packages. A GitHub APK installs over an existing copy only when that copy also came from GitHub releases: other channels may sign with a different key.

The separate Play AAB is built with `ARES_PLAY_BUILD=true` and `--dart-define=ARES_PLAY_BUILD=true`. Every distribution links the [privacy policy](PRIVACY.md) and provides an AI-output report action.

## Server installs from Ares

Some Ares features need something on the computer that runs Hermes. Ares can
put it there for you. Everything below lives under **More › Server plugins**,
and nothing is installed or changed until you confirm.

### Server plugins (Hermes plugins)

These are ordinary Hermes plugins. Ares asks your Hermes to download one (from
the Hermes plugin catalogue or this repository) and switch it on; Hermes does
the install itself.

| Plugin | What it is for | What else the server needs |
| --- | --- | --- |
| Host browser (`ares_browser_view`) | Shows the browser Hermes uses on its own computer | Camofox, below |
| Camofox | The browser Hermes drives | A Camofox browser server, with `CAMOFOX_URL` set on the Hermes server |
| Mobile push (`mobile-push`) | Background notifications over UnifiedPush | A signing key and settings on the server; see [Background notifications](#background-notifications-server-setup-required) |
| Mobile app connector | Pairs this device for push notifications | A push relay the connector can reach, such as the Ares push relay |
| Ares push relay | Delivers the connector's notifications to Ares | The relay service, started on the server with `install.sh` from this repository |
| Phone use (`ares_phone`) | Phone use when the chat runs on the server instead of on the phone | A Hermes with client tool support |

To install one, open **More › Server plugins**, tap the plugin and confirm. If
it does not work straight away, restart the gateway from **Host** (a restart
interrupts running chats).

### Server maintenance (group-chat Core update)

Server maintenance updates the Hermes software itself so group chats can hand
tasks to agents and get a report back when each one is done, and so you can
upload files up to 256 MiB. It works over SSH rather than through the gateway,
because the gateway has to stop while its files are replaced.

1. Open **More › Server plugins › Server maintenance over SSH**.
2. Enter the SSH host, port and username for the computer that runs Hermes.
   The host must be the same machine as your gateway. Ares uses your SSH
   password for that connection only and never saves it.
3. On first connection Ares checks the server's SSH host key against the keys
   your gateway reports. If it cannot confirm them, it shows the fingerprint
   for you to approve (check it on the server with
   `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`). Ares stops if the key
   ever changes.
4. Tap **Check server**. Checking is read-only and confirms that no chats or
   tasks are running.
5. Then approve each step in turn: **Prepare update** (downloads and backs up;
   the server keeps running), **Stop server & install**, and **Restart &
   verify server**. If you run the standalone Voice service, Ares can pause it
   while updating and restore it afterwards.

Your settings, models, chats and rooms are kept. Until you finish, **Roll back
to previous files** restores the previous version. **Technical details &
recovery** shows the saved server receipt and can copy a diagnostic report
with no passwords in it.

#### Run when idle

If the check passes except that chats or tasks are running, tap **Run when
idle** instead of waiting. After one confirmation (tick the box if Ares may
also pause an idle Voice service), Ares installs a one-time job on the server:
a launchd agent on macOS or a `systemd --user` timer on Linux. Every 5 minutes
it checks whether the server is idle. When it is, it runs the same prepare,
install and restart steps, and restores Voice if it paused it.

- If the updated server fails its check after restarting, the job rolls back
  to the previous files and restarts them.
- If anything unexpected happens part-way, it stops without retrying and
  leaves the recovery controls above in place.
- It expires after 7 days, and it removes itself when it finishes, fails,
  expires or is cancelled.
- While it waits, Server maintenance shows when it last checked and why it is
  still waiting, and **Cancel queued update** removes it.

### Quota booster

The quota booster is an optional Hermes plugin that uses subscription
allowances that are about to reset. When an allowance resets within about 24
hours and still has quota left, it makes that model the default at high
effort, then switches back when the allowance runs out or resets.

1. Open **More › Server plugins › Quota booster** and tap **Set up**.
2. Use the same SSH details as Server maintenance, and tap **Check server**
   (read-only).
3. Tap **Install** (or **Update**). It installs a job that runs every 5
   minutes, and starts in observe mode: it logs what it would do and leaves
   the default model alone.
4. Tap **Switch on** when you are happy. **Remove** undoes any active boost
   first, so the default model goes back to what it was.

The allowances it watches are set in
`~/.hermes/plugin-data/model-booster/settings.json` on the server. The Models
page shows what it is doing and has **Pause** and **Resume**.

### How the SSH installs stay safe

Server maintenance and the quota booster installer both run a script that is
built into the app. Ares checks it against a fixed SHA-256 before connecting,
pins the server's SSH host key, and can only run a short list of named steps.
Server maintenance never stops the server while chats or tasks are running;
Run when idle waits for them to finish instead.

## Background notifications: server setup required

Background push requires the paired **mobile-push server companion**, installed
and enabled separately for the saved connection's Hermes profile. Updating the
Android APK alone does not install it, and the phone's **Refresh / retry** only
rechecks availability—it cannot install server software.

The server operator must copy `server/mobile-push` into the profile's plugins,
generate a private VAPID key, authorise the verified dashboard login in the
companion's policy, and enable both the plugin and policy. Current Hermes plugin
enablement prepares its declared Python dependencies through package management.
Activate it in the dashboard **and** the gateway/turn processes that load its hooks
and sender worker: use supported live activation/reload, or restart affected
processes after draining active work when a new managed generation is selected.
Current host support is limited to the dashboard's launch profile in trusted
in-process mode; secondary-profile hosts cannot forward the required verified
login. Verify both the API and worker are active. Follow the
[server installation runbook](docs/mobile-push-server.md#operator-installation-not-performed-by-this-implementation),
then enable **Settings → Background notifications** on the phone and grant Android
notification permission. See the [phone setup guide](docs/mobile-push-android.md).

Built-in Google-backed transport needs working **Google Play Services** on the
phone, but **no Firebase project**, Firebase credentials or separate distributor
app. An external UnifiedPush distributor is an optional phone transport, not the
server companion; Google-free devices need that alternative. Neither transport
removes the server prerequisite or guarantees background delivery.

## Navigation in 3.0.0

The bottom bar is **Chats → Crons → Projects → Activity → More**. Chats is the
default screen; the separate Home tab has been removed.

- **Chats** lists human conversations with search and All, Recent, Unassigned
  and Archived filters. A compact **Needs you / Running now** section appears
  above the list only when the device has observed relevant work.
  Use **Chats → Archived** for archived conversations, including expired Quick
  Chats; the duplicate archive entry has been removed from More.
- **Crons** lists conversations produced by scheduled jobs, including older
  runs and runs whose job has since been deleted. It has its own search and
  All, Recent and Archived filters. Cron conversations do not appear in Chats.
  The settings button opens the existing cron-job manager; **More → Cron**
  remains available too. Script-only jobs without a conversation are still
  inspected through the job manager, not invented as chat sessions.
- **Projects**, **Activity** and **More** retain their existing roles.

Both conversation browsers show a small first preview while history loads.
Older history is not silently cut off after 2,000 rows. Archived history uses
the saved dashboard connection and profile; a failed read keeps available
rows and offers Retry rather than claiming the archive is empty.

## Chat guidance and shared files

- **Send while Hermes is working:** the composer keeps separate **Stop** and
  **Send** buttons. Remote Gateway sends text as guidance for the current run
  without interrupting it. Legacy REST uses an explicitly labelled **Stop and
  send** action instead. See [Sending while Hermes is working](docs/sending-while-working.md).
- **More → Assets** browses generated files explicitly shared in saved Hermes
  replies, plus recognised successful image-generation results. The same file
  cards appear in the chat timeline, including filesystem Markdown links.
  Tap to preview images, PDF pages, text or videos with playback controls.
  In 3.0.1, videos start paused; DOCX, XLSX and PPTX have offline text previews
  without original layout, images, charts or formatting. Use **Download** to
  choose a save destination, or **Share** to send the original file to another
  app. Legacy `.doc`/`.xls`/`.ppt`, OpenDocument and other unsupported binaries
  remain downloadable. History scans are incremental and downloads are lazy,
  with a 25 MiB per-file limit. This is not a complete attachment or
  filesystem catalogue. See [Browsing chat assets](docs/chat-assets.md).

## Remote Gateway edition highlights

- One Desktop Gateway JSON-RPC session for text, images, and files.
- Copy/select text, Read aloud, Stop, Edit and resend, Regenerate, and export.
- Up to 10 Remote Gateway attachments per draft, capped at 64 MiB total;
  generic files retain the 16 MiB per-file limit.
- Paste more than 3,000 characters into a Remote Gateway chat to attach them as
  `paste.txt`, keeping your instructions in the composer. Short pastes and REST
  chats stay inline. See [Long pastes](docs/long-pastes.md).
- File-backed app cache, metadata-sanitized JPEG/PNG/WebP images, ordered
  sequential upload, accessible reordering, remove, and individual retry.
  Sanitized JPEG inputs remain JPEG; PNG and WebP inputs are emitted as PNG.
- Legacy REST remains fail-closed to one image and does not expose multi-select.
- Per-chat model and thinking effort without changing the profile default.
  The chat model picker searches model IDs and providers as you type (ignoring
  case and surrounding spaces). Clear the search to restore the full list;
  filtering does not change your selection until you choose a model and apply it.
- Search, Rename, Branch, and Delete for remote conversations.
- Rename a chat from its Chats row's action menu or the open chat's top-right
  menu. The title saves to Hermes and appears on other devices after refresh;
  REST-only connections also support Rename. See [Renaming chats](docs/renaming-chats.md).
- Move conversations into a Project or between Projects from the Chats action
  menu. Destination Projects need a server folder. See [Moving chats](docs/moving-chats.md).
- Pin and unpin chats on this device from the Chats action menu. Local pins
  stay above the dated chat list, including when a chat has moved past the
  first page; they do not change Hermes's server-side pinned flag or another
  device's ordering. Pins are saved per connection and included in app backups.
- **New chat inside a Project** uses that Project's server folder as the
  session working directory before the first prompt, so the chat appears in
  the Project on refresh. Project card chat counts refresh when you return
  from a Project or reselect the Projects tab. A Project without a folder
  cannot file chats on stock Hermes: add a folder first rather than opening
  an unassigned chat.
  **Quick chat** remains deliberately unfiled.
- Native approval, sudo/secret, clarification, reasoning, tool activity,
  notifications, background results, reviews, and subagent status. Expanded
  tool cards show a time for each call, and a collapsed card shows the latest
  known activity. Live events use the phone's observation time; persisted
  results use the server's recorded time. Unknown times are not guessed.
- **Settings → Chat → Highlight chats with replies** is on by default. Turn it
  off to hide green unread-reply and blue update highlights (and their attention
  badges) when, for example, you read replies on another client. Input/approval
  highlights and running indicators remain visible; unread tracking is unchanged.
- Tap a delegated task to inspect its recorded messages, tool arguments/results
  and exposed reasoning in a read-only sheet or dialog above the parent chat.
  Missing durable references show an unavailable explanation; omitted compression
  segments show **Partial history**. See [Task timelines](#inspect-a-delegated-task).
- Follow text, exposed reasoning and consecutive tool groups in receipt order
  across REST/SSE and Remote Gateway replies. Expanding a card keeps that choice
  while its contents update. Tool sections start collapsed on each chat visit,
  showing only the current call (or the latest call when none are running).
  Tap to view the full group; leaving and reopening the chat resets that choice.
  Enable Verbose mode to see these sections; they start collapsed.
- **Activity** shows app-observed Remote Gateway turns: waiting for input,
  running, failed and completed, plus an explicit unconfirmed state during
  recovery or when an outcome cannot be proven. Recent turn metadata survives
  app restarts; no prompt, response, title or approval content is stored there.
  It also lists gateway chats updated within seven days, including REST-only
  connections and chats started elsewhere. These are labelled **Updated**, not
  assumed to be running or completed. The tab refreshes while visible,
  pauses beneath other tabs/chat routes and in the background, supports
  pull-to-refresh and opens the relevant chat. A bounded gateway scan is
  labelled partially loaded rather than claiming no activity or an exhaustive
  count. This is not a complete server audit log: live outcomes from other
  clients and historic per-turn outcomes predating this build are unavailable.
- Persistent reconnect/session resume and defensive retry handling.
- App-owned stock Gateway turns outlive an open chat route. Reopen a chat to
  reattach, including while other chats run. Pending markers survive process
  restart; the app checks server history without resubmitting uncertain prompts.
- Background protection uses one foreground service with a required disclosure
  and quiet per-chat ongoing entries. Notification taps open the relevant chat;
  permission, preferences and Android lifecycle restrictions still apply.
- Background notifications can use built-in Google-backed delivery without a
  separate app or manual push details. External UnifiedPush remains available.
  Enable the separate server companion and opt in on the phone; server policy
  controls which current and future chats are eligible. See
  [Background work and push](#background-work-and-notifications).

### Gateway transport compatibility

Stock Hermes Agent releases do not advertise the experimental
`capabilities.turn_recovery` v2 contract in `gateway.ready`. The app uses the
stock Desktop Gateway transport for those connections. Its app-owned session
keeps user-started turns across chat navigation and reconciles persisted history
after reconnect or process restart. It does not resubmit an uncertain prompt.
After an outage, the app keeps recovery pending until it can verify the server's
state. A proven-idle turn with no recorded terminal outcome becomes inactive
with an outcome-unknown status. It does not generate a completion alert.

In Verbose Mode, saved history and retained received output remain independent
sources. A complete gateway `persisted_turn` receipt plus fresh history containing
all addressed rows can prove the handover to saved content and remove the covered
live copy. Matching text, an admission baseline or idle status cannot prove it.
Older gateways or lagging history may retain repetition across sources. Received
output is bounded and temporary within the app/connection session, not an offline
transcript archive. See [Chat presentation](docs/chat-presentation.md).

The experimental v2 path adds a separate durable exactly-once recovery contract
when the gateway advertises support. A legacy-transport capability notice refers
to that contract; it does not mean stock chat reattachment is unavailable. Neither
transport guarantees an Android background connection or delivery after Force stop.

See [CHANGELOG.md](CHANGELOG.md) for the complete release history and
[docs/HERMESAPK_DEVELOPMENT_LOG.md](docs/HERMESAPK_DEVELOPMENT_LOG.md) for the
sanitized implementation and validation record.

## Ares 4.0.0 highlights

- **Ares name and icon.** Hermes Android is now Ares, with new launcher,
  adaptive, round, themed and store artwork. The package and signer are
  unchanged, and the app still connects to Hermes Agent.
- **NextGen interface.** Choose Classic or NextGen during setup, or switch later
  in Settings while sharing gateways and chats. NextGen includes the
  Kyllene-style sidebar, pill composer, inline approvals, model controls,
  attachments, file cards, session dock, live tasks, subagents, unread chats and
  timestamps. Sidebar searches can be cleared with one tap. Cron-run
  conversations have a separate **Crons** filter, while **Scheduled** remains
  the job manager.
- **One dashboard sign-in.** Use a username/password or browser PKCE login with
  token refresh, LAN discovery, profile selection, staged connection checks and
  optional Cloudflare Access service tokens.
- **Notifications and catch-up.** Replies, failures, approvals and questions can
  notify out of sight. Ordered event replay and transcript fallback recover work
  after gaps, reconnects and resume.
- **Long-chat performance.** Paged history, cached Markdown, bounded automatic
  backfill and background decoding keep long, tool-heavy chats responsive.
- **Provider filters and code controls.** The NextGen model picker has
  tap-to-filter provider chips and readable dark-mode labels. Fenced code blocks
  in Classic and NextGen offer copy and line-wrap controls.
- **Play distribution and safety.** A separate Play AAB is published on Google
  Play. Both builds link the [privacy policy](PRIVACY.md), and assistant replies
  offer **Report AI output**.

NextGen adapts [Kyllene](https://github.com/Giton22/kyllene) by Giton22 (MIT).
See [4.0.0 release notes](docs/releases/4.0.0.md).

## What's new in v5.5.5

- **Composer handoff and recovery:** accepted sends hand off immediately while you can prepare the next draft; definite refusals restore only the draft they still own. Queue retries reuse the same submission ID.
- **Quiet and Verbose chat:** runtime process batches are hidden with Verbose off and start collapsed with Verbose on. Reasoning, plain table cells and incremental artifact-history scans avoid repeated work without changing saved content.
- **Photos, backups and models:** photo sanitising and backup encryption run in workers. Lost photo picks are recovered only into their stable draft; bubble avatars are bounded. Local model downloads are verified before atomic publication, and wake-word work is reduced.
- **Connections and background work:** edited connections are checked over the tailnet without losing LAN results on timeout. Ongoing notifications are deduplicated, background context polling pauses, and notification bindings use a per-install HMAC. Open legacy dashboards are refused and credential checks cover more paths.
- **Desktop and shared chats:** native tools end process trees, voice tools are bounded, cron edits are fenced and bad Windows resizes keep the shell open. Shared rosters are read once per refresh, mention bots are cached and Fleet SSH output is cleaned incrementally. Slavic plurals and booster token handling are corrected.
- **Server update required for mobile push:** transaction and outcome-consent checks, sending outside the write lock, idle backoff, targeted wakes, safe pruning, parallel relay fan-out and failover require the compatible mobile-push plugin/server update. Upgrading Ares alone does not update an existing server or broaden notification consent.

Pack-of-Pups is **not added**. The audit is **not all complete**. No benchmark speed-up is claimed. Full integrated tests, native/device checks, signed builds and store submission remain release-owner gates; these notes are not evidence that those gates passed.

Every platform, in all 15 locales. See [5.5.5 release notes](docs/releases/5.5.5.md).

## What's new in v5.5.4

- **Lost-turn recovery:** `/discard` and `/discard <admission_id>` use the
  canonical fenced recovery call, never replay the lost prompt and let the
  saved queue continue. `/Discard` works too.
- **More commands that work here:** `/queue` uses the shared server queue;
  Clear, Retry, bare Compress, History, Export, Branch, Rewind and Checkpoints
  open or run their existing Ares controls.
- **No accidental prompts:** gateway commands retain their normal dispatch;
  an unsupported command keeps your draft and shows the refusal instead.

Every platform, in all 15 locales. See [5.5.4 release notes](docs/releases/5.5.4.md).

## What's new in v5.5.3

- **Guided first run:** choose where Hermes runs, install it on a computer over
  SSH, or use a command or QR code. Existing Hermes installations are left
  unchanged.
- **Nous Portal and your first agent:** sign in, name the agent and describe
  its purpose without replacing its existing SOUL.
- **Reliable sign-in return:** provider status refreshes after the browser
  closes. Desktop uses the system browser and Copy instead of a share sheet.
- **Delete group tasks:** use Delete in a task's menu, with confirmation and a
  warning when the task is still running.
- **Group fixes:** read the recorded blocked reason and open the exact hosted
  member chat. The compatible Core update is bundled for Server plugins.

Every platform, in all 15 locales. See [5.5.3 release notes](docs/releases/5.5.3.md).

## Features

- **Hermes chat everywhere:** browse sessions, create new chats and send prompts to your Hermes Agent from Android, iPhone, iPad, Mac or Windows.
- **Streaming responses:** Remote Gateway chat uses JSON-RPC over WebSocket;
  REST chat uses `POST /v1/chat/completions` with SSE. Live text, exposed reasoning
  and tool activity keep their receipt order without changing request history.
- **Messaging-style UI:** ten colour palettes, independent dark/light/system appearance, Markdown, local message times and responsive phone/tablet layouts.
- **Hermes branding:** the gold/black default remains available alongside nine other full-app palettes. Chat surfaces, controls, code blocks and navigation follow the selected theme.
- **Gateway API integration** — sessions and chat run through the Hermes Gateway API Server, normally on port `8642`, with HTTP and HTTPS endpoints supported. Reverse-proxy deployments can set a gateway path prefix that is applied before `/api` and `/v1` routes.
- **Dashboard integrations:** Memory, Cron Jobs, Skills, Settings and Remote Gateway chat use the authenticated Hermes dashboard (default port `9119`, configurable per connection). Use the built-in password login or a trusted reverse proxy. Current Hermes requires an authentication provider before the dashboard can bind to a non-loopback address; `--insecure` no longer bypasses this requirement.
- **Model settings** — manage the profile default, auxiliary models and ordered fallback providers/models under **More → Agent → Model**, where the dashboard supports configuration. Chats retain their own overrides. In NextGen this is the **Models** page, which also shows each model's context window, prices and abilities, and each provider's allowance. See [docs/model-management.md](docs/model-management.md).
- **Cron management** — list, trigger, pause/resume, create, edit, and delete scheduled Hermes cron jobs.
- **Skills browser** — view available Hermes skills with descriptions and trigger conditions.
- **Memory viewer:** More → Memory opens saved facts about you from `USER.md`,
  with a separate Agent notes tab for `MEMORY.md`. Reads follow the connection’s
  Hermes profile; long facts can be read in full. The view is read-only and does
  not enumerate external providers such as MemPalace. See [Saved memory facts](docs/MEMORY_FACTS.md).
- **Verbose mode toggle** — switch between conversation-only chat and retained
  reasoning, tools, tasks and metadata, all initially collapsed. Current work
  remains visible in the bottom status bar in either mode.
- **Task inspection:** read recorded delegated-task history without joining or
  controlling the child runtime. The viewer preserves the parent chat and draft.
- **Background work:** keep active stock Gateway turns above chat routes, review
  device-local battery/notification settings and opt in to separate UnifiedPush.
- **Appearance:** Gold, Purple, Orange, Green, Blue, Red, Teal, Pink, Indigo and Cyan, with separate Dark / Light / System controls.
- **Keyboard handling** — Enter inserts a new line; use the on-screen Send button to submit. The composer stays editable during setup and replies, so you can draft a follow-up without waiting. A failed submission restores its prompt only if you have not edited the cleared composer. FAB to scroll to bottom.
- **Voice chat** — microphone dictation sends recognised speech to Hermes, with optional text-to-speech replies.

## NextGen interface and single login

Settings has a **NextGen** switch. NextGen is a second interface adapted from
the design and connection model of [Kyllene](https://github.com/Giton22/kyllene):
one dashboard address and one sign-in reach everything, with no separate
Gateway API key. Turn it on to get:

- A connect screen that tests the address, finds dashboards on your network
  (port 9119 or a port you choose, plus any computer you have already saved,
  including Tailscale addresses), explains which address to use (LAN,
  Tailscale, HTTPS), accepts a Cloudflare Access service token and imports a
  client certificate (.p12/.pfx or PEM).
- Username/password or browser sign-in (PKCE), with a profile picker for
  machine-level dashboards and a staged connection check in Settings.
- A chat sidebar with search, pinned chats, All / Running / Needs you filters,
  and shortcuts to Scheduled jobs, Insights, Capabilities (skills, toolsets,
  MCP servers) and Archived chats.
- A pill composer with a model and thinking-level picker (starred and recent
  models), photo, camera and file attachments, dictation, inline approvals and
  questions, and steer, queue or stop-and-send while a turn runs.
- Notifications that open the chat they are about, including approvals and
  questions that arrive while the app is in the background.
- The same languages as the classic interface.
- Theme, accent, pure black and glow options.

Both interfaces share the same saved gateways and chats, so you can switch at
any time. NextGen's **More** page opens the classic features Kyllene doesn't
have, and the classic **Add Connection** button offers the single-login flow
too. Start the dashboard on the server with `hermes dashboard --host 0.0.0.0`
and connect to its port (9119 by default).

## Quick start

### Prerequisites

- A device running Ares: Android 7.0+, iOS/iPadOS 15.0+, macOS 13.0+ (Apple silicon) or Windows 10 (1809)/11 x64.
- Hermes Agent installed on the host machine.
- Hermes Gateway API Server reachable from that device.
- `API_SERVER_KEY` from the Hermes host environment (`~/.hermes/.env`).
- Optional: Hermes dashboard reachable for Memory/Cron/Skills/Settings screens.

Hermes Agent docs: <https://hermes-agent.nousresearch.com/docs>

### Install Ares

Install from [Google Play](https://play.google.com/store/apps/details?id=com.hermesagent.hermes_android), [F-Droid](https://f-droid.org/packages/com.hermesagent.hermes_android/), the [App Store](https://apps.apple.com/app/ares-hermes-client/id6838264591) (iPhone, iPad and Mac) or the [Microsoft Store](https://apps.microsoft.com/detail/9nc2ds1m30dd). Direct downloads (APK, Windows installer, macOS DMG and an unsigned IPA for sideloading) are on the [GitHub releases](https://github.com/rusty4444/ares/releases) page.

To sideload the APK on an Android phone, install the ARM64 build:

```bash
adb install -r app-arm64-v8a-release.apk
```

If sideloading directly on Android, enable **Install unknown apps** for your browser or file manager, then open the downloaded APK.

### 1. Start the Gateway API Server

The Android chat/session features connect to the Hermes Gateway API Server. It must bind to an address your phone can reach, not only `127.0.0.1`.

Use your normal Hermes gateway/API-server startup command and confirm:

- host/IP is reachable from Android
- port is usually `8642`
- `API_SERVER_KEY` is available in `~/.hermes/.env`

### 2. Optional: start the dashboard for drawer features

Memory, Cron Jobs, Skills, and Settings use the Hermes dashboard API (default port `9119`).

Configure a dashboard authentication provider before exposing it to your LAN or
tailnet. For password login, Hermes uses `dashboard.basic_auth.username`, a
scrypt `dashboard.basic_auth.password_hash`, the bundled `basic` auth plugin,
and a separate session-signing secret. Follow the current
[Hermes documentation](https://hermes-agent.nousresearch.com/docs) for setup;
keep passwords and signing secrets out of commands, chat and committed files.

Start the configured dashboard:

```bash
hermes dashboard --host 0.0.0.0 --port 9119 --no-open
```

Enter its username/password in the app's **Dashboard / Proxy Settings** dialog
(see [Dashboard access](#4-optional-configure-dashboard-access)). An existing
trusted reverse proxy can supply identity instead. A public `/api/status`
response proves reachability, not successful login: validate a protected route
after authenticating.

> `--host 0.0.0.0` is required when connecting from another device. A localhost-only dashboard cannot be reached from Android.

### 3. Connect the app

1. Put the Android device and Hermes host on the same Wi-Fi/LAN (or connect via Tailscale — see below).
2. Find the Hermes host IP:

   ```bash
   # macOS
   ipconfig getifaddr en0

   # Linux
   hostname -I | awk '{print $1}'
   ```

3. Open the Hermes Android app.
4. Tap **+** to add a connection.
5. Enter:
   - **Label:** any name, e.g. `Home`
   - **Host:** the host IP, e.g. `192.168.1.50`
   - **Port:** `8642`
   - **API Key:** `API_SERVER_KEY` from the Hermes machine
6. If your deployment is behind a reverse proxy path, expand **Custom proxy and dashboard details** and set the gateway/dashboard prefixes there. Do not put URL paths in the Host field; the Host field is just the scheme, hostname, and optional port.
7. Tap the saved connection to browse sessions.
8. Tap a session to start chatting, or create a new one.

### 4. Optional: configure dashboard access

The drawer screens (Memory, Cron Jobs, Skills, Settings) talk to the Hermes
dashboard, which can run on a different port from the Gateway API Server and may
be password-protected. Configure it per connection — either while adding the
connection (expand **Custom proxy and dashboard details** in the Add Connection dialog) or
afterwards:

1. On the connections list, tap the **⋮** menu on a connection → **Dashboard / Proxy Settings**.
2. Fill in:
   - **Gateway path prefix** — optional reverse-proxy path before gateway `/api`
     and `/v1` routes, e.g. `/profile/peter`.
   - **Dashboard path prefix** — optional reverse-proxy path before dashboard
     `/api` routes, e.g. `/dashboard`.
   - **Dashboard behind proxy** — enable this when the proxy injects dashboard
     authentication and the app should not fetch a dashboard SPA token or log in
     with username/password.
   - **Dashboard Port** — leave blank to use the default (`9119` for HTTP, or the
     same external port for HTTPS deployments), or set an explicit port if your
     dashboard is exposed elsewhere.
   - **Username / Password** — the dashboard's password-login credentials.
     Leave both blank only when a trusted proxy supplies identity or for a
     local loopback dashboard. `--insecure` is not a remote-auth bypass.
   - **Hermes profile** — only when the dashboard is a *machine-level* one
     (`hermes dashboard` / `hermes serve` without `--isolated`) that hosts
     several profiles. Hermes scopes each JSON-RPC call on that socket by a
     `profile` field in the request, and falls back to its own default
     profile when it is missing, so without this field chats can quietly land
     in the wrong profile. Use the profile name exactly as in `hermes profile
     list`, e.g. `sol`. Leave blank for an isolated per-profile dashboard.
3. Tap **Save**. The app validates the settings against the dashboard before
   storing them.

When credentials are set, the app authenticates via the dashboard's
`/auth/password-login` flow and reuses the returned session cookie — the same
mechanism the Hermes desktop client uses.

## Connect remotely with Tailscale

Tailscale gives your phone and Hermes machine a private encrypted network, so you do **not** need to expose Hermes directly to the public internet.

Tailscale website: <https://tailscale.com/>

### Install Tailscale on Android

1. Install Tailscale for Android: <https://tailscale.com/download/android>
2. Sign in with the same Tailscale account/tailnet used by your Hermes machine.
3. Leave Tailscale connected while using the Hermes app.

### Install Tailscale on the Hermes machine

Install Tailscale for your OS: <https://tailscale.com/download>

Examples:

```bash
# macOS with Homebrew
brew install --cask tailscale

# Debian/Ubuntu
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up
```

After the Hermes machine is connected, get its Tailscale address:

```bash
tailscale ip -4
```

You can also enable MagicDNS and use the machine name instead of the `100.x.y.z` IP:

- MagicDNS docs: <https://tailscale.com/kb/1081/magicdns>

### Connect the app over Tailscale

In the Android app connection dialog:

- **Host:** the Hermes machine Tailscale IP, e.g. `100.64.12.34`, or its MagicDNS name
- **Port:** `8642`
- **API Key:** `API_SERVER_KEY`

If using Memory/Cron/Skills/Settings remotely, keep the dashboard reachable on the same Tailscale host at port `9119`.

### Embedded Tailscale (no Android VPN)

On Android, Ares can join your tailnet from inside the app, without the
Tailscale app or an Android VPN (#409). Only the saved Hermes host and port for
that connection go through the in-app node: the chat connection, the dashboard
and voice streams all use it, while other apps, external links, browser
sign-in, WebRTC and radio are not routed.

Which builds include it: Android builds include the embedded node by default,
including the release APKs and the Play build; a self-built APK leaves it out
only when both build switches described in
[`native/tailscale/README.md`](native/tailscale/README.md) are turned off. The
iOS, macOS, Windows and Linux apps do not include it; there the card only says
native Tailscale support is not present, so use the Tailscale app steps above.

1. Save the connection first (host and port as above). The connection must
   not use browser sign-in or a separate dashboard address or port.
2. Open **Settings → Connections → Embedded Tailscale**.
3. Turn on **Use embedded Tailscale for this connection** and paste a Tailscale
   auth key (`tskey-…`). The key is needed for the first registration and is
   cleared after it succeeds.
4. Optional: set a **Control URL** for Headscale, a **Tailnet hostname**, or
   make the node **Ephemeral** so it is removed after it goes offline.

Use a tagged, reusable auth key restricted to this device, and make your
tailnet ACL allow this node to reach only the Hermes host and port.
**Forget node** logs the node out, disables the option and erases the saved
key. If the node is not running, Ares does not fall back to your normal
network for that connection; the connection check says so. Build details are
in [`native/tailscale/README.md`](native/tailscale/README.md).

## Connect over HTTPS

For hosted/reverse-proxy deployments (e.g., Hugging Face Spaces, VPS with nginx/Caddy), enter the full HTTPS URL in the **Host** field:

```text
https://your-hermes-host.example.com
```

If no port is included, the app uses port `443`. If your HTTPS service uses a custom port, either include it in the URL (`https://host.example.com:8443`) or set the Port field to that value before connecting.

Leave the **Port** field blank and the app infers the scheme default — `443` for HTTPS, `8642` for HTTP. A value typed into **Port** is always used as-is, including `8642` over HTTPS (for example a `tailscale serve` endpoint that terminates TLS on the API-server port). A port inside the Host URL (`https://host.example.com:8443`) takes precedence over the Port field.

For HTTPS connections, dashboard drawer screens use the same external HTTPS port. For local HTTP/LAN connections, chat uses port `8642` and dashboard screens use port `9119`.

### Reverse-proxy paths

If your proxy exposes Hermes under URL paths, keep the **Host** field to the origin only and put paths in **Custom proxy and dashboard details**:

```text
Host: https://your-hermes-host.example.com
Port: 443
Gateway path prefix: /profile/peter
Dashboard path prefix: /dashboard
Dashboard behind proxy: on, if the proxy injects dashboard auth
```

With that setup, the app calls gateway routes such as
`https://your-hermes-host.example.com/profile/peter/v1/chat/completions` and
dashboard routes such as
`https://your-hermes-host.example.com/dashboard/api/model/info`.

### Optional client certificates (mTLS)

For an HTTPS proxy that requires a client identity, use the connection editor's certificate import. Pick a PEM certificate/key pair in either order, a combined PEM file, or a PKCS#12 `.p12`/`.pfx` identity. The app asks for a password after selecting a protected file and validates the identity before reporting it loaded. Imports are limited to 1 MiB.

The saved identity applies to that connection's API, dashboard, WebSocket, search and file access. It does not replace API/dashboard credentials or bypass server certificate trust. Private keys remain in app-private files, not Android KeyChain/non-exportable hardware storage; key passphrases use secure credential storage. Encrypted backups can include the portable identity and passphrase, so protect them as credentials. Remove or replace an identity through the connection editor.

Thanks to [@smhc](https://github.com/smhc) for the certificate support and mobile picker improvements. See the [mTLS report and device-specific limits](docs/mtls-report.md).

### Security notes

- Prefer Tailscale/VPN for remote use.
- Do not port-forward the Gateway API Server or dashboard directly to the public internet.
- Rotate `API_SERVER_KEY` if it is shared or exposed.
- Local/Tailscale examples use HTTP, so the private network boundary matters. Use HTTPS for public or hosted endpoints.

## Architecture

```text
Android app (Flutter)
├─ Gateway API Server, port 8642 or HTTPS proxy prefix
│  ├─ GET /api/sessions
│  ├─ GET /api/sessions/{id}/messages
│  └─ POST /v1/chat/completions  (SSE streaming)
└─ Hermes dashboard, port 9119 or HTTPS proxy prefix
   ├─ /api/memory
   ├─ /api/cron/jobs
   ├─ /api/skills
   ├─ /api/model/*
   ├─ /api/auth/ws-ticket → /api/ws  (Remote Gateway JSON-RPC)
   └─ /api/sessions/{id}/messages  (richer dashboard transcript)
```

## Using the app

### Chat screen

- **Send messages:** Type in the input field and tap Send. Enter/Return inserts a new line.
- **Streaming responses:** Replies arrive through Remote Gateway JSON-RPC or legacy REST/SSE. The chat follows new content while you are at the end; scrolling up lets you read earlier messages.
- **Current work:** the responding bar shows the active tool, reasoning or gateway status in either mode. Verbose Mode also exposes retained tool cards, starting collapsed.
- **Verbose mode** — Toggle in the app settings. Off shows the conversation only;
  on exposes retained reasoning, tools, tasks and message metadata in collapsed
  sections. The bottom status bar shows current work in both modes.
- **Markdown rendering** — Assistant messages render markdown (code blocks,
  tables, lists, links and simple `<details>` sections).
- **Hermes GenUI boards** — When the `hermes-genui` plugin and its dashboard
  API are available on the chat's gateway, supported board blocks render in
  the reply. Message buttons continue an idle chat. Unsupported blocks are
  identified and can be read using the plugin's plain-text fallback when
  available; interactive charts, forms and persistent checklist state are
  not yet supported.
- **Message times:** local-clock footers follow your device locale and 12/24-hour setting. A tooltip shows the full date and server-recorded versus device-observed provenance. Missing server times are not guessed. Conversation lists retain relative ages.

### Inspect a delegated task

1. Tap a task row in the parent chat's delegated-task card. The app opens
   **Task timeline** above the chat, as a phone sheet or a wider-screen dialog.
2. Expand recorded tool calls for the server's arguments and results, or expand
   exposed reasoning. **Refresh task history** checks for saved rows;
   **Load older** requests another bounded page. Live previews carry a separate
   label and do not count as recorded transcript rows.
3. Close the viewer or press Back to return to the parent's draft and scroll
   position. The viewer cannot send, steer, stop or watch the child runtime.

Configure authenticated dashboard access for that saved connection first. The
API-server key alone cannot read the richer task transcript. Old tasks without a
durable child-session reference show **Task transcript unavailable**. A gateway
may omit a newer compression segment or older ancestors; **Partial history**
identifies that gap. Refresh can retry, but reopening does not prove complete
history. See [Delegated-task timeline](docs/DELEGATED_TASK_TIMELINE.md) for the
read-only API, identity checks and backend limits.

### Background work and notifications

In the connection's **Settings → Background work**, use **Keep chats active in
the background** to control device-local connection protection. Turning it off
does not stop server work. Use **Battery optimisation settings** to review
Android's restrictions; the app does not request an exemption on startup.

While protection is active, Android requires a foreground-service disclosure.
Hermes uses one service for active chats and separate quiet ongoing entries for
their status. **Settings → Notifications** controls optional alerts, including
an opt-in report of activity in the open chat and a completion sound. The
activity report is off until enabled, counts only input inside the chat
(touches, clicks, keys, and typing or focus in the composer), and is sent on
the chat's existing connection when the gateway accepts it. Panes that share a
connection send one report for the pane used most recently, and leaving the
chat withdraws it at once. Pop-out chat windows follow the same setting. The
completion sound can be the system sound, Mail, Reminder or silent. Mail and
Reminder are original short tones on Android and Apple, and Windows
notification sounds on Windows. While Ares is open
it also plays the chosen sound in the app when a reply finishes (System default
plays a short chime); **Mute app sounds** turns that off. Approvals, other
notification kinds, background notifications from the server and Android Auto
messages keep the system sound. Returning to the app does not mean all chat
notifications should disappear: ongoing work
and other chats retain their own state. Grant or revoke OS notification permission
in Android settings; the app refreshes that status on return without another
startup prompt.

Reopening a stock Gateway chat reattaches to its app-owned turn. After a network
drop or process restart, the app reconciles pending markers with saved server
history. An acknowledgement or a lost connection does not prove completion;
uncertain work remains unresolved and the app does not resubmit its prompt.

For notifications without a live app socket:

1. The server operator installs/enables the paired `server/mobile-push` companion
   and authorises your verified dashboard login. A personal-server owner can be
   explicitly granted current and future chats with `owner_all_sessions: true`;
   restricted accounts keep their restrictions. Installing the APK does not set
   up the server. Follow [Server companion setup](docs/mobile-push-server.md).
2. In the connection's Settings, enable **Background notifications** and accept
   Android's notification permission prompt. On Google-enabled phones, the
   built-in transport needs no separate app, URLs, keys or chat IDs. External
   UnifiedPush is an optional advanced alternative for Google-free devices.
3. Keep/reopen Hermes until **Active**. An encrypted challenge and authenticated
   confirmation establish registration; **Pending** does not mean active. Retry
   after a connection failure. If no supported transport or server is available,
   the app explains the prerequisite rather than reporting success.
4. Disable background notifications to revoke consent. Local delivery stops
   before server revocation; failed remote revocations remain pending for retry.

One installation binds one saved connection. Automatic subscriptions cover only
that login's currently authorised durable chats, including future chats allowed by
server policy—not other users or profiles. Existing selected-session subscriptions
are not silently expanded; disable and enable again to choose automatic scope.

The built-in transport uses Google's network and Play Services, but bundles no
Firebase or proprietary Google messaging SDK. Devices without working Play Services
need a compatible external distributor. See the [dependency licence notice](third_party/embedded-push-notice.md)
for the upstream licence discrepancy and pre-release review requirement.
Push hints and notifications omit
chat text; a tap resolves its destination through the authenticated server feed.
Push cannot approve an action or resubmit a prompt. See
[Android UnifiedPush setup and privacy](docs/mobile-push-android.md).

Delivery remains best-effort. Force stop, OEM battery controls, Doze, offline
devices, distributor availability and notification permissions can prevent or
delay it. A foreground service or battery exemption does not guarantee a live
connection, and push requires its own working server/distributor setup.

### Voice chat

The chat input bar has two voice controls:

| Button | Icon | What it does |
|--------|------|-------------|
| **Mic** | 🎤 / 🎤🔴 | Tap to start voice dictation. Speak your message — it appears in the input field and sends automatically when you pause. Tap again (or the red stop icon) to cancel. |
| **Voice reply toggle** | 🔊 / 🔇 | Toggles whether Hermes reads its response aloud after a voice-input message. On = 🔊 (volume up), Off = 🔇 (volume off). |

**How voice replies work:**

1. Tap the mic, speak your question, and wait for the recognition to finish (the text appears and auto-sends).
2. Hermes streams its response as text in the chat as usual.
3. After the full response arrives, if the voice reply toggle is on (🔊), the app reads the response aloud using text-to-speech.

Voice replies **only** trigger when you send a message via the mic button. Typed messages produce text responses only.

#### Setting up text-to-speech (Android)

Spoken replies require Google Text-to-Speech to be installed and configured on your device. The app uses the device's built-in TTS engine — it does not bundle its own voices.

**Step-by-step:**

1. **Install Google Text-to-Speech** — If not already on your device, install from the Play Store: [Google Text-to-Speech](https://play.google.com/store/apps/details?id=com.google.android.tts)
2. **Set as default engine** — Settings → Accessibility → Text-to-speech output → Preferred engine → **Google Text-to-Speech**
3. **Download voice data** — In the same TTS settings screen, tap the gear icon ⚙️ next to Google Text-to-Speech → Install voice data → select **English (Australia)** or your preferred English voice → download
4. **Check media volume** — TTS uses the **media** audio stream, not the ringer. Turn up media volume and make sure your phone isn't in silent/vibrate-only mode.
5. **Test TTS** — In the TTS settings screen, tap "Play" to hear a test phrase. If you hear it, the app should work.

**Troubleshooting voice:**

- **Mic button does nothing** — Speech recognition may be unavailable on your device. Ensure Google app is installed and has microphone permission.
- **Voice reply toggle is on (🔊) but Hermes doesn't speak** — Google TTS is likely not installed or has no voice data downloaded. Follow the TTS setup steps above.
- **Hermes speaks quietly or too fast** — Adjust speech rate and volume in Settings → Accessibility → Text-to-speech output.
- **Recognition is inaccurate** — Speak clearly, reduce background noise, and check that the device's system language includes English.

### Session list

- Browse all Hermes sessions.
- Tap a session to open its chat.
- Use a chat's **⋮** menu to **Pin on this device** or **Unpin on this device**.
  Pinned chats appear first in the Workspace Chats browser and the classic
  session list. Filters and search still apply, and the pin is only stored in
  the Android app, not synced to the Hermes server.
- Pull to refresh the session list.
- Create a new session from the session list header.

### Navigation drawer (☰)

Access these dashboard-powered screens:

- **Memory:** read the connected profile's saved `USER.md` facts and `MEMORY.md` agent notes, not an external-provider or complete conversation-memory catalogue.
- **Cron Jobs** — List all scheduled cron jobs. Trigger, pause/resume, create, edit, or delete jobs.
- **Skills** — Browse available Hermes skills with descriptions and trigger conditions.
- **Settings** — View and change the configured Hermes model, theme preference, and verbose mode.

### Theme

Choose **Gold, Purple, Orange, Green, Blue, Red, Teal, Pink, Indigo or Cyan** in **Settings → Appearance**, or use the palette button on the connection screen before connecting. Select **Dark**, **Light** or **System** independently of the palette.

The palette applies to the whole app, including existing chats, code blocks, dialogs and navigation. Choices persist across restarts and encrypted backup/restore. The launcher icon and native splash retain their branding. See [Appearance and themes](docs/APPEARANCE_THEMES.md).

### Cron job management

The Cron Jobs screen supports full CRUD:

- **List** — See all jobs with status (enabled/disabled), next run, and schedule.
- **Create** — Tap **+** to add a new job with schedule (cron expression or interval), prompt, and optional skills.
- **Edit** — Tap a job to modify its schedule, prompt, skills, or status.
- **Trigger** — Manually run a job immediately.
- **Pause/Resume** — Toggle job enabled state.
- **Delete** — Remove a job (with confirmation).

## iOS, iPadOS and macOS (Apple port)

Ares ships the **same Dart chat client** on iOS/iPadOS and macOS (bundle id
`com.hermesagent.ares`, display name **Ares**) alongside Android. The Apple
bundle id deliberately differs from the Android application id
`com.hermesagent.hermes_android`: App Store Connect's bundle-id form rejects
underscores, so `com.hermesagent.ares` was registered for the iOS/macOS app
container. This is a native Flutter port, not an APK wrapper or a web shell. Deployment
floors for current source builds are **iOS 16.4** and **macOS 13.0**; the Xcode 27 / Flutter 3.44 runner
uses arm64-only `ARCHS` and a Podfile deployment-target clamp because Xcode 27
rejects the older Flutter ancillary targets.

Current source iOS builds also include **bundled Local Hermes** in the standard
Runner app, exposed in onboarding and Settings without an experimental flavor.
It can use a cloud provider without downloading a model; optional pinned local
inference is foreground-only and still needs physical-device qualification.
See [bundled iOS runtime and release gates](docs/local-runtime/bundled-ios.md).
Previously published App Store/IPA versions linked above retain their published
requirements; these source changes do not imply a new store release.

### Adaptive layout (size-driven, never a device-name check)

| Window width | Behaviour |
| --- | --- |
| `< 600 pt` | Normal phone navigation/stack: bottom `NavigationBar` (Classic), modal sessions drawer (NextGen). |
| `600..<840 pt` | Navigation rail where appropriate; NextGen keeps the drawer with a sidebar toggle. |
| `>= 840 pt` (and `>= 480 pt` tall) | Productive wide layout: **list + detail** in Classic (sessions list beside an inline conversation) and a **docked sessions sidebar** beside the chat in NextGen. |

The same code serves an unfolded foldable, an iPad in Split View, and an
arbitrarily resized Mac window. Selection, session-list filters, composer
drafts and scroll state survive resize/fold: Classic keeps every visited pane
mounted in its `IndexedStack`, and NextGen reuses one `NgChatController`
(`ObjectKey(chat)`) plus one keyed `NgSessionsSidebar` state as it moves
between the drawer and the docked pane. Folding a Classic wide window back to
compact re-homes the inline chat as a full-screen route.

### macOS desktop polish

- Keyboard shortcuts: `Cmd+N` new chat, `Cmd+K`/`Cmd+F` search, `Cmd+,`
  settings, `Cmd+1..4` switch destinations/pages. Plain `Enter` sends the
  composer and `Shift+Enter` inserts a newline.
- A purposeful commented sidebar/rail, readable content widths, full-width
  transcript/code views, hover/pointer-aware controls, Dynamic Type, dark
  mode, safe areas and accessible labels/targets.

### Apple platform notes

- Local notifications use `DarwinInitializationSettings`/`DarwinNotificationDetails`
  with Approve/Deny categories and passive permission checks; the secure
  credential stores use `MacOsOptions(usesDataProtectionKeychain: false)` so
  ad-hoc local macOS builds do not fail with `errSecMissingEntitlement`.
- Native Swift channels implement PDF preview, voice-fragment duration/join
  (AAC M4A), and cached-file export via `UIDocumentPicker` / `NSSavePanel`.
- Privacy usage strings are present only for features actually used:
  microphone, speech recognition, camera and photo library (iOS/macOS), plus
  local-network access for gateway connections.
- **Android-only features are hidden, not broken:** the foreground/background
  work service, battery-optimisation prompts, embedded FCM push bridge and the
  Android hands-free wake-word service do not apply to Apple platforms and are
  omitted there. The in-app GitHub updater is removed on every platform.
- **Known limitations:** background execution follows iOS/macOS rules (no
  Android-style foreground service), so a backgrounded turn is reported via
  local notifications rather than a persistent socket. `image_picker` camera
  capture is unavailable on macOS (gallery/file import works). Apple builds
  must be code-signed/provisioned by the release owner; local ad-hoc builds
  are unsigned.

### Build & verify

```bash
flutter pub get
flutter analyze                       # excludes build/** (SPM checkouts)
flutter test                          # includes apple_adaptive_layout_test.dart
flutter build ios --simulator         # unsigned simulator build
flutter build macos --release         # unsigned/ad-hoc local build
```

Signed App Store archives, notarisation, upload and metadata are owned
centrally and are **not** performed here. Releases carry a Developer ID signed,
notarised DMG of the Mac App Store build and an unsigned IPA for sideloading.

## Windows

Ares runs on Windows 10 (1809 or later) and Windows 11, x64, from the same
Dart sources as the Android, iOS and macOS apps. The app is `ares.exe`,
version `5.0.5`, distributed on the [Microsoft Store](https://apps.microsoft.com/detail/9nc2ds1m30dd)
as an MSIX and as an installer on the [releases page](https://github.com/rusty4444/ares/releases) once published.

What is specific to Windows:

- **Runner** (`windows/runner`): one Ares window per user. A second launch
  brings the running window forward and exits.
- **Saving large attachments**: a native save dialog copies the downloaded
  file to the place you choose (`ares_platform.cpp`, channel
  `com.hermesagent.hermes_android/attachment_save`). Only files Ares itself
  downloaded to its temporary folder can be saved this way.
- **PDF previews** are rendered in Dart with `pdfx` (PDFium), inside the same
  size limits as the other platforms.
- **Voice drafts**: recording uses the `record` plugin. Measuring a draft and
  joining it after pause/resume uses the `ffmpeg.exe` and `ffprobe.exe` that
  ship in an `ffmpeg` folder beside `ares.exe`. Ares only ever runs that
  bundled copy.
- **Notifications**: Classic and NextGen use Windows toasts
  for background replies and requests. Category controls, the test
  notification, the completion sound and optional chat activity sharing are
  the same controls as on the other platforms; Windows plays the chosen
  completion sound as a Windows notification sound.
  Turn notifications on or off in Windows **Settings → System → Notifications**.
  Installed, portable and MSIX builds all post toasts: an unpackaged copy
  registers its own per-user notification identity when it starts.
  [Native verification and remaining gates](docs/windows-notifications.md).
- **Android-only settings** (mobile push and background work) are hidden.

### Build

On a Windows machine with Flutter and the Visual Studio C++ tools. `nuget.exe`
must be on `PATH`: the `flutter_tts` plugin needs it and the build stops
without it.

```powershell
flutter pub get --enforce-lockfile
flutter build windows --release
```

The app is written to `build\windows\x64\runner\Release`.

Windows builds do not check GitHub for updates. Update through the Microsoft
Store for Store installs, or use the releases page for manually installed
builds. No platform includes an in-app update check or APK installer.

### Test

```powershell
flutter analyze
flutter test
```

`test/windows_voice_tools_ffmpeg_test.dart` runs the voice-draft tools against
real FFmpeg executables. It is skipped unless both are named:

```powershell
$env:ARES_TEST_FFMPEG = 'C:\path\to\ffmpeg.exe'
$env:ARES_TEST_FFPROBE = 'C:\path\to\ffprobe.exe'
flutter test test/windows_voice_tools_ffmpeg_test.dart
```

### Package

1. Copy an **LGPL** FFmpeg build (`ffmpeg.exe`, `ffprobe.exe` and their DLLs)
   into `build\windows\x64\runner\Release\ffmpeg`, and its licence text and a
   link to its source into `Release\licenses`. Ares is MIT-licensed; do not
   ship a GPL build of FFmpeg with it.
2. Remove the `.lib`, `.exp` and `.pdb` files from `Release`.
3. Build the package:

```powershell
dart run msix:build --build-windows false
dart run msix:pack
```

`pubspec.yaml` holds the identity used for sideloading. A Microsoft Store
package must instead carry the values Partner Center shows under
**Product identity**, and its display name must be the reserved product name.
Pass them on the command line to both commands:

```powershell
--store --identity-name <Package/Identity/Name> `
  --publisher <Package/Identity/Publisher> `
  --publisher-display-name <PublisherDisplayName> `
  --display-name "<reserved product name>" --version 5.0.5.0
```

Between `msix:build` and `msix:pack`, edit `Release\AppxManifest.xml`:

- `Application Id`: msix derives `hermesandroid` from the Dart package name.
  Set it to `Ares`. Windows treats it as part of the app's identity, so it
  must not change after the first release.
- `uap:VisualElements DisplayName` and `uap:DefaultTile ShortName`: set to
  `Ares` so the Start menu shows the short name.

To upload, put the `.msix` at the root of a ZIP and name it `.msixupload`.
Partner Center signs Store packages, so the package is left unsigned.

### Test installer

A Store package cannot be installed until Microsoft has signed it. To try the
same files on a PC, build the Inno Setup installer from an unpacked copy of the
package. It installs for the current user and needs no administrator rights:

```powershell
ISCC.exe /DSourceDir=C:\path\to\unpacked-msix windows\installer\ares.iss
```

The installer is unsigned, so Windows SmartScreen asks for confirmation before
running it.

## Development

```bash
cd hermes-android
flutter pub get
flutter analyze
flutter test
flutter run -d android
```

## Build release APKs

```bash
flutter clean
flutter pub get
flutter build apk --release --split-per-abi
mkdir -p release-apks
cp build/app/outputs/flutter-apk/app-*-release.apk release-apks/
```

`pubspec.yaml` declares the base Android `versionCode`. The F-Droid ABI-split
block in `android/app/build.gradle.kts` derives per-ABI codes as
`base * 10 + ABI code` (armeabi-v7a = 1, arm64-v8a = 2, x86_64 = 3), so the
codes stay ordered armeabi-v7a < arm64-v8a < x86_64 as fdroiddata requires.
For v5.0.5, base `5005` produces codes `50051`/`50052`/`50053`.
Before publication, CI verifies all three actual APKs: package, version, ABI,
effective code, production signer and required licence/source assets. Releases
include checksums and exact-commit source/relink materials. Release-floor checks
continue to apply to the base value and must not rely on the ABI digit alone.

Build the separate Google Play bundle with Play-managed updates:

```bash
ARES_PLAY_BUILD=true flutter build appbundle --release --no-pub \
  --dart-define=ARES_PLAY_BUILD=true
```

The Play bundle is `build/app/outputs/bundle/release/app-release.aab`. CI verifies
its package, base version code, target API, absent package-install permission
and production upload signer, then uploads it as the `ares-play-app-bundle`
workflow artifact. It is not added to the GitHub APK release asset set.

Output files:

```text
build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk
build/app/outputs/flutter-apk/app-x86_64-release.apk
```

## Release checklist

Every release PR must complete [`CODE_QUALITY_CHECKLIST.md`](CODE_QUALITY_CHECKLIST.md) before tagging or publishing APKs. The checklist covers analysis, architecture, UX, security, release, and manual smoke-test checks.

Minimum release flow:

1. Update `pubspec.yaml` version.
2. Complete `CODE_QUALITY_CHECKLIST.md` and record any exceptions in the release PR.
3. Build split release APKs.
4. Tag the release, e.g. `v1.0.0`.
5. Create a GitHub Release with all APK assets.
6. Replace the generated release body with `docs/releases/X.Y.Z.md`, then add the
   exact-commit workflow, review and published-asset verification receipts. The
   release is not complete with generated notes alone.
7. Confirm the repository visibility and release assets on GitHub.

## Troubleshooting

### I can see sessions but dashboard drawer screens fail

Chat/session features use port `8642`. Memory, Cron Jobs, Skills, and Settings use the dashboard on port `9119`. Start the dashboard with `--host 0.0.0.0` and make sure port `9119` is reachable over Wi-Fi or Tailscale.

### Chat fails with an auth error

Check that the Android connection's API key matches `API_SERVER_KEY` from the Hermes machine (`~/.hermes/.env`).

### The app cannot find the host

- Verify phone and host are on the same Wi-Fi or same Tailscale tailnet.
- Try the raw IP before a hostname.
- Check local firewall rules for ports `8642` and `9119`.
- On Android, ensure the app has network permission (granted by default).

### Streaming stops or messages don't appear

- The SSE connection may have timed out. Pull to refresh the session list and re-enter the chat.
- Check reachability with `curl http://<host>:8642/health`. This public endpoint does not validate the API key; session/model reads require Bearer authentication.
- If using a reverse proxy, ensure it supports long-lived SSE connections (no aggressive timeouts).

### Dashboard screens show empty or error

- Verify the dashboard is running with `--host 0.0.0.0` and a configured password/OAuth authentication provider or trusted proxy. Current Hermes ignores the deprecated `--insecure` flag rather than disabling authentication.
- If the dashboard is password-protected, set the username/password under **⋮ → Dashboard / Proxy Settings** (or **Custom proxy and dashboard details** when adding the connection). A 401 here means the credentials are wrong.
- If the dashboard sits behind a reverse-proxy path, set **Dashboard path prefix**. If the proxy injects dashboard auth, enable **Dashboard behind proxy** so the app sends clean requests.
- Check the dashboard port matches the connection (default `9119` for local/Tailscale, same HTTPS port for hosted; override it in Dashboard / Proxy Settings if needed).
- The dashboard must be on the same host as the Gateway API Server for the app's drawer to reach it.

### Voice dictation or spoken replies aren't working

- **Spoken replies not working** — Install Google Text-to-Speech, set it as the default engine, and download English voice data. See [Setting up text-to-speech](#setting-up-text-to-speech-android) above for step-by-step instructions.
- **Speech recognition not working** — Ensure the Google app is installed and has microphone permission (Settings → Apps → Hermes → Permissions → Microphone).
- **Voice reply toggle is off** — Check the speaker icon in the chat input bar: 🔊 = on, 🔇 = off. Tap it to enable spoken replies.
- **Media volume is zero** — TTS uses the media audio stream, not the ringer. Turn up media volume with the physical volume buttons while on the home screen.
- **Hermes speaks but audio is quiet or fast** — Adjust speech rate and volume in Settings → Accessibility → Text-to-speech output.

### Host field examples

The app accepts any of these forms and normalizes them when saving:

```text
192.168.1.50
192.168.1.50:8642
http://192.168.1.50:8642
100.64.12.34
hermes-machine.tailnet-name.ts.net
https://your-hermes-host.example.com
https://your-hermes-host.example.com:8443
```

For hosted paths such as `https://your-hermes-host.example.com/profile/peter`, enter `https://your-hermes-host.example.com` as the host and `/profile/peter` as the **Gateway path prefix**.

## Project structure

```text
lib/
├── main.dart                          # App shell, saved connections, navigation drawer
├── core/
│   ├── models/
│   │   ├── attachment_draft.dart       # File-backed image/file composer model
│   │   ├── connection.dart             # SavedConnection model and host normalization
│   │   └── session.dart                # Session model
│   ├── screens/
│   │   ├── session_list_screen.dart   # Session browser
│   │   ├── chat_screen.dart           # Remote Gateway and legacy REST/SSE chat
│   │   ├── settings_screen.dart       # Model/theme/app settings
│   │   ├── memory_screen.dart         # Memory viewer
│   │   ├── skills_screen.dart         # Skills browser
│   │   └── cron_screen.dart           # Cron job manager
│   ├── services/
│   │   ├── attachment_draft_service.dart # Cache, sanitization, limits, upload order
│   │   ├── connection_manager.dart    # Saved connections, Gateway API, Dashboard API
│   │   └── ws_client.dart             # Active Remote Gateway JSON-RPC transport
│   └── utils/
│       └── responsive.dart            # Phone/tablet breakpoints
└── assets/
    └── icon/
        └── icon.png                   # App icon source
```

## Credits

- **Kyllene** by Giton22 (MIT) — the NextGen interface adapts its design,
  copy and single-login connection model; see `third_party/NOTICE.md`.

- **esc247** — added the M3 Expressive floating composer pill, last-reply
  quick-action chips, and foldable cover-screen layout improvements in PR #271
  (v3.2.8), in-app APK download, SHA-256/certificate verification, and
  installer handoff in PR #270 (v3.2.7), slash-command autocomplete and
  `commands.catalog` / `slash.exec` Gateway integration in PR #269 (v3.2.6),
  and per-chat model-picker search with provider/selection and compact-layout
  regression tests in PR #248 (v3.2.1). Original commits preserved.
- **simplaerai-sv** — added the Ukrainian locale, persistent in-app language
  selector, and related regression tests in PRs #261, #258, #257, #256 and #255
  (v3.2.3). Original commits preserved.
- **manuelanguitatrejo** — reported and fixed dashboard password sign-in against
  the gateway Webapp's suffixed session cookie and sign-in binding, with
  regression tests (#281, PR #282, v4.0.5), fixed NextGen profile
  preselection on multiplexed gateways with regression tests (PR #292,
  v4.0.9), replayed open requests after the catch-up resume (PR #295,
  v4.0.10), and offered the profile chooser after sign-in on gated gateways
  (PR #296, v4.0.10). Original commits preserved.
- **Thaeland** — kept NextGen history paging alive while a running turn grows
  the chat, with regression tests for page-aligned growth and long tool-heavy
  turns (PR #275, v4.0.5), then carried the paging overlap forward so growth
  bursts never re-fetch shown rows and a live turn's stored rows stop paging
  back in (PR #284, v4.0.7). Original commits preserved.
- **Thaeland** — scrolled the transcript to the end when the keyboard opens,
  edge-triggered and composer-focused (PR #300, v4.0.11), and made `/new` and
  `/reset` start a fresh session locally like the desktop instead of the
  headless slash worker (PR #301, v4.0.11), with regression tests. Original
  commits preserved.
- **Thaeland** — narrowed the chat model pickers to the providers actually configured on the gateway, keeping pinned pairs and local-runtime/MoA rows, with widget tests and independent reviews (PR #381, v4.0.19). Original commits preserved.

**AI assistance:** Hermes Agent assists with implementation, research, code
review and regression tests, including the saved-memory viewer and compact chat
details in v2.1.33. Existing contributor credits below remain unchanged.
Automated checks do not substitute for device validation; release notes list
the checks performed.

- **shmuelsash** — reported the Hermes 0.23.x `prompt.submit` refusal with a
  source-level diagnosis of the missing `submission_id` (#285, v4.0.7), then
  the `session.create`/`session.resume` invalid_params refusals on Hermes
  0.23.2 with a source-level diagnosis (#291, v4.0.9).
- **bruno-keeper** — reported the NextGen chat list stopping at one or two
  conversations on cron-heavy gateways, with measured page evidence and a
  source-level diagnosis (#297, v4.0.10).
- **Susensio** — reported the NextGen Read aloud / code-copy regression with a
  source-level comparison against Classic (#288, v4.0.8), on behalf of a user.
- **igitur** — reported the REST/API-server approval path regression (#229) with
  server-side frame evidence and a precise reproduction of the malformed SSE
  choices crash.
- **mordekai-lab** — fixed approval-dialog route ownership and added navigation
  regression tests in PR #220 (v3.0.5), then made mobile notifications clearer
  and more private with regression tests in PR #224 (v3.0.6). The original
  commit history is preserved.
- **smhc** — contributed optional imported client certificates in PR #166, then
  improved Android/iOS certificate picking, protected-file password entry and
  loaded-certificate layout in PR #187, including a physical Android mTLS report.
  Maintainer follow-ups cover encrypted PEM imports and certificate-chain parsing.
- **krotname** (Andrei Ovcharenko) — fixed duplicate final answers after
  Gateway interim previews, including late reasoning and widget regressions
  (PR #153, v2.1.23). A maintainer follow-up handles exact-match edge cases.
|- **simplaerai-sv** — kept the attachment composer, multiline captions, and
  Send button usable above the keyboard across narrow, landscape, and
  large-text layouts, with focused widget regressions in PR #139 (v2.1.18), then
  added resumable voice drafts with screen-awake handling and transcription
  admission in PR #261, preserved manual scroll pause across streaming
  snapshots in PR #258, restored the nested workspace viewport through keyboard
  lifecycle changes in PR #257, added defensive shared-intent Parcelable parsing
  in PR #256, and contributed Ukrainian locale plus a persistent in-app language
  selector in PR #255 (v3.2.3).
|- **dadofsambonzuki** — fixed batch clarification navigation so answering a
  question does not dismiss the chat or another prompt (PR #145, v2.1.22).
- **HorCyChangGenitek** — reported and documented the API-only model-picker
  failure that incorrectly required the Desktop Dashboard on port `9119`
  (#129). Fixed in v2.1.17.
- **maebahesioru** — corrected Gateway session liveness handling with focused
  regressions in PR #121 (v2.1.9), added complete Flutter localisation and
  on-device Japanese QA in PR #115 (v2.1.11), then added Android per-app locale
  support and the bounded idle-session fallback in PRs #125 and #123 (v2.1.12),
  selectable message text with dark-theme and localisation coverage in PR #127
  (v2.1.13), and accessible single-line navigation labels across every shipped
  locale in PR #126 (v2.1.14), followed by desktop-parity notifications in PR
  #128 and durable per-chat drafts with live status refresh in PR #131
  (v2.1.15).
- **igitur** — diagnosed and fixed explicit HTTPS port handling (PR #111) and
  preserved running Hermes turns when leaving a chat (PR #113), with focused
  regression coverage for both fixes (v2.1.8). They also added the in-app
  GitHub release update check, translations, and initial regressions in PR #143
  (v2.1.20). They contributed Compact chat density and persistent tool-card
  expansion with widget regressions in PRs #147 and #148 (v2.1.22).
- **Thaeland** — contributed the extensive stock-gateway compatibility and
  reliability work in PR #106: durable reconnect recovery, Projects and Chats
  wire-contract fixes, safe pagination and folder ownership, transport
  hardening, and the accompanying regression suite. Released in v2.1.7. They
  later added secure inline `MEDIA:` delivery cards and the complete gateway
  file-type contract in PR #137 (v2.1.15), then turn-bounded Android foreground
  keep-alive for backgrounded Gateway chats in PR #152 (v2.1.24). A maintainer
  follow-up closed shutdown edges while preserving their commit history. Their
  explicitly AI-labelled 3.0.0/3.0.1 audit (#207) prompted the independently
  reproduced [audit fixes and finding dispositions](docs/audit-207/README.md).
- **spsDrop** — reported that Android could not connect through a private
  Caddy/Tailscale gateway whose CA was installed in the device trust store
  (#108). Fixed in v2.1.6.
- **kon1z** — supplied the detailed tablet reproduction, measurements, and root-cause analysis for clipped long messages (#104). Fixed in v2.1.4.
- **AletheiaVox** — Hermes-profile plumbing on the Desktop Gateway socket (PR #98): optional profile field on connections, injected into every JSON-RPC payload so machine-level dashboards scope chats to the right profile. Merged in v2.1.3.
- **software-greg** — gateway-less chat model listing and application (PR #97). Merged in v2.1.3.
- **realchrisolin** — removed the hardcoded desktop gateway URL default and made optional connection fields clearable (PR #86). Merged in v2.1.3.
- **Thaeland** — diagnosed that Project chats were blocked on stock Hermes gateways (#100) and contributed the cwd-based fallback and stock `session.create` wire shape so Project chats open everywhere (PR #102). Merged in v2.1.2.
- **CarlosReyesPena** — community daily-driver workspace edition (PR #88): Workspace shell with Home/Projects/Chats/Activity/More, gateway projects integration, three-mode session search (on-device / FTS5 full-text / AI-assisted), encrypted config backup & restore, quick-chat lifecycle and share intents, capability discovery, and 900+ tests. Merged in v2.1.0.
- **CristianGCiocoi** — community Remote Gateway edition: unified JSON-RPC transport, per-chat model selection, multi-attachment uploads, durable turn recovery, voice dictation, gateway contract test suite, and the comprehensive CHANGELOG. Merged in v2.0.0.
- **AI-Guru** — detailed review, independent testing, and scroll-offset bug identification for the community edition.
- **grunjol** — technical review and transport-architecture feedback for the community edition; also contributed PR #68: reverse-proxy path prefix and proxied dashboard support.
- **louquillio** — contributed PR #74: session source filters in Settings.
- **sternbergm** — contributed PR #67: password-protected dashboards and configurable dashboard port.

## License

Application code is distributed under the [MIT License](LICENSE), as previously
declared in this README. Copyright (c) 2026 Sam Russell and contributors. The
canonical file records those existing terms, not a relicensing of third-party
code or assets. Contributor attribution and source history are preserved.

The [historical contribution evidence](docs/licensing/README.md) records the
pre-existing MIT declaration and applicable contribution terms, including
PR #88. See [the scoped third-party inventory](third_party/NOTICE.md) for
additional template and build-material attribution.

Third-party components retain their separate terms:

- **Cinzel font:** [SIL Open Font License 1.1](assets/fonts/OFL.txt), copyright
  2020 The Cinzel Project Authors.
- **Embedded FCM distributor 3.1.0:** the retained upstream
  [LGPL-2.1-or-later licence](third_party/licenses/embedded-fcm-distributor-LGPL-2.1.txt),
  copyright 2022 Simon Gougeon. See the [Library notice](third_party/embedded-push-notice.md)
  for the POM/source licence discrepancy and the
  [local source/relink instructions](third_party/embedded-push-relink.md).
- Other dependencies retain their own copyright and licence notices.

The full application, Cinzel and embedded Library notices, including the local
Library source/relink instructions, are available offline in **Settings → About
→ Licences** (the label follows the device language). That page also includes
Flutter's dependency notices. See [NOTICE.md](NOTICE.md) for attribution and
community-edition status.
### Reviewable voice-message drafts

Record a message in short sections, pause while reading a long reply, continue recording, preview, then submit one combined message. See [Voice message drafts](docs/VOICE_MESSAGE_DRAFTS.md).