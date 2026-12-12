# Group chat workspace

App lane: `ares-531-groups`, `feat/531-group-chat-workspace`.
Core consumer frozen against `2a125e4b84848e4a35034fc3e7db94ac70fafffe` and
`docs/diagnostics/group-room-observation-contract.md` in the core worktree.
This lane does not edit core or the shared-bot/Discover app lanes.

## Behaviour

- Group chats have their own connection-keyed collapsible heading, independent
  of Agents, matching-room search, loading/empty/error/unsupported states and
  existing create/join management access.
- Room and ordinary composers use the same surface, input decoration, plus and
  upward-arrow Send primitives. Mentions, manifests, exact matching receipt IDs,
  explicit retry/recheck, approval gates and owner-fenced draft/focus recovery
  remain in the existing send path.
- The model-picker slot shows current-room active/waiting identity, avatar and
  count. Expansion shows public status/tool names, not arguments, tool results,
  hidden reasoning, global roster activity or another session's work. Narrow
  layouts preserve the name and count; expansion/tooltip retains full feedback.
- A successful observation timestamp and persistent state remain visible during
  quiet transcripts. Foreground read-only polling runs every three seconds,
  independently of new log rows or optional `groups.changed` events. Stale,
  failed, missing and unknown observations are not idle. Background/resume and
  owner/account/room replacement fence pending reads and reset subscriptions.
- `discussion_observation_v1` makes the typed `driver_status.observation` primary.
  Only public reason enums are presented. Legacy log-derived feedback is used
  only without that capability. Settled means no more runnable room turns, not
  confirmed project completion. Explicit Continue still requires its existing
  receipt/capability/grant; the app never automatically continues or spends.
- `member_session_navigation_v1` enables only complete current local
  `(session_profile, session_id, task_id, execution_generation)` tuples. The app
  rechecks capabilities, authority, owner/route and the current generation at
  pointer dispatch and after awaited reads. Normal authorized `session.resume`
  must return the exact stored ID/profile before the existing chat page opens.
  It never constructs a canonical/default chat, synthesizes an agent from a
  profile name or routes a peer/foreign/unknown reference to a local chat.
- `room_kanban_provenance_v1` consumes only exact top-level `{board, task_id}`
  references. Missing/unadvertised is unsupported; null/malformed is failed;
  `[]` means no confirmed links. These are distinct readable states. References
  are bounded to 200, validated without normalizing identifiers, and replaced
  rather than accumulated. Driver room-task IDs are never Kanban IDs.
- The existing `ChatKanbanDockController`, `WorkspaceChatKanbanSource`, REST
  parsers, `NgDock` renderer and board/card navigation are reused. One controller
  follows the exact referenced boards, one subscription per board (or its shared
  fallback poller), including after the room settles. Removing links/background/
  disposal stops observation. Room card navigation starts with a board-specific
  room-card filter, not an unrelated global board. No name/title/assignee/session
  inference broadens a room's authoritative link set.
- Ordinary Kanban had a separate discovery gap: an empty/settled dock watched no
  board and missed provenance-only background work. Mounted ordinary docks now
  follow their current board and discover exact `Task.session_id` matches;
  unsupported/read failures remain visible even without seeded cards.
- Public room text shares safe Markdown/code/table rendering with ordinary chat,
  without a foreign FilesClient, executable artifacts or arbitrary session links.
  Owner-scoped ordinary activity feeds cover Agents/sidebar/chat/mentions/Bubbles.
  Inline turn production belongs to the separate shared-bot lane.

## Evidence and limits

`test/fixtures/room_observation_contract.json` is serialized output captured from
frozen core's real native-admission/Kanban test, not a hand-authored extra-field
schema. `test/support/capture_room_contract.py` verifies that exact core SHA and
runs the isolated test with fake inference. It captures capabilities, active,
approval and settled room state, logs, actual `get_board`/`get_task`/board registry
serializers and a normal production authorized resume. No live gateway, actual
user send, credential or paid inference is used.

Regressions exercise the actual room screen and production REST source, exact
session navigation, denied/withdrawn/replaced/peer/foreign/unsupported targets,
owner/account fences, real serialized linkage, task updates/reopen, multi-board
subscriptions, lifecycle cleanup and Arabic RTL 320px/2x composer hit tests.
The small `room_kanban_native_wire_test.dart` uses the pre-consumer public API so
it can demonstrate the missing-card failure on `c1b74aee` without a compile-error
substitute. Simulated negative/update variants are explicitly test mutations of
the captured schema, not claims about live server execution.

The focused 18-file gate passed 193 tests; fatal-info analysis passed. The
baseline-compatible test failed on archived `c1b74aee` with no `Fixture card`
rendered, then passed on this consumer. The isolated frozen-core capture test
passed. Generated localization retains existing unrelated Russian/Ukrainian ICU
warnings; the new keys add no placeholders.

Focused Flutter tests, all 14 ARBs/generated localization, fatal-info analysis
and `git diff --check` are app gates. Real-font screenshots load Geist,
GeistMono and MaterialIcons; optional SFArabic supplements Arabic capture. The
wide native-link capture is legible without overflow. The Arabic stress capture
has reachable plus/Send and visible name/count; some unrelated RichText fallback
has missing glyphs in this headless capture, and narrow labels/time ellipsize.
These screenshots are fixture UI, not live execution receipts.

Parent owns independent integration, full suite and native builds. No dependency,
version/release metadata, installs, pushes/tags/store operations, live sends or
gateway restarts are part of this lane. Older servers intentionally retain
unavailable navigation/task hints rather than invented links.
