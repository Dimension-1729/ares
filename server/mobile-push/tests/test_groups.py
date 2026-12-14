"""Real native SQLite source + real companion API/outbox; no live gateway.

Run with HERMES_AGENT_SOURCE naming the read-only core checkout. Core writes
occur only in isolated HOME/HERMES_HOME subprocesses owned by these fixtures.
"""

import json
import os
import sqlite3
import subprocess
import sys
from pathlib import Path

import pytest
from conftest import PREFIX, activate, pending

from mobile_push.groups import PublicGroups, poll_groups, public_notification_kind


@pytest.fixture
def native(env, monkeypatch):
    source = os.environ.get("HERMES_AGENT_SOURCE")
    if not source:
        pytest.skip("set HERMES_AGENT_SOURCE for real public native persistence fixture")
    monkeypatch.syspath_prepend(source)
    monkeypatch.setenv("HERMES_HOME", str(env.profile.home))
    monkeypatch.setenv("HOME", str(env.profile.home / "isolated-user"))
    (env.profile.home / "state.db").unlink()
    writer = Path(__file__).with_name("group_fixture_writer.py")

    def write(op="append", **kwargs):
        child = {
            **os.environ,
            "PYTHONPATH": source,
            "HERMES_HOME": str(env.profile.home),
            "HOME": str(env.profile.home / "isolated-user"),
        }
        result = subprocess.run(
            [sys.executable, str(writer), str(env.profile.home), json.dumps({"op": op, **kwargs})],
            env=child,
            capture_output=True,
            text=True,
            timeout=30,
        )
        assert result.returncode == 0, result.stderr

    write("create")
    env.config["principals"][0]["room_ids"] = ["room-a"]
    env.save()
    env.body.pop("session_ids")
    env.body["session_scope"] = "authorized"
    return write


def feed(env, generation=1, **params):
    response = env.client.get(
        PREFIX + "/events", params={"installation_id": "phone", "generation": generation, **params}
    )
    assert response.status_code == 200, response.text
    return response.json()["events"]


def poll(env):
    poll_groups(env.runtime.store, env.profile, env.profile.policy())


def test_native_read_only_source_and_historical_cutoff(env, native):
    native(id="historical")
    registration, hint = pending(env, group_rooms=["room-a"])
    native(id="while-pending")
    result = env.client.post(
        PREFIX + "/registrations/phone/confirm",
        json={"generation": registration["generation"], "challenge": hint["challenge"]},
    )
    assert result.status_code == 200, result.text
    before = (env.profile.home / "state.db").read_bytes()
    assert PublicGroups(env.profile.home).read("room-a")["events"]
    assert (env.profile.home / "state.db").read_bytes() == before
    poll(env)
    assert feed(env) == []
    native(id="new-message", payload={"text": "The idle timer is fixed."})
    poll(env)
    events = feed(env)
    assert [(e["kind"], e["room_id"], e["source_event_id"]) for e in events] == [
        ("group_message", "room-a", "new-message")
    ]
    assert "session_id" not in events[0]
    poll(env)  # durable cursor replay is idempotent, including new Store instances
    assert feed(env) == events
    with env.runtime.store.connection() as db:
        hint = json.loads(db.execute("SELECT payload FROM outbox WHERE done=0").fetchone()[0])
    assert hint["kind"] == "group_message"
    assert "room_id" not in hint and "session_id" not in hint and "text" not in hint
    assert not any(
        e["kind"].startswith("group_") for e in env.client.get(PREFIX + "/events").json()["events"]
    )
    if artifact := os.environ.get("GROUP_PUSH_HINT_ARTIFACT"):
        Path(artifact).write_text(json.dumps(hint, indent=2) + "\n")


def test_idle_is_typed_and_opt_in(env, native):
    activate(env, group_rooms=["room-a"])
    native(id="pass", kind="turn.settled", payload={"passed": True, "message_event_id": None})
    native(id="prose", payload={"text": "idle is a normal English word"})
    poll(env)
    assert [e["source_event_id"] for e in feed(env)] == ["prose"]
    activate(
        env, group_rooms=["room-a"], group_idle=True, registration_nonce="new_nonce_0123456789"
    )
    native(id="pass2", kind="turn.settled", payload={"passed": True, "message_event_id": None})
    poll(env)
    assert [e["kind"] for e in feed(env, 2)] == ["group_idle"]
    assert (
        public_notification_kind(
            {
                "kind": "turn.settled",
                "actor": {"kind": "gateway"},
                "payload": {"passed": "true", "message_event_id": None},
            }
        )
        is None
    )


