import dataclasses
import json
import sqlite3
import threading

import pytest
from conftest import PREFIX, activate, end, pending

from mobile_push.service import Runtime
from mobile_push.store import Store


class RecordingSender:
    def __init__(self, status=201):
        self.status = status
        self.hints = []

    def send(self, registration, payload, policy):
        self.hints.append(json.loads(payload))
        return self.status


def test_real_outcome_hooks_dedup_minimal_hint_and_restart(env):
    activate(env)
    sender = RecordingSender()
    end(env)
    end(env)
    restarted = Runtime(env.profile, sender)
    restarted.initialise()
    assert restarted.deliver_one()
    assert not restarted.deliver_one()
    end(env)  # dedup includes previously delivered work
    assert not restarted.deliver_one()
    assert len(sender.hints) == 1
    hint = sender.hints[0]
    assert set(hint) == {
        "schema",
        "event_id",
        "kind",
        "generation",
        "registration_nonce",
        "expires_at",
    }
    assert hint["kind"] == "turn_done"
    assert "session-a" not in json.dumps(hint)


def test_hook_ignores_legacy_incomplete_interrupted_and_aliases(env):
    activate(env)
    env.runtime.session_end(session_id="session-a", completed=True)
    for kwargs in [
        dict(session_id="session-a", turn_id="old", completed=True, failed=False, interrupted=True),
        dict(
            session_id="runtime-alias",
            turn_id="new",
            completed=True,
            failed=False,
            interrupted=False,
        ),
    ]:
        env.runtime.session_end(**kwargs, turn_exit_reason="stop")
    assert env.runtime.store.claim(env.profile.policy()) is None
    env.runtime.session_end(
        session_id="session-a",
        turn_id="failed",
        completed=False,
        failed=True,
        interrupted=False,
        turn_exit_reason="error",
    )
    job = env.runtime.store.claim(env.profile.policy())
    assert json.loads(job["payload"])["kind"] == "turn_error"


def test_attention_resolution_out_of_order_cancels_stale_request(env):
    activate(env)
    env.runtime.human_input(
        kind="approval",
        session_id="session-a",
        request_id="observer-id",
        prompt="rm -rf secret",
        approval_id="RPC-ID",
        code="secret",
    )
    env.runtime.human_resolved(
        kind="approval", session_id="session-a", request_id="observer-id", outcome="deny"
    )
    env.runtime.human_resolved(kind="sudo", session_id="session-a", request_id="out-of-order")
    env.runtime.human_input(kind="sudo", session_id="session-a", request_id="out-of-order")
    events = env.client.get(PREFIX + "/events").json()["events"]
    assert [event["kind"] for event in events] == ["challenge", "input_resolved", "input_resolved"]
    assert events[1]["request_id"] == "observer-id"
    assert "RPC-ID" not in json.dumps(events) and "secret" not in json.dumps(events)
    sender = RecordingSender()
    env.runtime.sender = sender
    while env.runtime.deliver_one():
        pass
    assert all(hint["kind"] == "input_resolved" for hint in sender.hints)


def test_turn_completion_cancels_attention(env):
    activate(env)
    env.runtime.human_input(kind="clarify", session_id="session-a", request_id="question")
    end(env)
    assert "input" not in [
        event["kind"] for event in env.client.get(PREFIX + "/events").json()["events"]
    ]


def test_claim_lease_excludes_workers_and_recovers_after_expiry(env):
    activate(env)
    end(env)
    clock = [env.runtime.store.now()]
    first = Store(env.profile.database, clock=lambda: clock[0])
    second = Store(env.profile.database, clock=lambda: clock[0])
    job = first.claim(env.profile.policy())
    assert job and second.claim(env.profile.policy()) is None
    clock[0] += 31
    recovered = second.claim(env.profile.policy())
    assert recovered["id"] == job["id"] and recovered["lease_token"] != job["lease_token"]


def test_concurrent_claims_never_lease_same_job(env):
    activate(env)
    end(env)
    barrier = threading.Barrier(2)
    claims = []

    def worker():
        barrier.wait()
        claims.append(env.runtime.store.claim(env.profile.policy()))

    threads = [threading.Thread(target=worker) for _ in range(2)]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join()
    assert len([job for job in claims if job]) == 1


