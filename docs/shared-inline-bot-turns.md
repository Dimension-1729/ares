# Shared inline bot turns — implementation checkpoint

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
- `flutter test --no-pub test/shared_chat_bridge_test.dart test/inline_bot_chat_test.dart --reporter expanded`: **23 passed**.
- Fatal-info analysis of the 14 touched app/test Dart sources and `git diff --check`: clean.
- The request-contract generator now preserves numeric `Literal[1]` as an integer enum instead of incorrectly refusing native protocol `1`. Its source quotes were refreshed for the frozen core's optional `slash.exec.ask_owner`; the generated strict fixture is pinned to the reviewed core.

These are separate native-core capture and real Dart-client/loopback regression proofs, **not** a Flutter-to-core end-to-end deployment claim. Group-branch integration, further focused gates and real-font UI captures are pending in the next checkpoint. No final APK/native build, release metadata change, dependencies, push or tags.
