# Native Kanban worker-link captures

These five JSON files are unmodified outputs of the isolated native gateway tests in `tests/gateway/test_hosted_room_kanban_worker_links.py`, Core implementation commit `8c84b75bbb3bd26a53a4e59fbd8a6f3438b6f1d2`. Capture-script SHA-256: `91e4a34fc295e8cd4f093d355e5e2c80fe1fe3b6f4d42732d54742400ad65322`.

The harness used real disposable `gateway.run` processes, the production CLI Kanban dispatcher and canonical worker admission/session resume. Inference was a loopback FakeLLM server; these contain synthetic rooms, tasks and profiles, not live user conversations. Temporary paths and skills in the resume response belong to that disposable test environment. There were no paid/external model requests.

The parent independently reran the same worker tests plus the owning suites on successor Core `7ea0a0119ba4102da3e38a081320c6c21e54ebab`: 70 tests passed without skips. That successor differs from the capture implementation only in the older native completion test fixture, whose per-profile fake credential and explicitly enabled Kanban toolset were corrected. Product code and the capture script are unchanged.

`room_kanban_worker_native_capture_test.dart` checks every file's SHA-256 and the real Dart parser/resolver over these bytes: same-profile worker vs canonical resume, three simultaneous workers, a retained blocked worker, and reattempt generation/session replacement. This is a producer/consumer boundary test, not a claim of a physical-device live-server UI run. Public-screen pointer, account, authority and asynchronous capability fences are tested separately in `room_active_task_bars_test.dart`.