def test_generation_and_authz_are_rechecked_after_claim(env):
    activate(env)
    end(env)
    original = env.runtime.store.claim
    sender = RecordingSender()
    env.runtime.sender = sender

    def revoke_between_claim_and_send(policy):
        job = original(policy)
        if job:
            env.runtime.store.revoke(("fixture", "alice"), "phone")
        return job

    env.runtime.store.claim = revoke_between_claim_and_send
    assert env.runtime.deliver_one()
    assert sender.hints == []
    activate(env, installation="new-phone", registration_nonce="new_nonce_0123456789abcdef")
    end(env, turn="turn-b")

    def remove_acl_between_claim_and_send(policy):
        job = original(policy)
        env.config["principals"][0]["session_ids"] = []
        env.save()
        return job

    env.runtime.store.claim = remove_acl_between_claim_and_send
    assert env.runtime.deliver_one()
    assert sender.hints == []


def test_retries_are_capped_and_expire_with_durable_retention(env):
    activate(env)
    end(env)
    clock = [env.runtime.store.now()]
    env.runtime.store.clock = lambda: clock[0]
    sender = RecordingSender(503)
    env.runtime.sender = sender
    for index in range(5):
        assert env.runtime.deliver_one()
        assert not env.runtime.deliver_one()
        clock[0] += 300
    assert not env.runtime.deliver_one()
    assert len(sender.hints) == 5
    clock[0] += 5000
    assert env.runtime.store.claim(env.profile.policy()) is None
    with env.runtime.store.connection() as db:
        assert db.execute("SELECT count(*) FROM events").fetchone()[0] == 0
        assert db.execute("SELECT count(*) FROM outbox").fetchone()[0] == 0


def test_expired_challenge_never_activates(env):
    _, hint = pending(env)
    with env.runtime.store.transaction() as db:
        db.execute("UPDATE registrations SET challenge_expires=0")
    assert (
        env.client.post(
            PREFIX + "/registrations/phone/confirm",
            json={"generation": 1, "challenge": hint["challenge"]},
        ).status_code
        == 409
    )


def test_404_and_410_revoke_and_cancel_sibling_jobs(env):
    for status in [404, 410]:
        installation = f"phone-{status}"
        activate(
            env, installation=installation, registration_nonce=f"nonce_unique_for_status_{status}"
        )
        end(env, turn=f"turn-{status}")
        end(env, turn=f"sibling-{status}")
        env.runtime.sender = RecordingSender(status)
        assert env.runtime.deliver_one()
        assert (
            env.runtime.store.registration(("fixture", "alice"), installation)["status"]
            == "revoked"
        )
        assert not env.runtime.deliver_one()


def test_retention_is_capped_and_bounded_even_with_many_events(env):
    activate(env)
    policy = dataclasses.replace(env.profile.policy(), max_events=3)
    for index in range(8):
        env.runtime.store.record(
            {
                "kind": "turn_done",
                "session_id": "session-a",
                "turn_id": str(index),
                "dedup": str(index),
            },
            policy,
        )
    with env.runtime.store.connection() as db:
        assert db.execute("SELECT count(*) FROM events").fetchone()[0] == 3
        assert db.execute("SELECT count(*) FROM outbox").fetchone()[0] == 3


def test_opaque_ids_cannot_collide_through_delimiters(env):
    env.config["principals"][0]["session_ids"] = ["a:b", "a"]
    env.save()
    with sqlite3.connect(env.profile.home / "state.db") as db:
        db.executemany("INSERT INTO sessions VALUES(?,NULL)", [("a:b",), ("a",)])
    activate(env, session_ids=["a:b", "a"])
    for sid, turn in [("a:b", "c"), ("a", "b:c")]:
        env.runtime.session_end(
            session_id=sid,
            turn_id=turn,
            completed=True,
            failed=False,
            interrupted=False,
            turn_exit_reason="stop",
        )
    events = env.client.get(PREFIX + "/events").json()["events"]
    assert [
        (event["session_id"], event["turn_id"]) for event in events if event["kind"] == "turn_done"
    ] == [("a:b", "c"), ("a", "b:c")]


