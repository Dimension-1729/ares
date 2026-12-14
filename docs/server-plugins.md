# Server plugins

**More → Server plugins** lists the Hermes plugins that Ares features rely on, says whether the connected server has each one, and offers **Install on this server** for the missing ones and **Switch on** for the ones that are installed but off.

| Plugin | What it is for | Where Hermes gets it | What an install leaves for you to do |
|---|---|---|---|
| `ares_browser_view` | [Host browser](host-browser-view.md) | This repository, `hermes_plugins/ares_browser_view` | Nothing |
| `camofox` | The browser Hermes drives, which Host browser shows | Hermes's plugin catalogue | Run a Camofox browser server and set `CAMOFOX_URL` on the Hermes server |
| `mobile-push` | [Background notifications over UnifiedPush](mobile-push-server.md) | This repository, `server/mobile-push` | Create the signing key and settings on the server, as the push guide describes |
| `hermes-mobile-app-connector` | Pairing this device for push notifications | Hermes's plugin catalogue | Give it a push relay it can reach |
| `ares-push-relay` | Delivering the connector's notifications to Ares | This repository, `server/ares-push-relay` | Start the relay service on the server with `server/ares-push-relay/install.sh` |
| `ares_phone` | [Phone use](phone-use-remote-setup.md) when the chat runs on the server | This repository, `hermes_plugins/ares_phone` | A Hermes with client tool support; older servers need the patch in the phone use guide |

## What the button does

- Ares asks the connected Hermes to run its own installer (`plugins.manage` → `install`, with `enable`). Hermes downloads the plugin, scans it, and refuses it if the scan blocks it; Ares shows the reason. Ares itself copies no files and runs no commands on the server.
- Nothing is installed or switched on until you confirm. The confirmation names the plugin, where it comes from and what else the feature needs.
- A plugin from this repository is installed at one exact commit, the one this build of Ares was tested with, never from a moving branch. A catalogue plugin is installed at the commit Hermes's catalogue has reviewed.
- If a plugin does not work after installing, restart the gateway from **Host** (the page has a button that opens it). Ares never restarts the server from this page. A restart interrupts running chats.
- A Hermes too old to have `plugins.manage` cannot list or install plugins from Ares; the page says so. Install by hand as each guide describes.

## For maintainers

The list and the pins live in `lib/nextgen/data/server_plugins.dart`. `test/server_plugins_test.dart` holds a digest of each plugin folder: change a plugin and the test fails until the pin points at the commit containing the change and the digest is updated.
