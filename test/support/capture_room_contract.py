"""Capture serialized production room/resume/board DTOs from frozen core.

Usage: <existing core pytest python> test/support/capture_room_contract.py CORE OUTPUT
Run only with HOME/HERMES_HOME/HERMES_RUNTIME_DIR/TMPDIR isolated; no installed gateway is contacted.
The native core test substitutes inference, not admission, authorization or Kanban.
"""
import json
import os
from pathlib import Path
import subprocess
import sys
from typing import Any

import pytest  # type: ignore[import-not-found]  # run with the core test interpreter

CORE_SHA = "2a125e4b84848e4a35034fc3e7db94ac70fafffe"
core, output = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
scratch = Path(os.environ["TMPDIR"]).resolve()
for variable in ("HOME", "HERMES_HOME", "HERMES_RUNTIME_DIR"):
    if not Path(os.environ[variable]).resolve().is_relative_to(scratch):
        raise RuntimeError("Capture requires an isolated " + variable)
if output.is_relative_to(core):
    raise RuntimeError("Never write captured artifacts into the core worktree")
if subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=core, text=True).strip() != CORE_SHA:
    raise RuntimeError("The core checkout is not the verified frozen contract")
sys.dont_write_bytecode = True
sys.path.insert(0, str(core))
captured: dict[str, Any] = {
    "source_commit": CORE_SHA,
    "source_test": "tests/gateway/test_hosted_room_public_observation.py::test_native_attempt_navigation_and_real_created_card_survive_room_completion",
}


class Capture:
    @pytest.fixture(autouse=True)
    def capture(self, request, monkeypatch):
        original = request.module._group

        def group(authority, principal, method, params, **kwargs):
            value = original(authority, principal, method, params, **kwargs)
            if method == "groups.capabilities":
                captured["capabilities"] = json.loads(json.dumps(value))
            elif method == "groups.state":
                from tui_gateway.contracts.groups_bot_relay import GroupsStateResult
                GroupsStateResult.model_validate(value)
                rows = value.get("driver_status", {}).get("member_activity", [])
                status = value.get("driver_status", {}).get("observation", {}).get("status")
                if rows and rows[0].get("session_id"):
                    captured["active"] = json.loads(json.dumps(value))
                    captured["log_active"] = json.loads(json.dumps(original(
                        authority, principal, "groups.log", {"room_id": params["room_id"]})))
                    if status == "waiting_for_approval":
                        captured["approval"] = json.loads(json.dumps(value))
                if status == "settled":
                    captured["settled"] = json.loads(json.dumps(value))
                    captured["log_settled"] = json.loads(json.dumps(original(
                        authority, principal, "groups.log", {"room_id": params["room_id"]})))
                if value.get("kanban_tasks") and "board" not in captured:
                    from plugins.kanban.dashboard.plugin_api import get_board, get_task, list_boards
                    captured["board"] = json.loads(json.dumps(get_board(
                        tenant=None, include_archived=False, board="default",
                        workflow_template_id=None, current_step_key=None)))
                    captured["boards"] = json.loads(json.dumps(list_boards(include_archived=False)))
                    reference = value["kanban_tasks"][0]
                    captured["task_detail"] = json.loads(json.dumps(get_task(
                        reference["task_id"], board=reference["board"],
                        run_state_type=None, run_state_name=None)))
            return value

        monkeypatch.setattr(request.module, "_group", group)
        from gateway.session_authority import SessionAuthority
        from gateway.session_controls import AuthorityConnection
        original_attach = SessionAuthority.attach
        capturing_resume = False

        async def attach(authority, actor, ref, **kwargs):
            nonlocal capturing_resume
            snapshot = await original_attach(authority, actor, ref, **kwargs)
            rows = captured.get("active", {}).get("driver_status", {}).get("member_activity", [])
            if not capturing_resume and "resume" not in captured and rows and rows[0].get("session_id") == ref.session_id:
                capturing_resume = True
                from gateway.session_local_recovery import local_adapter_map
                # Expose the fixture's existing real adapter/policy registry to
                # its ordinary runner lookup for the extra read-only resume.
                monkeypatch.setattr(authority.runner, "_adapter_for_source",
                    lambda source: local_adapter_map(authority).get(source.platform), raising=False)
                connection = AuthorityConnection(authority, lambda frame: None, {
                    "user_id": "fixture-capture", "profile_id": authority.profile_id,
                    "instance_id": authority.instance_id})
                connection.actor = actor  # actual already-authorized fixture room principal
                try:
                    reply = await connection.resume(ref, {
                        "session_id": ref.session_id, "omit_messages": True,
                        "defer_history": True, "source": "desktop"})
                    from tui_gateway.contracts.canonical_sessions import CanonicalSnapshot
                    CanonicalSnapshot.model_validate(reply)
                    captured["resume"] = json.loads(json.dumps(reply))
                finally:
                    capturing_resume = False
            return snapshot

        monkeypatch.setattr(SessionAuthority, "attach", attach)
        yield


os.chdir(core)
result = pytest.main([
    "-p", "no:cacheprovider", "-q", "--tb=short", captured["source_test"],
    "--basetemp", str(scratch / "room-contract-capture/core-contract-tmp"),
], plugins=[Capture()])
if result:
    raise SystemExit(result)
for required in ("active", "approval", "settled", "capabilities", "board", "boards", "task_detail", "resume", "log_active", "log_settled"):
    if required not in captured:
        raise RuntimeError("Missing actual capture: " + required)
output.parent.mkdir(parents=True, exist_ok=True)
output.write_text(json.dumps(captured, indent=2, sort_keys=True) + "\n")
print("Captured production DTOs:", output)