def test_deleted_durable_session_is_rechecked_at_send(env):
    activate(env)
    end(env)
    with sqlite3.connect(env.profile.home / "state.db") as db:
        db.execute("DELETE FROM sessions WHERE id='session-a'")
    sender = RecordingSender()
    env.runtime.sender = sender
    assert env.runtime.deliver_one()
    assert sender.hints == []
    assert all(
        event["kind"] == "challenge"
        for event in env.client.get(PREFIX + "/events").json()["events"]
    )


class _HeldSender(RecordingSender):
    """Holds the network send until released, then answers [status]."""

    def __init__(self, status=201):
        super().__init__(status)
        self.entered = threading.Event()
        self.release = threading.Event()

    def send(self, *args):
        self.entered.set()
        assert self.release.wait(3)
        return super().send(*args)


def _in_flight(env, sender):
    env.runtime.sender = sender
    worker = threading.Thread(target=env.runtime.deliver_one)
    worker.start()
    assert sender.entered.wait(2)
    return worker


def _finish(sender, worker):
    sender.release.set()
    worker.join(3)
    assert not worker.is_alive()


def _registration(env, installation="phone"):
    with env.runtime.store.connection() as db:
        return dict(
            db.execute(
                "SELECT * FROM registrations WHERE installation=?", (installation,)
            ).fetchone()
        )


def _outbox(env):
    with env.runtime.store.connection() as db:
        return [dict(row) for row in db.execute("SELECT * FROM outbox ORDER BY id")]


def test_revoke_wins_over_an_inflight_send(env):
    activate(env)
    end(env)
    sender = _HeldSender()
    worker = _in_flight(env, sender)
    # The send holds no write lock: revoke completes at once.
    assert env.client.delete(PREFIX + "/registrations/phone").status_code == 200
    revoked = _registration(env)
    _finish(sender, worker)
    # The late success resurrects nothing.
    assert _registration(env) == revoked
    assert revoked["status"] == "revoked"
    assert _outbox(env) == []
    assert len(sender.hints) == 1


def test_gone_after_a_midsend_renewal_keeps_the_new_subscription(env):
    activate(env)
    end(env)
    sender = _HeldSender(status=410)
    worker = _in_flight(env, sender)
    activate(env, registration_nonce="renewed_registration_0123456789")
    renewed = _registration(env)
    _finish(sender, worker)
    after = _registration(env)
    assert after["status"] == "active"
    assert after["generation"] == renewed["generation"]
    assert after["endpoint"] == renewed["endpoint"]


def test_gone_for_the_sent_registration_revokes_it(env):
    activate(env)
    end(env)
    sender = _HeldSender(status=410)
    worker = _in_flight(env, sender)
    _finish(sender, worker)
    assert _registration(env)["status"] == "revoked"
    assert _outbox(env) == []


@pytest.mark.parametrize("status", [201, 503, 410])
def test_a_stale_lease_records_no_outcome(env, status):
    activate(env)
    end(env)
    sender = _HeldSender(status=status)
    worker = _in_flight(env, sender)
    # The lease expired mid-send and another worker reclaimed the job.
    with env.runtime.store.transaction() as db:
        db.execute("UPDATE outbox SET lease_token='other-worker' WHERE done=0")
    before = (_registration(env), _outbox(env))
    _finish(sender, worker)
    assert (_registration(env), _outbox(env)) == before


def test_retry_after_a_transient_failure_keeps_the_job(env):
    activate(env)
    end(env)
    sender = _HeldSender(status=503)
    worker = _in_flight(env, sender)
    _finish(sender, worker)
    [job] = [row for row in _outbox(env) if not row["done"]]
    assert job["lease_token"] is None and job["lease_until"] == 0
    assert job["next_at"] > env.runtime.store.now()
    assert _registration(env)["status"] == "active"


