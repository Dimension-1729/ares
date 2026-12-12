# Group chat workspace

App lane: `ares-531-groups`, `feat/531-group-chat-workspace`.

## Core contract requirements (not implemented by this app lane)

The installed `tui_gateway/contracts/groups_bot_relay.py::RoomMemberActivity`
contains only member_id/status/thread_id/round_index/started_at/tool/progress_at.
`HostedRoomService._member_activity` does not expose a session. Therefore a room
member must not open profiles.list's canonical/last/worker chat: that need not be
the room attempt.

Required additive fields on each `driver_status.member_activity` row:
- `session_id`: actual persisted session backing this room task/attempt, or null;
- `session_profile`: exact local profile owning that persisted session, or null.
These must come from the member transport's authoritative execution result/info,
not a profile/name construction. Peer rows remain unavailable until a trusted
peer-navigation identity/route is supplied. Include the fields in the canonical
contract and isolated serialized fixtures.

Room Kanban linkage needs an additive `kanban_tasks` list on the `groups.state`
result, each item `{board, task_id}` identifying tasks created/linked by this
room, retained across member turn completion. Room task IDs from pending_actions
are **not** Kanban task IDs. Alternative: an authoritative room-specific list of
persisted member session IDs, scoped to this room and including completed turns,
which can match Kanban's existing `Task.session_id` provenance. Do not return all
profile worker sessions or infer title matches. Until available the app must
show an explicit unavailable explanation, never another chat's board cards.

These requirements are for the parent/core lane; this lane never edits core.

## Implemented app behaviour

- Group chats have an independent connection-keyed fold, their own header,
  matching-room title/id search, explicit loading/empty/unsupported states and
  the existing Agents management entry point for create/join.
- Ordinary and room composers share the surface, input decoration, plus and
  upward-arrow Send widgets. Room mention completion, manifests, approval gates,
  matching receipt IDs and explicit retry/recheck stay in the existing send path.
- The room model-picker slot is an expandable current-room working/waiting
  roster, with public tool names only. Queued/stopping are active. Missing driver
  activity is unknown, not idle. No global roster activity or private arguments,
  results or thinking enter this panel. On this core contract, chat navigation
  and room Kanban linkage deliberately show unavailable rather than inventing
  identifiers. The actual shared room Kanban dock remains blocked on the fields
  above; the fallback is not evidence of completed room-task integration.
- One retained foreground `session.active_list` feed is shared by sidebar and
  Agents for a gateway object. Its board is connection-object/account-epoch
  scoped; local observed bot-chat failures use that same scoped board. Group
  halos come from each room's `groups.state`, never a matching profile name's
  unrelated activity. Background, disposal and account replacement fence reads.
- Normal Kanban had a real discovery gap: an empty/fully settled dock watched
  no board and stopped discovering provenance-only background work. It now
  watches the current board while mounted and discovers cards by exact
  `Task.session_id`; no title/assignee matching. Unsupported/read failures render
  even without seed cards. Existing route/pane attachment owns subscriptions.
- The canonical Kanban fixture was produced locally by the installed core's
  `plugins.kanban.dashboard.plugin_api._task_dict(Task(...))`, without creating
  tasks, sending messages or touching a live gateway. Volatile age fields are
  retained as captured, not interpreted as progress.
- Public room message text uses the same extracted safe Markdown prose/style,
  table renderer and syntax-highlighted copyable code widget as ordinary chat.
  It has SelectionArea and chunk/cache reuse. No room-foreign FilesClient,
  executable HTML/artifact reader or arbitrary session-link navigation is
  supplied. Explicit room attachments keep their existing owner-bound actions.
- Confirmed ordinary new-prompt and room Send receipts dismiss only their
  captured focused editor. Refusal/unknown outcomes keep draft and focus, and
  an explicit unchanged ordinary retry reuses its submission ID. A delayed old
  owner cannot clear/unfocus a replacement composer. Ordinary running-turn
  queue/steer/Stop controls retain their separate existing semantics.

## Validation scope

Focused Flutter widget/service tests, generated localisation checks (14 ARBs),
real-font headless screenshots and fatal-info analysis are the app-lane gates.
Screenshots are fixture UI, not live gateway execution receipts. English captures
load Geist/GeistMono plus MaterialIcons; optional macOS Arabic captures supplement
with SFArabic as a system-font fallback. Horizontal code/table scrolling and
transcript viewport clipping are intentional; composer controls stay pinned.
Parent owns independent integration verification, full suite and native builds.
No dependency/version/release metadata changes, live sends, installs, pushes,
store operations or gateway restarts are part of this lane.

## Feedback review-fix

The compact composer row now always reports a public execution/observation state
and a successful observation timestamp, including when the transcript is quiet.
Queued, running, stopping and approval waits use driver state; unresolved bounded
Discussion events identify round/message caps. Only typed public failure codes
identify time/provider limits. Deferred/indeterminate work needs attention.
Quiescence requires a positive settled Discussion receipt with no outstanding
runnable/uncertain work, and explicitly does **not** confirm project completion.
Failed/stale observations are not idle. The expanded panel also shows a safe tool
name and the existing explicit Continue action when its receipt/capability/grant
allows it; it never continues or spends automatically.

Three-second read-only room polling is independent of new log rows and optional
`groups.changed` push events. The existing bound RPC is used; there is no invented
HTTP group-state endpoint. Backgrounding fences pending reads and replaces the
refresh scheduler on resume so an old socket timeout cannot hold new observations.
Old owner/room/account responses and queued Continue callbacks cannot commit into
a replacement view. Historical paging cancellation cannot leave `_loadingOlder`
stuck across background/resume.

The parent-found roster regression was a fixed-idle fallback when no NgScope feed
existed. `buildBotFace` now accepts/subscribes to an explicit owner board; standalone
Agents, sidebar rows, opened agent-chat headers, mentions and Bubbles use their
scoped board. Room medallion member faces stay static rather than borrowing global
activity. Local `reportSource`/`closeSource` aggregate concurrent turns by canonical
profile plus a local source object, not a fabricated session or transcript row id.

**Other lane handoff:** `nextgen/data/inline_bot_turns.dart` is not edited here.
Its global report/close currently uses `entry.key` (`inline-bot:<id>`), which cannot
match a roster profile. Its owning worker should use
`NgAgentActivityFeed.boardForConnection(owner.gateway.connection)` and
`reportSource(entry.bot.name, source: entry, running: ..., waiting: ..., failed: ...)`
plus `closeSource(entry.bot.name, source: entry)`. Inline faces already receive the
authoritative `turn.activity` override. This remaining producer is not claimed as
migrated by this lane.

The room panel exposes `canOpenMember`/`onOpenMember` and `taskDock` consumer seams,
rechecks availability at pointer dispatch and refuses unknown/peer navigation.
No new wire fields are parsed until the core worker supplies its verified DTO.
