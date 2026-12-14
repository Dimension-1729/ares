# Shared inline bot turns — app hand-off

The app lane includes frozen group branch `c1b74aee6b08e2806566391bcf86c3deff6a0a70` through merge `d442787db9fbfe21616313d7ead4a15be1775e58`. ARBs, generated localisations and the minimal normal-composer hook merged without conflicts; both feature sets are retained. Inline activity now reports canonical profile names with per-entry source identity on the captured scoped board and closes only its own reports.

Core contract pin: `e71e564eb4db842e6bd6555649115b3cea978be8` (read-only throughout this app phase).

## Modes and ownership

Normal composer **Bot context & sync** opens authenticated `chat.bridge.describe` even while sharing is disabled. The user chooses explicit local/text-only or server-shared mode. Server setup requires history/eligible attachment/normal extra usage consent and a local target allowlist. Settings are read back. Source-scoped protocol-v1 description/feature negotiation, not an absent/cached host-level capability, determines readiness. `runtime.describe` is read fresh without profile params after setup; it cannot describe a secondary profile's consent state.

The chosen mode and target identities are written ahead of uploads/paid source submission. The ordinary selected-model submit is unchanged. The actual prepared-image submission ID is bound once before that native submit; adopting an old image attempt without its original mode/intent proof refuses. After the source ACK, shared mode stages its saved key and exact original native source submission. It never invokes local bot create/submit, including uncertain/error outcomes. Open/reconnect perform observations only.

Authoritative server pages/jobs are merged by job ID and revision/change sequence. The actual returned profile/session is resumed with a real child controller, never recreated. Source-anchor placement uses submission metadata or the immutable native anchor row; unknown windows do not receive floating groups. A fresh device needs no local child-link preferences. Old local entries remain explicitly local; no arbitrary saved shared child IDs are imported.

Child controls retain account, source, connection, profile, socket epoch and visibility fences. Approval/question answers now carry a physical-write guard through the existing canonical and recovered-request answer SDK, including handshake awaits. Disposing shared observers does not stop server-owned work. Source history/attachment permission errors are visible and do not select legacy mode.

## Media and setup

Sharing must be enabled before source uploads, including untagged source attachments while shared mode is selected. Eligible images/text/Markdown/CSV/JSON follow ordinary upload APIs and server provenance. Unsupported/older unverifiable media receives an explicit server refusal rather than silent omission. Receipts display included stored rows, estimated tokens, truncation/public omission counts and attachment manifests. Original attachment previews use source-authorised chunk RPCs and verify byte length plus SHA-256, not model paths or arbitrary URLs.

The setup screen links to the existing authenticated **Host operations** flow. Its check/start/status/receipt and separately confirmed restart semantics remain there. A compatible **published** Hermes distribution remains prerequisite: this unpublished SHA cannot be installed by pretending it is a plugin or by a shell-patching path. No installation/restart/deployment was performed.

## Recorded execution at this checkpoint

- `tool/capture_shared_bridge_wire.py` booted an isolated native daemon with source and target SQLite stores and a loopback HTTP model. It captured 10 real bridge frames from the pinned core, including disabled/enabled descriptions, settings, waiting source, terminal/get/list, duplicate-device stage correlation, refusal and authorised image/document bytes. Exactly one target fixture model request contained the public history, document data and native PNG, with the tagged request occurring once. No hosted model was contacted.
- `bash tool/test_shared_chat_bridge.sh`: **243 passed across 27 focused test files**, including both shared/group features and normal controls, questions, reconnect handshake, image recovery, larger attachments and existing host-maintenance gates.
- Fatal-info analysis of the 17 touched app/test Dart sources: clean. All 22 shared keys and placeholder signatures are checked in all 14 ARBs; generated localisations retain the merged group additions.
- The request-contract generator now preserves numeric `Literal[1]` as an integer enum instead of incorrectly refusing native protocol `1`. Its source quotes were refreshed for the frozen core's optional `slash.exec.ask_owner`; the generated strict fixture is pinned to the reviewed core.

