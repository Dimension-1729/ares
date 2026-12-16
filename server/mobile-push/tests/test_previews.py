"""Opt-in reply previews (docs/push-previews.md): off by default, bounded, per generation."""

import json
from types import SimpleNamespace

from conftest import PREFIX, activate, end

from mobile_push.preview import MAX_CHARS, PreviewCache, bounded

BASE_KEYS = {"schema", "event_id", "kind", "generation", "registration_nonce", "expires_at"}


def reply(env, turn="turn-a", text="Done: all 18 tests pass.", **changes):
    env.runtime.post_llm_call(session_id="session-a", turn_id=turn, assistant_response=text)
    end(env, turn=turn, **changes)


def queued(env, installation="phone"):
    with env.runtime.store.connection() as db:
        rows = db.execute(
            "SELECT payload FROM outbox WHERE installation=? AND done=0 ORDER BY id",
            (installation,),
        ).fetchall()
    return [json.loads(row[0]) for row in rows]


def choose(env, generation, previews, installation="phone"):
    return env.client.post(
        f"{PREFIX}/registrations/{installation}/previews",
        json={"generation": generation, "previews": previews},
    )


def test_previews_are_off_by_default_and_hint_is_unchanged(env):
    activate(env)
    reply(env)
    [hint] = queued(env)
    assert set(hint) == BASE_KEYS
    assert "18 tests" not in json.dumps(hint)
    # Nothing opted in: the reply text is not even cached in memory.
    assert not env.runtime.previews.items


def test_opt_in_adds_bounded_preview_only_to_completed_replies(env):
    registration = activate(env)
    response = choose(env, registration["generation"], True)
    assert response.status_code == 200, response.text
    assert response.json() == {"generation": registration["generation"], "previews": True}
    reply(env, text="Done:\n\tall 18 tests pass.\u202e")
    env.runtime.post_llm_call(session_id="session-a", turn_id="turn-b", assistant_response="boom")
    env.runtime.session_end(
        session_id="session-a",
        turn_id="turn-b",
        completed=False,
        failed=True,
        interrupted=False,
        turn_exit_reason="error",
    )
    env.runtime.human_input(kind="approval", session_id="session-a", request_id="r1")
    done, error, attention = queued(env)
    assert done["kind"] == "turn_done"
    assert done["preview"] == "Done: all 18 tests pass."
    assert set(done) == BASE_KEYS | {"preview"}
    assert "session-a" not in json.dumps(done)  # routing stays on the authenticated feed
    assert error["kind"] == "turn_error" and "preview" not in error
    assert attention["kind"] == "input" and "preview" not in attention
    # The authenticated reconciliation feed never becomes a store of chat text.
    events = env.client.get(PREFIX + "/events").json()["events"]
    assert events and "18 tests" not in json.dumps(events)


def test_duplicate_turn_end_keeps_one_hint(env):
    registration = activate(env)
    choose(env, registration["generation"], True)
    reply(env)
    reply(env)  # same session/turn: same dedup key for replies and scheduled turns
    assert len(queued(env)) == 1


def test_opt_out_strips_queued_previews_and_stops_new_ones(env):
    registration = activate(env)
    choose(env, registration["generation"], True)
    reply(env)
    assert queued(env)[0]["preview"]
    assert choose(env, registration["generation"], False).json()["previews"] is False
    assert all("preview" not in hint for hint in queued(env))
    reply(env, turn="turn-b")
    assert all("preview" not in hint for hint in queued(env))


def test_choice_is_bound_to_owner_and_active_generation(env):
    registration = activate(env)
    generation = registration["generation"]
    assert choose(env, generation + 1, True).status_code == 409
    assert choose(env, generation, True, installation="unknown").status_code == 404
    assert choose(env, generation, True, installation="bad id").status_code in {404, 422}
    env.identity[0] = SimpleNamespace(provider="fixture", user_id="bob")
    assert choose(env, generation, True).status_code == 404
    env.identity[0] = None
    assert choose(env, generation, True).status_code == 401
    env.identity[0] = SimpleNamespace(provider="fixture", user_id="alice")
    # Turning previews off stays possible after the operator disables push.
    env.config["enabled"] = False
    env.save()
    assert choose(env, generation, True).status_code == 503
    assert choose(env, generation, False).status_code == 200


def test_new_generation_and_revocation_reset_previews(env):
    registration = activate(env)
    choose(env, registration["generation"], True)
    # Endpoint renewal / recovery: fresh consent per generation.
    renewed = activate(env, registration_nonce="nonce_renewed_0123456789")
    assert renewed["generation"] == registration["generation"] + 1
    reply(env)
    assert all("preview" not in hint for hint in queued(env))
    choose(env, renewed["generation"], True)
    assert env.client.delete(PREFIX + "/registrations/phone").status_code == 200
    with env.runtime.store.connection() as db:
        row = db.execute("SELECT previews,status FROM registrations").fetchone()
    assert tuple(row) == (0, "revoked")
    assert queued(env) == []


def test_only_opted_in_installation_receives_text(env):
    first = activate(env)
    activate(env, installation="tablet", registration_nonce="nonce_tablet_0123456789")
    choose(env, first["generation"], True)
    reply(env)
    assert queued(env)[0]["preview"]
    assert "preview" not in queued(env, "tablet")[0]


def test_inbox_path_keeps_text_only_for_opted_in_targets(env):
    registration = activate(env)
    policy = env.profile.policy()
    env.runtime.inbox.put({"dedup": "blocker", "kind": "turn_done"}, policy)

    def payloads():
        with env.runtime.inbox.connection() as db:
            return [row[0] for row in db.execute("SELECT payload FROM inbox")]

    reply(env)
    assert len(payloads()) == 2 and "18 tests" not in "".join(payloads())
    choose(env, registration["generation"], True)
    reply(env, turn="turn-b")
    assert len(payloads()) == 3 and "18 tests" in payloads()[-1]


def test_interrupted_turn_consumes_cached_text(env):
    registration = activate(env)
    choose(env, registration["generation"], True)
    env.runtime.post_llm_call(session_id="session-a", turn_id="t", assistant_response="secret")
    env.runtime.session_end(
        session_id="session-a",
        turn_id="t",
        completed=False,
        failed=False,
        interrupted=True,
        turn_exit_reason="interrupt",
    )
    assert not env.runtime.previews.items
    assert queued(env) == []


def test_bounded_text_and_cache_limits():
    assert bounded(None) is None and bounded("  \n\t ") is None
    assert bounded("a\u0000b\u200fc\nd") == "abc d"
    long = "x" * 1000
    clipped = bounded(long)
    assert clipped is not None
    assert len(clipped) == MAX_CHARS and clipped.endswith("\u2026")
    emoji = bounded("\U0001f600" * 500)
    assert emoji is not None
    assert len(emoji) == MAX_CHARS
    # Worst case still fits inside one RFC8291 record with the hint fields.
    assert len(json.dumps({"preview": emoji})) < 3200
    cache = PreviewCache(capacity=2)
    for turn in ("a", "b", "c"):
        cache.put("s", turn, turn)
    assert cache.take("s", "a") is None and cache.take("s", "c") == "c"
    cache.put("bad id", "t", "x")
    cache.put("s", 7, "x")
    assert list(cache.items) == [("s", "b")]
