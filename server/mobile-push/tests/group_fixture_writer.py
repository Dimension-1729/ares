"""Isolated fixture writer: only public core persistence/hosted-room APIs.

No gateways, inference, private imports or changes to the core checkout. A core
fixture is not evidence of live encrypted transport or physical Android delivery.
"""

import json
import sys
from pathlib import Path

from gateway import hosted_rooms
from persistence_assembly import open_persistence, profile_scope

home = Path(sys.argv[1])
operation = json.loads(sys.argv[2])
with open_persistence(profile_scope(home=home), eager=True) as store:
    if operation["op"] == "create":
        hosted_rooms.create_room(
            store,
            placement="profile",
            room_id="room-a",
            name="Fixture room",
            members=[{"member_id": "m1", "profile": "p1"}],
            authority_gateway_id="gw",
        )
    else:
        kind = operation.get("kind", "message.member")
        actor = (
            {"kind": "gateway", "id": "gw"}
            if kind == "turn.settled"
            else {"kind": "member", "id": "m1"}
        )
        hosted_rooms.append_event(
            store,
            placement="profile",
            room_id="room-a",
            event_id=operation["id"],
            kind=kind,
            actor=actor,
            payload=operation.get("payload", {"text": "The idle timeout is fixed."}),
            authority_gateway_id="gw",
            authority_epoch=1,
        )
print("public native fixture committed")