These are separate native-core capture and real Dart-client/loopback regression proofs, **not** a Flutter-to-core end-to-end deployment claim. The native capture pins e71; re-export requires a worktree at that exact commit, not the parent's subsequently merged core HEAD. Simulated pagination/race/hold variants are explicitly marked in the Dart fixture and must not be called additional captured native frames.

## Final regression boundaries and review fixes

- Shared mode stages once after source acceptance and never enters local create/submit, including unknown stage, queued source, setup denial, old host or incompatible DTO. A fresh empty-preferences device restores the exact server child. Missing profiles/children refuse rather than create replacements. Corrupt original-mode WAL holds instead of becoming a paid local fallback.
- The real composer image path is exercised with `composerImageText`: the stage's source submission equals the original prepared-image wire UUID, not its different composer logical ID. Shared selection checks source ingress readiness even for untagged new photos before upload.
- Pre-admission Cancel uses `chat.bridge.hold` with a fresh explicit request ID and the observed `expected_job_revision`, followed by an exact get/read-back. A hold conflict or unknown result is never automatically retried. Already-running child Stop remains the native child control, not a parent interrupt.
- Physical answer and Stop guards capture a focus identity as well as source/account/socket fences. A→B→A cannot revive a queued answer. Focus return re-reads active exact child snapshots without creating/submitting, so authoritative questions can return after a fenced response or another device's answer.
- Source-bound original document previews are exercised through real Dart wire/chunk decoding and SHA checks. Account mutation removes already-displayed bytes and filename. View identity also fences cached A→B→A source changes. Visible-only polling is cancelled on hide/background/dispose; unsupported old hosts no longer acquire leaked no-op timers.
- UI review fixed applied-consent display, target-edit reconfirmation, restrictive Disable availability and the enabled-state Save label. The normal host header callback and debug-banner removal are fixture-only capture corrections. No app header was replaced by a mock.

Reproduce the exact focused selection (and optional captures):

```sh
env -u PYTHONPATH \
  ARES_TEST_TMPDIR="$HOME/.hermes/cache/scratch" \
  ARES_SHARED_SCREENSHOT_DIR="$PWD/artifacts/shared-bots" \
  bash tool/test_shared_chat_bridge.sh
```

`--list` prints the selected files. Screenshots use the actual setup and chat widgets with bundled Geist/GeistMono/Cinzel and MaterialIcons: `artifacts/shared-bots/setup.png` and `shared-reply.png`, each 430×1100. They show fixture data, not live inference. The source snapshot receipt is the captured native 3-row/~395-estimated-token/2-file receipt; selected-model and Operations replies are separate. The fixture does not advertise Kanban, so its unrelated unavailable notice and unknown tok/s are retained honestly.

## Parent integration verification

The parent merged this app lane with the verified group-feedback and Discover branches, preserving both independently added localization key sets and regenerating all locale classes. The combined **41-file focused selection passed 376 tests**, and full-tree fatal-info analysis passed. A reconnect fixture previously waited for the server to receive `session.resume`, which precedes applying its response; it now waits for the actual reconciled replay epoch without changing the wrong-epoch rejection assertions. The standalone original test also passed. Full-suite and final-build qualification remain separate.

## Publication prerequisites / remaining review

A compatible published core distribution, parent independent review, full-suite/native builds and release remain outside this lane. No actual host update, install, restart, live inference, version/release metadata change, dependency change, push or tag was performed.

**Boundary resolved in the reviewed core:** ordinary/local-only uploads no longer inherit the bridge's 20 MiB retention or aggregate-blob quota. Core `fc0d6d3ec186afe6fa76885fc3017574fad8ee54` admits those uploads under the existing native limits, revokes only the exact owner's future reference mapping, and blocks unverified shared intents before child creation/submission. The parent independently passed **588 tests across 64 core files**, including a real native 21 MiB file admission, exact size boundaries, immutable bindings and scoped invalidation. No live gateway was changed; a compatible published distribution remains required.
