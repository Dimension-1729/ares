# Group and Agents task allocation

The task menu in `BotRoomScreen`, `BotsScreen` and the NextGen sidebar Agents
header provides **Create task** and **Assign / reassign task**. It uses the
existing `WorkspaceKanban` typed REST transport; it sends no chat message and
never opens or resumes an agent session.

## Scope and admission

- Read the current board from the server board list; never hardcode a board or
  an assignee. Select an actual authorized roster profile that is also exposed
  by Kanban's profile picker.
- In a group, intersect that roster with current local room members. Peer
  members, foreign target kinds, and nonmembers cannot be selected.
- For group reassignment, require advertised `room_kanban_provenance_v1`, valid
  current `kanban_tasks`, and exact `(board, task_id)` references. Fetch only
  those task details. Do not enter the ordinary unfiltered board editor.
- Before writes, reread room capability/state, roster, board existence and
  exact task; recheck room state immediately before dispatch. Reject a changed
  revision, authority gateway, authority epoch, removed assignee or withdrawn
  reference. Every asynchronous read/write is fenced by its original target
  and account epoch. Target invalidation and backgrounding permanently revoke
  an open confirmation, including A–B–A transitions.
- The explicit assignment action calls `kanbanReassignTask` with
  `reclaimFirst: true`. The dialog warns that this can stop a running worker.
  Neither creation nor reassignment reports that an agent has started; the
  existing backend dispatcher/nudge determines scheduling.
- Read back the exact task before showing a verified receipt. Keep a draft on
  failure. Once a write is dispatched, disable resubmission in that dialog,
  including a lost acknowledgement/readback, to avoid duplicate creates.
- The receipt's **Open board task** link reads that exact card into a read-only
  viewer. It is not an escape to a global task list or an unrestricted editor.

## Native prerequisites and limitations

Frozen core `2527abef2e6afafd396fe144e8ee436dd21dbd39`,
`plugins/kanban/dashboard/plugin_api.py`:

- `CreateTaskBody` supports title, body and local assignee, but **neither
  `room_id` nor `session_id`**. This app therefore creates a truthful board-only
  task, displays its real board/task reference, and explicitly says it is not
  linked to the group. It does not manufacture a session, conversation message,
  private member ID, tenant provenance or RPC. Existing read-only room task
  provenance is unchanged.
- A manually created task will not appear in `groups.state.kanban_tasks` merely
  because this menu was opened in that group. Durable group association requires
  a backend-supported, advertised, authorized room-link/create field/API; it
  cannot be supplied by the current REST create contract.
- `ReassignBody.profile` is a **local profile name**, not a peer/member target.
  Cross-installation/peer assignment requires an advertised backend contract
  that accepts and authorizes such identities. The UI explains this limitation.
- Room admission checks are client fences, not a server-side atomic room CAS.
  Atomic group membership/authority enforcement spanning the Kanban write would
  require that same backend group-aware write contract.

## Verification

Run `flutter pub get --offline`, then focused tests (no native build/signing):

```sh
flutter test --no-pub test/group_task_allocation_test.dart \
  test/nextgen_sidebar_agents_test.dart test/room_observation_contract_test.dart \
  test/room_kanban_native_wire_test.dart test/kanban_wire_test.dart \
  test/bots_kanban_l10n_test.dart
```

The new regressions drive the actual three entrypoints, explicit wire writes,
readback, room member/peer restrictions, capability withdrawal, held-read account
and source A–B–A, background/disposal and 320px RTL at 2x text. All new UI strings
use `group_task_` in all fourteen ARB catalogues. The optional defines
`TASK_ALLOCATION_WIRE_CAPTURE` and `TASK_ALLOCATION_CAPTURE` save the production
Dart transport's serialized request bodies and a real-font RTL capture.
`test/fixtures/task_allocation_wire.json` is such a widget transport capture,
not a fabricated native-store success response. The mutable HTTP double is
explicitly UI-only and based on the existing captured native task DTO.

`test/support/validate_task_allocation.py CORE OUTPUT [WIRE_CAPTURE]` validates
those payloads with the real native Pydantic models, then calls native create,
reassign and exact readback against a completely isolated HOME/HERMES_HOME and
runtime below TMPDIR. It never starts a dispatcher/model/worker. Use the frozen
read-only core checkout at `/Volumes/Storage/Hermes/workspace/hermes-group-completion`.
Do not remove an inherited `HERMES_DELEGATED_CHILD_CONTEXT` marker: if the
runtime fences scratch because it lies beneath the protected live root, the
store portion must run in an authorized parent test process. Validator success
alone is not a completed native-store check.
