## [5.5.6] - 2026-12-20

Prepared as `5.5.6+6067`; unpublished and awaiting physical-device testing and distribution gates.

- **Responsive groups:** conversation history is displayed without waiting for optional roster, capability or migration details. Initial loads and periodic refreshes share one request flight, with one trailing refresh rather than superseding each other.
- **Immediate sent-message feedback:** a matching positive group-send receipt displays the message immediately, even while history is slow or persistence is lagging. Canonical history replaces it by exact event ID; unknown or refused sends do not manufacture a delivered bubble or resend automatically.
- **Custom models in both picker styles:** use the pencil control in the list search field or wheel header, select a configured provider and type the model ID. Blank entry and Cancel change nothing; selection uses the existing model-switch path.
- **Collapsed tool batches:** normal chats show consecutive tool calls under one collapsed line in either bubble layout. Expand to inspect every call; streaming updates preserve your choice, and reopening starts collapsed again.
- **Also since 5.5.5:** group the chat list by project folder, use local `/steer` on busy sessions and queue attachments, and back up NextGen settings with live restoration.

## [5.5.5] - 2026-12-19

Prepared for every platform as `5.5.5+6066`; pending CI, builds and store gates. Covers all changes since published 5.5.4 and retains its complete release ancestry and every prior feature.

- **Composer handoff and recovery:** accepted sends hand off immediately while you can prepare the next draft; definite refusals restore only the draft they still own. Queue retries reuse the same submission ID.
- **Quiet and Verbose chat:** runtime process batches are hidden with Verbose off and start collapsed with Verbose on. Reasoning, plain table cells and incremental artifact-history scans avoid repeated work without changing saved content.
- **Photos, backups and models:** photo sanitising and backup encryption run in workers. Lost photo picks are recovered only into their stable draft; bubble avatars are bounded. Local model downloads are verified before atomic publication, and wake-word work is reduced.
- **Connections and background work:** edited connections are checked over the tailnet without losing LAN results on timeout. Ongoing notifications are deduplicated, background context polling pauses, and notification bindings use a per-install HMAC. Open legacy dashboards are refused and credential checks cover more paths.
- **Desktop and shared chats:** native tools end process trees, voice tools are bounded, cron edits are fenced and bad Windows resizes keep the shell open. Shared rosters are read once per refresh, mention bots are cached and Fleet SSH output is cleaned incrementally. Slavic plurals and booster token handling are corrected.
- **Server update required for mobile push:** transaction and outcome-consent checks, sending outside the write lock, targeted wakes, safe pruning, parallel relay fan-out and failover require the compatible mobile-push plugin/server update. Upgrading Ares alone does not update an existing server or broaden notification consent.

Pack-of-Pups is **not added**. The audit is **not all complete**. No benchmark speed-up is claimed. Full integrated tests, native/device checks, signed builds and store submission remain release-owner gates; these notes are not evidence that those gates passed.

## 5.5.4 public release preparation — base 6064 (pending CI, builds and store gates)

- **Slash commands work through Ares where an app route exists:** `/discard` resolves recovered unknown admissions through `prompt.resolve_unknown` with each admission's own execution generation, never replays the lost prompt, and works bare or with an admission ID. `/queue` uses the shared canonical queue; Clear, Retry, bare Compress, History, Export, Branch, Rewind and Checkpoints use existing app controls. Other commands retain their exact gateway dispatch and definite refusals never become prompts.
- **Recovery is fenced against stale snapshots:** a delayed older empty session snapshot cannot erase a newer actionable lost admission. Command copy and the new What's New entry are translated in all 15 locales.
- Prepared identity `5.5.4+6064` for every platform. Windows uses `5.5.4.0`. Android splits `60641`–`60643`, full ARM64 `60644`, Play `60649` and Automotive `1000006064` stay above published 5.5.3 and every earlier build.

## 5.5.3 public release preparation — base 6063 (pending CI, builds and store gates)

- **Complete guided setup and local use:** the unpublished 5.5.2 onboarding, Nous sign-in and task-deletion work is included, with local Hermes and on-device models on supported devices.
- **Group fixes:** blocked reasons come from task events, exact room-owned member chats can be opened, and the compatible Core updater carries the server navigation fix.
- Prepared identity `5.5.3+6063` for every platform. Windows uses `5.5.3.0`. Android splits `60631`–`60633`, full ARM64 `60634`, Play `60639` and Automotive `1000006063` stay above the 5.5.2 draft and published 5.5.1.

## 5.5.2 public release preparation — base 6062 (pending CI, builds and store gates)

- **Guided first run on every platform:** choose where Hermes runs, install it on a Mac or Linux computer over SSH, or use a command or QR code. Existing Hermes installations are never reinstalled, given a new password or restarted.
- **Nous Portal and first agent:** sign in after connecting, then name the first agent and describe its purpose without replacing its existing SOUL.
- **Sign-in return:** the provider catalogue refreshes after the browser closes, with one readback retry and a refresh even when the sign-in page is closed with Back. Desktop uses the system browser and Copy rather than a phone share sheet.
- **Group task deletion:** delete a task from its menu, with confirmation and a warning when it is still running.
- Prepared identity `5.5.2+6062` for every platform, descending from and retaining all published `5.5.1` work. Windows uses `5.5.2.0` (`ares.iss` `5.5.2`). Reserved codes `60621`–`60624`, `60629` and `1000006062` stay above `5.5.1` (`6061*`).

## 5.5.1 public release preparation — base 6061 (pending CI, builds and store gates)

- **Built-in Tailscale keeps the device's identity when setup fails:** a setup cancelled after the node registered (for example because the gateway probe over the tailnet failed) used to delete the node's state, leaving an orphaned node and a device that needed a new single-use auth key. The identity is now parked and adopted by the next setup for the same control server; Forget node erases it.
- **Background:** the embedded node no longer stops when Ares is paused, so a reply streaming under the keep-alive service keeps its connection. On return Ares restarts the node only if it is no longer running.
- **Defaults and errors:** new nodes are not ephemeral by default, and a refused auth key gets its own message in all 15 locales.
- **Release test:** the R6 transcript-redaction timing budget is 3 s (the 5.5.0 Release run measured 1047 ms against 1 s).
- Prepared identity `5.5.1+6061`. Android only: the App Store and Microsoft Store keep 5.5.0. Reserved codes `60611`–`60614`, `60619` and `1000006061` stay above `5.5.0` (`6060*`).

## 5.5.0 public release preparation — base 6060 (pending CI, builds and store gates)

- **Group tasks popup:** a tasks button in a group chat opens every linked task with its assignee. Blocked tasks are red and can be answered and unblocked in place (the answer is saved as a task note for the assigned agent). Tasks can be assigned and reassigned among the group's local agents. Every write re-validates the group, the member and the task link first.
- **Mentions and "Asking you":** agent @names in a chat are highlighted, and a reply that asks the reader a question, waits on their decision or hands off to them gets an "Asking you" frame. A switch in Settings › Appearance turns the frame off.
- **Groups owned by another profile:** the server keeps one group store per profile, and Ares asked only the launch profile, so a group made under another profile (as Hermes Desktop does) never appeared. The sidebar and the groups list now ask every profile on the server, later calls on such a group name its profile, and the launch profile's list is read to its last page instead of the first 50.
- **iPhone and iPad: bundled Local Hermes (experimental).** The standard iOS build embeds the on-device Hermes runtime under a fixed application policy (bounded tool set, allow-listed HTTP and WebSocket surface, foreground only). Minimum iOS is 16.4. See `docs/local-runtime/bundled-ios.md`.
- **Local Hermes on every platform:** an imported model file is verified by size and SHA-256, a model is not loaded when memory is too low, and a saved default pointing at a removed local model is cleared.
- **Server maintenance:** a queued update (Run when idle) now waits while Hermes restarts on the server (draining, between processes, or back under a new process) instead of failing and removing its scheduled job. Ares says "Hermes is restarting" for it. Payload unchanged; runner rebuilt.
- Prepared identity `5.5.0+6060` for every platform. Windows uses `5.5.0.0` (`ares.iss` `5.5.0`). Reserved codes `60601`–`60604`, `60609` and `1000006060` stay above `5.4.1` (`6059*`).

## 5.4.1 public release preparation — base 6059 (pending CI, builds and store gates)

- **Server maintenance:** a gateway stop refused because work started after the idle check no longer strands the update at `stopping`. Run when idle goes back to waiting and tries again; with Voice paused it restores Voice and ends cleanly. The refusal reads as "busy", not "not supported", and the CLI's refusal text is kept on the server. Payload unchanged; runner rebuilt.
- Prepared identity `5.4.1+6059` for every platform. Windows uses `5.4.1.0` (`ares.iss` `5.4.1`). Reserved codes `60591`–`60594`, `60599` and `1000006059` stay above the never-submitted `5.4.0` (`6058*`) and `5.3.10` (`6057*`).

## 5.4.0 public release preparation — base 6058 (pending CI, builds and store gates)

