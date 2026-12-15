"""Bounded, opt-in reply previews (docs/push-previews.md). Never logged or persisted beyond
the inbox/outbox payload that carries the encrypted hint."""

from __future__ import annotations

import threading
import unicodedata
from collections import OrderedDict

from .config import identifier

MAX_CHARS = 240
# Only a completed reply carries text. Errors, questions and approvals stay activity-only.
KINDS = frozenset({"turn_done"})
CAPABILITY = {"schema": 1, "max_chars": MAX_CHARS, "kinds": sorted(KINDS)}


def bounded(text: object, limit: int = MAX_CHARS) -> str | None:
    """Plain single-line text of at most ``limit`` code points, or None.

    Control/format characters (including bidi overrides) are dropped, whitespace is
    collapsed, and an over-long reply ends with an ellipsis inside the limit.
    """
    if not isinstance(text, str):
        return None
    kept = []
    for char in text:
        category = unicodedata.category(char)
        if char.isspace():
            kept.append(" ")
        elif category[0] != "C":
            kept.append(char)
    flat = " ".join("".join(kept).split())
    if not flat:
        return None
    if len(flat) <= limit:
        return flat
    return flat[: limit - 1].rstrip() + "\u2026"


class PreviewCache:
    """post_llm_call text for the turn's later on_session_end, bounded and memory-only."""

    def __init__(self, capacity: int = 64):
        self.capacity = capacity
        self.lock = threading.Lock()
        self.items: OrderedDict[tuple[str, str], str] = OrderedDict()

    def put(self, session_id: object, turn_id: object, text: object) -> None:
        if not (
            isinstance(session_id, str)
            and isinstance(turn_id, str)
            and identifier(session_id)
            and identifier(turn_id)
        ):
            return
        preview = bounded(text)
        if preview is None:
            return
        key = (session_id, turn_id)
        with self.lock:
            self.items[key] = preview
            self.items.move_to_end(key)
            while len(self.items) > self.capacity:
                self.items.popitem(last=False)

    def take(self, session_id: str, turn_id: str) -> str | None:
        with self.lock:
            return self.items.pop((session_id, turn_id), None)

    def clear(self) -> None:
        with self.lock:
            self.items.clear()
