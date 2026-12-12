"""Read-only public hosted-room source, pinned to the vetted profile home.

Never use default_db_path: on secondary profiles that names the root shared DB.
This source deliberately supports profile-placement native rooms only. A room
visible in another placement is NOT evidence of access in this profile.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

from .config import Rejected, identifier


@dataclass(frozen=True)
class PublicGroups:
    home: Path

    @staticmethod
    def supported() -> bool:
        try:
            from gateway import hosted_rooms
            from persistence_assembly import open_persistence_reader

            return callable(open_persistence_reader) and all(
                callable(getattr(hosted_rooms, name, None))
                for name in ("room_state", "read_events")
            )
        except Exception:
            # An optional old/incompatible core must not break ordinary push.
            return False

    def read(self, room_id: str, after: int = 0, limit: int = 100) -> dict:
        if not identifier(room_id) or len(room_id) > 128 or type(after) is not int or after < 0:
            raise Rejected(422, "Invalid public room cursor")
        if not self.supported():
            raise Rejected(503, "Public native room reader unavailable")
        from gateway import hosted_rooms
        from persistence_assembly import open_persistence_reader

        # Explicit file + profile placement prevent shared-state fallback. The
        # public reader owns and closes its handle; it never migrates the core DB.
        with open_persistence_reader(self.home / "state.db", patience_s=0.1) as reader:
            room = hosted_rooms.room_state(reader, placement="profile", room_id=room_id)
            page = hosted_rooms.read_events(
                reader, placement="profile", room_id=room_id, since_seq=after, limit=limit
            )
        if (
            room.get("room_id") != room_id
            or page.get("authority")
            != {
                "gateway_id": room.get("authority_gateway_id"),
                "epoch": room.get("authority_epoch"),
            }
            or any(e.get("room_id") != room_id for e in page.get("events", []))
        ):
            raise Rejected(503, "Public room identity mismatch")
        members = {
            member.get("member_id")
            for member in room.get("members", [])
            if isinstance(member, dict)
        }
        page["events"] = [
            event
            for event in page["events"]
            if event.get("authority_epoch") == room.get("authority_epoch")
            and (
                event.get("actor", {}).get("kind") == "member"
                and event["actor"].get("id") in members
                or event.get("actor", {}).get("kind") == "gateway"
                and event["actor"].get("id") == room.get("authority_gateway_id")
            )
        ]
        return {"room": room, **page}


def public_notification_kind(event: dict) -> str | None:
    """Typed core contract, not a keyword heuristic or private agent output.

    Core plan_publication/_settled_effects emits no message.member for a pass;
    its gateway turn.settled has passed=True and message_event_id=None.
    """
    actor, payload = event.get("actor"), event.get("payload")
    if not isinstance(actor, dict) or not isinstance(payload, dict):
        return None
    if event.get("kind") == "message.member" and actor.get("kind") == "member":
        text = payload.get("text")
        if isinstance(text, str):
            return "group_message"
    if (
        event.get("kind") == "turn.settled"
        and actor.get("kind") == "gateway"
        and payload.get("passed") is True
        and "message_event_id" in payload
        and payload["message_event_id"] is None
    ):
        return "group_idle"
    return None


def validate_subscription(profile, principal, policy, rooms, idle):
    if (
        not isinstance(rooms, list)
        or len(rooms) > 128
        or len(set(rooms)) != len(rooms)
        or any(not identifier(room) or len(room) > 128 for room in rooms)
        or type(idle) is not bool
        or (idle and not rooms)
    ):
        raise Rejected(422, "Invalid public room subscription")
    if not rooms:
        return {}
    if not PublicGroups.supported():
        raise Rejected(503, "Public native room reader unavailable")
    for room in rooms:
        if not policy.room_allowed(principal, room):
            raise Rejected(403, "Room not explicitly authorised")
        PublicGroups(profile.home).read(room, limit=1)
    # No cursor until the first active observation: pending registration cannot
    # accumulate historical notifications. Every subsequent rotation starts anew.
    return {"rooms": rooms, "idle": idle, "cursors": {}, "acl": ""}


def _acl(policy, principal):
    import hashlib
    import json

    return hashlib.sha256(
        json.dumps([policy.room_revision, sorted(policy.room_grants.get(principal, ()))]).encode()
    ).hexdigest()


def permitted_group(registration, event, policy, profile):
    import json

    if (
        not policy.enabled
        or not registration
        or registration["status"] != "active"
        or event["kind"] not in {"group_message", "group_idle"}
    ):
        return False
    principal = (registration["provider"], registration["user_id"])
    subscription = json.loads(registration["groups_json"])
    room = event["room_id"]
    if (
        not policy.admitted(principal)
        or room not in subscription.get("rooms", ())
        or not policy.room_allowed(principal, room)
        or (event["kind"] == "group_idle" and not subscription.get("idle"))
        or subscription.get("acl") != _acl(policy, principal)
        or event["group_acl"] != _acl(policy, principal)
    ):
        return False
    try:
        # Public durable source is revalidated at send and reconciliation. No
        # session authorisation, message text, alias or private member transcript.
        sequence = event["source_seq"]
        if type(sequence) is not int or sequence < 1:
            return False
        page = PublicGroups(profile.home).read(room, after=sequence - 1, limit=1)
        return any(
            source["event_id"] == event["source_event_id"]
            and public_notification_kind(source) == event["kind"]
            for source in page["events"]
        )
    except Exception:
        return False


def poll_groups(store, profile, policy):
    """One bounded source page per opted-in room, with frozen admission targets.

    Read source and eligibility before the outbox write lock. Commit cursor and
    event atomically only for the exact generation and previous subscription.
    A second worker/replay cannot expand the captured target or duplicate hints.
    An ACL change resets watermarks conservatively (no retroactive grants).
    """
    import json

    with store.connection() as db:
        registrations = [
            dict(row)
            for row in db.execute(
                "SELECT * FROM registrations WHERE status='active' AND groups_json!='{}'"
            )
        ]
    source = PublicGroups(profile.home)
    for admitted in registrations:
        principal = (admitted["provider"], admitted["user_id"])
        previous = admitted["groups_json"]
        subscription = json.loads(previous)
        cursors = dict(subscription.get("cursors", {}))
        acl = _acl(policy, principal)
        changed = subscription.get("acl") != acl
        deliveries = []
        for room in subscription.get("rooms", ()):
            try:
                after = 0 if changed else cursors.get(room, 0)
                page = source.read(room, after=after)
                if changed or room not in cursors or not policy.room_allowed(principal, room):
                    cursors[room] = page["latest_seq"]
                    continue
                for event in page["events"]:
                    kind = public_notification_kind(event)
                    if kind and (kind != "group_idle" or subscription.get("idle") is True):
                        deliveries.append((room, event, kind))
                cursors[room] = page["cursor"]
            except Exception:
                # A missing/malformed/foreign room cannot establish a baseline.
                # Drop its watermark so restoration never backfills its absence.
                cursors.pop(room, None)
        updated = {**subscription, "cursors": cursors, "acl": acl}
        with store.transaction() as db:
            current = db.execute(
                "SELECT * FROM registrations WHERE installation=?", (admitted["installation"],)
            ).fetchone()
            live = profile.policy()
            if (
                not current
                or current["status"] != "active"
                or current["generation"] != admitted["generation"]
                or current["groups_json"] != previous
                or not live.enabled
                or not live.admitted(principal)
                or _acl(live, principal) != acl
            ):
                continue
            db.execute(
                "UPDATE registrations SET groups_json=? WHERE installation=?",
                (json.dumps(updated), admitted["installation"]),
            )
            now = store.now()
            for room, event, kind in deliveries:
                if not live.room_allowed(principal, room):
                    continue
                # Include installation+generation in dedup: a new registration
                # never inherits another generation's historical event authority.
                dedup = json.dumps(
                    [
                        "group",
                        admitted["installation"],
                        admitted["generation"],
                        room,
                        event["event_id"],
                    ]
                )
                event_id = store._event(db, principal, dedup, kind, now, now + policy.ttl)
                db.execute(
                    "UPDATE events SET room_id=?,source_event_id=?,group_acl=?,source_seq=? WHERE event_id=?",
                    (room, event["event_id"], acl, event["seq"], event_id),
                )
                hint = store.hint(
                    event_id, kind, admitted["generation"], admitted["nonce"], now + policy.ttl
                )
                store._queue(
                    db, admitted["installation"], admitted["generation"], event_id, hint, now
                )
            store._prune(db, live, now)
