"""Profile-owned lifecycle observers and restart-safe sender."""

from __future__ import annotations

import contextvars
import json
import logging
import sqlite3
import threading

from .config import Rejected, identifier
from .groups import permitted_group, poll_groups
from .inbox import Inbox
from .preview import KINDS as PREVIEW_KINDS
from .preview import PreviewCache
from .scope import SessionScope
from .store import Store
from .transport import Sender

logger = logging.getLogger(__name__)


class Runtime:
    def __init__(self, profile, sender=None):
        self.profile = profile
        self.store = None
        self.inbox = None
        self.sender = sender or Sender()
        self.stopping = threading.Event()
        # Set by this process's observers when they queue work, so an idle worker
        # wakes at once instead of waiting out its backoff.
        self.wake = threading.Event()
        self.thread = None
        self.previews = PreviewCache()

    def initialise(self):
        self.store = Store(self.profile.database)
        self.inbox = Inbox(self.profile.directory / "inbox.sqlite3")

    def start(self):
        context = contextvars.copy_context()
        self.thread = threading.Thread(
            target=context.run, args=(self.run,), name="mobile-push", daemon=True
        )
        self.thread.start()

    def stop(self):
        self.stopping.set()
        self.wake.set()
        self.previews.clear()
        if self.thread and self.thread is not threading.current_thread():
            self.thread.join(timeout=12)

    # The full idle pass (claim under a write lock, prune, group polling) backs off from
    # 1 s to IDLE_MAX. Between passes a read-only check every IDLE_MIN still finds ready
    # inbox/outbox work written by another process (the dashboard API's registration
    # challenges), and this process's observers wake the worker at once, so urgent work
    # is never delayed by the backoff. Any delivery resets the wait to the floor.
    IDLE_MIN = 1.0
    IDLE_MAX = 8.0

    def notify(self):
        self.wake.set()

    def _ready(self):
        """Read-only: is there inbox or deliverable outbox work right now?"""
        assert self.store is not None and self.inbox is not None
        try:
            if self.inbox.peek():
                return True
            now = self.store.now()
            with self.store.connection() as db:
                return (
                    db.execute(
                        "SELECT 1 FROM outbox WHERE done=0 AND next_at<=? AND lease_until<=? "
                        "LIMIT 1",
                        (now, now),
                    ).fetchone()
                    is not None
                )
        except Exception:
            return True  # unknown: take the full pass rather than risk a delay

    def _idle(self, idle):
        """Wait up to [idle] seconds; True if woken or work became ready."""
        waited = 0.0
        while waited < idle and not self.stopping.is_set():
            step = min(self.IDLE_MIN, idle - waited)
            if self.wake.wait(step):
                return True
            waited += step
            if self._ready():
                return True
        return False

    def run(self):
        idle = self.IDLE_MIN
        while not self.stopping.is_set():
            try:
                worked = self.deliver_one()
            except sqlite3.OperationalError as error:
                # The API's deliberately short lock wait turns a peer's write into "busy"; the
                # dashboard and the gateway each own a worker over the same database, so this is
                # contention, not a failure. Retry on the idle tick without logging.
                # sqlite_errorcode only exists on errors raised by the sqlite3 module itself; a
                # plain OperationalError raised further up the stack has no such attribute, and
                # reading it unguarded would raise AttributeError inside this handler and kill
                # the worker thread for good.
                if getattr(error, "sqlite_errorcode", None) not in {
                    sqlite3.SQLITE_BUSY,
                    sqlite3.SQLITE_LOCKED,
                }:
                    logger.warning("mobile-push worker attempt failed")
                worked = False
            except Exception:
                # Exception text can contain subscription endpoints/keys: do not log it.
                logger.warning("mobile-push worker attempt failed")
                worked = False
            if worked:
                idle = self.IDLE_MIN
                continue
            woken = self._idle(idle)
            self.wake.clear()
            idle = self.IDLE_MIN if woken else min(self.IDLE_MAX, idle * 2)

    def deliver_one(self):
        assert self.store is not None and self.inbox is not None
        policy = self.profile.policy()
        if not policy.enabled or self.stopping.is_set():
            return False
        poll_groups(self.store, self.profile, policy)
        # Move inbox -> outbox before sending any queued hints. Record-then-delete is
        # crash-safe because Store.record deduplicates; inbox and outbox need no shared WAL.
        for _ in range(32):
            incoming = self.inbox.peek()
            if not incoming:
                break
            if incoming["expires_at"] > self.store.now():
                event = json.loads(incoming["payload"])
                event["expires_at"] = incoming["expires_at"]
                if self.profile.durable(event["session_id"]):
                    self.store.record(event, policy)
            self.inbox.remove(incoming["id"])
        if self.inbox.peek():
            return True  # finish queued resolutions before sending any potentially stale input
        job = self.store.claim(policy)
        if not job:
            return False
        # Claim -> send -> conditional commit. The network send happens outside any SQLite
        # write transaction, so a slow push service never blocks revoke/update or the API.
        # Every outcome write below rechecks that this worker still owns the lease and that
        # the registration (generation, endpoint, status) and policy are what was sent to;
        # a revoke or update that landed mid-send therefore always wins.
        with self.store.transaction() as db:
            prepared = self._prepare(db, job)
        if prepared is None:
            return True
        registration, payload = prepared
        try:
            status = self.sender.send(registration, payload, self.profile.policy())
        except Rejected:
            status = 400  # Changed/unsafe DNS is permanent until an explicit update.
        except Exception:
            status = 503
        with self.store.transaction() as db:
            self._commit(db, job, registration, status)
        return True

    def _prepare(self, db, job):
        """Recheck the claim under the write lock; drop it if no longer deliverable."""
        row = db.execute(
            "SELECT * FROM outbox WHERE id=? AND lease_token=? AND done=0",
            (job["id"], job["lease_token"]),
        ).fetchone()
        if not row:
            return None
        registration = db.execute(
            "SELECT * FROM registrations WHERE installation=?", (row["installation"],)
        ).fetchone()
        event = db.execute("SELECT * FROM events WHERE event_id=?", (row["event_id"],)).fetchone()
        policy = self.profile.policy()  # current authz/consent, not the claim's snapshot
        if not self._permitted(registration, event, row, policy):
            db.execute("UPDATE outbox SET done=1,payload='' WHERE id=?", (row["id"],))
            return None
        return dict(registration), row["payload"]

    @staticmethod
    def _same_registration(db, sent):
        current = db.execute(
            "SELECT * FROM registrations WHERE installation=?", (sent["installation"],)
        ).fetchone()
        return (
            current is not None
            and current["generation"] == sent["generation"]
            and current["status"] == sent["status"]
            and current["endpoint"] == sent["endpoint"]
        )

    def _commit(self, db, job, sent, status):
        """Record a send's outcome only if this worker still holds the lease."""
        row = db.execute(
            "SELECT * FROM outbox WHERE id=? AND lease_token=? AND done=0",
            (job["id"], job["lease_token"]),
        ).fetchone()
        if not row:
            # Revoked, renewed, cancelled or reclaimed mid-send: their state stands.
            return
        if status in {404, 410}:
            # The push service says this subscription is gone, but only for the endpoint we
            # sent to: a renewal that landed mid-send keeps its new subscription.
            if self._same_registration(db, sent):
                self.store.revoke_in(db, sent)
            else:
                db.execute(
                    "UPDATE outbox SET lease_token=NULL,lease_until=0 WHERE id=?", (row["id"],)
                )
        elif 200 <= status <= 202 or (400 <= status < 500 and status not in {408, 429}):
            db.execute(
                "UPDATE outbox SET done=1,payload='',lease_token=NULL,lease_until=0 WHERE id=?",
                (row["id"],),
            )
        else:
            delay = min(300, 2 ** row["attempts"])
            db.execute(
                "UPDATE outbox SET lease_token=NULL,lease_until=0,next_at=? WHERE id=?",
                (self.store.now() + delay, row["id"]),
            )

    def _permitted(self, registration, event, job, policy):
        assert self.store is not None
        if (
            self.stopping.is_set()
            or not policy.enabled
            or not registration
            or not event
            or event["cancelled"]
        ):
            return False
        if (
            registration["generation"] != job["generation"]
            or event["expires_at"] <= self.store.now()
        ):
            return False
        principal = (registration["provider"], registration["user_id"])
        if not policy.admitted(principal):
            return False
        scope = SessionScope.from_registration(registration)
        if event["kind"] == "challenge":
            return registration["status"] == "pending" and scope.ready(
                principal, policy, self.profile.durable
            )
        if event["room_id"]:
            return permitted_group(registration, event, policy, self.profile)
        return (
            registration["status"] == "active"
            and event["kind"] in json.loads(registration["kinds_json"])
            and scope.allows(principal, event["session_id"], policy)
            and self.profile.durable(event["session_id"])
        )

    def _record(self, event):
        if self.stopping.is_set():
            return
        assert self.store is not None and self.inbox is not None
        try:
            policy = self.profile.policy()
            if policy.enabled and self.profile.durable(event["session_id"]):
                targets = self.store.targets(event, policy)
                event = {**event, "registration_generations": targets}
                if "preview" in event and not self.store.wants_previews(targets):
                    # Nobody captured here opted in: the text never reaches inbox/outbox.
                    event.pop("preview")
                # Even an empty delivery target map must retain resolution/turn
                # cancellation, independently of subscriptions to those kinds.
                try:
                    # Preserve order behind any events already queued during a network send.
                    if self.inbox.peek():
                        self._queue_inbox(event, policy)
                    else:
                        self.store.record(event, policy)
                except sqlite3.OperationalError as error:
                    # Same trap as Runtime.run: only sqlite3's own errors carry
                    # sqlite_errorcode, so read it defensively — an AttributeError here
                    # would escape the observer hook that calls us.
                    if getattr(error, "sqlite_errorcode", None) not in {
                        sqlite3.SQLITE_BUSY,
                        sqlite3.SQLITE_LOCKED,
                    }:
                        raise
                    self._queue_inbox(event, policy)
                self.notify()
        except (OSError, ValueError, sqlite3.Error):
            logger.warning("mobile-push observer enqueue unavailable")

    def _queue_inbox(self, event, policy):
        assert self.store is not None and self.inbox is not None
        # Drain/send may narrow this observer-time decision, never add targets after
        # a later consent or ACL grant. Preserve an already captured (even empty) map.
        captured = (
            event
            if "registration_generations" in event
            else {**event, "registration_generations": self.store.targets(event, policy)}
        )
        self.inbox.put(captured, policy)

    def session_end(self, **kwargs):
        # Ignore incomplete legacy hooks: no turn IDs/outcome flags means no safe dedup/outcome.
        if not all(identifier(kwargs.get(key)) for key in ("session_id", "turn_id")):
            return
        sid, turn = kwargs["session_id"], kwargs["turn_id"]
        # Always consume the cached text, even for a turn that emits nothing.
        text = self.previews.take(sid, turn)
        if not all(
            isinstance(kwargs.get(key), bool) for key in ("completed", "failed", "interrupted")
        ):
            return
        if kwargs["interrupted"] or not isinstance(kwargs.get("turn_exit_reason"), str):
            return
        kind = "turn_error" if kwargs["failed"] else "turn_done" if kwargs["completed"] else None
        if kind:
            event = {
                "kind": kind,
                "session_id": sid,
                "turn_id": turn,
                # One dedup key for interactive replies and scheduled/background turns.
                "dedup": json.dumps([kind, sid, turn], separators=(",", ":")),
            }
            if text is not None and kind in PREVIEW_KINDS:
                event["preview"] = text
            self._record(event)

    def post_llm_call(self, **kwargs):
        """Caches the bounded reply text for this turn's on_session_end; memory only."""
        if self.stopping.is_set() or self.store is None:
            return
        try:
            if not self.store.any_previews():
                return
        except sqlite3.Error:
            return
        self.previews.put(
            kwargs.get("session_id"), kwargs.get("turn_id"), kwargs.get("assistant_response")
        )

    def human_input(self, resolved=False, **kwargs):
        if (
            kwargs.get("kind") not in {"approval", "clarify", "sudo"}
            or not identifier(kwargs.get("session_id"))
            or not identifier(kwargs.get("request_id"))
        ):
            return
        kind = "input_resolved" if resolved else "input"
        sid, request = kwargs["session_id"], kwargs["request_id"]
        # Observer request_id is not the surface's RPC approval ID. No answers/commands retained.
        self._record(
            {
                "kind": kind,
                "session_id": sid,
                "request_id": request,
                "dedup": json.dumps([kind, sid, request], separators=(",", ":")),
            }
        )

    def human_resolved(self, **kwargs):
        self.human_input(resolved=True, **kwargs)