def test_one_send_in_flight_per_installation_keeps_order(env):
    activate(env)
    end(env, turn="one")
    end(env, turn="two")
    store = env.runtime.store
    policy = env.profile.policy()
    first = store.claim(policy)
    assert first is not None
    # Never the same phone's next hint while its earlier one is in flight.
    assert store.claim(policy) is None
    # Another installation is not held up by it.
    activate(env, installation="tablet", registration_nonce="tablet_registration_0123456789")
    end(env, turn="three")
    other = store.claim(policy)
    assert other is not None and other["installation"] == "tablet"
    with store.transaction() as db:
        db.execute(
            "UPDATE outbox SET done=1,lease_token=NULL,lease_until=0 WHERE id=?",
            (first["id"],),
        )
    following = store.claim(policy)
    assert following is not None
    assert following["installation"] == "phone" and following["id"] > first["id"]


def test_resolution_hint_names_the_question_it_answers(env):
    # Answered on another device: the phone must take the earlier "input"
    # notification down. The hint carries no session/request, only the opaque
    # event id of the input hint it resolves.
    activate(env)
    sender = RecordingSender()
    env.runtime.sender = sender
    env.runtime.human_input(kind="clarify", session_id="session-a", request_id="observer-id")
    assert env.runtime.deliver_one()
    asked = sender.hints[-1]
    assert asked["kind"] == "input"
    env.runtime.human_resolved(kind="clarify", session_id="session-a", request_id="observer-id")
    assert env.runtime.deliver_one()
    resolved = sender.hints[-1]
    assert resolved["kind"] == "input_resolved"
    assert resolved["resolves"] == asked["event_id"]
    assert "session_id" not in resolved and "request_id" not in resolved


def test_resolution_of_an_unknown_question_names_nothing(env):
    activate(env)
    sender = RecordingSender()
    env.runtime.sender = sender
    env.runtime.human_resolved(kind="approval", session_id="session-a", request_id="never-asked")
    assert env.runtime.deliver_one()
    assert sender.hints[-1]["kind"] == "input_resolved"
    assert "resolves" not in sender.hints[-1]


def test_idle_worker_preserves_one_second_room_poll_cadence_and_observer_wake(env, monkeypatch):
    activate(env)
    runtime = env.runtime
    passes, waits = [], []

    def deliver_one():
        passes.append(len(waits))
        if len(passes) == 4:
            end(env, turn="woken")
        if len(passes) == 6:
            runtime.stop()
        return False

    real_wait = runtime.wake.wait

    def wait(timeout):
        waits.append((timeout, real_wait(0)))
        return waits[-1][1]

    monkeypatch.setattr(runtime, "deliver_one", deliver_one)
    monkeypatch.setattr(runtime.wake, "wait", wait)
    runtime.run()
    assert passes == [0, 1, 2, 3, 4, 5]
    assert all(timeout == 1.0 for timeout, _ in waits)
    assert waits[3][1] is True  # observer wakes immediately
    assert waits[-1][1] is True  # stop also wakes the idle wait


@pytest.mark.parametrize("status", [201, 503, 410])
def test_policy_revocation_during_send_drops_job_without_revoking_registration(env, status):
    activate(env)
    end(env)
    sender = _HeldSender(status=status)
    worker = _in_flight(env, sender)
    try:
        before = _registration(env)
        env.config["enabled"] = False
        env.save()
    finally:
        _finish(sender, worker)
    assert _registration(env) == before
    [job] = _outbox(env)
    assert job["done"] == 1
    assert job["payload"] == ""
    assert job["lease_token"] is None and job["lease_until"] == 0


def test_policy_parse_is_reused_only_for_identical_content(env, monkeypatch):
    from mobile_push import config as config_module

    parses = []
    real = config_module.Profile._parse_policy

    def counting(raw, room_revision):
        parses.append(room_revision)
        return real(raw, room_revision)

    monkeypatch.setattr(config_module.Profile, "_parse_policy", staticmethod(counting))
    config_module._POLICY_CACHE.clear()
    first = env.profile.policy()
    second = env.profile.policy()
    assert len(parses) == 1 and second == first
    # An in-place edit is seen at once, whatever the timestamps say.
    env.config["enabled"] = False
    env.save()
    assert env.profile.policy().enabled is False
    assert len(parses) == 2