def test_session_owner_grants_do_not_grant_rooms(env, native):
    env.config["principals"][0].pop("room_ids")
    env.config["principals"][0]["owner_all_sessions"] = True
    env.save()
    result = env.client.put(
        PREFIX + "/registrations/phone", json={**env.body, "group_rooms": ["room-a"]}
    )
    assert result.status_code == 403
    with env.runtime.store.connection() as db:
        assert db.execute("SELECT count(*) FROM registrations").fetchone()[0] == 0


def test_acl_revoke_and_restore_never_replays_old_events(env, native):
    activate(env, group_rooms=["room-a"])
    native(id="queued-before-revoke")
    poll(env)
    assert len(feed(env)) == 1
    env.config["principals"][0]["room_ids"] = []
    env.save()
    assert feed(env) == []
    native(id="while-denied")
    # Restore between worker ticks (ABA): config revision still changes.
    env.config["principals"][0]["room_ids"] = ["room-a"]
    env.save()
    poll(env)
    assert feed(env) == []
    native(id="after-restoration")
    poll(env)
    assert [e["source_event_id"] for e in feed(env)] == ["after-restoration"]
    env.client.delete(PREFIX + "/registrations/phone")
    assert (
        env.client.get(
            PREFIX + "/events", params={"installation_id": "phone", "generation": 1}
        ).status_code
        == 409
    )


def test_wrong_profile_room_and_malformed_scope_fail_closed(env, native):
    sibling = env.profile.home / "profiles" / "sibling"
    sibling.mkdir(parents=True)
    assert not (sibling / "state.db").exists()
    with pytest.raises(Exception):
        PublicGroups(sibling).read("room-a")
    assert not (sibling / "state.db").exists()
    for scope in [["bad/id"], ["room-a", "room-a"], [""], ["room-a\n"]]:
        result = env.client.put(
            PREFIX + "/registrations/phone", json={**env.body, "group_rooms": scope}
        )
        assert result.status_code == 422
    # Corrupting the native source cannot degrade into ordinary session delivery.
    with sqlite3.connect(env.profile.home / "state.db") as db:
        db.execute("DELETE FROM hosted_rooms WHERE room_id='room-a'")
    result = env.client.put(
        PREFIX + "/registrations/phone", json={**env.body, "group_rooms": ["room-a"]}
    )
    assert result.status_code == 503


def test_source_recheck_at_locked_send_and_principal_fences(env, native):
    activate(env, group_rooms=["room-a"])
    native(id="deliverable")

    class Capture:
        def __init__(self):
            self.calls = []

        def send(self, registration, payload, policy):
            self.calls.append(json.loads(payload))
            return 202

    sender = Capture()
    env.runtime.sender = sender  # transport seam: no real user/distributor
    assert env.runtime.deliver_one()
    assert [hint["kind"] for hint in sender.calls] == ["group_message"]
    assert not env.runtime.deliver_one()
    native(id="removed-before-send")
    poll(env)
    with sqlite3.connect(env.profile.home / "state.db") as db:
        db.execute("DELETE FROM hosted_room_events WHERE event_id='removed-before-send'")
    assert env.runtime.deliver_one()
    assert len(sender.calls) == 1
    from types import SimpleNamespace

    env.identity[0] = SimpleNamespace(provider="fixture", user_id="bob")
    assert (
        env.client.get(
            PREFIX + "/events", params={"installation_id": "phone", "generation": 1}
        ).status_code
        == 404
    )


def test_real_outbox_write_lock_and_late_grant_cannot_expand_admission(env, native):
    activate(env, group_rooms=["room-a"])
    env.config["principals"][0]["room_ids"] = []
    env.save()
    native(id="denied-under-lock")
    with sqlite3.connect(env.profile.database) as locked:
        locked.execute("BEGIN IMMEDIATE")
        with pytest.raises(sqlite3.OperationalError):
            poll(env)
    env.config["principals"][0]["room_ids"] = ["room-a"]
    env.save()
    poll(env)
    assert feed(env) == []
    native(id="fresh-after-grant")
    poll(env)
    assert [event["source_event_id"] for event in feed(env)] == ["fresh-after-grant"]