- **Chat toolbar:** choose which actions show as icons (Settings › Chat); no optional icons until chosen, old layout switchable back on (PR #517).
- **Server push previews:** a switch for message text in server push, on by default, plus a lock-screen switch, off by default (#260).
- **Chats that need you first:** optional sidebar order that lists chats waiting for an approval or an answer first, with the reason; off by default (PR #478).
- **Scrolling and rendering:** no flicker while streaming (#549), new replies stop at their first line with Jump to latest (#494), [SILENT] replies hidden (#540), typeset maths and session-link switches (#418, #498).
- **Bubbles, read aloud, agents, appearance:** per-message bubbles and a React button (#530, #529), faster, pausable read aloud with sentence highlight (PRs #472, #548, #550), answerable questions and settled subagent cards (#531, #542), Match system accent (#544), rename saved gateways (#547), built-in Tailscale for chat and voice (#409), Android Auto replies while on screen (#252, partial).
- Prepared identity `5.4.0+6058` for every platform. Windows uses `5.4.0.0` (`ares.iss` `5.4.0`). Reserved codes `60581`–`60584`, `60589` and `1000006058` stay above the never-submitted `5.3.10` (`6057*`) and `5.3.9` (`6056*`).

## 5.3.10 public release preparation — base 6057 (pending CI, builds and store gates)

- **Sidebar shortcuts:** choose what the four sidebar tiles above More and Settings open (long-press, or Settings › Chat & sessions).
- **Run when idle on sign-in dashboards:** the gateway cross-check accepts the SSH-confirmed gateway when the dashboard hides `gateway_pid` behind sign-in.
- Prepared identity `5.3.10+6057` for every platform. Windows uses `5.3.10.0` (`ares.iss` `5.3.10`). Reserved codes `60571`–`60574`, `60579` and `1000006057` stay above `5.3.9` (`6056*`) and `5.3.8` (`6055*`).

## 5.3.9 public release preparation — base 6056 (pending CI, builds and store gates)

- **Server maintenance › Run when idle:** queue the group-chat Core update so the server installs it by itself once no chats or tasks are running (5-minute checks, automatic rollback on a failed post-check, 7-day expiry, cancellable, self-removing scheduler job). Payload unchanged; runner rebuilt.
- **README:** new *Server installs from Ares* guide.
- Prepared identity `5.3.9+6056` for every platform. Windows uses `5.3.9.0` (`ares.iss` `5.3.9`). Reserved codes `60561`–`60564`, `60569` and `1000006056` stay above `5.3.8` (`6055*`) and `5.3.7` (`6054*`).

## 5.3.8 public release preparation — base 6055 (pending CI, builds and store gates)

- **Quota booster:** a Models-page section shows and pauses the gateway's optional `model-booster` plugin, and More › Server plugins installs, updates, switches on or removes it over SSH with a pinned runner, pinned host key and typed operations only (`server/model-booster/`).
- Prepared identity `5.3.8+6055` for every platform. Windows uses `5.3.8.0` (`ares.iss` `5.3.8`). Reserved codes `60551`–`60554`, `60559` and `1000006055` stay above `5.3.7` (`6054*`) and `5.3.6` (`6053*`).

## 5.3.7 public release preparation — base 6054 (pending CI, builds and store gates)

- **Enter sends on computers, every time:** the composer now checks for text at the key press (`SendOnEnter.canSend`), so text typed into an empty message box sends on Enter; group chats gained Enter-to-send; Shift+Enter still adds a new line.
- **Optional "Enter adds a new line"** in Settings → Keyboard shortcuts (Ctrl+Enter or Cmd+Enter then sends); off by default, device-local, 15 locales.
- **Send and stop buttons keep a gap** from the message box outline under the compact density used on computers.
- Prepared identity `5.3.7+6054` for macOS (`5.3.7` / `6054`) and Windows (`5.3.7.0`, `ares.iss` `5.3.7`). Android, iPhone and iPad stay on 5.3.6: nothing in 5.3.7 changes them. Reserved codes `60541`–`60544`, `60549` and `1000006054` stay above `5.3.6` (`6053*`).

## 5.3.6 public release preparation — base 6053 (pending CI, builds and store gates)

- **Context meter on by default again (5.3.5 regression):** `context-usage` is no longer in the hidden-by-default status set, so the meter shows after updating; + → Status → Context still hides it and the choice is kept. Cache, timers and throughput stay hidden until chosen.
- **Status chips never cut off by the message box:** with the keyboard open, the folded status bar shows only whole rows (`ComposerWholeRows`); a row that does not fit drops out until there is room, instead of being cut in half by the composer field.
- Prepared identity `5.3.6+6053`: official splits `60531`/`60532`/`60533`, full-runtime ARM64 `60534`, Play phone bundle `60539`, Play Automotive bundle `1000006053`, Apple `5.3.6` / `6053`, Windows `5.3.6.0` (`ares.iss` `5.3.6`), Linux `5.3.6` — all strictly above `5.3.5+6052` (`6052*`) and local test builds `60525`–`60528`. Replaces 5.3.5 in the Apple and Play queues.

## 5.3.5 public release preparation — base 6052 (pending CI, builds and store gates)

- **Gateway HTML file previews:** HTML files your agent creates on your Hermes server now open in Ares's sandboxed preview, instead of showing an error (`lib/core/preview/gateway_html_preview_controller.dart`, `lib/nextgen/ui/gateway_html_preview_pane.dart`).
- **Hide context usage and collapse status bar (#519, PR #521):** turning off context usage in the status bar settings now hides the meter and its breakdown. With every status item turned off, the status bar takes no space. Thanks to contributor Mastadon85 for PR #521.
- **Custom gateway headers on auth and fallback requests (#500):** custom request headers you add for your gateway (for example for an access proxy) are now also sent when Ares refreshes its sign-in token, on the fallback health check and on password sign-in.
- **Server, CI and documentation:** the push relay server plugin rejects malformed input more strictly and its tests run in CI (#520, #526 moves the plugin pin); README documents the embedded Tailscale connection option (#523, issue #409).
- Prepared identity `5.3.5+6052`: official splits `60521`/`60522`/`60523`, full-runtime ARM64 `60524`, Play phone bundle `60529`, Play Automotive bundle `1000006052`, Apple `5.3.5` / `6052`, Windows `5.3.5.0` (`ares.iss` `5.3.5`), Linux `5.3.5` — all strictly above `5.3.4+6051` (`6051*`).

## 5.3.4 public release preparation — base 6051 (pending parent integration, fresh CI, builds and store gates)

- Includes locked-handle host-key verification and request-owned resized-thumbnail decoder cleanup from `23524311`. Strict pinning, composer-file isolation and the existing localized 5.3.4 What's New entry remain intact. New build family `6051` replaces held `6050` artifacts; none of those older artifacts is relabelled. A late Discover fixture response is guarded without hiding serialization or unrelated protocol errors. Final-head full tests and store gates are still pending.

- Standing patch rule after delivered immutable private `5.3.3` (`60474`): shipping production fixes (`f7baeeb1` and the parallel Windows video-preview ownership repair) requires patch version `5.3.4` (`5.3.4+6051`), not a different silent `5.3.3` APK. Because no `5.3.4` build was ever tagged, uploaded, published or privately delivered, marketing version `5.3.4` stays unchanged while new build codes (`6051*`) supersede held `5.3.4+6049` (`2e066e51`) without reusing any `6049*` artifact.
- **Free-model background check budget expiration fix (`f7baeeb1`):** free-model background checks (`FreeModelsAssignmentInventory.boundedBotRead`) latch timeout expiration when the bot read time budget expires (or remaining time is non-positive), stopping cleanly without issuing extra bot requests (pre-deadline individual HTTP timeouts/errors remain unaffected). Portable screenshot temp output in `test/prompt_cache_screenshots_test.dart` is a CI test-portability fix, not a user-facing app feature.
- **Safe temporary-file cleanup for video previews:** video previews clean up their temporary files safely (fixing a production `AttachmentVideoDirectoryOwner` locked open-marker `Error 32` deletion bug on Windows during close/sweep, integrated by parent from the parallel Windows repair worktree alongside portable test fixes; localized What's New bullet `whats_new_534_video_cleanup` added second after `whats_new_534_free_models_deadline` across all 15 locales).
- Cumulatively carries all 5.3.3, 5.3.2, 5.3.1 and 5.3.0 features for users upgrading from public stable `5.2.4` (public stable remains `v5.2.4` until parent publishes; no public store tag/publication of `5.3.3` exists; `ares-shared-context-v1` is unrelated and immutable). Pinned Core maintenance target (`3495ad50f2a15193cc81de0ad2e77ff4ead62062`, payload `b6ecd3bf7daaa6e6be92c014b9f49b7be60a7b89e0d027e97ab76587ce8555f6`, runner `dbcff1279ed7e620c6b57ffb5549e64017d55e05db7e9f34279e0255f8d783e6`, 17 delta writes / 28 preimages, no auto-apply), live Core (`564`), and fresh managed `35c` installer are unchanged.
- Prepared public identity `5.3.4+6051`: official splits `60511`/`60512`/`60513`, full-runtime ARM64 `60514` (pending parent build/signing; never relabel `60474` or reuse `60494`), Play phone bundle `60519` (never reuse `60499`), Play Automotive bundle `1000006051`, Apple `5.3.4` / `6051` (subject to parent unused-build check), Windows `5.3.4.0` (unchanged, unbuilt) — all strictly above delivered immutable private `60474`, non-published prepared `6048*`, and held baseline `6049*`. Gate log: `2e066e51` (`6049`) passed Linux Quality/Native/Release CI with parent-verified `60491`–`60493`/`60499` and codesign/marker-audited iOS `6049` (macOS `6049` archiving), ALL HELD with zero upload/tag/store/delivery, because Windows full suite ran 8,353P/19S/67F (including production `AttachmentVideoDirectoryOwner` locked open-marker Error 32). This commit is metadata-only preparation (`6051`); parent combines parallel Windows repair then runs fresh exact-head CI, Windows full suite and new `6051*` builds. Historical private `60474` proof remains scoped only to old `170b1822` source (8,417P/17S/1 old Settings failure -> `ff706096` 28P -> 8,418 verified / 17 skips). Trailer is one combined anime-first + 13 deduplicated features showcase (captures still from `60474`, disclosed; new singer/song asset not ready; no store/post claims).

## 5.3.3 public release preparation — base 6048 (pending CI and store gates)

- Guided read-only-first SSH server maintenance replaces raw low-level controls with real step status/progress, plain-language error explanations, careful pre-connect intent checks and safe unknown-outcome journal reopen while preserving explicit per-step approval. Pinned production Core maintenance target `3495ad50f2a15193cc81de0ad2e77ff4ead62062` (payload `b6ecd3bf7daaa6e6be92c014b9f49b7be60a7b89e0d027e97ab76587ce8555f6`, runner `dbcff1279ed7e620c6b57ffb5549e64017d55e05db7e9f34279e0255f8d783e6`) applies 17 delta runtime writes across 28 union preimages over unchanged checkout base `750c82d8`, file baseline `564bda68` and prior `46b6d44f`/`9133acad` overlay with no auto-apply (current live Core `564` unchanged; fresh separate managed `35c` installer unchanged; separate universal compatibility unproven; native OS 3-service full proof and hardware E2E not claimed).
- Group chats use explicit server/cron author labels (such as cron `Hera`, never `"you"` or forged roster labels) and present group `MEDIA` and own-dashboard Kanban attachment cards via real SSH/authenticated same-origin HTTP (configured LAN origins allowed; peer local paths unavailable with no identity borrowing; code/directives inert). Streamed Save/Share remains up to 1 GiB separate from the 25 MiB preview/inline budget; new disk-streamed Kanban attachment uploads and completion file copies up to 256 MiB require the consented Server Update (`3495ad50`, tested for unbuffered ASGI, paused-client caps, full multipart completion and cancel cleanup; neither 1 GiB all-uploads nor 256 MiB all-previews claimed).
- Cumulatively carries all 5.3.2, 5.3.1 and 5.3.0 features for users upgrading from public stable 5.2.4 (public stable remains `v5.2.4` until parent publishes; `ares-shared-context-v1` is unrelated and immutable). Mechanical public identity `5.3.3+6048`: official splits `60481`/`60482`/`60483`, full-runtime ARM64 `60484` (pending build), Play phone bundle `60489`, Play Automotive bundle `1000006048`, Apple `5.3.3` / `6048`, Windows `5.3.3.0` — all strictly above delivered immutable private 5.3.3 full ARM64 `60474` (source `170b1822`, production-identical to `ff706096` except one Settings button test expectation; historical `60464` and `60454` preserved). Private `60474` acceptance (`release-5.3.3-maintenance-ux/artifacts/60474-android-acceptance.json`: original 8,417P/17S/1 old Settings inventory failure -> `ff706096` 28/28P -> programmatic consolidated 8,418P/17S/0 unresolved, plus 29 isolated perf, 163 native, 119 updater, 74 Core, real `60464 -> 60474` upgrade `UID 10207` no crash, Apple DEBUG `5.3.3+6047`) stays scoped to `170b1822`; parent owns all new public `6048*` CI, signing, builds and store gates.

## 5.3.2 patch release metadata — base 6046 (draft; publication held)

- Persistent yellow active / red blocked group Kanban strip that expands with associated tasks and agents, opening verified Core-attested local worker chats on compatible gateways (server completion capability does not imply worker-link support).
- Group activity expansion now lists all working agents, with improved mobile keyboard layout and hardened navigation fencing.
- Cumulatively carries all 5.3.1 and 5.3.0 features for users upgrading from public stable 5.2.4. Source identity `5.3.2+6046`: official splits `60461`/`60462`/`60463`, full-runtime ARM64 `60464`, Play phone bundle `60469`, Play Automotive bundle `1000006046`, Apple `5.3.2` / `6046`, Windows `5.3.2.0` — all above delivered immutable private 5.3.1 full ARM64 `60454`. Publication remains held pending parallel Core final proof, native payload retargeting, full-suite acceptance and signed builds.

## 5.3.1 final integrated candidate — base 6045

- All four selected PRs: catalogue/cache cleanup (#506/#507), model-picker accessibility (#504) and Polish (#489), preserving original authorship.
- Groups open in the normal chat pane, Latest floats above messages, all scoped agent activity is retained, idle/pass visibility and notification controls are explicit, image sends keep their frozen intent, and group/Agents surfaces can create and assign tasks.
- Existing baseline-750 servers can install the completion-handoff fix from Settings through verified SSH with separate stage, stop/apply, restart and rollback approvals. Real isolated macOS manual/dual-launchd update, rollback and recovery passed; no live user installation was changed.
- Rendered HTML previews with Source; browser trackpad and exact tap coordinates with the updated browser plugin.

Source identity `5.3.1+6045`: official splits `60451`/`60452`/`60453`, Play bundle `60459`, full-profile ARM64 candidate `60447`, all above delivered `60445`. Windows remains `5.3.1.0`. Fresh separate-server and browser-plugin packages require independent publication/readback. Earlier source-only candidate notes below are historical, not current artifact receipts.

## Historical private recut — base 6044

- HTML file previews render inside Ares with a Source toggle and the existing isolated sandbox.
- Lead-routed groups report delegated results and return to the coordinator within room limits on the updated server.
- Remote browser control adds a trackpad and visible cursor; browser plugin 1.0.1 preserves exact tap coordinates instead of centring large elements.

Optional separate Ares-managed shared-context server installation over pinned, verified SSH. Stage and authenticated loopback activation have separate consent. Existing origins, homes, providers, services and history are not migrated. No automatic connection or public listener. Server publication is separate from Android releases; parent owns publication and private signing.

Source identity `5.3.1+6044`: full-private ARM64 `60444`, splits `60441`/`60442`/`60443`, above delivered `60434`. Windows remains `5.3.1.0`. Prior 6043/6042 notes below are retained.

# Changelog

All notable changes since v1.0.7 are documented here. This project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). The [README](README.md)
shows the three latest published stable releases (including the prepared stable
promotion), excluding source-only preparations and prereleases.

<!-- source-only-releases: 3.1.1, 3.1.2, 3.1.3, 3.1.4, 3.1.5, 3.1.6, 4.0.6 -->

Publication correction: tags 3.1.1–3.1.6 have no published APK assets. Their
historical entries below describe source preparations, not downloadable releases;
production-code and verification statements do not establish publication.
When those entries were written, the latest verified published stable was 3.2.1.

Publication correction: the 3.2.3 entry below lists the Ukrainian catalogue and
persistent in-app language selector (#255), but that change merged after the
v3.2.3 tag and is absent from its published APKs. It first ships in 3.2.4, where
the credit to @simplaerai-sv is repeated.

Publication correction: tag v4.0.6 has no published APK assets; its release
workflow failed the identity gate because the tag preceded the version bump.
The paging change it names (#284) first ships in the published 4.0.7 APKs.

## [5.5.4] - 2026-12-19

Prepared for release (`5.5.4+6064`, pending CI, builds and store gates) for every platform. This successor retains the complete 5.5.3, 5.5.2 and published 5.5.1 ancestry.

### Fixed
- **Slash command recovery and parity:** `/discard` resolves lost turns with the canonical admission/generation fence instead of returning the generic local-session refusal. It never replays the lost prompt. `/queue` uses the shared server queue, and Clear, Retry, bare Compress, History, Export, Branch, Rewind and Checkpoints use their Ares controls. Unsupported commands still keep the draft rather than becoming prompts.

## [5.5.3] - 2026-12-18

Prepared for release (`5.5.3+6063`, pending CI, builds and store gates) for every platform. This fresh immutable successor retains the complete 5.5.2 work and published 5.5.1 ancestry.

### Added
- **Guided first run and local Hermes:** onboarding, Nous sign-in return and group-task deletion from 5.5.2, plus local Hermes and on-device models on supported devices.

### Fixed
- **Group task reasons and member chats:** blocked reasons use recorded task events; exact room-owned sessions open read-only. The compatible managed Core update is bundled for Server plugins.

## [5.5.2] - 2026-12-18

Prepared for release (`5.5.2+6062`, pending CI, builds and store gates) for
every platform. Windows uses `5.5.2.0` (`ares.iss` `5.5.2`). Reserved Android
codes `60621`/`60622`/`60623`, `60624`, `60629` and `1000006062` strictly
exceed `5.5.1` (`6061*`).

### Added
- **Guided first run on every platform.** Choose where Hermes runs, install
  it on a Mac or Linux computer over SSH, or use a command or QR code. Nous
  Portal sign-in and first-agent setup follow the connection.
- **Existing Hermes is preserved.** Setup never reinstalls it, changes its
  password or restarts it; Ares connects to what is already there.
- **Fifteen locales** cover the new flow with device-neutral wording.
- **Delete group tasks** from the task menu, with confirmation and a warning
  when the task is still running.

### Fixed
- **Group member chats open from the room.** Server maintenance installs an exact room-owned session read (source `3a0d5eb2fa38d55e7b341db5ced5bc5515151a7e`) over the existing maintenance baseline. It is started from Server plugins, and it does not replace a newer checkout that is not on that baseline.
- **Nous sign-in now refreshes after the browser closes.** A transient account
  readback is retried, and closing the sign-in page with Back still refreshes
  provider status instead of requiring an app restart.
- **Desktop setup uses the system browser** and copies install instructions
  rather than trying to open a phone share sheet.

## [5.5.1] - 2026-12-17

Prepared for release (`5.5.1+6061`, pending CI, builds and store gates) for
Android only; the App Store and Microsoft Store keep 5.5.0. Reserved Android
codes `60611`/`60612`/`60613`, `60614`, `60619` and `1000006061` strictly
exceed `5.5.0` (`6060*`).

### Fixed
- **Built-in Tailscale keeps the device's identity when setup fails.** A setup
  cancelled after the node registered no longer deletes its state; the next
  setup for the same control server reuses it, so a used single-use auth key
  is not needed again and no orphaned device is left in the tailnet.
- **The Tailscale connection stays up in the background**, so a reply still
  streaming when you switch apps keeps it. On return Ares restarts the node
  only if the system stopped it.

### Changed
- New built-in Tailscale nodes are not ephemeral by default.
- A refused auth key gets its own message.

## [5.5.0] - 2026-12-16

Prepared for release (`5.5.0+6060`, pending CI, builds and store gates) for
every platform. Windows uses `5.5.0.0` (`ares.iss` `5.5.0`). Reserved Android
codes `60601`/`60602`/`60603`, `60604`, `60609` and `1000006060` strictly
exceed `5.4.1` (`6059*`).

### Added
- **Group tasks popup.** A tasks button in a group chat shows every task the
  group is linked to and who is assigned. The button shows a red count while
  any task is blocked.
- **Resolve blocked tasks in place.** Blocked tasks are highlighted in red
  with the agent's reason; type a resolution or decision and send it to the
  assigned agent, with or without unblocking.
- **Assign and reassign** tasks among the group's agents from the same popup.

### Changed
- The create-task and assign-task menu in a group moved from the header into
  the tasks popup.

## [5.4.1] - 2026-12-16

Prepared for release (`5.4.1+6059`, pending CI, builds and store gates) for
every platform. Windows uses `5.4.1.0` (`ares.iss` `5.4.1`). Reserved Android
codes `60591`/`60592`/`60593`, `60594`, `60599` and `1000006059` strictly
exceed `5.4.0` (`6058*`, prepared but never tagged or submitted) and `5.3.10`
(`6057*`).

### Fixed
- **Server update no longer gets stuck when the server turns busy as the
  install starts.** Run when idle waits and tries again; a manual Install can
  be repeated; an attempt stranded by an earlier version is released.
- The message for this case says the server is busy instead of "not supported
  for automatic updates".

## [5.4.0] - 2026-12-16

Prepared for release (`5.4.0+6058`, pending CI, builds and store gates) for
every platform. Windows uses `5.4.0.0` (`ares.iss` `5.4.0`). Reserved Android
codes `60581`/`60582`/`60583`, `60584`, `60589` and `1000006058` strictly
exceed `5.3.10` (`6057*`, prepared but never tagged or submitted), `5.3.9`
(`6056*`, tagged but not submitted) and `5.3.8` (`6055*`).

### Added
- **Customisable chat toolbar and title** (PR #517, @fedosis / Shtorm):
  **Customisable chat toolbar** (on) and **Show chat title in the toolbar** (on).
- **Rename saved gateways** (#547); **Scale icons with text size** (off) with
  48 dp hit areas and tooltips (#541).
- **Keep the start of new replies in view** (on) with **Jump to latest** (#494).
- **Typeset maths (LaTeX)** (on) (#418); **Open session links in chat** (on),
  session links open on this profile only (#498).
- **Separate bubble for each message** (off) (#530); emoji reactions behind
  one **React** button, kept on this device (#529, PR #532).
- Read aloud: **Start speaking sooner** (on) (PR #548, @venus-fire), pause and
  resume and **Highlight the sentence being read** (on) (PR #550, @venus-fire).
- **Warn when Kanban is unavailable** (on); the notice can be dismissed (#546).
- **Match system** accent (#544; new dependency `dynamic_color` 2.1.0,
  Apache-2.0); Background work guidance (#543, PR #560).
- **Server push message previews** (#260): **Show message previews in
  notifications** (on) and **Show previews on the lock screen** (off).
- **Show chats that need you first** (off): the sidebar lists chats waiting
  for an approval or an answer first and says why (PR #478, @Thaeland).
  API-only push is documented, not built.
- **Android Auto message notifications** (on): replies reach the car while
  Ares is on screen (#252, partial).

### Changed
- **Default change:** the chat toolbar shows no optional icons until you
  choose them; the previous layout can be switched back on.
- **Behaviour change:** connector push no longer shows message text by
  default.
- Dependency updates (#509, #510, #511, #513, #516, #527, #534, #535, #536,
  #537, #538, #539, part of #525); `compileSdk` 37. Not included:
  `flutter_webrtc` 1.7.0 (#441), `qr` (#438), `build_runner` (#512), `xml` (#514).

### Fixed
- Rename dialog crash (#551, PR #552, @Worldstone).
- Transcript anchored during layout: no flicker while streaming, scrubber no
  longer bounces (#549).
- [SILENT] replies hidden in chat, notifications, read aloud and unread
  (#540, PR #545); display-maths fixes (#418).
- Read aloud names the cause of a failure (PR #472, @mycotrip).
- Subagent cards settle from the transcript (#542, PR #559); pending clarify
  prompts stay answerable (#531, PR #558); Live workers on real hosts (#451).
- Audit fixes (PR #478, @Thaeland): rewind keeps the draft, chat-swap intake
  fence, refused clarify answer returns, queue edit lock, OAuth poll restart,
  completion notification outcome.
- Embedded Tailscale used by NextGen sockets, probes and audio (#409).
- Linux icon install (PR #456, @mycotrip).

## [5.3.10] - 2026-12-15

Prepared for release (`5.3.10+6057`, pending CI, builds and store gates) for
every platform. Windows uses `5.3.10.0` (`ares.iss` `5.3.10`). Reserved Android
codes `60571`/`60572`/`60573`, `60574`, `60579` and `1000006057` strictly
exceed `5.3.9` (`6056*`) and `5.3.8` (`6055*`).

### Added
- **Sidebar shortcuts:** choose what the four sidebar shortcut tiles open,
  including Kanban and Agents. More and Settings stay fixed.

### Fixed
- **Run when idle** now appears for servers whose dashboard requires sign-in.

## [5.3.9] - 2026-12-15

Prepared for release (`5.3.9+6056`, pending CI, builds and store gates) for
every platform. Windows uses `5.3.9.0` (`ares.iss` `5.3.9`). Reserved Android
codes `60561`/`60562`/`60563`, `60564`, `60569` and `1000006056` strictly
exceed `5.3.8` (`6055*`) and `5.3.7` (`6054*`).

### Added
- **Run when idle** in Server maintenance: a one-time server job installs the
  group-chat Core update once the server is idle, then removes itself.
- **Server installs from Ares** guide in the README.

## [5.3.8] - 2026-12-15

Prepared for release (`5.3.8+6055`, pending CI, builds and store gates) for
every platform. Windows uses `5.3.8.0` (`ares.iss` `5.3.8`). Reserved Android
codes `60551`/`60552`/`60553`, `60554`, `60559` and `1000006055` strictly
exceed `5.3.7` (`6054*`) and `5.3.6` (`6053*`).

### Added
- **Quota booster monitor** on the Models page, with Pause and Resume.
- **Quota booster installer** under More › Server plugins (SSH, pinned runner
  and host key, typed operations).

## [5.3.7] - 2026-12-15

Prepared for release (`5.3.7+6054`, pending CI, builds and store gates) for
macOS and Windows. Windows uses `5.3.7.0` (`ares.iss` `5.3.7`); macOS uses
marketing version `5.3.7` and build `6054`. Android, iPhone and iPad stay on
5.3.6, which behaves the same there. Reserved Android codes
`60541`/`60542`/`60543`, `60544`, `60549` and `1000006054` strictly exceed
`5.3.6` (`6053*`).

### Fixed
- **Enter sends what you have just typed (computers):** text typed into an
  empty message box now sends on Enter instead of gaining a new line.
- **Enter sends in group chats (computers).**
- **Send button no longer touches the message box outline (computers).**

### Added
- **"Enter adds a new line" setting (computers):** Settings → Keyboard
  shortcuts; with it on, Ctrl+Enter or Cmd+Enter sends.

## [5.3.6] - 2026-12-15

Prepared for public release (`5.3.6+6053`, pending CI, builds and store gates)
across Android, iOS, iPadOS, macOS and Windows, with Linux source support
retained. Windows uses `5.3.6.0` (`ares.iss` `5.3.6`); Apple inherits marketing
version `5.3.6` and base build `6053`. Android splits `60531`/`60532`/`60533`,
full-runtime ARM64 `60534`, Play phone bundle `60539` and Play Automotive bundle
`1000006053` strictly upgrade `5.3.5` (`6052*`), local test builds
`60525`–`60528` and all earlier builds. Replaces 5.3.5 in the Apple and Play
review queues.

### Fixed
- **Context meter on by default again (5.3.5 regression):** the meter shows
  after updating, with its breakdown folded as in 5.3.4; + → Status still hides
  it and the choice is kept.
- **Status chips no longer cut off by the message box:** with the keyboard
  open, a row of chips that does not fit hides whole until there is room.
- **Server update says "busy", not "not supported", while Hermes is working:**
  running chats or tasks now show as a wait-and-check-again state.

### Changed
- **Server update without an SSH fingerprint:** Ares confirms the server's SSH
  host key with the signed-in gateway (its public `/etc/ssh/ssh_host_*.pub`
  keys), or asks once on first connection and remembers the answer. A key
  that does not match the gateway, or that changed since it was approved,
  still stops the update before signing in. A typed fingerprint is still
  accepted.
- **Clearer server update screen:** plain-language description of what the
  update does and how it works, a description for the current step, and
  progress shown with the context meter's bar instead of a loading line.

Full details: [docs/releases/5.3.6.md](docs/releases/5.3.6.md).

## [5.3.5] - 2026-12-14

Prepared for public release (`5.3.5+6052`, pending CI, builds and store gates)
across Android, iOS, iPadOS, macOS and Windows, with Linux source support
retained. Windows uses `5.3.5.0` (`ares.iss` `5.3.5`); Apple inherits marketing
version `5.3.5` and base build `6052`. Android splits `60521`/`60522`/`60523`,
full-runtime ARM64 `60524`, Play phone bundle `60529` and Play Automotive bundle
`1000006052` strictly upgrade `5.3.4` (`6051*`) and all earlier builds.

### Added
- **Gateway HTML file previews:** HTML files your agent creates on your Hermes
  server now open in Ares's sandboxed preview, instead of showing an error
  (`lib/core/preview/gateway_html_preview_controller.dart`,
  `lib/nextgen/ui/gateway_html_preview_pane.dart`).

### Fixed
- **Status bar context usage toggle (#519, PR #521):** turning off context usage
  in the status bar settings now hides the meter and its breakdown. With every
  status item turned off, the status bar takes no space. Thanks to Mastadon85.
- **Custom gateway headers on auth and fallback requests (#500):** custom
  request headers you add for your gateway (for example for an access proxy) are
  now also sent when Ares refreshes its sign-in token, on the fallback health
  check and on password sign-in.

### Server, CI and documentation
- **Push relay hardening and CI tests (#520, #526):** the push relay server
  plugin rejects malformed input more strictly and its tests run in CI; #526
  updates the shipped plugin pin.
- **Embedded Tailscale documentation (#523, issue #409):** README documents the
  embedded Tailscale connection option.

Full details: [docs/releases/5.3.5.md](docs/releases/5.3.5.md).

## [5.3.4] - 2026-12-14

Prepared for public release (`5.3.4+6051`, pending parent integration of parallel
Windows repair, fresh CI, builds and store gates) across Android, iOS, iPadOS,
macOS and Windows, with Linux source support retained. Per the standing release
rule after delivered immutable private `5.3.3` (`60474`), shipping production
fixes (`f7baeeb1` and the parallel Windows video-preview ownership repair)
requires patch version `5.3.4` (`5.3.4+6051`) rather than a different silent
`5.3.3` APK. Marketing version `5.3.4` remains unchanged because no `5.3.4`
build was ever tagged, uploaded, published or privately delivered; new `6051*`
build codes supersede held `5.3.4+6049` (`2e066e51`) without reusing any
`6049*` artifact. Windows uses `5.3.4.0` unchanged/unbuilt (`ares.iss` `5.3.4`);
Apple inherits marketing version `5.3.4` and base build `6051` (subject to fresh
App Store Connect unused-build check by parent; prior `6049` iOS archive built
and codesign/marker-audited and macOS `6049` archiving were held with zero
upload/store submission). Android splits `60511`/`60512`/`60513`, full-runtime
ARM64 `60514` (pending build/signing; never relabel `60474` or reuse `60494`),
Play phone bundle `60519` (never reuse `60499`) and Play Automotive bundle
`1000006051` all strictly upgrade delivered immutable private `60474`,
non-published prepared `6048*` and held baseline `6049*` (historical minimum
`2127` and all prior `6049*`/`6048*`/`6047*`/`6046*`/`6045*` notes and artifacts
remain untouched). No public store tag or publication of `5.3.3` exists; latest
public stable GitHub and store release remains `v5.2.4` until parent publishes;
`ares-shared-context-v1.0.0` is unrelated and immutable.

### Fixed
- **Free-model background check budget expiration (`f7baeeb1`):**
  `FreeModelsAssignmentInventory.boundedBotRead` now latches expiration when the
  overall bot read budget times out (or remaining time is non-positive), so
  free-model background checks stop cleanly at time-budget expiry without
  issuing extra bot requests (pre-deadline individual HTTP timeouts and errors
  remain unaffected).
- **Safe temporary-file cleanup for video previews:** video previews clean up
  their temporary files safely (fixing a production
  `AttachmentVideoDirectoryOwner` locked open-marker `Error 32` cleanup failure
  on Windows during close/sweep; integrated by parent from the parallel Windows
  repair worktree alongside test-portability fixes).

### Cumulative since public stable 5.2.4
- Retains all **5.3.3**, **5.3.2**, **5.3.1** and **5.3.0** user-facing features
  unchanged: guided read-only-first SSH server maintenance with pinned Core
  target `3495ad50f2a15193cc81de0ad2e77ff4ead62062` (payload
  `b6ecd3bf7daaa6e6be92c014b9f49b7be60a7b89e0d027e97ab76587ce8555f6`, runner
  `dbcff1279ed7e620c6b57ffb5549e64017d55e05db7e9f34279e0255f8d783e6`, 17 delta
  writes / 28 union preimages, no auto-apply; no real backend server mutations
  rolled out; live Core `564` and fresh separate managed `35c` installer
  unchanged); group author labels, attachment cards and strictly distinct file
  limits (**25 MiB** preview/inline budget, **1 GiB** streamed Save/Share,
  **256 MiB** disk-streamed Kanban uploads and completion artifact copies
  requiring the consented Server Update — neither 1 GiB all-uploads nor 256 MiB
  all-previews claimed); persistent active/blocked Kanban task dock with
  verified worker links on compatible gateways (`kanban_completion_handoff_v1`
  does not imply worker-link support) and all-agent activity; inline tagged bots
  (own models; explicit legacy local-only vs opt-in shared mode requiring
  compatible server and consent); group workspace, `@` mentions, model wheel,
  Pantheon avatars, Host and Agent/Ares browsers (precision trackpad, local
  zoom, annotations/pins), prompt-cache visibility (app cache warm/read stats
  only, not a chat write counter or savings guarantee), Discover responsiveness
  and install feedback, rendered HTML previews with Source toggle, Polish (`pl`,
  15 languages) and community PRs #489/#504/#506/#507 (original authorship
  ancestry preserved) within existing platform/store limits (no all-platform
  Tailnet/local-runtime, all-traffic encryption, Core auto-upgrade or native
  3-service E2E claims).

Gate log and pending verification: historical `5.3.4+6049` baseline
(`2e066e51`) passed Linux Quality, Native and Release workflows with
parent-verified signed Android splits `60491`/`60492`/`60493`, Play AAB
`60499` and codesign/marker-audited iOS `6049` (macOS `6049` archiving), ALL
HELD with zero upload, tag, store submission or private `60494` delivery,
because the Windows full suite ran 8,353P / 19S / 67F (root causes: `TMPDIR`
null, `dart.bat`, path separators, CRLF test fixtures, loopback interleavings,
and production `AttachmentVideoDirectoryOwner` deleting its own locked open
marker file on Windows with `Error 32`). Earlier `5.3.3+6048` (`22b88199`) CI
failed on 3 portable screenshot paths and 1 deadline test (fixed in `f7baeeb1`,
22/22 targeted + 10×30 deadline runs passing). Historical private `60474` proof
remains scoped only to old `170b1822` source (8,417P / 17S / 1 old Settings
failure -> `ff706096` 28P -> 8,418 verified / 17 skips, not a fresh clean full
run). This child commit qualifies `5.3.4+6051` metadata only (NOT Windows-fix
proof or fresh full CI proof; `2e066e51` CI green is baseline only); parent
combines the parallel Windows repair commit, runs fresh exact-head CI and
Windows full suite, and builds/signs new `6051*` packages and `60514` private
APK before any tag or publication. Trailer is one combined anime-first + 13
deduplicated features showcase (captures still from `60474`, disclosed; new
singer/song asset not ready; no store/post claims). Full details:
[docs/releases/5.3.4.md](docs/releases/5.3.4.md).

## [5.3.3] - 2026-12-14

Prepared for public release (`5.3.3+6048`, pending CI and store gates) across
Android, iOS, iPadOS, macOS and Windows, with Linux source support retained.
Windows stays `5.3.3.0`; Apple inherits marketing version `5.3.3` and base
build `6048` (fresh App Store Connect unused build check and per-platform build
numbers owned by parent). Android splits `60481`/`60482`/`60483`, full-runtime
ARM64 `60484` (pending build/signing), Play phone bundle `60489` and Play
Automotive bundle `1000006048` all strictly upgrade the highest delivered
immutable private 5.3.3 full ARM64 APK `60474` (source `170b1822`,
production-identical to `ff706096` except one Settings button test expectation;
earlier delivered private `60464` and `60454` remain preserved). Public stable
GitHub and store release remains `v5.2.4` until parent publishes; existing
public server release `ares-shared-context-v1.0.0` is unrelated and immutable.
This is prepared public release metadata on the same `5.3.3` app code, not a
claim that public `6048*` binaries are built, signed or store-live.

### Added and improved
- **Guided read-only-first SSH server maintenance (`3495ad50`):** opt-in SSH
  server maintenance replaces raw controls with a read-only-first guided flow
  showing real step status/progress, plain-language error explanations, safe
  next actions, careful pre-connect intent/admission checks and safe unknown-outcome
  journal reopen while preserving explicit per-step approval. Pinned production
  Core target `3495ad50f2a15193cc81de0ad2e77ff4ead62062` (payload
  `b6ecd3bf7daaa6e6be92c014b9f49b7be60a7b89e0d027e97ab76587ce8555f6`, runner
  `dbcff1279ed7e620c6b57ffb5549e64017d55e05db7e9f34279e0255f8d783e6`) applies 17
  delta runtime writes against 28 union preimages over unchanged checkout base
  `750c82d8`, file baseline `564bda68` and prior `46b6d44f`/`9133acad` overlay
  with no auto-apply. Current live Core (`564`) is unchanged; fresh separate
  managed `35c` source installer is unchanged; separate universal compatibility
  is unproven; native OS 3-service full proof and hardware E2E are not claimed.
- **Group author labels, attachment cards and streamed 256 MiB Kanban uploads:**
  group author labels use explicit server/cron attribution (e.g. cron `Hera`),
  not `"you"` or forged roster attribution. Group `MEDIA` and own-dashboard
  Kanban attachment cards use real SSH/authenticated same-origin HTTP
  (configured LAN origins allowed; peer local paths unavailable with no identity
  borrowing; code blocks and directives inert). Streamed Save/Share for
  delivered files stays up to 1 GiB separate from the 25 MiB preview/inline
  budget; new disk-streamed Kanban attachment uploads and completion file copies
  up to 256 MiB require the consented Server Update (`3495ad50`, backed by
  unbuffered ASGI, paused-client caps, full multipart completion and cancel
  cleanup tests). Neither 1 GiB all-uploads nor 256 MiB all-previews is claimed.
- **Cumulative 5.3.2, 5.3.1 and 5.3.0 baseline (since public 5.2.4):** retains
  persistent red blocked / yellow active group Kanban dock with Core-attested
  worker links on compatible gateways (completion capability does not imply
  worker-link support), all-working-agent expansion and fenced navigation;
  inline tagged bots (own models; explicit legacy local-only vs opt-in shared
  mode requiring compatible published Core and consent), separate loopback-only
  managed-server installer (`35c`, does not upgrade existing servers), group
  workspace/unified composer/rich text/floating Latest/task assignment, Discover
  performance and install progress, rendered HTML previews with Source toggle,
  precision browser trackpad, Polish (15 languages) and community PRs
  #489/#504/#506/#507 (preserving authorship); and 5.3.0 live rooms, Pantheon
  avatars, `@` filtered mentions, model wheel, free-model background monitoring,
  Agent/Host browsers and streaming voice within their existing platform limits.

Private `60474` acceptance (`release-5.3.3-maintenance-ux/artifacts/60474-android-acceptance.json`:
original 8,417 passed / 17 skipped / 1 old Settings button inventory failure on
`170b1822` reconciled by `ff706096` 28/28 focused pass to programmatic
consolidated 8,418 passed / 17 skipped / 0 unresolved — not a single clean full
run — plus 29 isolated perf, 163 native, 119 updater, 74 Core, real
`60464 -> 60474` upgrade `UID 10207` no crash and Apple DEBUG `5.3.3+6047`;
existing Darwin Linux-only Core failures from `7ea0a011` base documented)
remains valid for exact source `170b1822`. Public `5.3.3+6048` CI, signed builds
and store submissions remain parent-owned pending gates. Full details:
[docs/releases/5.3.3.md](docs/releases/5.3.3.md).

## [5.3.2] - 2026-12-13

Draft release metadata prepared for `5.3.2+6046` across Android, iOS, iPadOS,
macOS and Windows, with Linux source support retained. Windows uses `5.3.2.0`;
Apple inherits marketing version `5.3.2` and base build `6046` (per-platform
App Store Connect build numbers selected separately). Android splits
`60461`/`60462`/`60463`, full-runtime ARM64 `60464`, Play phone bundle `60469`
and Play Automotive bundle `1000006046` all upgrade the already delivered
immutable private 5.3.1 full ARM64 build `60454`. Public stable GitHub remains
`v5.2.4` (`5.3.1` was never publicly app- or store-tagged); existing public
server release `ares-shared-context-v1.0.0` is unrelated and immutable. This is
unpublished draft source preparation, not a store release, hardware acceptance
claim or final build receipt.

### Added and improved
- **Persistent group Kanban bar and verified worker links:** group chats display
  a persistent yellow active or red blocked Kanban strip (red precedence when
  blocked) that expands with tasks and agents and opens Core-attested direct
  local worker chats when supported by a compatible gateway. Server completion
  capability does not imply worker-link support; older or unadvertised gateways
  do not receive guessed links.
- **All-agent group activity and navigation fencing:** group activity expansion
  lists all working agents, with improved keyboard layout and hardened
  navigation fencing across owner, route and generation changes.
- **Cumulative 5.3.1 and 5.3.0 baseline:** retains inline tagged bots (local-only
  and opt-in shared mode with compatible server support and consent), opt-in SSH
  Core maintenance with manual in-app consent (separate from the fresh
  side-by-side managed-server installer, which does not upgrade existing
  servers), group workspace/floating Latest/task assignment, Discover
  responsiveness, HTML previews with Source toggle, browser trackpad, Polish (15
  languages), accessible model picker and all 5.3.0 capabilities with their
  existing platform limits.

Publication remains held pending parallel Core final worker proof, native
maintenance payload retargeting, full-suite verification, signed native builds
and store/privacy review. Full details: [docs/releases/5.3.2.md](docs/releases/5.3.2.md).

## [5.3.1] - 2026-12-12

Prepared `5.3.1+6043` for Android, iPhone/iPad, macOS and Windows, with Linux
source support retained. Windows stays `5.3.1.0`; Apple inherits `5.3.1 / 6043`.
Android splits `60431`/`60432`/`60433` and full-private ARM64 `60434` upgrade the
already delivered private `60424`. Historical 6042 notes/receipts remain unchanged.
This is unpublished source preparation, not a store release or final build receipt.

### Fixed and added
- **Tagged bots:** separate replies use each bot's own model and normal usage;
  the selected main model still responds. Real replies, avatars, activity and
  approval/question controls remain inline. Results do not feed back automatically.
- **Two explicit modes:** legacy local-only turns receive no earlier history or
  attachments and keep device-local links outside source-server history/exports.
  Opt-in shared mode can share public history, images and UTF-8 text/Markdown/CSV/JSON
  with selected bots and sync authoritative links across devices. It requires a
  compatible published server, consent/target allowlist and extra model usage.
  PDF, Office, audio, video and unverifiable older media are refused.
- **Setup and recovery:** guided Host operations maintenance plus consent is not
  a standalone plugin or a promise to install unpublished core. Unknown outcomes
  do not auto-resend; shared errors never silently become local paid turns.
- **Groups:** dedicated sidebar sections, safe rich text, a unified composer and
  current-agent feedback; exact session/task links require compatible capabilities.
  Settled means no more runnable discussion turns, not project completion.
- **Discover:** responsive catalogue processing/scoped reuse and visible action
  progress, inventory verification, setup/restart needs, failures and unknown
  outcomes. No invented percentage, duplicate mutation replay or automatic restart.

Cumulatively retains 5.3.0's rooms, browser, Discover/MCP, workspace, model and
streaming-voice features with existing platform limits. Shared-mode public privacy
copy/data flows still require review before submission; compatible core publication,
the pending core ingress/non-sharing boundary fix, final full-suite/build/signing
and store gates remain parent-owned. Full details:
[docs/releases/5.3.1.md](docs/releases/5.3.1.md).

## [5.3.0] - 2026-12-12

Prepared release `5.3.0+6041` for Android, iOS, iPadOS, macOS and Windows;
Linux source support is retained, not a new store publication. Android split
codes `60411`–`60413` upgrade the delivered parity test code `60407`.
Details and platform limits: [docs/releases/5.3.0.md](docs/releases/5.3.0.md).

### Added and improved
- **Room conversations:** live agent replies and public activity, a pinned composer,
  incremental older history and a cursor-aware room-agent @ picker; safer Send recovery.
- **Browser tools:** in-app Agent Browser annotations and chat pins, host-browser
  live view and local zoom, with capability and privacy checks.
- **Discover and administration:** skills/plugins catalogues, update checks,
  MCP management, messaging and Cloud controls where the host supports them.
- **Workspace:** searchable More/settings, grouped agents, transcript timeline and
  references, session housekeeping, prompt-cache status and streaming voice.
- **Retained capabilities:** model wheel, free/on-device models, embedded Tailscale
  setup and phone-use features retain their platform, build and permission limits.
  Keyboard, maths, clarification attachments and recovery also improve.

These notes cover the cumulative feature source since 5.2.4, including all
5.3.0 testing candidates. Preparation does not mean submitted, approved or live.

## [5.2.4] - 2026-12-10

Release `5.2.4+6031` for Android, iOS, macOS, Windows and Linux. Details:
[docs/releases/5.2.4.md](docs/releases/5.2.4.md).

### Fixed
- **Questions and approvals no longer vanish.** A question or approval from an
  agent is shown when it arrives while Ares is in the background, and stays on
  screen when Ares catches up after returning to the foreground (#493).
- **Long answer options wrap.** Each option of a question is a full-width row
  whose wording wraps, and Skip and Answer stay in view (#493).

## [5.2.3] - 2026-12-10

Release `5.2.3+6029` for Android, iOS, macOS, Windows and Linux. Details:
[docs/releases/5.2.3.md](docs/releases/5.2.3.md).

### Added
- **Agents first in the @ list.** Typing `@` in any chat lists your agents
  above the `@file:`, `@diff` and `@git` hints, each with its avatar, handle,
  description and live status (Idle, Working, Waiting for you, Last turn
  failed). Tapping one inserts `@handle` so the gateway hands the message to
  that agent (#491).

### Changed
- The `@` and argument completion list shows about five rows with the keyboard
  open, instead of two (#491).

## [5.2.2] - 2026-12-10

Release `5.2.2+6027` for Android, iOS, macOS, Windows and Linux. Details:
[docs/releases/5.2.2.md](docs/releases/5.2.2.md).

### Added
- **Fallback models per agent.** New agent and Edit profile list the agent's
  own fallback models: add them on the model wheel, reorder or remove them
  (#488).

### Fixed
- The Rooms tab loads gateway rooms again (#483, #484).
- The Clone from profile label is no longer clipped in New agent (#488).

## [5.2.1] - 2026-12-09

Release `5.2.1+6026` for Android, iOS, macOS, Windows and Linux. Details:
[docs/releases/5.2.1.md](docs/releases/5.2.1.md).

### Added
- **Live agent status.** Avatars glow green and move while an agent works,
  yellow while it waits for you, red after a failed turn; an agent's chat shows
  its avatar, name and status in the top bar.
- **Agent Bubbles** (Android, macOS, Windows, Linux): pinned agents float as
  chat bubbles while Ares is minimised, with a quick-chat window.
- **Hermes GenUI boards** and collapsible sections in replies (#425).
- **Reply highlights setting** (#485).
- **Local Hermes updates in place** with `hermes update` and a few seconds'
  restart, falling back to the installer.
- Local model downloads can be cancelled; a duplicate download is refused.

### Changed
- New agent and Edit profile use the god avatars; models are picked on the
  model wheel.
- Gemma 4 E2B downloads the 4-bit QAT build, which uses tools.
- Skate gets faster with more varied gaps.

### Fixed
- Return inserts a new line on Android and iOS again (#447).
- The tokens-per-second counter works with Ares's own Hermes.
- Agent Bubbles are translated into every language Ares ships.

## [5.2.0] - 2026-12-08

Release `5.2.0+6021` for Android, iOS, macOS, Windows and Linux. It replaces
5.1.3, which was prepared but never published.

Google Play gets build `6022`: the same release without the accessibility
service. Google Play does not accept an assistant that reads and controls the
screen through the Accessibility API, so Phone use in the Google Play version
has no **Read the screen** or **Control the screen**; its other categories
are unchanged. GitHub APKs keep every category.

### Added
- **Agents.** The sidebar has an Agents entry where Archived was (Archived
  chats are now under More). It lists rooms and agents in flat rows; a tap
  opens an agent's chat, and a long press or the row menu opens its details.
  On a wide window the roster, the chat and the agent's overview (with its
  routines) sit side by side.
- **God medallions.** An agent without a picture of its own is drawn as one
  of fourteen Greek gods, in the theme colour or mono, with an embossed border
  that carries the god's motif. The god is picked in the New agent form or
  from **Change avatar**, is suggested from the agent's title, and is stored
  on the agent's profile so other devices draw the same one. An uploaded
  picture still wins.
- **Skate under More.** The skateboard game opens in a small floating window
  over the current screen, near the bottom on a phone.
- **Local Hermes on Windows and Linux.** Ares can install the official Hermes
  Agent into its own private folder, run it on loopback and connect to it:
  **Run Hermes on this computer** when adding a connection, and **Hermes on
  this computer** in Settings, which also manages local models (hardware fit,
  downloads, the model server). Nothing in an existing `~/.hermes` or
  `%LOCALAPPDATA%\hermes` is read or changed. On Linux the installer needs the
  distro's `libatomic1` package, and Ares says so when it is missing.
- **Small models on the desktop.** The four models the phone app offers are
  listed under Local models and download through Hermes.
- **A skateboard game for the wait.** A one-button pixel game sits under the
  install and download bars: tap, click or press Space to jump.
- **Connect to Hermes on this Mac.** The macOS build looks for a Hermes
  dashboard already running on port 9119 and fills in the connection. The Mac
  App Store sandbox does not allow Ares to install or run Hermes itself.
- **Model search on the wheel.** A magnifying glass in the picker header
  searches every provider's models. Results appear as wedges carrying the
  provider's logo and the model name.
- **Live widgets.** A `::preview` widget in a reply now runs in a sandboxed
  web view inside the chat on Android, iOS, macOS and Windows: its scripts and
  styles work, it takes the app's theme colours, sizes itself to its content,
  and its send buttons post to the chat after a tap. Linux has no web view, so
  the card there opens the widget, sandboxed, in the default browser.

### Changed
- **Model picker wheel.** Wedges are raised keys with a side wall, shadow and
  embossed rim, and they slide into a slot at each end of the fan instead of
  fading out. A provider with five or more models shows five wedges. The hub
  and the current-model key share the style, and tapping the current-model key
  turns the wheel back to the model the chat is using.
- **Composer model button** is a glass pill.
- **Install and download bars** use the context meter's style and show a
  percentage: exact for downloads, estimated from the installer's stages for
  the Hermes install.
- Text that said "this phone" on a computer now says "this PC" or "this Mac".
- **Context meter** is a 24 px bar with the thinking-effort slider's moving
  starfield in the meter's own green, amber and red. The word Context and the
  percentage sit inside the bar. It is still while usage is unknown or when
  the system asks for reduced motion.
- Model labels drop a catalogue path prefix such as `models/`, and shrink
  before they truncate.

### Dependencies
- Adds `webview_flutter` 4.14.1 (BSD-3-Clause) and `webview_windows` 0.4.0
  (BSD-3-Clause, uses the system WebView2 runtime).

## [5.1.2] - 2026-12-08

Patch `5.1.2+6012` for Android, iOS, macOS, Windows and Linux. It carries the
5.1.1 link fixes, which Android and iOS did not have yet.

### Fixed
- **Thinking-effort slider.** Dragging the slider in the model picker towards
  either end threw a range error on the frames just short of the end. Release
  builds drew that as a grey box over the picker, and the box swallowed the
  rest of the drag. The slider now stays in place at every position.

## [5.1.1] - 2026-12-08

Desktop patch `5.1.1+6011` for macOS, Windows and Linux. Android and iOS stay
on 5.1.0; the fix reaches them with their next release.

### Fixed
- **File links in replies.** `sandbox:/path` links to a file on the Hermes host
  open in the in-app file preview. Windows no longer offers to "get an app to
  open this 'sandbox' link".
- **Link schemes.** Chat replies open `http`, `https`, `mailto` and `tel` links
  only. Every other scheme is inert instead of being handed to the system.

## [5.1.0] - 2026-12-08

NextGen-only release `5.1.0+6010` for Android, iOS, macOS, Windows and Linux.

### Removed
- **Classic UI.** The Classic interface, shell, chooser and mode split are
  removed. Settings migrate to NextGen on first launch.

### Added
- **Model picker wheel** with provider and model stages, wrapping labels, an
  accent-glow focused wedge and stepwise back navigation.
- **Thinking slider** at double height with a seamless parallax starfield.
- **Hermes Mobile connector push** (Android) through the Ares relay.
- **On-device Hermes** (separate Android arm64 APK): embedded Hermes runtime,
  local llama.cpp models including Qwen4 Tarkh with native MTP, MiniCPM5 and
  Inkling, and embedded Tailscale.
- **Linux** x86_64 tarball and AppImage on GitHub releases.
- Composer generation-speed meter with per-session model averages.

### Changed
- One consolidated, left-aligned Notifications page without Classic duplicates.

### Fixed
- Device and browser OAuth sign-in completion across restarts and endpoint
  rotation.
- Dictation uses the selected voice locale (#423).
- Android Dart transports trust user-installed CAs (#417).
- Linux launcher icon and inline video preview gating (#448, #450).

## [5.0.6] - 2026-12-05

Android-only patch `5.0.6+5006` for Play phone packaging compliance. No Apple
or Windows release is needed: their native packaging and app behaviour are
unchanged. The separate parked Android Automotive OS packaging is unchanged.

### Fixed

- Remove Android Auto projection metadata and its receiver from the Play phone
  bundle because Ares is not a permitted Android Auto app category. Keep phone
  notifications, taps, replies and mark-as-read through a private phone receiver
  using the same sealed action validation, without car notification extensions.
  Default/GitHub Android Auto support is unchanged.
- The mobile Play bundle verifier now refuses Android Auto declarations; the
  parked Automotive verifier keeps its existing requirements.
- Add Android-only What's new notes in every app language.

## [5.0.5] - 2026-12-04

Patch release `5.0.5+5005`, with release APK codes `50051`, `50052` and
`50053`. Each split exceeds the 5.0.4 splits (`50043`). Installs over the
existing app. See the [5.0.5 release notes](docs/releases/5.0.5.md).

### Added

- **Always-on live chat context meter (Classic and NextGen) (#412).** Initial
  implementation by @rusty4444 and Copilot (with `Co-authored-by` trailers
  retained in git history), with review fixes by Hermes Agent; no code from
  obsolete #378 is included. Keeps a persistent live context meter near the
  composer in both Classic and NextGen, showing live context-window percentage
  (never cumulative billing totals), semantic warning bands using active theme
  tokens (green `< 65%`, amber `>= 65%`, red `>= 90%`), `—` when unavailable,
  `~` for estimates, tap-to-open category breakdown, bounded observational RPC
  polling on existing sessions only, and stale session/profile/socket fencing.
- The What's new screen includes 5.0.5 in every app language.

### Fixed

- **Optional mobile-push server companion compatibility and worker resilience
  (#400).** Contributed by @zephyr3568 (`zephyr`). Relaxes the `fastapi` lower
  bound in `server/mobile-push/pyproject.toml` to `>=0.133.1,<1` so the
  optional server companion installs alongside older supported FastAPI versions
  (matching Hermes core's pinned FastAPI). Handles SQLite peer-worker lock
  contention (`SQLITE_BUSY`/`SQLITE_LOCKED`) quietly without logging repeated
  worker failures, and reads `sqlite_errorcode` defensively so the outbox
  worker and observer hook survive codeless `sqlite3.OperationalError`
  exceptions. (Installed separately on the Hermes host; updating Ares does not
  automatically install or modify the companion.)

## [5.0.4] - 2026-12-03

Patch release `5.0.4+5004`, with release APK codes `50041`, `50042` and
`50043`. Each split exceeds the 5.0.3 splits (`50033`). Installs over the
existing app. See the [5.0.4 release notes](docs/releases/5.0.4.md).

### Added

- **Switch server profiles after sign-in (Classic and NextGen).** Pick between
  Hermes profiles directly from the **Server profile** switcher using one saved
  connection and login on Dashboard-backed single-login hosts that list
  profiles, without creating duplicate saved connections or changing the
  server's global CLI default (`POST /api/profiles/active`). Legacy
  API-key-only servers continue working unchanged without exposing unsupported
  profile queries.
- The What's new screen includes 5.0.4 in every app language.

### Fixed

- **Per-profile state isolation and turn preservation.** Isolated local drafts,
  pinned chats, projects caches/roots, unread/seen state, last-opened chat,
  spaces, quick chats and turn recovery per profile while preserving running
  server turns and notification origin routing across profile switches.

## [5.0.3] - 2026-12-03

Patch release `5.0.3+5003`, with release APK codes `50031`, `50032` and
`50033`. Each split exceeds the 5.0.2 splits (`50023`). Installs over the
existing app. See the [5.0.3 release notes](docs/releases/5.0.3.md).

### Fixed

- **Continue dictation.** When speech recognition ends after you speak, the
  text stays in the draft and an explicit **Continue** action lets you add
  more. Ares asks for up to eight seconds of pause instead of three, but the
  speech service may ignore that request and end sooner. Nothing restarts or
  sends automatically, and this change adds no recording upload.
- The What's new screen includes 5.0.3 in every app language.

## [5.0.2] - 2026-12-01

Patch release `5.0.2+5002`, with release APK codes `50021`, `50022` and
`50023`. Each split exceeds the 5.0.1 splits (`50013`). Installs over the
existing app. See the [5.0.2 release notes](docs/releases/5.0.2.md).

### Fixed

- **Unsent text in a new chat.** Text typed into a chat is kept as a draft
  when you switch to another chat and come back. A chat that had never been
  sent had no way back to it: its draft stayed under a temporary ID and the
  next new chat opened empty. A new chat now continues the last unsent
  new-chat text, in Classic and NextGen, across restarts, and only for the
  same connection, account and profile.

## [5.0.1] - 2026-12-01

Patch release `5.0.1+5001`, with release APK codes `50011`, `50012` and
`50013`. Each split exceeds the 5.0.0 splits (`50003`). Installs over the
existing app. See the [5.0.1 release notes](docs/releases/5.0.1.md).

### Added

- **What's new after an update.** The first launch after an update shows what
  changed, once, in Classic and NextGen and in every app language. The 5.0.1
  screen also lists what 5.0.0 added. A fresh install is not shown it.

### Fixed

- **Left-edge back swipe on Android.** With gesture navigation, swiping back
  from the left edge in NextGen opened the sidebar and closed it again at
  once, because the same swipe also dragged the sidebar open before Back
  arrived. Back alone now opens it. Three-button navigation keeps the edge
  drag.

## [5.0.0] - 2026-11-29

Major release `5.0.0+5000`, with release APK codes `50001`, `50002` and
`50003`. Each split exceeds the published 4.0.19 stable splits (`30753`).
Installs over the existing app. This entry covers all changes since 4.0.19.

5.0.0 ships for Android, iOS, macOS and Windows. Linux is deferred to a later
release: no Linux binaries are published for 5.0.0. The release goes out first
as a `v5.0.0-rc.N` GitHub prerelease (not marked latest); the stable release
follows once the candidate has been tested. See the
[5.0.0 release notes](docs/releases/5.0.0.md).

### Added

- **Parallel workspace.** More → Parallel workspace in Classic and NextGen
  opens chats as tabs, docks two side by side, hides a pane without closing it
  and reopens recently closed tabs. On desktop a chat can pop out into its own
  window.
- **Terminals.** Workspace tools → Terminals opens a shell on the chat's
  gateway (after a confirmation naming the host), a verified SSH shell (the
  host-key fingerprint is checked before any password is sent) or, on desktop,
  a local shell. Hidden terminals keep running with their scrollback.
- **Hermes CLI.** NextGen More → Hermes CLI opens a gateway terminal in the
  gateway's default folder and runs `hermes`, after the usual host
  confirmation. It needs an HTTPS or same-device connection; a plain-HTTP
  network gateway shows it disabled with the reason.
- **Gateway fleet.** More → Gateway fleet keeps several saved gateways side by
  side, offers gateway-managed SSH with a clear trust-on-first-use warning
  (a changed host key is never accepted silently), and updates eligible
  gateways.
- **Remote profiles and agent transfer.** More → Profiles creates, clones,
  renames and deletes server profiles, edits `SOUL.md`, manages channels and
  webhooks, exports and imports portable profiles, and transfers a whole
  Hermes home with confirmation.
- **Bots and Kanban.** More → Bots manages named bots with persona, avatar,
  model and skills, plus rooms, routines and Bot Desktop. A native Kanban
  board handles boards, dependencies, worker logs and orchestration. Cards a
  chat sends to Kanban show live above its composer and open on the board.
- **GPT-Live voice.** A real-time voice conversation in both composers, with
  mute, interrupt and barge-in, automatic reading of replies, and delegation
  to the open chat. It ends when the app goes to the background or the chat
  changes.
- **Session history, rewind and export.** Edit, restore or regenerate any
  stored user turn; branch and see fork lineage; restore filesystem
  checkpoints; export JSON, Markdown or HTML with secrets redacted; import
  Claude Code and Codex sessions from the host.
- **Search and reading.** Opt-in message search in both chat browsers, find
  inside an open transcript, jump between prompts and a remembered reading
  position. Markdown files open in a formatted preview with a Source toggle.
- **Git review.** Review the bound session's uncommitted, branch and last-turn
  diffs; stage, commit, push and open a pull request when the gateway reports
  `gh` is ready; create, convert and remove worktrees.
- **Host operations, schedules and memory.** Host logs, health, Doctor and
  remote Hermes updates; schedules from every profile with actions sent to
  each job's owner; a memory graph.
- **Capabilities and Browser vault.** Install, update, lock and archive skills
  and plugins, add MCP servers and control tools. Browser vault manages site
  logins, addresses, cards and credential sources.
- **Live workers.** See running child tasks grouped by parent and steer the
  selected child.
- **Gateway queue and draft recovery.** Review, edit and remove the gateway's
  queued turns, and discard a turn whose outcome is unknown.
- **Model picker settings.** Settings → Connections & models → Model picker,
  in Classic and NextGen: Automatic, or Show/Hide per provider and hide
  individual models, saved per connection and profile. The model a chat is
  using always stays in its picker.
- **Desktop integration (Windows, macOS).** Opt-in tray or menu-bar icon with
  close-to-tray, a remappable global hotkey for quick entry, a command
  palette, `hermes://` links, keep-awake during active work, screen capture
  into the composer, and gateway sockets that pause on sleep or lock.
- **Native Windows notifications.** Classic and NextGen post Windows toasts
  for background replies and requests. Installed, portable and MSIX copies all
  post: an unpackaged copy registers its own per-user notification identity,
  and the installer writes and removes it.
- **Notifications and presence.** Recent notifications keeps the last 50
  attempts. A completion sound (system, Mail, Reminder or silent) with an
  in-app cue and mute; optional activity sharing for the open chat.
- **Composer.** Drop files and paste images on desktop, prompt snippets,
  reference completion, prompt recall with Up/Down, and a failure card that
  switches to a suggested model and retries.
- **Appearance and settings.** Settings are grouped into nine searchable
  categories. Imported themes, a pet companion, a radio and an in-app tour.
- **Ares brand on first run.** Fresh installs start in NextGen. The setup
  screens show the large Ares logo and the ARES title; NextGen cold starts
  open on the brand screen. Existing installs keep their saved interface.
- **Languages.** Arabic and Traditional Chinese join the catalogue, for 14 in
  total.

### Changed

- The chat model picker trusts a gateway's "configured providers" list only
  when the dashboard declares the `explicit_only` filter. Otherwise it keeps
  the 4.0.19 rule (user-defined, current, local runtime and MoA rows) and the
  full-list fallback.
- PDF attachments preview on iOS, macOS and Windows, as well as Android.
- [PRIVACY.md](PRIVACY.md) is rewritten for 5.0.0: voice, WebRTC, desktop
  capture and every shipped platform.
- `xml` 7.0.1 and `image` 4.9.2; `intl` stays at the SDK-pinned 0.20.2.

### Fixed

- **Notification taps open the right chat.** On Android, tapping a reply
  notification opens that chat from a cold start or the background, in
  Classic and NextGen, including a chat on another saved connection. On iOS,
  taps reach Ares and Approve/Deny work. A notification for a removed
  connection says so instead of opening another account.
- **Queued prompts run once.** A held prompt whose acknowledgement was lost is
  checked against recovery before anything is sent again; it is never
  resubmitted automatically.
- **Git review whole-list actions** (Stage all, Discard all, Commit, Commit and
  push) act only on the reviewed files, and refuse if the list changed.
- **Browser vault** shows its errors, guards against double actions and asks
  for a plain confirmation before locking.
- Host update and memory-reset confirmations name the gateway default instead
  of "null".
- A fleet host can be updated again after a finished update.
- Canonical `clarify.request` questions show in NextGen (#387).
- Delivered-file indexing bounds redundant quote nesting (#383).

### Known limits

- Linux is deferred: no Linux build ships with 5.0.0.
- The Windows build bundles WebRTC with FFmpeg (LGPL-2.1-or-later); see the
  release notes for the corresponding source links.
- Not every Hermes Desktop workflow is in Ares yet;
  [the 5.0.0 scope](docs/plans/ares-5.0.0-scope.md) tracks each one.

## [4.0.19] - 2026-11-27

Stable release `4.0.19+3075`, with release APK codes `30751`, `30752` and
`30753`. Each split exceeds the published 4.0.18 stable splits (`30743`).
Installs over the existing app.

### Changed

- Chat model pickers list only the LLMs from providers actually configured on
  the gateway, instead of the whole provider catalog (PR #381). The picker
  keeps a pinned provider/model pair visible and selected, keeps managed
  local-runtime and MoA rows that the gateway treats as configured, and falls
  back to the full list when the gateway sends no flags or the filter would
  leave the picker empty. The cron picker, model management screen and NextGen
  models page keep the full catalog.

### Thanks

- [Thaeland](https://github.com/Thaeland) — chat model pickers list only the
  configured gateway providers, with widget tests and independent reviews
  (PR #381). Original commits preserved.

## [4.0.18] - 2026-11-26

Stable release `4.0.18+3074`, with release APK codes `30741`, `30742` and
`30743`. Each split exceeds the published 4.0.17 stable splits (`30733`).
Installs over the existing app.

### Removed

- **In-app update check and APK installer (#379).** Ares no longer checks
  GitHub Releases on launch, prompts about a newer version, or downloads and
  installs an APK. **Settings → About** loses **Check for updates** and
  **Check for updates on launch**. Updates come from the store the app was
  installed from, or from the
  [releases page](https://github.com/rusty4444/ares/releases) for a GitHub
  APK. The check also ran outside Android, where it offered APK instructions.
- **`REQUEST_INSTALL_PACKAGES`.** The Android permission to install packages,
  the update file provider and the GitHub-only network security rules are
  gone. APKs that an earlier version left in the app cache, and the update
  check's saved state, are deleted on first launch.

### Changed

- Configuration backups no longer carry the two update preferences. A backup
  made by an earlier version still restores; those two entries are skipped.
- [PRIVACY.md](PRIVACY.md): the app makes no update request to GitHub.

## [4.0.17] - 2026-11-26

Stable release `4.0.17+3073`, with release APK codes `30731`, `30732` and
`30733`. Each split exceeds the published 4.0.16 stable splits (`30723`).
Installs over the existing app.

### Added

- **Parked Android Automotive preview (#376).** Isolated packaging for the
  Android Automotive target under the existing Ares application id, with
  driver-display checks, a text-first preview across media and update
  boundaries, and CI-verified Play-bundle checks (rejection controls run
  before signing). The phone release package and the Play listing are
  unchanged; the preview is parked and is not published to either Play track.

## [4.0.16] - 2026-11-25

Stable release `4.0.16+3072`, with release APK codes `30721`, `30722` and
`30723`. Each split exceeds the published 4.0.15 stable splits (`30713`).
Installs over the existing app.

### Added

- **NextGen chat menu for mouse and keyboard (#373).** Right-click a chat row,
  or use the ⋯ button shown on hover, focus and the open chat, to pin, unpin,
  mark read or unread, rename, archive or delete. Shift+F10 and the menu key
  open it on a focused row. Android long-press is unchanged.
- **Suggested slash commands in NextGen (#374).** Typing `/` opens a box of
  matching commands above the composer, from the gateway's `complete.slash`
  with the command catalogue as fallback, including argument completions.
  Selecting fills the composer and never sends.

## [4.0.15] - 2026-11-25

Stable release `4.0.15+3071`, with release APK codes `30711`, `30712` and
`30713`. Each split exceeds the published 4.0.14 stable splits (`30703`).
Installs over the existing app.

### Added

- **NextGen Projects (#304).** More → Projects reuses the Classic project
  browser for the selected connection and profile, opens project chats and
  starts new chats in a project's folder (#367).
- **Project picker on new chats.** An empty NextGen chat names its project in
  the greeting; tap it to choose Home or another project. A deliberate pick
  sends `cwd_explicit` so a named profile's default folder cannot override it
  (#367).
- **Slash command highlight and usage card** in both composers (#369).
- **NextGen runs slash commands** through `slash.exec` / `command.dispatch`
  like Classic and Kyllene, with no resend after a lost reply (#370).
- **Android Auto notification replies (#356, @davidKooreman).** Completed
  replies post as car-ready conversations with reply and mark-as-read; reply
  actions are sealed, single-use and bound to the existing chat.

### Fixed

- **Refused slash commands** show a refusal instead of leaking into the chat as
  prose, and keep the draft (#303, @Thaeland; audit #302).
- **Repeat alerts after answering elsewhere.** Questions and approvals answered
  on another device no longer re-notify or keep their highlight, and the push
  "answered" hint now clears the original notification (#371).
- **NextGen composer** mic and send sit flush right on wide windows (#363).
- **NextGen chat list** excludes one-shot, subagent, kanban and tool runs,
  respecting the profile's Show subagents setting (#362, #364).
- **Canonical gateways:** Stop and Steer send the running turn's generation, and
  NextGen replay uses the session's own epoch with a reconciling foreground
  fallback (#84 items 1–3, #366).
- **CI:** one Robolectric version with cached runtimes (#360) and a
  deterministic root-navigation test (#361) (#365).

### Dependencies

- Gradle 9.9.2, Android Gradle plugin 9.5.2, embedded relink Kotlin 2.4.21 and
  coroutines 1.11.0, `flutter_riverpod` 3.5.0, push companion `cryptography`
  50.0.2, `actions/setup-java` v6, `actions/cache` v6 and
  `gradle/actions/setup-gradle` v6 with its proprietary caching disabled (#368).

## [4.0.14] - 2026-11-25

Stable release `4.0.14+3070`, with release APK codes `30701`, `30702` and
`30703`. Each split exceeds the published 4.0.13 stable splits (`30693`).
Installs over the existing app.

### Fixed

- **NextGen German copy corrected (#359).** The German catalogue had carried
  Spanish wording through the NextGen screens; `app_de.arb` now carries real
  German copy with matching regression tests.

## [4.0.13] - 2026-11-25

Stable release `4.0.13+3069`, with release APK codes `30691`, `30692` and
`30693`. Each split exceeds the published 4.0.12 stable splits (`30683`).
Installs over the existing app.

### Fixed

- **The NextGen Models page can change the default model and fallback models
  (#357).** In 4.0.12 the default was read-only whenever its provider had an
  address saved with it that the app did not recognise, which included every
  provider plugin and every named endpoint, and a fallback row could not be
  given another model. Any provider the gateway lists by name can now be chosen
  as the default, a fallback or a helper-task model, and tapping a fallback row
  gives it another model. The default stays read-only only when its address
  would not come back on switching back: an endpoint with no name, a named
  endpoint at another address, or an address typed for a provider the app has
  no reviewed address for. Fallback rows with routing details keep their model.
  The classic model screen is unchanged. See
  [model management](docs/model-management.md).

## [4.0.12] - 2026-11-25

Stable release `4.0.12+3068`, with release APK codes `30681`, `30682` and
`30683`. Each split exceeds the published 4.0.11 stable splits (`30673`).
Installs over the existing app.

### Added

- **A Models page in NextGen (#347).** NextGen's model settings are now one
  page, opened from Settings, More and the top of a chat's model picker. It
  shows the default model with what the gateway reports about it (context
  window, maximum output, prices, and whether it supports tools, vision,
  reasoning and fast mode), the ordered fallback list, every helper task with
  the model and thinking level it uses, and each provider with its model count,
  allowance and rate limits. A change counts as saved only after it has been
  read back from the gateway, one change runs at a time, and a model the
  gateway warns is expensive is assigned only after you agree. Anything the
  gateway does not report is left out rather than guessed. The classic model
  screen is unchanged. See [model management](docs/model-management.md).

## [4.0.11] - 2026-11-24

Stable release `4.0.11+3067`, with release APK codes `30671`, `30672` and
`30673`. Each split exceeds the published 4.0.10 stable splits (`30663`).
Installs over the existing app.

### Fixed

- **The transcript scrolls to the end when the keyboard opens (#300).** Opening
  the composer keyboard mid-conversation used to leave the last message behind
  the keyboard with no scroll, forcing a manual scroll to reply. The
  keyboard-rise edge now triggers one composer-focused end-scroll, edge-triggered
  and re-armed on the keyboard-drop reset, so parked readers stay put when a
  dialog steals focus and the follow-after-stream re-arm still works.
- **`/new` starts a fresh session locally like the desktop (#301).** Typing
  `/new` and hitting send used to route to the slash worker's headless
  `slash.exec`, which always answered "cancelled, no input". The bare `/new`
  command (and `/reset`) is now intercepted locally before the gateway round
  trip and pushes a fresh chat carrying the parent model, project name and
  working directory, exactly like the desktop's `/new` handling.

### Thanks

- @Thaeland — both of these, with regression tests and a focused review pass.

## [4.0.10] - 2026-11-20

Stable release `4.0.10+3066`, with release APK codes `30661`, `30662` and
`30663`. Each split exceeds the published 4.0.9 stable splits (`30653`).
Installs over the existing app.

### Fixed

- **The NextGen chat list fills past cron-only pages (#298, fixes #297).**
  On gateways with many scheduled jobs, the first activity-ordered pages
  were nothing but cron runs, which the chat list hides: the All list showed
  one or two conversations with no scroll extent, and search found chats the
  list never reached. Refresh now reads bounded pages until the list is
  usable, load-more pages from the raw server offset instead of the filtered
  row count, and a short list gets an explicit Load more row. Reported by
  @bruno-keeper with measured gateway evidence.
- **Clarify questions survive returning to a chat (#295).** A question asked
  while the app was away is replayed from the catch-up resume's
  `open_requests`, matching the attach path, so NextGen shows the card
  instead of nothing. By @manuelanguitatrejo; original commits preserved.
- **Gated multiplexed gateways offer the profile chooser after sign-in
  (#296, completes #292).** When the status probe hides profiles, NextGen
  reads them from the authenticated API after sign-in and offers the chooser
  before connecting, with a visible-chat preselect. A maintainer follow-up
  clears the pending choice when leaving the step, so signing in to another
  gateway can no longer connect the previous one. By @manuelanguitatrejo;
  original commits preserved.

### Thanks

- @manuelanguitatrejo — replayed open requests after the catch-up resume
  (#295) and offered the profile after sign-in on gated gateways (#296),
  both with regression tests.
- @bruno-keeper — reported the cron-only first page with measured gateway
  evidence and a precise root-cause diagnosis (#297).

## [4.0.9] - 2026-11-20

Stable release `4.0.9+3065`, with release APK codes `30651`, `30652` and
`30653`. Each split exceeds the published 4.0.8 stable splits (`30643`).
Installs over the existing app.

### Fixed

- **Sending and live updates work on Hermes 0.23.x session-authority
  gateways (#293, fixes #291).** v4.0.8 still failed with "Not sent:
  invalid_params" and "Live updates are unavailable: invalid_params"
  because `session.create` sent the legacy `source: 'desktop'` and
  `session.resume` sent the legacy-only `inline_images` key, which the
  canonical session authority's params models refuse. The app now reads
  the `session_authority` flag from its real place in the gateway ready
  frame (`params.payload` — the previous top-level read never matched the
  wire), sends `source: 'gui'` on create and omits `inline_images` on
  resume for authority gateways, and keeps the exact legacy shapes for
  older gateways. With the flag live, authority gateways also get the
  intended `reasoning` create field and `session.mutate` model switches.
- **NextGen finds chats on multiplexed gateways without picking a profile
  (#292).** With the profile left on Server default, a multiplexed gateway
  answered the profile-less session list from its default store, showing
  "no chats yet" even when another profile held the chats. On save, NextGen
  now reads the all-profiles session counts and, when exactly one
  non-default profile owns all the chats, saves the connection with that
  profile (same stored row, no duplicate). Ambiguous or default-only cases
  keep the server default; any failure keeps the previous behaviour, and
  single-profile gateways are unaffected. An explicit Server-default choice
  is treated the same as no selection, so auto-select can override it.
  Testing a connection no longer clears a stored profile when the gateway
  reports an empty profile list. By @manuelanguitatrejo; original commits
  preserved.

### Thanks

- @shmuelsash — reported the `session.create` / `session.resume`
  invalid_params refusals on Hermes 0.23.2 with a source-level diagnosis
  (#291).
- @manuelanguitatrejo — fixed the multiplexed-gateway profile preselection
  with regression tests (#292).

## [4.0.8] - 2026-11-19

Stable release `4.0.8+3064`, with release APK codes `30641`, `30642` and
`30643`. Each split exceeds the published 4.0.7 stable splits (`30633`).
Installs over the existing app.

### Fixed

- **NextGen reads replies aloud and copies code blocks in one tap (#289,
  fixes #288).** Every completed assistant reply in NextGen now offers
  Read aloud/Stop, matching Classic: one shared playback engine per chat,
  starting a reply stops the previous one, and switching chats or removing
  the reading reply stops playback. Voice selection mirrors Classic's
  settings; Android playback uses the same completion-correlated speaker as
  hands-free mode, so long replies are chunked and Stop is a real barrier.
  Fenced code blocks gain a labelled Copy code button that copies just that
  block's source in one tap; Classic's icon-only header is unchanged.

### Thanks

- @Susensio — reported the NextGen Read aloud / code-copy regression with a
  source-level comparison against Classic (#288), on behalf of a user.

## [4.0.7] - 2026-11-19

Stable release `4.0.7+3063`, with release APK codes `30631`, `30632` and
`30633`. Each split exceeds the published 4.0.5 stable splits (`30623`).
Installs over the existing app. Covers all changes since 4.0.5, including the
paging fix prepared under the unpublished 4.0.6 tag.

### Fixed

- **Sending works against Hermes 0.23.x gateways (#286, fixes #285).** Hermes
  0.23.0 began refusing a Desktop Gateway `prompt.submit` without a
  `submission_id`/`input_id` with a bare `invalid_params`, so every send over
  that transport failed with "Not sent: invalid_params" on those gateways,
  in new and existing chats alike. Both send paths now mint a UUID
  `submission_id` per turn and fall back once without it if a pre-0.23
  gateway rejects the extra field. NextGen's Retry reuses the failed send's
  id; the classic path recovers ambiguous sends from server history without
  resending. Reported with a source-level diagnosis by @shmuelsash.
- **NextGen paging carries growth overlap forward (#284, fixes #280).** After
  a burst of new rows, paging no longer re-fetches offsets full of rows
  already on screen, and a live turn's stored rows no longer page back in as
  older duplicate items after the turn ends. This removes the known limits
  recorded in 4.0.5. Thanks to @Thaeland.

## [4.0.6] - 2026-11-18

Source-only preparation: the v4.0.6 tag was pushed before the release identity
was bumped, so its release workflow failed and no APK assets were published.
The tag names one change, which first ships in the published 4.0.7 APKs:

### Fixed

- NextGen paging carries the growth overlap forward instead of re-fetching
  shown rows, and adopts a live turn's stored rows at turn end (#284, fixes
  #280). Thanks to @Thaeland.

## [4.0.5] - 2026-11-18

Stable release `4.0.5+3062`, with release APK codes `30621`, `30622` and
`30623`. Each split exceeds the published 4.0.4 stable splits (`30613`).
Installs over the existing app. Covers all changes since 4.0.4.

### Fixed

- **NextGen history paging survives a running turn (#275).** Scrolling back
  through a long chat while a turn was still writing rows could stop paging
  for good once a fetched page held only rows already on screen, leaving older
  history unreachable until a reconnect. Paging now skips past such a page and
  carries on, including beside a long, tool-heavy turn. After a burst of growth
  paging can fetch rows that are already shown before reaching new ones (#280).
  Thanks to @Thaeland.
- **Dashboard sign-in through the gateway Webapp (#282, fixes #281).** The
  Webapp served by `hermes webapp` adds a per-gateway suffix to every sign-in
  cookie name and binds each session to its browser credential. Ares now
  recognises the suffixed session cookie and sends the sign-in binding cookie
  beside it, so password sign-in works against the Webapp as well as the
  standalone `hermes dashboard`. Thanks to @manuelanguitatrejo.

## [4.0.4] - 2026-11-16

Stable release `4.0.4+3061`, with release APK codes `30611`, `30612` and
`30613`. Each split exceeds the published 4.0.3 stable splits (`30603`).
Installs over the existing app. Covers all changes since 4.0.3.

### Fixed

- **NextGen back gesture closes the sidebar (#278).** In NextGen mode the back
  gesture opened the chat sidebar, but a second back exited the app instead of
  closing the sidebar. Back now dismisses the open sidebar, restoring the
  open/close toggle; pushed pages (Settings, Scheduled, …) still pop first.

## [4.0.3] - 2026-11-16

Stable release `4.0.3+3060`, with release APK codes `30601`, `30602` and
`30603`. Each split exceeds the published 4.0.2 stable splits (`30503`).
Installs over the existing app. Covers all changes since 4.0.2.

### Fixed

- **Full-message text selection.** A long-press drag now selects as much of a
  reply as you want — across paragraphs, lists and fenced code — instead of
  being confined to a single block. Both interfaces are covered: the Classic
  **Select text** dialog and the NextGen inline reply. The whole reply renders
  inside one selection scope with plain-text prose and code, so a single drag
  spans the entire message.

## [4.0.2] - 2026-11-15

Stable release `4.0.2+3050`, with release APK codes `30501`, `30502` and
`30503`. Each split exceeds the published 4.0.1 stable splits (`30493`).
Installs over the existing app. Covers all changes since 4.0.1.

### Fixed

- **Collapsed session-arc summaries keep the assistant tail.** When an LCM
  summary envelope is merged into an assistant turn (`absorbed_message_uids`),
  NextGen splits the envelope out into a collapsed **Summary** card while the
  trailing assistant content stays visible.

## [4.0.1] - 2026-11-15

Stable release `4.0.1+3049`, with release APK codes `30491`, `30492` and
`30493`. Each split exceeds the published 4.0.0 stable splits (`30483`).
Installs over the existing app. Covers all changes since 4.0.0; promotes the
4.0.1-rc.1 testing candidate (#276).

### Fixed

- **Multi-chat performance.** Switching between chats no longer re-fetches
  multi-MB history pages: a bounded LRU cache keeps the 3 most recently viewed
  transcripts in memory and catches up via event replay on switch-back.
- **Streaming UI coalescing.** Token deltas, reasoning and subagent events now
  batch notifications to once per frame instead of rebuilding the transcript on
  every token. Terminal events (turn end, errors, approvals) remain immediate.
- **Bounded tool JSON.** Tool arguments and results are compact-encoded first;
  pretty-printing only runs when the payload fits the 16 KB cap. Prevents
  multi-MB `JsonEncoder.withIndent` spikes on the UI thread.
- **Throttled session list.** Socket-driven sidebar refreshes debounce to 5 s
  (2 s while the drawer is open) and pause entirely while the app is
  backgrounded, eliminating 1 Hz HTTP churn during concurrent turns.
- **History skips inline images.** `getMessagesBytes` now sends
  `inline_images=false`, avoiding re-transmission of stored data-URI images on
  every page fetch and resync.

### Added

- **Summary card.** LCM context summaries (Recent, Session Arc, Durable,
  Depth-N) now collapse into a dedicated card titled "Summary" with a
  summarise icon, instead of appearing as open transcript text or a generic
  "Background task finished" card. Tap to expand the full body; long-press
  copies. Localised across all 12 shipped locales.

## [4.0.0] - 2026-11-15

Stable release `4.0.0+3048`, with release APK codes `30481`, `30482` and
`30483`. Each split is above the highest published 4.0.0-rc.10 split (`30473`)
and above 3.2.8. This release covers all changes since 3.2.8. The production
package and signing key are unchanged, so it installs over the existing app.

### Added

- **Hermes Android is now Ares.** The app is named "Ares - formerly Hermes
  Android", with Ares as the launcher label and a new black-and-white Ares icon
  across the launcher, adaptive, round, themed and store artwork. It still
  connects to Hermes Agent.
- **NextGen interface**, adapted from the design and connection model of
  [Kyllene](https://github.com/Giton22/kyllene). Settings switches the whole app
  between Classic and NextGen while sharing saved gateways and chats. NextGen
  adds Geist type, accent colours, pure black and glow options, a chat sidebar
  with search, pins and All / Running / Needs you / Crons filters, Scheduled,
  Insights, Capabilities and Archived, plus a pill composer with model and
  thinking-level controls, inline approvals and questions, steering, queuing,
  stop-and-send and dictation. Cron-run conversations stay out of the normal
  chat filters, while Scheduled remains the job manager. New installs can choose
  Classic or NextGen before connecting. Fenced code blocks in both interfaces
  provide copy and line-wrap controls. Sidebar searches have a one-tap clear
  button. More opens Classic features Kyllene lacks, including memory, projects,
  model management, provider sign-in, Nous Portal, the full cron editor and the
  gateway config file.
- **Single login.** A gateway can use its dashboard address and one username/
  password or browser PKCE sign-in, with token refresh and no API-server key on
  that path. The connect screen probes `/api/status`, discovers LAN dashboards,
  warns about unencrypted public addresses, stores Cloudflare Access service
  tokens per host, selects a profile when several are available and names a
  failed server, sign-in or live-connection stage. Classic Add Connection offers
  the same flow.
- **NextGen attachments, certificates and localisation.** Photo, camera and file
  attachments, client-certificate selection, notification routing and every
  shipped app language work in NextGen.
- **Session dock, tasks and subagents.** Goal, loop and heartbeat controls, a
  live task list and delegated-child status sit above the composer. The dock
  folds into Goal, Subagents and Tasks rows, with management and stop controls.
- **Unread chats and timestamps.** Sidebar attention colours distinguish running,
  finished and waiting chats; read state syncs with the gateway where supported.
  User messages, replies, tools, system cards and notices show timestamps.
- **Notifications and catch-up.** NextGen replies, failures, approvals, questions
  and secret requests can notify while out of sight, with Allow once and Deny
  actions where applicable. Ordered replay uses `session.events.since` after a
  gap, reconnect or resume, with transcript fallback. Settings includes reply,
  approval and question notifications, keep-alive, battery optimisation, a test
  notification and recent notification diagnostics.
- **Google Play distribution and safety controls.** A separate Play AAB removes
  the GitHub APK install permission, provider, update checks and prompts, using
  Play-managed updates instead. Both distributions link the public privacy policy
  in Settings, and assistant replies offer Report AI output without attaching
  private chat content automatically.
- **Resumable voice-message drafts.** Record in parts, preview the combined clip
  and send one recognised message through the configured Hermes transcription
  route. Drafts survive chat navigation, and uncertain delivery never
  automatically resends the prompt.

### Changed

- **NextGen attachments and files follow Kyllene.** Images and other files up to
  12 MB attach inline; larger files stream to `/api/files/upload-stream` up to
  the gateway's 100 MB limit. Save and Share stream delivered files up to 1 GiB
  without holding them in memory, while previews retain the 25 MiB budget.
  `MEDIA:` deliveries render as download, open and share cards.
- **Model settings in NextGen.** Main, fallback and auxiliary models are
  available in Settings and at the top of the model picker, as well as More.
  Classic-only appearance, voice and session-source settings are labelled.
- **Long-chat performance.** NextGen opens the latest 60 rows, pages earlier
  history as the reader scrolls, caches parsed Markdown and lays out long replies
  in paragraph chunks. Large history pages decode on a background isolate and
  trim tool and message payloads to the displayed budgets. Automatic backfill is
  bounded instead of repeatedly blocking the UI on tool-only pages.
- **NextGen navigation and runtime notices.** Back opens the sidebar before
  leaving the app. Background results, delegated batches, model switches and
  runtime notices collapse into readable cards while hidden rows stay hidden.
- **Provider filters in the NextGen model picker.** Tap a provider chip below
  the composer search field to show only its models; tap it again or choose All
  to clear the filter. Search, starred and recent models follow the same filter.
- **Desktop prompt context matches Kyllene.** NextGen opens and resumes sessions
  as `source: desktop`, so stock Hermes supplies its own desktop file-delivery
  hint; the Android client-context note is no longer appended on that transport.
  REST/API-server prompts retain the Android note because that hint has no file
  delivery. Older saved turns containing the note still display cleanly.
- The NextGen sidebar's All / Running / Needs you / Crons filters scroll sideways
  when translated labels do not fit.
- Notifications and keep-alive use the monochrome status-bar icon.

### Fixed

- Insights waits for the gateway's 7/30/90-day report windows and offers retry;
  a slow older request cannot overwrite a newer period.
- Structured text parts whose `text` is an object or list no longer break
  NextGen or Classic delegated-task history (Kyllene #419).
- NextGen history decoding no longer freezes long, tool-heavy chats into an
  Android not-responding dialog.
- **NextGen selected chips remain readable in dark mode.** Selected chips now
  use an accent-tinted surface with explicit high-contrast labels instead of a
  near-white surface with light text.
- **NextGen catch-up and sidebar refresh authority.** Incomplete, truncated or
  wrong-epoch event replays fall back to transcript recovery instead of skipping
  unseen work. Refresh bursts share one active request and one trailing read,
  and a stale load-more response cannot overwrite a newer session list.
- A large-attachment test handles an already-cleaned temporary folder.

## [3.2.8] - 2026-11-11

### Added

- M3 Expressive floating composer pill and last-reply quick-action chips in
  chat (#271). The composer floats in an elevated tonal pill with a borderless
  editor, a draft-only formatting row, and a filled accent Send button that
  morphs from a circle to a squircle while a turn runs while keeping the
  separate **Stop** control and compact `320 dp` / `200%` text-scale width
  budget. Beneath the newest completed assistant reply (when no turn is active),
  40 dp tonal circular chips offer one-tap **Copy**, **Select text**, **Read
  aloud** and **Regenerate**, while long-pressing any chip opens the full
  message action sheet.

### Fixed

- Foldable cover-screen chat error state no longer overflows when the software
  keyboard is open (#271).

### Thanks

- @esc247 contributed the M3 Expressive composer pill, last-reply quick-action
  chips, foldable cover-screen layout fix, and widget regression suites (#271);
  their original commits are preserved through that merge.

## [3.2.7] - 2026-11-10

### Added

- In-app APK download and installation for official GitHub releases (#270).
  On supported Android installs, the update dialog selects the device's
  matching ABI split (`arm64-v8a`, `armeabi-v7a` or `x86_64`) and its expected
  digest from `SHA256SUMS`, streams the APK over HTTPS from the pinned GitHub
  release hosts with live progress and cancellation, and verifies the byte
  count, SHA-256 checksum, package name, signing certificates, ABI
  compatibility, `minSdkVersion`, and a strictly higher `versionCode` before
  handing a `FileProvider` URI to the system package installer. If Android
  requires unknown-sources permission, the verified APK is retained across the
  Settings round-trip and re-verified on the worker executor before launching
  the installer. Debug builds and releases without a verified asset keep the
  browser **View release** action.

### Thanks

- @esc247 contributed the in-app APK download and installation flow, native
  archive/signature verification, and regression tests (#270); their original
  commits are preserved through that merge.

## [3.2.6] - 2026-11-10

### Added

- Slash-command autocomplete and `slash.exec` execution in Remote Gateway chats
  (#269). Typing a leading `/` in the composer opens a filterable popup of
  built-in, plugin and skill commands read from `commands.catalog`, including
  canonical aliases and `argument_mode` metadata. Selecting a command that
  requires arguments inserts `/command ` in the composer; commands with no
  arguments can run immediately. Leading slash invocations (with or without
  arguments) dispatch via `slash.exec`, rendering worker/plugin `{output,
  warning}` replies as compact in-chat notices and honouring `skill`, `send`,
  `prefill`, `plugin` and `alias` directives. Explicit unsupported refusals
  fall back to a normal prompt send, while post-write timeouts or disconnects
  preserve the composer draft and surface a delivery-uncertain warning without
  double-submitting.

### Thanks

- @esc247 contributed the slash-command autocomplete UI, `commands.catalog` /
  `slash.exec` wire integration, and regression tests (#269); their original
  commits are preserved through that merge.

## [3.2.5] - 2026-11-06

### Changed

- Chat pins now use the server's `pinned` flag, the same one Hermes Desktop
  reads and writes, so a pin syncs both ways across every client of the host.
  Pin and Unpin save with `PATCH /api/sessions/{id}` and succeed only after an
  exact read-back. Each list read adopts pins changed elsewhere, and a read
  already in flight cannot undo a confirmed change. Workspace Chats and the
  classic list show a shared **Pinned** section ahead of the date groups, still
  inside the current search and filter (#268).
- Archiving a pinned chat clears its pin in the same request, as Hermes Desktop
  does. When the phone's copy was stale, the archive reply's pin state triggers
  a verified unpin, so an archived chat never stays pinned on Desktop. Archived
  and unsaved chats no longer offer Pin (#268).
- Server search hits, which carry no pin state, take it from the matching list
  row; an unmatched hit offers neither Pin nor Unpin (#268).

### Migration

- Pins that 3.2.4 and earlier saved only on this device move to the server the
  first time Chats opens. Each one stays on the device until the server confirms
  it, so a network error or an older server loses nothing (#268).

### Compatibility

- Hermes servers from before synced pins (August 2026) report no pin state, so
  Pin is hidden on them. Device pins from earlier versions are kept and move to
  the server once Hermes is updated.

## [3.2.4] - 2026-11-05

This entry covers all changes since 3.2.3, superseding the 3.2.4-rc.1 and
3.2.4-rc.2 testing candidates.

### Added

- Crons now opens on an **Upcoming** view listing scheduled job definitions read
  from the cron manager, so a job scheduled for next week is visible before it
  has ever run. **History** retains the existing run browser, and the full cron
  manager still owns every schedule mutation. Next-run times always state their
  timezone; where the schedule supplies only a numeric offset that offset is
  shown, and missing zone information is labelled unknown rather than assumed to
  be device-local (#259).
- The server-side Projects root is now configurable per saved connection under
  **More -> Projects folder on the server**, and existing server folders can be
  adopted as Projects from **Projects -> Add an existing folder**. A dashboard
  `locked_root` still outranks the local choice and is shown read-only (#232).
- Ukrainian catalogue and persistent in-app language selector (#255). Choose any
  generated locale or system default; the choice survives restarts and
  configuration backup restoration. This change merged after the v3.2.3 tag, so
  3.2.4 is the first stable release to contain it.

### Changed

- A send refused as `permission_denied` on a connection holding only an
  API-server key now explains what to check, while preserving the server's own
  refusal wording. Send routing, principals and retry behaviour are unchanged,
  and the note never claims that every refusal means missing credentials (#253).
- The visible-pane background refresh no longer re-pages the archived session
  list while a non-archived filter is selected. Selecting Archived catches the
  archive authority up, and explicit refreshes keep their existing scope (#149).

### Documentation

- Added a Buy Me a Coffee link to the top of the README (#263).

### Tests

- Widget coverage pinning API-server versus Dashboard principal routing for the
  send path (#254). No production routing or authentication flow changed.

### Thanks

- @simplaerai-sv contributed the Ukrainian catalogue and language selector
  (#255); their original commits are preserved through that merge.

Hermes Agent implemented the issue work, integration tests and release
preparation. Physical-device testing remains separate from automated checks.

## [3.2.3] - 2026-11-04

### Added

- Resumable voice drafts: pause and resume recording across reading breaks, then
  preview and send the combined draft as one message (#261). Active recording
  keeps the screen awake; ambiguous delivery retains the draft.
- Preserve manual scroll pause across repeated streaming snapshots (#258).
  `beginStreaming` is idempotent while the stream is active; a genuinely new
  stream still chooses its initial follow state normally.
- Restore the nested workspace viewport through keyboard lifecycle changes
  (#257). The inner shell owns keyboard resizing; fresh insets are requested on
  resume/new-intent without inventing keyboard height.
- Defensive shared-intent parsing guards against unexpected `Parcelable` types
  in `EXTRA_STREAM` (#256). Valid `ClipData` is retained; mixed multiple-share
  lists are filtered to valid URIs with de-duplication.
- Ukrainian catalogue and persistent in-app language selector (#255). Choose
  any generated locale or system default; the choice survives restarts and
  configuration backup restoration.

### Thanks

- @simplaerai-sv contributed all five features above. Their original commits are
  preserved through merges #261, #258, #257, #256 and #255.

Hermes Agent assisted with independent review, integration tests and release
preparation. Physical-device testing remains separate from automated checks.

## [3.2.2] - 2026-11-04

### Added

- Fallback provider/model editor in **More → Agent → Model**. Add or delete
  rows, change standard provider/model pairs and reorder the retry chain.
- Explicit Save validates the complete chain and requires host acceptance plus
  matching ordered readback. Discovery and writes retain the selected profile,
  Dashboard origin, authentication, proxy prefix and mTLS identity.
- Preserve unknown models and existing routing metadata; protect custom routes
  from incomplete edits. Loading the editor does not change host configuration.
- Translations and regressions for editing, failed saves, profile replacement
  and compact layouts.

Hermes Agent assisted with implementation, review, tests and release preparation.
Physical-device testing remains separate from automated checks.

## [3.2.1] - 2026-11-01

### Added

- Search model IDs and provider names in the per-chat model picker (#248).
  Filtering preserves the selected provider/model; only Apply changes the chat.
- Scrollable picker content and wrapping actions keep search and Apply reachable
  above the keyboard on compact and large-text layouts.

### Thanks

- @esc247 contributed the model-picker search and regression tests. Their original
  commits are preserved through merge #248.
- Hermes Agent assisted with independent review, integration tests and release
  preparation. Widget coverage does not replace real-device keyboard testing.

## [3.2.0] - 2026-11-01

Covers **all changes since 3.1.7**, promoting the user-approved RC.5 application
without application, asset, Android or dependency changes. Identity `3.2.0+3026`
yields expected split codes `30261`, `30262`, `30263`, all above RC.5's `30253`.
The package, required production signer and accepted upgrade floor are unchanged.
Published with all five assets after successful release CI; see the exact
verification record in the GitHub release body.

### Added

- **More → Usage** groups Nous Portal, OpenRouter, OpenAI, Claude and DeepSeek;
  provider entries remain available with empty/partial discovery. Portal shows
  gateway status and profile-wide analytics; provider screens filter recorded
  Hermes activity, not live billing, balances, prices or entitlements (#235/#237/#238).
- Independently loaded host-reported Codex/Claude OAuth allowances, separate from
  paid API usage: only reported five-hour/session and weekly windows, remaining
  percentages and reset times; unavailable missing values, individual accounts
  and preserved model/unknown labels. No invented daily quota (#243).
- Dashboard-only host-managed device-code sign-in for Nous, OpenAI Codex,
  MiniMax and xAI. Anthropic remains external-only; OpenRouter is not in the
  audited OAuth catalogue. Explicit browser taps, transient codes, host-held
  tokens and redirect rejection preserve saved profile/auth/prefix/mTLS (#245).
  Approval is explicitly not current-account verification. OAuth and quota copy
  is translated across all 11 shipped ARB locales, including regional variants.
- **More → Agent → Model** manages profile defaults and server-owned auxiliary
  tasks, moved from Settings. Explicit supported assignments require acceptance
  and exact readback, retain server cost guards and leave chat overrides alone.
  Custom/local/overridden routes stay read-only. Main editing requires matching
  route metadata; reviewed exact canonical provider/URL pairs remain editable,
  while active named custom routes and unknown endpoints fail closed (RC.5).
- Per-cron provider/model picker with **Follow default**, selected-profile
  discovery and exact-job route readback. Reset and model selection clear stale
  `base_url` as well as model/provider; unchanged routes remain untouched.
  Custom, retired and endpoint-only pins stay visible; script-only pins remain
  retained but non-editable (RC.4).
- Searchable command palette and composer code/bold/italic helpers (#239).

### Fixed

- Copy the latest visible assistant code across received/saved handoff, without
  selecting hidden reports or stale replies. Compact, 200%-text and keyboard
  layouts remain usable; scrollable new-chat modes remain reachable (#234/#239).
- REST approvals preserve canonical prompt identity/execution generation and
  selected-profile authority, rejecting malformed/stale controls instead of
  downgrading. Back cannot race an in-flight response with denial (#244/#247).
- Consistent normalised Dashboard origin for feature clients; model discovery,
  mutations and readback keep the selected profile, auth, prefix and mTLS.
  Missing TLS identity is safely retryable; stale responses are fenced (#233).
- Hide untitled cron shells only with explicit valid zero counts and no preview;
  unknown-count, titled and content-bearing rows are retained, never deleted (#240).
- LAN follow-up bounds probes/cancellation, validates response bodies and retains
  verified HTTPS/port/scoped-IPv6 identity. Discovery itself shipped in 3.1.7.

The full notes include review fixes, host/account limits and remaining publication
gates: [3.2.0](docs/releases/3.2.0.md). Existing exact-host mobile-push secondary-
profile restrictions remain; no host configuration or companion is installed.
Original contributor ancestry and README credits are retained. Thanks to
@rusty4444 for the feature and maintainer work; Hermes Agent assisted with
implementation, integration, independent review, tests and release preparation.
RC.1–RC.3 documents remain preparation-time records, not current publication claims.

## [3.1.7] - 2026-10-31

Stable release for the LAN discovery feature. Release identity is
`3.1.7+3020`; production APK codes are `30201`, `30202` and `30203`, above
every 3.1.6 split. The production package and signing identity remain
unchanged. Install over the existing app without uninstalling.

### Added

- Find Hermes on LAN discovery (IPv4 and IPv6 subnet probing, HTTPS-aware,
  bounded concurrency).

### Fixed

- Test file cleanup in lan_discovery_service_test.dart (removed dead mock
  scaffolding and unused imports).


## [3.1.6] - 2026-10-29

Stable patch for the v3.1.5 release window README. Release identity is
`3.1.6+3019`; production APK codes are `30191`, `30192` and `30193`, above
every 3.1.5 and 3.1.4 split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- README release window now shows exactly the three latest changelog releases,
  matching the release validation script.

## [3.1.5] - 2026-10-29

Stable patch for the v3.1.4 release window README. Release identity is
`3.1.5+3018`; production APK codes are `30181`, `30182` and `30183`, above
every 3.1.4 and 3.1.3 split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- README release window now shows exactly the three latest changelog releases,
  matching the release validation script.

## [3.1.4] - 2026-10-29

Stable patch for the v3.1.4 release window README. Release identity is
`3.1.5+3018`; production APK codes are `30181`, `30182` and `30183`, above
every 3.1.4 and 3.1.3 split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- README release window now shows exactly the three latest changelog releases,
  matching the release validation script.

## [3.1.4] - 2026-10-29

Stable patch for the v3.1.3 release window README. Release identity is
`3.1.4+3017`; production APK codes are `30171`, `30172` and `30173`, above
every 3.1.3 and 3.1.2 split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- README release window now shows exactly the three latest changelog releases,
  matching the release validation script.

## [3.1.3] - 2026-10-29

Stable patch for the v3.1.3 release window README. Release identity is
`3.1.4+3017`; production APK codes are `30171`, `30172` and `30173`, above
every 3.1.3 and 3.1.2 split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- README release window now shows exactly the three latest changelog releases,
  matching the release validation script.

## [3.1.3] - 2026-10-29

Stable patch for the v3.1.2 release window README. Release identity is
`3.1.3+3016`; production APK codes are `30161`, `30162` and `30163`, above
every 3.1.2 and 3.1.1 split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- README release window now shows exactly the three latest changelog releases,
  matching the release validation script.

## [3.1.2] - 2026-10-29

Stable patch for the v3.1.2 release window README. Release identity is
`3.1.3+3016`; production APK codes are `30161`, `30162` and `30163`, above
every 3.1.2 and 3.1.1 split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- README release window now shows exactly the three latest changelog releases,
  matching the release validation script.

## [3.1.2] - 2026-10-29

Stable patch for the v3.1.1 release window README. Release identity is
`3.1.2+3015`; production APK codes are `30151`, `30152` and `30153`, above
every 3.1.1 and 3.1.0 split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- README release window now shows the three latest changelog releases, matching
  the release validation script.

## [3.1.1] - 2026-10-29

Stable patch for the v3.1.1 release window README. Release identity is
`3.1.2+3015`; production APK codes are `30151`, `30152` and `30153`, above
every 3.1.1 and 3.1.0 split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- README release window now shows the three latest changelog releases, matching
  the release validation script.

## [3.1.1] - 2026-10-29

Stable patch for the REST/API-server approval path. Release identity is
`3.1.1+3014`; production APK codes are `30141`, `30142` and `30143`, above
every 3.1.0 and 3.1 RC split. The production package and signing identity
remain unchanged. Install over the existing app without uninstalling.

### Fixed

- REST/API-server transport now handles `event: approval.request` frames
  instead of crashing on the non-object `choices` list. Approval frames are
  forwarded into the existing approval dialog, and the responder falls back to
  `POST /v1/runs/{run_id}/approval` when no Desktop Gateway session is
  available (#229).

### Thanks

- Thanks to @igitur for the detailed bug report and server-side frame evidence
  for #229.

## [3.1.0] - 2026-10-29

Stable promotion of RC2's application code. This entry covers **all changes
since 3.0.6**, including RC1 and RC2. Release identity is `3.1.0+3013`;
production APK codes are `30131`, `30132` and `30133`, above every 3.1 RC and
every 3.0.x split. The production package, `com.hermesagent.hermes_android`,
and signing identity remain unchanged. Export an encrypted configuration
backup, then install over the existing app without uninstalling or clearing
data. See the [detailed release notes](docs/releases/3.1.0.md).

### Added

- Opt-in foreground Android hands-free voice: local English “Hey Hermes” wake
  detection, one recognised prompt through normal chat admission, that turn's
  spoken reply, and a configurable 0–30 second follow-up window. The mode is off
  by default and stops on navigation, backgrounding, account changes or errors;
  returning never restarts the microphone. Wake detection is offline, but the
  Android speech provider, selected voice and gateway may use networks.
- A Settings → Voice switch turns the hands-free feature off entirely: the
  “Hey Hermes” start/stop control and in-chat voice controls disappear, and a
  running session stops immediately. Re-enabling restores the control surface
  without restarting capture (#227, #228).
- A shared, joinable native capture owner for Android manual dictation and
  hands-free input. Manual dictation remains draft-only. Bundled runtime/model
  provenance and licences accompany reproducible, hash-checked build inputs.
- Long pastes over 3,000 UTF-16 code units now attach as collision-safe
  `paste.txt` files in Remote Gateway chats, matching the Desktop threshold.
  Short pastes and legacy REST stay inline (#212).

### Fixed

- Stock idle turns settle only on owned successful completion receipts. A
  rejected foreign completion can no longer manufacture the next completion's
  evidence, and an owned receipt without a durable response-row floor releases
  admission as unknown instead of leaving the chat busy indefinitely (#221).

### Thanks

- Thanks to @mannok for the hands-free voice proposal (#142) and to
  @mordekai-lab for the stock-idle receipt policy work and regression tests
  in #221. Original commit histories are preserved.

Hermes Agent assisted with research, implementation, independent review,
documentation and tests. Automated checks do not establish physical-phone
acceptance: microphone → STT → gateway → TTS behaviour, Android 14–16
permission/privacy/lock scenarios, accents, noise, Bluetooth/car mode,
battery/thermal measurements, clipboard-paste behaviour and physical 16 KB-page
launch remain unverified limits, not promises.

## [3.0.6] - 2026-10-29

Release identity is `3.0.6+3010`, with production APK codes `30101`, `30102` and
`30103`, above every 3.0.5 split. The production package and signing identity
remain unchanged. Export an encrypted configuration backup, then install over
the existing app without uninstalling or clearing data. See the
[release notes](docs/releases/3.0.6.md).

### Fixed

- API-server (REST SSE) sends now register as app-wide turn activity, so
  backgrounding the phone mid-turn no longer freezes the process and destroys
  the turn (#225, #226).
- Approval and input notifications use generic body text — command details no
  longer reach the lock screen — with clearer connection attribution and state,
  controls placed next to the settings they affect, accessible switch labelling
  and honest disable messaging (#224).

### Thanks

- Thanks to @mordekai-lab for the notification clarity and privacy work and
  regression tests in #224. Their original commit history is preserved.

Hermes Agent assisted with review, integration, documentation and tests.
Automated checks do not establish physical-phone acceptance. The long-paste and
stock-idle settlement PRs shipped in 3.1.0-rc.1; uncertain delivery is not
automatically resent.

## [3.0.5] - 2026-10-28

Release identity is `3.0.5+3009`, with production APK codes `30091`, `30092` and
`30093`, above every 3.0.4 split. The production package and signing identity
remain unchanged. Export an encrypted configuration backup, then install over
the existing app without uninstalling or clearing data. See the
[release notes](docs/releases/3.0.5.md).

### Fixed

- Recognised scheduled-job setup, including embedded skill instructions, uses
  read-only Background task cards: collapsed in Verbose Mode and hidden in
  conversation-only mode. Ordinary human skill invocations, raw saved history
  and prompt ownership retain their existing behaviour (#218).
- An approval response dismisses only the dialog that submitted it. A removed
  dialog cannot pop the underlying chat, and a covered dialog cannot dismiss a
  newer prompt (#220).

### Thanks

- Thanks to @mordekai-lab for the approval-dialog route-ownership fix and
  regression tests in #220. Their original commit history is preserved.

Hermes Agent assisted with review, integration, documentation and tests.
Automated checks do not establish physical-phone acceptance. Stock-turn receipt
and long-paste changes from blocked PRs are not included; uncertain delivery is
not automatically resent.

## [3.0.4] - 2026-10-28

Release identity is `3.0.4+3008`, with production APK codes `30081`, `30082` and
`30083`, above every 3.0.3 split. Package and production signing identity remain
unchanged. Install over the existing production app without uninstalling or
clearing data; export an encrypted configuration backup first. See the
[release notes](docs/releases/3.0.4.md).

### Licence evidence and notices

- Document the MIT declaration that predates the community contributions,
  including all 56 PR #88 commits, and the applicable GitHub contribution terms.
  The application continues under its existing MIT terms; no contributor's
  silence is treated as permission or a new copyright assignment.
- Retain scoped upstream notices for the Graphify viewer, copied Hermes backend
  fixture templates, Gradle wrapper build materials and Flutter scaffolding.
  Preserve the unchanged embedded Library archive, its LGPL source/relink rights,
  Cinzel OFL and all existing third-party exceptions.
- Make the additional notice material available through the existing offline
  Licences page and corresponding source distribution, with regression gates.

No chat, authentication, notification-consent or gateway behaviour is changed.
Thanks to the original contributors and F-Droid reviewers for the evidence and
notice findings. Hermes Agent assisted with audit, implementation and tests.

## [3.0.3] - 2026-10-28

Release identity is `3.0.3+3007`, with production APK codes `30071`, `30072` and
`30073`, above every 3.0.2 split. Package and production signing identity remain
unchanged. Export an encrypted configuration backup, then install the matching
APK without uninstalling or clearing app data. See the
[release notes](docs/releases/3.0.3.md).

### Fixed

- Complete LCM context summaries render as read-only Background task reports,
  collapsed in Verbose Mode and hidden in conversation-only mode. Ordinary
  messages, genuine human input and saved history remain unchanged (#211).
- Recovery-v2 Stop preserves the admitted turn's observer through wind-down and
  handles Stop before its first state callback; attachment-only mid-turn Send
  now explains its unsupported action without losing staged files (#207).
- Stalled SSE bodies have an activity-renewed timeout, session paging does not
  truncate on misleading metadata, and message IDs stay within one URL segment.
- Connection reset verifies credential removal and rollback; rejected local
  space writes fail honestly. Closed Desktop clients cannot revive callbacks or
  send forgotten local clarification handles.
- Optional Android share-bridge failures no longer strand startup. Unsupported
  Projects metadata remains unknown instead of claiming every chat is Unassigned.
- Video staging uses process-held ownership locks for safe later reclamation,
  preserves original opening errors, and shares file classification with previews.
  Parser mutation and lifecycle regressions cover the independently validated
  audit gaps; see the [complete #207 dispositions](docs/audit-207/README.md).

### Thanks

- Thanks to @Thaeland for the explicitly AI-labelled #207 audits and follow-up
  evidence. Maintainer regression tests distinguish confirmed defects from
  disproved premises, intentional bounded behaviour and an unreproduced flake.

Hermes Agent assisted with validation, implementation, documentation and tests.
Automated checks do not certify physical-device codecs, memory use or every
gateway contract. Unknown outcomes remain unknown; prompts are not resent
automatically. The historical timing report remains not reproduced.

## [3.0.2] - 2026-10-27

Release identity is `3.0.2+3006`, with production APK codes `30061`, `30062` and
`30063`, above all 3.0.1 and 3.0.2-recovery.1 splits. The production package and
signing identity stay the same. Install over the existing production app without
uninstalling or clearing data. Export an encrypted configuration backup before
updating. See the [detailed release notes](docs/releases/3.0.2.md).

### Fixed

- Existing chats could appear frozen at an older unconfirmed reply even after
  newer saved messages arrived. Refreshed saved history now has its own end;
  retained unknown output stays available through a separate read-only inspector.
- The recovery inspector isolates its scroll and detail state, avoiding a
  scroll-offset/expansion-state type collision. Tool and reasoning expansion
  choices survive lazy scrolling within the visit.
- Delayed history reads, refresh and inspection respect newer reading and
  navigation intent. Failed or empty history reads do not hide retained output.

### Behaviour and limits

- Saved history and received output keep independent provenance. An unknown
  outcome remains unknown; idle state and matching text do not prove success or
  establish a saved-message match. The app does not resend missing requests.
- Quiet mode keeps its completed-reply filtering. Verbose Mode exposes retained
  public detail. Received output remains session-local and subject to existing
  retention limits; it is not a durable archive.
- You do not need a backend patch, gateway restart or app-data reset. Existing
  preview, backup, authentication and background-notification limits remain.

Sam confirmed the recovery testing build on his phone and approved stable
promotion. Hermes Agent assisted with implementation, review, documentation and
regression tests. Existing contributor credits and release history remain below.

## [3.0.1] - 2026-10-26

Release identity is `3.0.1+3004`, with production APK codes `30041`, `30042` and
`30043`, above all 3.0.0 splits. The production package and signing identity stay
the same. Export an encrypted configuration backup before updating. See the
[detailed release notes](docs/releases/3.0.1.md).

### Added

- In-app video attachment playback with play/pause, seeking and mute controls,
  using downloaded bytes rather than exposing gateway credentials to a player.
- Offline DOCX, XLSX and PPTX text previews in the shared chat/Assets viewer.
  Original formatting and images are not rendered; legacy binary Office formats
  and unsupported codecs retain Download/Share. PDF and plain-text previews remain.

### Behaviour and limits

- Videos start paused and offer replay after completion. Backgrounding the app
  or covering the preview pauses playback; returning does not resume it without
  a Play tap. The player reads an app-private local copy of cached original bytes.
- XLSX text includes sheet names and cell coordinates with raw stored values;
  the app does not evaluate formulas. DOCX tables and PPTX slides are text previews,
  without original layout, charts, images or formatting.
- Chat cards, inline file links and More → Assets share previews and cached
  original-byte Download/Share. Existing 25 MiB transfer and bounded-preview
  limits apply. Android/device codecs determine which videos can play; legacy
  Office and OpenDocument files retain the download/share fallback.
- These previews use existing gateway routes, with no backend patch or new
  server configuration. Background push and its separate companion requirements
  are unchanged. Automated checks do not establish physical-phone acceptance.

Hermes Agent assisted with implementation, review, documentation and regression
tests. Existing community credits and release history remain below.

## [3.0.0] - 2026-10-25

Stable promotion of RC3's application code. This entry covers **all changes since 2.1.33**, including RC1 and RC2, not only the final candidate. Release identity is `3.0.0+3003`; production APK codes are `30031`, `30032` and `30033`, above all 3.0 RCs. Package and production signer remain unchanged. Back up settings before updating. See [the detailed release notes](docs/releases/3.0.0.md) for the full behaviour inventory and compatibility limits.

### Added

- Ten complete colour palettes with independent light/dark/system appearance, live route updates, persisted preferences and encrypted backup/restore. Connection-screen appearance works before connecting; Android system chrome follows the app theme.
- A dedicated Crons conversation browser, with search, All/Recent/Archived filters and local pins. Scheduled conversations no longer appear in human Chats, including legacy job IDs and compressed roots.
- Verified Archive/Unarchive actions for stored chats, including durable restoration of expired Quick Chats and retryable incomplete archive reads.
- A current-work responding bar in quiet and Verbose modes, covering tools, exposed reasoning, delegated work and gateway status when emitted by the server.
- Local-time footers for human messages and completed Hermes replies, with server/device provenance, full-date tooltips and device locale/12-hour/24-hour formatting. Missing history times remain absent.
- Separate Stop and Send controls during active work. Remote Gateway Send provides text guidance through `session.steer`; REST/non-steering connections offer explicit Stop and send. Pending acknowledgements preserve newer edits and never trigger an automatic retry or interruption fallback.
- More → Assets with source-chat/filename search, type filters, incremental scans, source navigation and partial/retry reporting. Timeline and Assets recognise explicit MEDIA/filesystem deliveries and successful image-generation results, including outputs omitted from final prose.
- Zoomable image, Android PDF-page and selectable inert-text previews; direct native save/download from cards and popups, separately from Share. Other binaries retain metadata/download fallback. Transfers share a streaming 25 MiB per-file limit and resource/cancellation ownership.
- Tap-triggered HTTPS image downloads through a separate credential-free client, and external HTTP/HTTPS web-link opening in replies, selectable text and delegated-task transcripts. Code/unsupported schemes stay inert.
- Optional imported per-connection PEM/P12 client-certificate authentication, including encrypted PEM/password retries, bounded content-sniffed mobile picking, TLS validation and certificate-chain handling.
- Encrypted backup format v2 with portable imported identities, required passphrases and palette preferences; older supported backups remain readable.
- Simplified automatic background notifications with one opt-in plus Android permission, a built-in Google-backed transport on supported phones and optional external UnifiedPush. Authorised current/future-chat scope follows live server policy; old narrow consent is not expanded without a new choice.
- A bounded, metadata-only operational Activity index for stock Gateway turns, surviving restart and retaining compressed-chat lineage.
- Offline application/font/embedded-library/dependency licence notices in Settings → About → Licences, plus exact-source/relink release materials and checksums.

### Changed

- Navigation is Chats → Crons → Projects → Activity → More, with Chats replacing Home as the default. Relevant Needs you/Running now summaries sit above Chats.
- More groups Cron, Skills and Memory under Agent; duplicate archive navigation and unimplemented Organisation/batch/AI-filing placeholders are removed.
- Quiet mode shows human input and positively completed replies while keeping current work in the responding bar. Verbose Mode exposes retained detail with every expandable section initially collapsed; choices survive updates/lazy scrolling within a visit, not a true close/reopen.
- Recognised internal notices and preserved task reports use neutral, read-only background cards rather than editable human bubbles. Genuine steering, skill invocations, merged human follow-ups and public/hidden/model-only boundaries remain intact, including task history.
- Saved and received chat output retain independent provenance. Covered live copies yield to saved history only with a complete committed-turn receipt and fresh physical rows. The received-output explanation moves out of the transcript into Chat actions.
- Activity includes app-observed stock turns and gateway chats updated within seven days, including REST/other-client updates. Updated metadata is not inferred success/running; partial/stale coverage and uncertain outcomes remain explicit. Refresh pauses while hidden/backgrounded.
- Progressive, shared session scans replace the old 2,000-row ceiling. Active, archived and Project/Quick metadata complete independently and preserve known rows on failures.
- Android supplies file-delivery guidance through existing chat protocols, including reused TUI sessions, without a backend patch. Raw history retains ordinary app-added context; Android's public display/export hides recognised framing while preserving literal commands and voice-stop phrases.
- Release creation is immutable and create-only, bound to the peeled remote tag. Publication verifies every actual APK's identity, ABI code, production signer and licence/source bytes; early PR CI runs publisher/verifier/native-config regressions.

### Fixed

- Open chats at their latest visible message without pulling readers away during refresh, streaming, late history failure or task inspection.
- Preserve the previous completed REST reply when stopping a new response before its first text. Stale history cannot erase retained received output without its own proof.
- Keep canonical/local draft ownership, deliberate clears, reasoning/tool choices and child observers across identity binding, preference reloads, hydration failure, route reopen and delayed saves/rejections.
- Fence submission/recovery/history by request-start and observation authority so stale idle/terminal events cannot settle a newer turn, release Send early or resubmit uncertainty. Share proven receipt replacement across retained routes; retry superseded context without corrupting paging.
- Preserve newer external titles, confirmed archive/move results and late local pins through older aggregate reads and independent scope refreshes. Failed Quick Chat restoration remains retryable rather than claiming success.
- Preserve public-only export replacements, suppress hidden/model-only physical rows and image-only empty placeholders, and retain received unknown-outcome provenance.
- Keep appearance/device settings usable when server-model reads fail. Serialised saves and dismissed-picker rollback update the surviving app.
- Carry the saved TLS identity through independent REST/SSE, WSS, history/recovery, search, task, Memory, push and file clients, without lending it to GitHub updates or external images. Keep private-key passphrases in secure credential storage.
- Own staged/committed certificate files across queued account transactions and backup rollback. Preserve existing identities after cancellation/lost acknowledgements; report incomplete restoration under persistent storage failure.
- Serialise saved-account list transactions across managers, sanitise prerequisite-storage failures and isolate optional mutation observers.
- Retain notification taps across pause/resume and validate current credentials/profile/consent after asynchronous lookups. Coalesce canonical routes and reject stale/unscoped sensitive approval actions without preventing safe chat navigation.
- Start foreground protection only from confirmed policy; refresh notification permission without repeating startup prompts and clean up only the affected chat's entries.
- Recover fenced push registration/challenge state without widening consent. Old delayed writes/revocations/account changes cannot resurrect stale registration; native storage/leases belong to the Flutter engine across Activity detach/reattach.
- Explain missing/disabled/outdated/unauthorised push companions, link installation steps and scope off-state probes to Settings without enabling push. Companion dependency bounds admit current supported Hermes cryptography versions; guides distinguish mounted APIs from active hooks/workers and supported launch-profile hosting.
- Accept observed hosted `V2 Signer:` output while retaining strict production pinning and malformed/extra-signer rejection. Clean native CI provisions its pinned Gradle and actual Flutter version identity.

### Compatibility and limits

Quiet saved history needs completion metadata; duplicate handover needs optional `persisted_turn` receipts. Assets is partial discovery, not a filesystem catalogue. Imported identities are app-private files, not Android KeyChain keys. Push needs a separately installed/enabled/operator-authorised companion and supported phone transport; Force stop, Doze and OEM restrictions still apply. No host service is installed by the APK, and no private-CA, killed-process delivery, legal clearance or F-Droid approval is implied by automated checks. Some new strings retain English fallback in existing locales.

### Thanks

- @smhc contributed imported client certificates (#166), mobile picking/password/layout improvements (#187) and a physical Android mTLS report. Maintainer follow-ups preserve their commits and add encrypted-PEM, chain, ownership and transport coverage.
- Hermes Agent assisted with implementation, review, documentation and regression tests. Existing community credits remain in README/NOTICE. Historical RC entries below describe their status at publication, not the current stable version.

## [3.0.0-rc.3] - 2026-10-25

Testing candidate only. **2.1.33 remains latest stable.** Back up settings before
installing; stable 3.0 and GitLab/F-Droid updates remain on hold until phone
testing is approved. Base code **3002** produces **30021**, **30022** and
**30023**, above RC2's **30011–30013**, with the existing production signer.

### Fixed

- Show current tool, reasoning and delegated work in the responding bar even
  with Verbose Mode off, without adding partial replies to quiet chat (#200).
- Present recognised internal notices as neutral background tasks, preserving
  genuine human input, hidden/model-only exclusions and retry ownership (#201).
  Human follow-ups merged into a notice remain editable human messages and
  retain the reply's retry target, including delegated-task history.
- Replace saved/live duplicate presentation only when an exact committed-turn
  receipt and fresh complete history prove the handover. Share replacement
  context with retained chat routes and retry superseded context reads (#202).
  A held refresh cannot revive an answer vetoed by a newer alias observation;
  lagging history and uncertain outcomes never become inferred completion.
- Explain the separate mobile-push server prerequisite, link its installation
  guide and make off-state availability checks read-only and Settings-scoped
  without enabling notifications or clearing consent errors (#203).

### Changed

- Run the actual-APK verifier regressions during PR quality checks as well as
  tagged releases; publication still verifies all three signed splits and the
  corresponding source/relink materials before creating a release.

### Added

- Message-level local-time footers for user messages and completed Hermes
  replies in quiet/Verbose Mode and both chat densities (#198). Prefer recorded
  server times; label one-time device send/receipt observations in the tooltip.
  Missing or invalid history times remain absent rather than using fetch or
  rebuild time. Keep each completed message's footer when an earlier preview
  completes after later interim commentary. Preserve existing completion,
  source ownership and release gates.

## [3.0.0-rc.2] - 2026-10-24

Testing candidate only. The latest stable release remains **2.1.33**. Back up
settings before installing; phone acceptance is required before stable 3.0
promotion or GitLab/F-Droid updates. Base code **3001** produces split codes
**30011**, **30012** and **30013**, above RC1's **30001–30003**.

### Changed

- Keep quiet conversation presentation separate from Verbose Mode details.
  Quiet mode requires source-local reply-completion evidence; expandable
  verbose details start collapsed and preserve manual choices during a visit.
- Remove the unused Organisation section and its **Pin, batch and undo** and
  **AI-assisted filing** placeholders from More. Rename **Automation** to
  **Agent**, which groups Cron, Skills and Memory, across all supported languages.
- Replace the Home tab with a default Chats destination and a second Crons
  destination: Chats, Crons, Projects, Activity, More.
- Move actionable Needs you / Running now summaries above the human chat list
  without duplicating recent and completed conversation lists.
- Browse scheduled-job conversations separately, with source-aware search,
  Recent and Archived filters, local pins and access to cron-job management.
  Retain legacy cron IDs and compressed roots even when source metadata is absent.
- Share progressive history scans between the two browsers, preserve loaded
  rows on failed refreshes and continue past the old 2,000-row limit. Dashboard
  archive loading retains profile, origin and prefix and completes independently
  of active history.

### Fixed

- Preserve the previous completed reply when Stop or Stop and send cancels a
  new REST response before its first text arrives.
- Bound actual certificate-file reads to 1 MiB, fence pending picker/import
  callbacks and clear obsolete password retries when selecting another file.
- Preserve configured typed voice-stop phrases and literal slash-command text
  when adding Android attachment guidance. Leave input unchanged if the gateway
  cannot provide its voice configuration.
- Keep image-only history free of empty-text placeholders and keep hidden,
  model-only and replaced physical content out of chat exports.
- Open chats at the latest visible message without pulling a reader away from
  older history during refreshes, streaming or delegated-task inspection (#186).
- Make certificate files selectable on Android/iOS and ask for protected-file
  passwords after selection. Retain encrypted PEM retries and certificate-chain
  separators; reject an unusable PEM identity before reporting it loaded (#187).
- Remove the large received-output notice from the chat transcript. Keep its
  explanation under Chat actions → About received output, without changing
  message provenance, recovery or export details.
- Request attachment-capable chat instructions explicitly rather than inheriting
  the gateway host's terminal/TUI surface. Android adds its own versioned client
  guidance through existing chat protocols, including reused TUI sessions;
  no backend patch or Android companion is required. User-facing message text
  remains clean while raw server history retains the app-added context.
- Populate Activity from actual app-owned turn observations and honest gateway
  update metadata. Retain compression roots across restart and navigate older
  activity to the current conversation without duplicate continuation rows.
- Open web links in chat replies, selected message text and delegated-task
  transcripts in the external browser when tapped. Preserve gateway file
  downloads and keep code examples and non-web URI schemes inert.
- Verify manual Archive / Unarchive against the exact stored chat. An expired
  Quick Chat is reported restored only after its local retention change is
  durable; failed writes leave the row retryable rather than a phantom success.
- Keep separate Stop and Send controls while Hermes is responding. Remote
  Gateway sends guidance through `session.steer` without starting another turn;
  legacy REST explicitly stops its current response before sending a new one.
- Preserve newer composer edits while guidance is awaiting acknowledgement.
  Rejected or unconfirmed guidance keeps the draft, with no automatic resend or
  interrupt fallback. Both controls retain 48 dp targets on narrow screens.
- Replace completed archive snapshots independently of pending active history,
  and show incomplete/retry state when expired Quick Chat IDs remain unresolved.
- Keep newer external chat titles when an older aggregate scan completes,
  reconcile standalone renames into retained Chats, and hydrate supplied local
  pins without waiting for unrelated archive/history reads.
- Accept the hosted SDK's observed `V2 Signer:` certificate output in the
  fail-closed APK publication gate, retaining single-signer production pinning
  and logging selected SDK tool paths/build-tools revision for diagnosis.

### Added

- Generated attachments share timeline and Assets discovery: explicit `MEDIA:`
  deliveries, filesystem Markdown links and recognised successful image-tool
  results. Files stay visible independently of verbose tool details.
- Attachment popups preview images, Android PDF pages and inert text; other
  binary files retain a metadata/download fallback. Download opens the native
  save picker directly from either the card or popup, separately from Share.
- Chat attachment downloads use the same streaming 25 MiB budget as Assets.
  URL-only generated images use a separate, credential-free HTTPS connection
  only after a tap; gateway authentication never goes to the image host.

- Native **More → Assets** browser for explicit generated-file references in
  saved Hermes replies. Includes filename/source-chat search, file-type filters,
  on-demand image previews, download/share and navigation to the source chat.
- Bounded, incremental recent-chat and older-message scans with visible partial
  scope, refresh and retry for failed reads. Reads stay on the saved connection's
  Dashboard profile without resuming sessions or running an agent.
- A streaming 25 MiB per-file download budget for Assets, including chunked
  responses and authentication retries.

### Limits

- Assets is reconstructed from explicit saved deliveries and recognised media
  producer results, not a server-owned
  catalogue of all attachments, project files or outputs. Referenced files may
  have expired or been removed. Organisation placeholders are not shown:
  durable batch undo and correction-learning AI filing need separate contracts.
- This testing candidate was assisted by Hermes Agent. Automated verification
  does not establish phone acceptance, and the current stable version is unchanged.

### Thanks

- @smhc contributed the mobile certificate-picker and password-entry improvements
  in #187, with a physical Android mTLS report. Maintainer follow-ups add encrypted
  PEM and certificate-chain regressions. Original contributor commits are retained.
- Hermes Agent assisted with review, follow-up fixes and automated verification.

## [2.1.33] - 2026-10-24

### Fixed

- More → Memory now displays saved facts, not memory configuration options.
  About you opens the connected profile’s `USER.md` entries; Agent notes shows
  its `MEMORY.md` entries. Refresh, selectable text and on-demand full reads of
  long facts are read-only. External memory providers such as MemPalace are
  explicitly outside this view.
- Missing or unsupported saved-memory APIs show an actionable error rather than
  falling back to configuration or falsely reporting an empty memory store.
- Delegated-task bubbles keep a compact goal and status in the parent chat.
  Open the task timeline for its full details and model information (PR #173).
- Reasoning starts collapsed on a new chat visit. Manual expansion survives
  updates and scrolling within that visit; the app's explicit Verbose mode
  remains the open default. Gateway hints cannot reopen reasoning (PR #174).

### Validation

- Local static analysis and all 1,839 Flutter tests passed. The ARM64 debug APK
  compiled on the integrated tree. No physical-device validation is claimed.
- Release identity is `2.1.33+2176`; split codes are `21761` (armeabi-v7a),
  `21762` (arm64-v8a) and `21763` (x86_64). The upgrade floor remains `2127`.

### Thanks

- Hermes Agent assisted with implementation, independent review, documentation
  and regression tests. Existing community credits remain in the README and
  earlier entries; this release includes no new external-contributor commits.

## [2.1.32] - 2026-10-23

### Fixed

- Tool sections start collapsed on each chat visit, including while a turn is
  running. The collapsed header shows the newest in-flight call, or the latest
  call if none are running, with group status, failures and observed timing
  retained (PR #172).
- Manual expansion survives streaming updates and scrolling during a visit.
  Leaving and reopening the chat resets the choice; verbose mode remains an
  explicit open default.

### Validation

- Static analysis and all 1,795 Flutter tests passed before release preparation.
  Regression tests cover concurrent calls, failures, scrolling and reopening
  through the stored session identity. Physical-device validation is not claimed.

### Thanks

- Hermes Agent assisted with implementation, independent review and regression
  tests. Existing community credits remain in the README and earlier entries.

## [2.1.31] - 2026-10-23

### Added

- Tap a delegated-task row for a read-only timeline in a phone sheet or
  wider-screen dialog above the parent chat. Inspect recorded messages,
  actual tool call IDs, arguments/results and exposed reasoning. Refresh and
  Load older use bounded authenticated Dashboard GETs; live previews carry
  a separate label. Closing the viewer preserves the parent draft and scroll
  position, without joining, watching or controlling the child runtime (PR #167).
- Receipt-ordered live text, exposed reasoning and consecutive tool groups
  across REST/SSE, Remote Gateway and app-owned stock turns. Late tool updates
  update their original group. Stable expansion identities retain the reader's
  choice as content arrives and previews become durable history (PR #168).
- App-owned stock Gateway sessions retain user-started turns across chat-route
  removal, reopening and concurrent chats. Network recovery and process-restart
  pending markers reconcile against persisted history without resubmitting an
  uncertain prompt. This path works without the experimental turn-recovery v2
  contract.
- Quiet ongoing status entries for individual active chats, backed by one
  Android foreground service and its required disclosure. Settings includes
  device-local background-work controls and a link to battery optimisation
  settings. Turning protection off does not stop server work (PR #169).
- Opt-in Google-free UnifiedPush through a native Android connector and the
  separate `server/mobile-push` companion. Registration requires dashboard
  authentication, operator authorisation, explicit consent, exact durable
  session scopes and an encrypted challenge/confirmation. Generic encrypted
  hints, persistent event deduplication, endpoint renewal and revocation keep
  delivery separate from chat content and runtime authority (PR #170).

### Fixed

- Delegated-task recovery distinguishes spawn results from steer/stop/list
  acknowledgements. A control acknowledgement cannot finish a running child or
  stop its history refresh. Unknown statuses remain unresolved; failed,
  interrupted and cancelled tasks keep distinct terminal presentation under
  late progress. Mixed terminal groups say finished rather than implying success.
- Task-history reads require the exact stored ID and selected profile, even
  when the Dashboard resolves ID prefixes. Compression references
  need bounded same-lineage proof; a late ancestor cannot replace a verified tip,
  and an unrelated session or fork cannot supply another task's transcript.
- Task transcripts request compacted rows and respect the Dashboard's public
  content, commentary and reasoning projections, including empty/null values.
  JSON-looking public prose stays prose; duplicate raw reasoning and encrypted
  sidecars do not leak into the display. Missing tool arguments show an explanation.
- Compression gaps now carry explicit **Partial history** warnings. A missing
  verifiable newer segment can hide the final reply; omitted tool-source
  ancestors can hide earlier work even when the final reply is present. Known
  rows remain available, Refresh can retry, and reopening no longer implies
  complete history. Old tasks without durable references show unavailable.
- Preview completion preserves each reasoning run's receipt position, contents
  and expansion identity, including reasoning on both sides of a tool group.
  Ownership changes do not merge separate runs or reorder later commentary.
- Notification authorisation reflects current Android permission grants and
  revocations after resume. Passive initialisation does not repeat a permission
  prompt or retain a stale denied/granted latch. Optional chat preferences do
  not suppress Android's required foreground-service disclosure.
- Later canonical history replaces retained wire presentation after delayed persistence, including on chat reopen.
- Initial or unavailable chat history no longer duplicates live and canonical turns, without delaying sends or discarding received replies.
- Stock-turn recovery distinguishes interrupted/failed outcomes from successful
  completion. A proven-idle turn without a recorded outcome becomes inactive
  with an outcome-unknown status; partial assistant prose does not trigger a
  success alert. Canonical session identity retains per-chat drafts across
  reattachment. Pre-wire setup failures release send/alert admission without
  inventing a submitted turn or erasing a newer composer draft.
- Mobile-push operations select the saved Hermes profile for capabilities,
  registration, confirmation, revocation and event reads. Exact registration
  and confirmation retries recover lost acknowledgements without granting
  authority to pending, expired, revoked or superseded registrations.
- App-root integration initialises push after credential hydration and the first
  frame, checks queued tap authority after asynchronous lookups and opens the
  session from that authenticated lookup. Background-policy changes reach the
  active owner; native battery settings remain an explicit user action.
- README setup now describes the dashboard's authenticated password/proxy flow,
  the stock recovery path and the separate experimental exactly-once contract.
  It no longer promises that returning to the app clears all notifications.

### Compatibility and limits

- The richer task transcript requires compatible authenticated Dashboard routes;
  the API-server Bearer key alone cannot supply it. Snapshot polling does not
  reconstruct missing child references or guarantee complete compression history.
- UnifiedPush is off by default. Install and enable the companion in the intended
  server profile, configure VAPID/operator policy and install a compatible Android
  distributor before opting in. The APK does not install or configure a live
  server. One installation binds one selected connection and an explicit session
  allowlist; a push tap cannot approve an action or resubmit a prompt.
- Android Force stop, OEM battery controls, Doze, offline devices, permissions
  and distributor availability can prevent or delay delivery. A foreground
  service does not guarantee uninterrupted networking. Reopen and reconcile
  uncertain work; push is a hint rather than proof of a turn's current outcome.
- Without a verified baseline, received replies and known older context take
  precedence over unverified saved rows. The app caches ambiguous rows outside
  the combined transcript; unresolved history can remain partial.
- Release identity is `2.1.31+2174`; split version codes are `21741`
  (armeabi-v7a), `21742` (arm64-v8a) and `21743` (x86_64). The accepted base
  upgrade floor remains `2127`. Store notes cover the base and all three splits.

### Thanks

- Hermes Agent assisted with implementation, review, documentation and regression
  tests. This release builds on the community Remote Gateway and background
  keep-alive contributions credited in earlier entries and the README.


## [2.1.30] - 2026-10-22

### Fixed

- The keyboard's Enter/Return key inserts a new line. Send remains available
  through the on-screen button rather than submitting when adding a paragraph.
- The message composer remains editable during setup, attachment uploads,
  replies and reconnect recovery. Only the submitted draft is cleared; later
  setup and reply callbacks cannot erase a follow-up being typed. Leaving
  during setup retains the unsent prompt unless you have edited the new draft.
- Failed submissions restore the original prompt only when the cleared draft
  has not been edited, including when newer typing was deliberately deleted.
  Send admission is reserved before asynchronous setup to prevent duplicate
  submissions from rapid taps. Existing send/recovery guards remain in place.

### Thanks

- Hermes Agent assisted with implementation, review and regression tests.

## [2.1.29] - 2026-10-22

### Added

- Move to project in the Chats row action menu, including chats that already
  belong to another Project. Choose an active destination with a server
  folder; Hermes updates the stored chat's working folder and placement.
- Quick Chats filed into a Project leave their device-local quick retention
  schedule after the move. Messages, titles and pins stay intact.

### Fixed

- Chat rows update their Project label after a move and leave Unassigned.
  A list read started before the move cannot restore old placement metadata.
  Cancelling or a failed move preserves the original placement.

### Thanks

- Hermes Agent assisted with implementation, review and regression tests.

## [2.1.28] - 2026-10-22

### Added

- Rename chats from the Chats list and the open-chat action menu. Remote
  Gateway and REST-only connections save the title on the Hermes server,
  using the chat's stored identity without creating a new session.
- The rename dialog supports keyboard submission, trims surrounding spaces
  and prevents blank names. Cancelling or keeping the same name makes no
  request; failed saves retain the previous title and show the server error.

### Fixed

- Returning from an open chat refreshes its title in Chats. Search, exports
  and notifications use the renamed title. A list refresh started before a
  successful rename cannot restore the old title or discard other row data.

### Thanks

- Hermes Agent assisted with implementation, review and regression tests.

## [2.1.27] - 2026-10-22

### Fixed

- Project cards now update their chat counts when you return from a Project,
  reselect the Projects tab, or resume the app. An older overlapping response
  cannot overwrite newer counts or the shared Project placement cache (PR #159).

### Thanks

- No external contributors in this patch. Implementation and regression tests
  were assisted by Hermes Agent.

## [2.1.26] - 2026-10-21

### Fixed

- A new chat started inside a Project now binds the Project folder before its
  first prompt or attachment, so stock Hermes files it in the Project rather
  than creating an unassigned chat. Project detail refreshes after returning
  from the chat. A folderless Project now asks for a folder instead of quietly
  opening an unassigned chat.

### Added

- Tool activity shows a timestamp for each call when expanded and the latest
  known activity time when collapsed. Live times are labelled as observed on
  the phone; stored result times come from the server. Unknown times are
  explicitly marked unavailable, and no unobserved start time is invented.

### Thanks

- No external contributors in this patch. Implementation and regressions were
  assisted by Hermes Agent.

## [2.1.25] - 2026-10-21

### Fixed

- Reopening a tool-heavy chat now loads enough earlier history to keep the
  latest conversation visible rather than showing only collapsible tool calls.
  Older messages can be loaded on demand, and a fresh history page no longer
  discards previously loaded dialogue during an active turn.
- Home no longer labels a recently active conversation from another device as
  definitively idle. It distinguishes recent server activity from a turn the
  Android app knows is running, and sorts unfinished conversations by their
  latest activity instead of their creation time.

### Thanks

- No external contributors in this patch. Implementation and regression tests
  were assisted by Hermes Agent.

## [2.1.24] - 2026-10-21

### Added

- Android keeps an in-flight Gateway chat turn connected while the app is in
  the background, with a temporary foreground-service notification. The
  service stops when the turn settles, its socket is lost, the app resumes,
  or the activity finishes. Disconnected uncertain turns are not resent
  automatically (PR #152).

### Fixed

- Concurrent Home refreshes share pending session-list requests instead of
  starting duplicate full scans. A newer first page remains visible on Home
  and Chats when an older shared scan completes (PR #156). Issue #149 remains
  open for transfer measurements and separate API transport work.

### Thanks

- [@Thaeland](https://github.com/Thaeland) for the Android background-turn
  keep-alive, stock-gateway and existing-chat coverage, lifecycle guards and
  regressions in PR #152. Maintainer follow-up commits closed the Activity
  finish and mixed-turn shutdown edges without changing their commits.

## [2.1.23] - 2026-10-20

### Fixed

- A final Gateway answer that was already previewed no longer appears as a
  duplicate assistant bubble. Completion reconciles against the matching
  interim in the current turn; distinct commentary and late reasoning remain
  visible (PR #153).

### Thanks

- [@krotname](https://github.com/krotname) (Andrei Ovcharenko) for the
  previewed-completion fix and widget regressions in PR #153. A maintainer
  follow-up added exact-match reconciliation and further edge-case tests while
  preserving the contributor's commits.

## [2.1.22] - 2026-10-19

### Added

- Settings → Appearance now offers a Compact chat density that reduces bubble
  spacing and hides visual sender labels while preserving screen-reader speaker
  announcements. The choice updates open chats immediately, survives backup
  restore and remains available when the dashboard is offline (PR #147).

### Fixed

- Tool activity cards now respect a user's collapsed or expanded choice while
  more tools run, even when the card moves in the chat list or history pages
  change (PR #148).
- Answering one question in a batch clarification no longer closes the chat or
  the next question; cancellation and overlapping approval dialogs also leave
  the correct route open (PR #145).

### Thanks

- [@igitur](https://github.com/igitur) (Francois Botha) for Compact chat
  density and persistent tool-card expansion, with widget regressions in PRs
  #147 and #148.
- [@dadofsambonzuki](https://github.com/dadofsambonzuki) (Nathan Day) for
  diagnosing and fixing batch clarification navigation in PR #145.
- Maintainer follow-up commits addressed additional accessibility, identity,
  and overlapping-dialog edge cases while preserving contributor commits.

## [2.1.21] - 2026-10-19 — Optimisation Release

### Changed

- The first Flutter frame no longer waits for saved preferences, Android
  Keystore reads, or initial intent probes. Secure credential migration and
  share/Quick Chat intents still complete before entering Home.
- Home displays its first five sessions with a progress bar while the full
  list loads. Chats shows a provisional human-chat list when opened early,
  fills it from the same background scan, and reuses Home's complete list when
  available instead of starting another full scan (PR #146).

### Fixed

- Incomplete or shifting session pages no longer prune device-local Quick Chat
  archive records. Older blocked work and local pins remain reachable after
  the full scan.

### Thanks

- [@rusty4444](https://github.com/rusty4444) for testing the prereleases on
  Android and identifying the early Chats transition. Implementation was
  assisted by Hermes Agent.

## [2.1.20] - 2026-10-18

### Added

- Ordinary launches check GitHub Releases for a newer Hermes Android APK no
  more than once every 12 hours after an answered check. Offline attempts may
  retry next launch. The advisory prompt opens the release in a browser;
  it does not download or install anything. Shares, Quick Chat shortcuts, and
  another screen opened before a slow check completes are not interrupted.
- Settings → About offers a manual update check and an opt-out for launch
  checks. **Later** prompts again on the next launch, while **Skip this
  version** waits until a newer release. Both preferences are included in app
  backups.

### Fixed

- A `304 Not Modified` response now compares the cached validated release
  against the installed version instead of incorrectly claiming the app is
  current. Update controls remain available when dashboard settings cannot
  load; remote images in release notes no longer fetch third-party URLs.

### Thanks

- [@igitur](https://github.com/igitur) (Francois Botha) for the update-check
  implementation, translations, and initial regressions in PR #143.

## [2.1.19] - 2026-10-12

### Added

- Android-only chat pins now keep chosen conversations above the Chats browser
  and classic session list. Pins are per connection, survive app restarts and
  compression continuations, and travel with app backups without changing the
  Gateway's server-side pinned flag or other clients. Filters and search still
  apply (PR #140).

### Thanks

- No external contributors in this patch.

## [2.1.18] - 2026-10-12

### Fixed

- Multiline captions, multiple attachment drafts, large text, gateway notices,
  and the on-screen keyboard no longer push the chat editor or Send button
  below the visible viewport. Composer extras scroll before the fixed controls,
  including in narrow landscape and unusually short layouts (PR #139).

### Thanks

- @simplaerai-sv for the responsive composer implementation and regression
  coverage across portrait, landscape, narrow-screen, and large-text layouts.

## [2.1.17] - 2026-10-11

### Fixed

- The model picker now works on API-server-only connections over port `8642`
  without requiring the Desktop Dashboard on port `9119`. The selected provider
  and model are applied to subsequent chat turns while preserving the current
  session and normal automatic chat titles (#129, PR #138).

### Thanks

- @HorCyChangGenitek for the detailed API-only reproduction that identified the
  model picker's unintended Dashboard dependency (#129).

## [2.1.16] - 2026-10-10

### Fixed

- Chat headers now resolve the authoritative server-side Project instead of
  remaining **Unassigned** when navigation context is missing. Project metadata
  refreshes after durable-session binding and reconnect without blocking turn
  recovery, and stale or disposed routes cannot overwrite a newer label (#132,
  PR #133).

### Thanks

- No external contributors in this patch.

## [2.1.15] - 2026-10-10

### Added

- Android notifications now match the Desktop experience for completed and
  failed turns, approvals, clarifications, plugin events, credit changes, and
  other background activity, with per-kind controls and safe routing back to
  the owning chat (PR #128).
- `MEDIA:` deliveries now render as authenticated, tappable file cards with
  safe streaming detection, complete gateway file-type support, and coalesced
  downloads (PR #137).
- Composer drafts now persist per saved connection and session, survive route
  changes and process restarts, and are removed when their chat or connection
  is deleted (PR #131).

### Changed

- Session status chips refresh while their pane is visible without overlapping
  requests or continuing to poll under another route (PR #131).

### Thanks

- @maebahesioru for the desktop-parity notification system, durable composer
  drafts, live session refresh, and extensive lifecycle regression coverage in
  PRs #128 and #131.
- @Thaeland for the secure inline `MEDIA:` delivery cards, complete extension
  contract, and streaming/download race coverage in PR #137.

## [2.1.14] - 2026-10-08

### Fixed

- Bottom navigation labels now stay on one line on narrow phones at every
  supported text size and across every shipped locale. Concise Russian bar
  labels preserve the full pane titles (PR #126).

### Thanks

- @maebahesioru for the responsive navigation-label implementation,
  localisation updates, accessibility handling, and focused regression
  coverage in PR #126.

## [2.1.13] - 2026-10-05

### Added

- Long-pressing a chat message now opens a selectable-text dialog so any part
  of the message can be copied, with readable light and dark themes and
  complete localisation across all shipped languages (PR #127).

### Thanks

- @maebahesioru for the selectable-message-text implementation, localisation,
  dark-theme handling, and focused regression coverage in PR #127.

## [2.1.12] - 2026-10-04

### Added

- Android 13 and newer now expose a per-app language picker for all nine shipped
  locales (PR #125).

### Fixed

- Unended sessions no longer appear permanently active when the Gateway omits
  an authoritative liveness flag. Recent activity keeps them active for five
  minutes, while fixed `is_active: false` placeholders in Projects responses
  are ignored (PR #123).

### Thanks

- @maebahesioru for the Android locale declaration, session-liveness fix, and
  focused regression coverage in PRs #125 and #123.

## [2.1.11] - 2026-10-04

### Added

- Added complete app localisation for Japanese, Simplified Chinese, Korean,
  Spanish, French, German, Brazilian Portuguese, and Russian, with English kept
  as the fallback for unsupported locales (PR #115).

### Changed

- App copy now uses generated Flutter localisation catalogues, including
  locale-aware Russian plurals and region-safe Chinese and Portuguese
  resolution.

### Thanks

- @maebahesioru for the localisation implementation, regression coverage,
  on-device Japanese QA, and thorough review follow-up in PR #115.

## [2.1.10] - 2026-10-02

### Fixed

- Sending from an existing server-side chat now targets that exact session
  instead of opening and submitting into a new sibling session (#120, PR #122).
- Local drafts no longer race legacy `session.create` against recovery v2
  `session.open`; explicit legacy fallback still establishes one session.

### Thanks

- No external contributors in this patch.

## [2.1.9] - 2026-10-02

### Fixed

- Gateway clarification, approval, sudo, and secret requests now reach the
  phone during a running turn, with safe socket ownership and reconnect replay
  (#116, PR #118).
- Large server-side chats open with a bounded recent transcript, keep the
  composer usable during hydration, and preserve authoritative history across
  failed, concurrent, completed, and stopped turns (#117, PR #119).
- Session activity now follows the Gateway's explicit `is_active` state while
  retaining compatibility with older gateways that omit it (PR #121).

### Thanks

- @maebahesioru for correcting session liveness handling and adding focused
  regression coverage in PR #121.

## [2.1.8] - 2026-09-30

### Fixed

- HTTPS connections now honour an explicit Port field value, including `8642`;
  scheme defaults are inferred only when the field is blank (#110, PR #111).
- Leaving a chat during a running turn no longer closes its SSE connection and
  interrupts the work server-side. Detached clients now remain open until the
  stream settles, with failure and timeout paths still releasing them (#112,
  PR #113).

### Thanks

- @igitur for diagnosing and fixing both connection-lifecycle issues and for
  the comprehensive regression coverage in PRs #111 and #113.

## [2.1.7] - 2026-09-28

### Added

- Safely provision folders for name-only Projects, while refusing to adopt a
  directory whose ownership cannot be established.
- Show complete project ownership and server-archived chat information in the
  workspace using stock Hermes gateway contracts.

### Fixed

- Detached replies now recover across long outages, app backgrounding, capped
  message-history rollover, temporary fetch failures, and retained terminal
  failures without restoring the composer too early or polling forever.
- Session pagination now handles repeated pinned backfills without skipping or
  duplicating rows, and no longer prunes assignments from a mutable OFFSET scan
  that cannot prove deletion.
- Project creation, rename, archive, delete, selection, refresh, and cache writes
  now reconcile concurrent optimistic changes without persisting placeholders,
  losing confirmed updates, or allowing a disposed repository to overwrite a
  newer one.
- Stock gateway session moves use `session.workspace.move`; the never-shipped
  `projects.assign_session` dependency has been removed.
- Archived reads are profile-scoped and paged completely; machine-generated
  sessions stay out of human chat lists and unknown project maps no longer label
  chats as unassigned.
- WebSocket creation, session resume, dashboard authentication, HTTP timeouts,
  SSE cancellation, and stale runtime-session recovery are hardened against
  duplicate sockets, leaked streams, zombie reconnects, and stale in-flight
  state.
- Android now declares speech-recognition service visibility, restoring voice
  dictation discovery on Android 11 and newer.

### Thanks

- @Thaeland for the extensive stock-Hermes compatibility implementation,
  diagnostics, and regression coverage in PR #106.

## [2.1.6] - 2026-09-26

### Fixed

- Android now trusts certificate authorities that the device user explicitly
  installed, allowing private Caddy and Tailscale reverse proxies to reach the
  Hermes Gateway while retaining normal system certificate validation (#108).

### Thanks

- @spsDrop for reporting the private-CA connection failure and confirming the
  affected Caddy/Tailscale setup (#108).

## [2.1.5] - 2026-09-24

### Changed

- Android release APKs and app bundles no longer embed dependency metadata,
  matching F-Droid's build requirements.

## [2.1.4] - 2026-09-23

### Fixed

- Long user and Hermes messages now wrap inside the capped tablet chat column
  instead of sizing from the full screen and being clipped (PR #105, #104).

### Thanks

- @kon1z for the precise tablet reproduction, measurements, and root-cause
  analysis in #104.

## [2.1.3] - 2026-09-17

### Fixed

- Chats over the Desktop Gateway transport could silently run under the
  server's *default* profile instead of the profile the connection was meant
  for. A machine-level `hermes dashboard`/`hermes serve` hosts every profile
  and scopes each `/api/ws` JSON-RPC call by a `profile` field in its params
  (`session.create` / `session.resume` store it on the session), which the app
  never sent. Connections now have an optional **Hermes profile** field (under
  *Custom proxy and dashboard details*) that is added to every JSON-RPC
  payload on that socket, the way Hermes Desktop does. Leave it blank for
  isolated per-profile dashboards.
- Chat models can be listed and applied without a Desktop Gateway configured (PR #97).
- The desktop gateway URL field no longer hard-codes a default, and optional connection fields can now be cleared (PR #86).
- The release pipeline pins the production APK signing certificate so a wrong keystore aborts the release instead of publishing a broken APK (PR #99).

### Thanks

- @AletheiaVox for the Hermes-profile plumbing on the Desktop Gateway socket (PR #98).
- @software-greg for the gateway-less chat model picker (PR #97).
- @realchrisolin for the desktop gateway URL field fixes (PR #86).

## [2.1.2] - 2026-09-17

### Fixed

- Project chats open on stock Hermes gateways. The commit-before-open path no
  longer depends on `projects.assign_session` (never shipped upstream): a
  missing sibling falls back to binding the chat through the session `cwd`
  that the stock gateway already honours for project grouping, and the
  `session.create` request now matches stock `SessionCreateParams` (no
  client-supplied `session_id`).
- Reconnects after a dropped socket now resume the gateway-minted stored
  session identity instead of creating a second session, and remember the
  Project working directory so a recreated session stays in its project.

### Thanks

- @Thaeland for the stock-gateway diagnosis in #100 and the cwd-fallback fix
  in PR #102.

## [2.1.1] - 2026-09-06

### Fixed

- Parse the batch `questions[]` clarify payload emitted by stock Hermes
  gateways, not just the custom desktop gateway shape (PR #95).

### Changed

- Release builds now fail when an APK lacks a valid signing block, so unsigned
  artefacts can no longer be tagged and published (PR #96).

## [2.1.0] - 2026-09-03

Community daily-driver workspace edition from
[@CarlosReyesPena](https://github.com/CarlosReyesPena) (PR #88).

### Added

- Workspace shell: Home attention digest, global New chat button, Activity
  operational timeline, More pane routing Cron/Skills/Memory/Settings/dashboard.
- Projects pane over the gateway `projects.*` RPC family: tree overview,
  per-project chats, Spaces→Projects migration preview and write path, chat
  moves between projects, per-project search, safe deletion, and legacy-gateway
  compatibility mode.
- Chats browser with All/Recent/Unassigned/Archived filters, date grouping,
  status and project labels.
- Session search with three per-connection modes: on-device, dashboard FTS5
  full-text with matching excerpts, and AI-assisted query rewriting.
- Encrypted configuration export/import (PBKDF2 + AES-256-GCM), with restore
  available from the empty-connection state.
- Quick chat lifecycle: app shortcut, share-target intents, share review
  sheets, 72-hour archive policy.
- Gateway capability discovery (CapabilityRegistry) so older gateways degrade
  gracefully instead of erroring.
- Runtime Android 13+ notification permission request.
- Chat UI: sticky context header, You/Hermes role labels, long-press action
  sheet, fenced code blocks with copy and wrap/scroll toggle, full tool output
  on expanded activity cards.

### Fixed

- Fresh TCP per request with a 20 s timeout fixes stale keep-alive hangs.
- FAB no longer swallows taps on the More destination.

### Validation

- `flutter analyze` clean; 941 Flutter tests pass (including release-identity
  gates), CI green on PR #88.
- Secret scan of the merged diff: no real credentials (test fixtures only).

## [1.0.14-hermesapk.14] - 2026-07-30

### Added

- Remote Gateway attachments now identify the mobile source channel and active
  ATLAS profile so the server can register them in the canonical document inbox.
- The attachment response carries the document-intake status without exposing
  credentials or raw user/session identifiers.

### Changed

- Chat upload remains available if document catalog registration is temporarily
  unavailable and shows a non-blocking pending notice to the operator.

### Validation

- Static analysis passes with `--fatal-infos`.
- 113 Flutter tests pass.
- The synthetic Desktop Gateway contract suite passes with the extended
  `atlas_intake` response.
- An ARM64 debug APK builds successfully. It remains a private test artifact
  signed with the Android debug certificate.

## [1.0.13-hermesapk.13] - 2026-07-30

Community Remote Gateway edition based on Hermes Android 1.0.13.

### Added

- A unified Desktop Gateway JSON-RPC chat transport with session resume/create,
  reconnect handling, streaming, interruption, and persistent chat mapping.
- Per-chat model and thinking-effort selection. Supported effort values follow
  the Hermes Desktop contract: `none`, `minimal`, `low`, `medium`, `high`,
  `xhigh`, `max`, and `ultra`.
- Up to 10 mixed attachments per message, 16 MiB each, uploaded through
  `file.attach`, with per-file progress, remove, failure, and retry states.
- Selectable Markdown, Copy, Read aloud, Edit and resend, Regenerate, Stop,
  conversation export, session search, Rename, Branch, and Delete.
- Native handling for approval, sudo, secret, clarification, notification,
  reasoning, interim message, tool activity, background result, review summary,
  and subagent events from Hermes Desktop Gateway.
- A local synthetic Desktop Gateway fixture and contract test suite under
  `tools/fake_gateway`.
- A separate debug application ID (`com.hermesagent.hermes_android.dev`) so the
  community test build can coexist with the upstream application.

### Changed

- Text, images, and files in Desktop Gateway profiles now share one session and
  one JSON-RPC transport instead of splitting new messages across REST and
  WebSocket paths.
- Model and thinking overrides are scoped to one conversation; the profile
  default remains controlled from Settings.
- Release signing no longer falls back to the Android debug key. A real release
  requires an explicitly configured private keystore.

### Fixed

- Branch actions no longer open a dialog while the popup route is being torn
  down, preventing the Flutter `_dependents.isEmpty` assertion.
- If Hermes creates a branch but returns a late JSON-RPC error, the app refreshes
  history and reconciles the successful result instead of showing a false
  failure.
- Dashboard dialogs no longer refresh their parent while an IME-dependent route
  is closing.
- Microphone permission is requested only after an explicit microphone action.
- Session identity, official terminal events, retry state, delayed events, and
  duplicate tool progress are handled defensively.

### Validation

- 110 Flutter tests pass.
- The synthetic gateway contract suite covers Dashboard authentication,
  session lifecycle, model/reasoning configuration, attachments, streaming,
  interruption, interactive requests, activity, notifications, and subagents.
- The ARM64 debug build was validated on a physical Android phone connected to a
  private Remote Gateway network.

## [1.0.13]

### Changed
- Updated the Flutter package version to `1.0.13+113` so generated Android
  builds report the same version as the GitHub `v1.0.13` release.

## [1.0.12]

### Added
- **Session source filters** in Settings. Mobile users can now choose which
  Hermes session origins appear in the session list, including scheduled tasks,
  developer tool calls, CLI chats, desktop sessions, and messaging platforms.
- Filter preferences are scoped per saved connection so settings for one Hermes
  gateway do not affect another.

### Changed
- Session filtering is performed client-side against each session's recorded
  source, so it works without any Hermes Gateway API changes.

## [1.0.8]

### Added
- **Reverse-proxy path prefixes** for Gateway API and dashboard routes. Gateway
  prefixes are applied before `/api` and `/v1` routes; dashboard prefixes are
  applied before dashboard `/api` routes.
- **Proxied dashboard mode** for deployments where nginx/Caddy/another proxy
  injects dashboard authentication. In this mode the app sends clean dashboard
  requests without scraping the SPA token or using password login.
- **Dashboard / Proxy Settings** can edit gateway prefix, dashboard prefix,
  proxied-dashboard mode, dashboard port, and dashboard credentials after a
  connection is created.

### Fixed
- Existing chat history, streaming chat completions, session browsing, API-key
  validation, and dashboard validation now consistently use configured path
  prefixes.

## [1.0.7]

### Added
- Support for **password-protected dashboards**: the Memory, Cron Jobs, Skills,
  and Settings screens now authenticate against a basic-auth dashboard via the
  `/auth/password-login` flow and reuse the returned session cookie. Open
  (`--insecure`) dashboards continue to work via the existing token scrape.
- **Configurable dashboard port** per connection (`dashboardPortOverride`),
  defaulting to the previous behaviour (`9119` for HTTP, the external port for
  HTTPS) when unset.
- **Dashboard details in the Add Connection dialog** under a collapsible
  "Custom dashboard details" section, plus a **Dashboard Login** entry on each
  connection's overflow menu. Both validate the dashboard before saving.

### Changed
- `DashboardClient` accepts an optional `http.Client` for testability and
  de-duplicates concurrent login / token requests.

### Fixed
- Updating a connection's API key no longer clears its saved dashboard settings.
