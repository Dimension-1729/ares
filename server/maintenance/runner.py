#!/usr/bin/env python3
"""Pinned, owner-authorised SSH maintenance; never an in-band Core plugin.

Incremental successor over a verified 750 checkout carrying the authenticated
564 overlay (9133acad...). Never moves Git HEAD, never clears dirty bits, never
weakens baseline/consumer/busy/lock/ownership guards, and restores the exact
564 overlay on rollback.
"""

import base64
import contextlib
import datetime
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import time
import types
import uuid
import zlib

from lifecycle import Lifecycle, PROCESS_PROBE

PAYLOAD_B64 = None
PAYLOAD_SHA256 = None
OPERATOR_READINESS_B64 = None
OPERATOR_READINESS_SHA256 = None
_SELF_SKELETON_B64 = None
CHECKOUT_BASE = "750c82d8c6ea29fe0d431cd71d4baef86692eb64"
BASE = CHECKOUT_BASE
FILE_BASELINE_SOURCE = "564bda68b45727d59f9aff3aab05787b59f43994"
PRIOR_SOURCE = FILE_BASELINE_SOURCE
PRIOR_PAYLOAD_SHA256 = "9133acad2d22a08d6eb438c6b4e4ce87fdc3e5d3548d9c1cffb70054791b0a1c"
SOURCE = "3a0d5eb2fa38d55e7b341db5ced5bc5515151a7e"

PRIOR_ALLOWED = frozenset(
    (
        "gateway/hosted_room_discussion.py",
        "gateway/hosted_rooms.py",
        "gateway/kanban_watchers_notifier.py",
        "gateway/room_work/__init__.py",
        "gateway/room_work/admission.py",
        "gateway/room_work/context.py",
        "gateway/room_work/notifications.py",
        "gateway/room_work/policy.py",
        "gateway/session_group_controls.py",
        "gateway/session_hosted_service.py",
        "gateway/session_ingress.py",
        "hermes_cli/kanban_db.py",
        "hermes_cli/kanban_db_graph.py",
        "hermes_cli/kanban_db_notify.py",
        "session_rules/hosted_rooms.py",
        "tools/kanban_tools.py",
        "tui_gateway/hosted_room_service.py",
    )
)
DELTA_ALLOWED = frozenset(
    (
        "gateway/hosted_room_context.py",
        "gateway/hosted_room_kanban_workers.py",
        "gateway/hosted_room_observation.py",
        "gateway/hosted_rooms.py",
        "gateway/session_authority.py",
        "gateway/session_controls.py",
        "gateway/session_group_controls.py",
        "gateway/session_hosted_rpc.py",
        "gateway/session_kanban.py",
        "hermes_cli/kanban_db.py",
        "hermes_cli/kanban_source_provenance.py",
        "plugins/kanban/dashboard/attachment_stream.py",
        "plugins/kanban/dashboard/plugin_api.py",
        "session_rules/hosted_rooms.py",
        "tools/kanban_tools.py",
        "tui_gateway/contracts/groups_bot_relay.py",
        "tui_gateway/hosted_room_driver.py",
        "tui_gateway/hosted_room_service.py",
    )
)
ALLOWED = PRIOR_ALLOWED | DELTA_ALLOWED
ALLOWED_NEW_DIRS = frozenset()
OPERATIONS = frozenset(
    (
        "inspect",
        "stage",
        "stageWithVoice",
        "apply",
        "activate",
        "rollback",
        "activateRollback",
        "restoreVoice",
        "reconcileVoice",
        "renew",
        "receipt",
        "queueWhenIdle",
        "queueWhenIdleWithVoice",
        "cancelQueue",
    )
)
QUEUE_TTL_SECONDS = 7 * 86400
QUEUE_STATES = frozenset(
    ("queued", "running", "done", "failed", "expired", "cancelled")
)
ROOT_BUSY_REASONS = frozenset(
    (
        "root_busy",
        "backend_busy",
        "root_active_work_unknown",
        "root_active_agents_unknown",
    )
)
TRANSIENT_QUEUE_REASONS = frozenset(
    (
        "root_busy",
        "backend_busy",
        "busy",
        "unknown_work",
        "maintenance_busy",
        "runtime_lock_busy",
        "root_active_work_unknown",
        "root_active_agents_unknown",
        "root_status_stale",
    )
)
# Hermes restarting: draining for a restart, between processes, or relaunched
# under a new pid. A queued update waits for it to be back and idle; nothing
# runs until a tick finds no reason at all.
TRANSIENT_RESTART_QUEUE_REASONS = frozenset(
    (
        "root_not_running",
        "root_gateway_missing",
        "root_pid_unknown",
        "root_birth_unknown",
        "native_cli_process_mismatch",
    )
)
TRANSIENT_QUEUE_REASONS = TRANSIENT_QUEUE_REASONS | TRANSIENT_RESTART_QUEUE_REASONS
TRANSIENT_VOICE_QUEUE_REASONS = frozenset(
    (
        "voice_busy",
        "voice_active_work_unknown",
        "voice_active_agents_unknown",
        "voice_status_stale",
    )
)
HEX64_RE = re.compile(r"^[0-9a-f]{64}$")
REASON_RE = re.compile(r"^[a-z0-9_]{1,64}$")
_OPERATOR_READINESS_CACHE = None


def _iso_utc(epoch):
    return datetime.datetime.fromtimestamp(
        int(epoch), tz=datetime.timezone.utc
    ).strftime("%Y-%m-%dT%H:%M:%SZ")


def _safe_reason(value, default="operation_unknown"):
    if isinstance(value, str) and REASON_RE.fullmatch(value):
        return value
    return default


def _self_source_bytes():
    if isinstance(_SELF_SKELETON_B64, str):
        skeleton = zlib.decompress(base64.b64decode(_SELF_SKELETON_B64)).decode()
        text = (
            skeleton.replace(
                "PAYLOAD_" + "B64 = None", "PAYLOAD_B64 = " + repr(PAYLOAD_B64), 1
            )
            .replace(
                "PAYLOAD_" + "SHA256 = None",
                "PAYLOAD_SHA256 = " + repr(PAYLOAD_SHA256),
                1,
            )
            .replace(
                "OPERATOR_READINESS_" + "B64 = None",
                "OPERATOR_READINESS_B64 = " + repr(OPERATOR_READINESS_B64),
                1,
            )
            .replace(
                "OPERATOR_READINESS_" + "SHA256 = None",
                "OPERATOR_READINESS_SHA256 = " + repr(OPERATOR_READINESS_SHA256),
                1,
            )
            .replace(
                "_SELF_SKELETON_" + "B64 = None",
                "_SELF_SKELETON_B64 = " + repr(_SELF_SKELETON_B64),
                1,
            )
        )
        return text.encode()
    if "__file__" in globals() and __file__ and __file__ not in ("<stdin>", "-"):
        return read(Path(__file__).resolve())
    raise Refused("unbuilt_runner")


def _queue_public_summary(rec, *, linked_receipt=None):
    state = rec.get("state")
    outcome = None
    if state in ("failed", "expired", "cancelled"):
        outcome = rec.get("outcome_reason") or state
    elif state == "done":
        outcome = "done"
    summary = {
        "action": rec.get("action"),
        "linked_action": rec.get("linked_action") or rec.get("action"),
        "state": state,
        "voice": bool((rec.get("consent") or {}).get("voice")),
        "auto_rollback": bool((rec.get("consent") or {}).get("auto_rollback", True)),
        "created_at": rec.get("created_at"),
        "expires_at": rec.get("expires_at"),
        "last_check_at": rec.get("last_check_at"),
        "last_waiting_reason": rec.get("last_waiting_reason"),
        "outcome": outcome,
    }
    if isinstance(linked_receipt, dict):
        if isinstance(linked_receipt.get("state"), str):
            summary["linked_state"] = linked_receipt["state"]
        if type(linked_receipt.get("pid")) is int:
            summary["linked_pid"] = linked_receipt["pid"]
        if isinstance(linked_receipt.get("active_source"), str):
            summary["linked_active_source"] = linked_receipt["active_source"]
        voice = linked_receipt.get("voice")
        if isinstance(voice, dict):
            summary["linked_voice"] = {
                "profile": voice.get("profile"),
                "was_running": voice.get("was_running"),
                "state": voice.get("state"),
                "restored_pid": voice.get("restored_pid"),
                "restored_birth": voice.get("restored_birth"),
                "restored_uid": voice.get("restored_uid"),
                "restored_source": voice.get("restored_source"),
            }
    return summary


class Refused(Exception):
    pass


def require(test, reason):
    if not test:
        raise Refused(reason)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode()


def _is_hex64(value):
    return isinstance(value, str) and bool(HEX64_RE.fullmatch(value))


def _is_canonical_uuid(value):
    if not isinstance(value, str):
        return False
    try:
        return str(uuid.UUID(value)) == value
    except ValueError:
        return False


def owned(path, *, directory=False):
    path = Path(path)
    require(path.is_absolute(), "unowned_path")
    for item in [*reversed(path.parents), path]:
        st = item.lstat()
        require(not stat.S_ISLNK(st.st_mode), "symlink")
        require(st.st_uid in (0, os.getuid()), "unowned_path")
    st = path.lstat()
    require(st.st_uid == os.getuid() and not st.st_mode & 0o022, "unowned_path")
    require(
        stat.S_ISDIR(st.st_mode) if directory else stat.S_ISREG(st.st_mode),
        "wrong_file_type",
    )
    if not directory:
        require(st.st_nlink == 1, "linked_file")
    return st


def read(path):
    before = owned(path)
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        current = os.fstat(fd)
        require(
            (current.st_dev, current.st_ino) == (before.st_dev, before.st_ino),
            "path_changed",
        )
        with os.fdopen(fd, "rb", closefd=False) as stream:
            return stream.read(8 * 1024 * 1024)
    finally:
        os.close(fd)


def write_new(path, data, mode=0o600):
    owned(path.parent, directory=True)
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, mode)
    try:
        with os.fdopen(fd, "wb", closefd=False) as stream:
            stream.write(data)
            stream.flush()
            os.fsync(fd)
    finally:
        os.close(fd)


def replace(path, data, mode=0o600):
    temporary = path.with_name(path.name + ".ares-" + str(uuid.uuid4()))
    write_new(temporary, data, mode)
    os.replace(temporary, path)
    fd = os.open(path.parent, os.O_RDONLY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def command(argv, *, cwd=None, strip=True):
    result = subprocess.run(
        argv,
        cwd=cwd,
        stdin=subprocess.DEVNULL,
        env=dict(os.environ, GIT_OPTIONAL_LOCKS="0"),
        capture_output=True,
        timeout=100,
    )
    require(
        result.returncode == 0 and len(result.stdout) < 1024 * 1024, "command_refused"
    )
    text = result.stdout.decode()
    return text.strip() if strip else text


def payload():
    encoded = PAYLOAD_B64
    if not isinstance(encoded, str):
        raise Refused("unbuilt_runner")
    data = zlib.decompress(base64.b64decode(encoded))
    require(digest(data) == PAYLOAD_SHA256, "payload_digest")
    value = json.loads(data)
    require(
        isinstance(value, dict)
        and value.get("schema") == 2
        and value.get("base") == CHECKOUT_BASE
        and value.get("checkout_base") == CHECKOUT_BASE
        and value.get("file_baseline_source") == FILE_BASELINE_SOURCE
        and value.get("source") == SOURCE,
        "payload_source",
    )
    prior = value.get("prior_overlay")
    require(
        isinstance(prior, dict)
        and prior.get("checkout_base") == CHECKOUT_BASE
        and prior.get("source") == PRIOR_SOURCE
        and prior.get("payload_sha256") == PRIOR_PAYLOAD_SHA256
        and isinstance(prior.get("files"), dict)
        and set(prior["files"]) == PRIOR_ALLOWED,
        "payload_prior_overlay",
    )
    for meta in prior["files"].values():
        require(
            isinstance(meta, dict)
            and _is_hex64(meta.get("expected"))
            and (meta.get("checkout_old") is None or _is_hex64(meta.get("checkout_old")))
            and meta.get("checkout_old") != meta.get("expected"),
            "payload_prior_overlay",
        )
    require(
        isinstance(value.get("files"), dict) and set(value["files"]) == DELTA_ALLOWED,
        "payload_paths",
    )
    require(set(prior["files"]) | set(value["files"]) == ALLOWED, "payload_paths")
    for name, entry in value["files"].items():
        require(
            isinstance(entry, dict)
            and _is_hex64(entry.get("new"))
            and (entry.get("old") is None or _is_hex64(entry.get("old")))
            and entry.get("old") != entry.get("new"),
            "payload_digest",
        )
        if name in prior["files"]:
            require(
                entry["old"] == prior["files"][name]["expected"],
                "payload_prior_overlay",
            )
        require(
            digest(base64.b64decode(entry["bytes"], validate=True)) == entry["new"],
            "payload_digest",
        )
    return value


def lifecycle(home, core):
    return Lifecycle(
        home,
        core,
        read=read,
        require=require,
        command=command,
        owned=owned,
        digest=digest,
    )


def _load_operator_readiness():
    """Load the frozen operator_readiness module from pinned embedded bytes."""
    global _OPERATOR_READINESS_CACHE
    if _OPERATOR_READINESS_CACHE is not None:
        return _OPERATOR_READINESS_CACHE
    if isinstance(OPERATOR_READINESS_B64, str):
        raw = zlib.decompress(base64.b64decode(OPERATOR_READINESS_B64))
        require(digest(raw) == OPERATOR_READINESS_SHA256, "operator_readiness_digest")
        source_name = "<embedded:operator_readiness>"
    else:
        path = Path(__file__).with_name("operator_readiness.py")
        raw = read(path)
        source_name = str(path)
    mod = types.ModuleType("_ares_embedded_operator_readiness")
    mod.__file__ = source_name
    exec(compile(raw.decode(), source_name, "exec"), mod.__dict__)
    current_runner = types.SimpleNamespace(
        BASE=BASE,
        Lifecycle=Lifecycle,
        PROCESS_PROBE=PROCESS_PROBE,
        Refused=Refused,
        command=command,
        digest=digest,
        lifecycle=lifecycle,
        owned=owned,
        read=read,
        require=require,
    )

    def _embedded_runner_loader(_runner_path=None):
        return current_runner, PROCESS_PROBE, "<embedded>", PAYLOAD_SHA256

    mod._load_runner_module = _embedded_runner_loader
    _OPERATOR_READINESS_CACHE = mod
    return mod


class Maintenance:
    def __init__(self, home, release, lifecycle_factory=lifecycle, *, clock=time.time):
        self.home = Path(home)
        self.core = self.home / "hermes-agent"
        owned(self.home, directory=True)
        owned(self.core, directory=True)
        self.release, self.factory = release, lifecycle_factory
        self._clock = clock
        self.store = self.home / ".ares-maintenance"
        self.queue_dir = self.store / "queue"
        self.queue_path = self.queue_dir / "queue.json"
        self.queue_runner_path = self.queue_dir / "runner.py"
        self.queue_lock_path = self.queue_dir / "queue.lock"

    def _read_queue_record(self):
        require(
            self.queue_dir.exists() or self.queue_dir.is_symlink(), "missing_queue"
        )
        owned(self.queue_dir, directory=True)
        require(
            self.queue_path.exists() or self.queue_path.is_symlink(), "missing_queue"
        )
        try:
            rec = json.loads(read(self.queue_path))
        except (ValueError, UnicodeError):
            raise Refused("invalid_queue_record") from None
        require(
            isinstance(rec, dict)
            and rec.get("schema") == 1
            and _is_canonical_uuid(rec.get("action"))
            and rec.get("state") in QUEUE_STATES
            and isinstance(rec.get("consent"), dict)
            and isinstance(rec["consent"].get("voice"), bool)
            and isinstance(rec["consent"].get("auto_rollback"), bool)
            and _is_hex64(rec.get("runner_sha256"))
            and _is_hex64(rec.get("payload_sha256"))
            and type(rec.get("created_epoch")) is int
            and type(rec.get("expires_epoch")) is int
            and rec["expires_epoch"] > rec["created_epoch"],
            "invalid_queue_record",
        )
        return rec

    def _read_queue_record_readonly(self):
        if not self.store.exists() and not self.store.is_symlink():
            return None
        owned(self.store, directory=True)
        if not self.queue_dir.exists() and not self.queue_dir.is_symlink():
            return None
        owned(self.queue_dir, directory=True)
        if not self.queue_path.exists() and not self.queue_path.is_symlink():
            return None
        return self._read_queue_record()

    def _read_action_receipt_readonly(self, action):
        if not _is_canonical_uuid(action):
            return None
        action_dir = self.store / action
        if not action_dir.exists() and not action_dir.is_symlink():
            return None
        owned(action_dir, directory=True)
        receipt_path = action_dir / "receipt.json"
        if not receipt_path.exists() and not receipt_path.is_symlink():
            return None
        try:
            rec = json.loads(read(receipt_path))
        except (ValueError, UnicodeError):
            return None
        return rec if isinstance(rec, dict) else None

    def _write_queue_record(self, rec):
        if self.queue_path.exists() or self.queue_path.is_symlink():
            owned(self.queue_path)
            replace(self.queue_path, canonical(rec), 0o600)
        else:
            write_new(self.queue_path, canonical(rec), 0o600)

    def verify_prior_receipt(
        self, host, *, current_action=None, expected_prior_action=None
    ):
        require(
            self.store.exists() or self.store.is_symlink(), "missing_prior_receipt"
        )
        owned(self.store, directory=True)
        core_st = owned(self.core, directory=True)
        current_supervisor = host.identity()
        prior_files = self.release["prior_overlay"]["files"]
        matched = []
        for entry in sorted(self.store.iterdir(), key=lambda p: p.name):
            if entry.name == "maintenance.lock":
                owned(entry)
                continue
            if entry.name == "queue":
                owned(entry, directory=True)
                continue
            owned(entry, directory=True)
            require(_is_canonical_uuid(entry.name), "invalid_prior_receipt")
            if entry.name == current_action:
                continue
            receipt_path = entry / "receipt.json"
            require(
                receipt_path.exists() or receipt_path.is_symlink(),
                "invalid_prior_receipt",
            )
            try:
                rec = json.loads(read(receipt_path))
            except (ValueError, UnicodeError):
                raise Refused("invalid_prior_receipt") from None
            require(
                isinstance(rec, dict)
                and rec.get("schema") == 1
                and rec.get("action") == entry.name,
                "invalid_prior_receipt",
            )
            state = rec.get("state")
            if state == "rolled_back_running":
                # Historical completed rollback to 750; does not prove active 564.
                continue
            if (
                state == "cancelled_voice_restored"
                and isinstance(rec.get("voice"), dict)
                and rec["voice"].get("state") == "restored"
                and rec.get("active_source") == FILE_BASELINE_SOURCE
            ):
                # Historical cancelled no-op action with verified Voice restore.
                continue
            require(state == "activated_awaiting_feature", "unfinished_prior_action")
            rec_binding = rec.get("binding")
            require(
                rec.get("source") == PRIOR_SOURCE
                and rec.get("payload") == PRIOR_PAYLOAD_SHA256
                and rec.get("active_source") == PRIOR_SOURCE
                and isinstance(rec_binding, dict)
                and rec_binding.get("uid") == os.getuid()
                and rec_binding.get("home") == str(self.home)
                and rec_binding.get("core") == str(self.core)
                and rec_binding.get("device") == core_st.st_dev
                and rec_binding.get("inode") == core_st.st_ino
                and rec_binding.get("base") == CHECKOUT_BASE
                and rec_binding.get("source") == PRIOR_SOURCE
                and rec_binding.get("payload") == PRIOR_PAYLOAD_SHA256
                and rec_binding.get("supervisor") == current_supervisor,
                "invalid_prior_receipt",
            )
            manifest_path = entry / "manifest.json"
            require(
                manifest_path.exists() or manifest_path.is_symlink(),
                "invalid_prior_receipt",
            )
            manifest_bytes = read(manifest_path)
            require(
                digest(manifest_bytes) == PRIOR_PAYLOAD_SHA256,
                "invalid_prior_receipt",
            )
            try:
                prior_manifest = json.loads(manifest_bytes)
            except (ValueError, UnicodeError):
                raise Refused("invalid_prior_receipt") from None
            require(
                isinstance(prior_manifest, dict)
                and prior_manifest.get("schema") == 1
                and prior_manifest.get("base") == CHECKOUT_BASE
                and prior_manifest.get("source") == PRIOR_SOURCE
                and isinstance(prior_manifest.get("files"), dict)
                and set(prior_manifest["files"]) == PRIOR_ALLOWED,
                "invalid_prior_receipt",
            )
            for name, meta in prior_files.items():
                prior_entry = prior_manifest["files"][name]
                require(
                    isinstance(prior_entry, dict)
                    and prior_entry.get("old") == meta["checkout_old"]
                    and prior_entry.get("new") == meta["expected"],
                    "invalid_prior_receipt",
                )
            matched.append(entry.name)
        require(len(matched) > 0, "missing_prior_receipt")
        require(len(matched) == 1, "ambiguous_prior_receipt")
        if expected_prior_action is not None:
            require(matched[0] == expected_prior_action, "prior_receipt_changed")
        return matched[0]

    def baseline(self, host, *, current_action=None, expected_prior_action=None):
        owned(self.core / ".git", directory=True)
        require(
            command(
                ["/usr/bin/git", "-c", "core.fsmonitor=false", "rev-parse", "HEAD"],
                cwd=self.core,
            )
            == CHECKOUT_BASE,
            "unsupported_baseline",
        )
        prior_action = self.verify_prior_receipt(
            host,
            current_action=current_action,
            expected_prior_action=expected_prior_action,
        )
        dirty = command(
            [
                "/usr/bin/git",
                "-c",
                "core.fsmonitor=false",
                "status",
                "--porcelain",
                "-z",
                "--untracked-files=all",
                "--",
                *sorted(ALLOWED),
            ],
            cwd=self.core,
            strip=False,
        )
        observed = {}
        if dirty:
            require(dirty.endswith("\0"), "target_conflict")
            for record in dirty[:-1].split("\0"):
                require(len(record) >= 4 and record[2] == " ", "target_conflict")
                status_xy, rel_path = record[:2], record[3:]
                require(
                    rel_path in ALLOWED and rel_path not in observed,
                    "target_conflict",
                )
                observed[rel_path] = status_xy
        expected_status = {
            name: ("??" if meta["checkout_old"] is None else " M")
            for name, meta in self.release["prior_overlay"]["files"].items()
        }
        require(observed == expected_status, "target_conflict")
        self.hashes("old")
        return prior_action

    def _check_file(self, name, expected):
        path = self.core / name
        ancestor = path.parent
        while not ancestor.exists() and not ancestor.is_symlink():
            ancestor = ancestor.parent
        owned(ancestor, directory=True)
        if expected is None:
            require(not path.exists() and not path.is_symlink(), "target_conflict")
        else:
            require(digest(read(path)) == expected, "target_conflict")

    def hashes(self, revision):
        # Always verify ALL 12 unchanged prior-overlay preconditions plus all
        # delta targets (23-path union) before stage, before/after stop, before/
        # after apply, before/after activate, and before/after rollback.
        for name, meta in self.release["prior_overlay"]["files"].items():
            if name not in self.release["files"]:
                self._check_file(name, meta["expected"])
        for name, entry in self.release["files"].items():
            self._check_file(name, entry[revision])

    def protected_state(self):
        # Hash only; never copy credentials, settings, history or profiles into
        # the payload/backups. A native CLI migration or a concurrent owner edit
        # must not be silently accepted as preservation.
        homes = [self.home]
        profiles = self.home / "profiles"
        if profiles.exists() or profiles.is_symlink():
            owned(profiles, directory=True)
            for profile in profiles.iterdir():
                if profile.is_dir() or profile.is_symlink():
                    owned(profile, directory=True)
                    homes.append(profile)
        values = {}
        for home in homes:
            for name in ("config.yaml", ".env", "profile.yaml", "SOUL.md"):
                path = home / name
                relative = str(path.relative_to(self.home))
                values[relative] = (
                    digest(read(path)) if path.exists() or path.is_symlink() else None
                )
        return values

    def preserved(self, value):
        require(self.protected_state() == value["protected"], "protected_state_changed")

    def binding(self, host):
        st = owned(self.core, directory=True)
        return {
            "uid": os.getuid(),
            "core": str(self.core),
            "home": str(self.home),
            "device": st.st_dev,
            "inode": st.st_ino,
            "supervisor": host.identity(),
            "payload": PAYLOAD_SHA256,
            "source": SOURCE,
            "base": CHECKOUT_BASE,
            "checkout_base": CHECKOUT_BASE,
            "file_baseline_source": FILE_BASELINE_SOURCE,
            "prior_source": PRIOR_SOURCE,
            "prior_payload": PRIOR_PAYLOAD_SHA256,
        }

    @contextlib.contextmanager
    def stopped_lock(self, host):
        host.stopped()
        path = self.home / "gateway.lock"
        if path.exists() or path.is_symlink():
            owned(path)
        fd = os.open(path, os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW, 0o600)
        owned(path)
        try:
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                raise Refused("runtime_lock_busy") from None
            before = os.fstat(fd)
            require(
                (before.st_dev, before.st_ino)
                == (path.stat().st_dev, path.stat().st_ino),
                "path_changed",
            )
            host.stopped()
            yield
        finally:
            os.close(fd)

    def _inspect_readiness(self, host):
        op_mod = _load_operator_readiness()
        plan = op_mod.check_operator_readiness(
            self.home,
            core=self.core,
            allow_standalone_profile="voice",
            lifecycle_factory=lambda _home, _core: host,
            check_cli_plan=True,
        )
        reasons = list(plan.get("reasons") or [])
        root_gw = plan.get("root", {}).get("gateway", {})
        root_pid = root_gw.get("pid") if type(root_gw.get("pid")) is int else None
        root_idle = root_gw.get("idle") is True
        voice = plan.get("voice") or {}
        voice_live = voice.get("live") is True
        voice_idle = False
        voice_plan = None
        provenance_ok = False
        voice_busy_only_provenance_ok = False
        if voice_live:
            voice_home_str = str(self.home / "profiles" / "voice")
            provenance_ok = (
                voice.get("home") == voice_home_str
                and voice.get("uid") == os.getuid()
                and type(voice.get("pid")) is int
                and voice["pid"] > 1
                and type(voice.get("birth")) is int
                and voice.get("native_owned") is True
                and voice.get("source_matches") is True
                and voice.get("gateway_cmdline_matches") is True
                and voice.get("profile_cmdline_matches") is True
            )
            if voice.get("verified") is not True and "voice_busy" not in reasons:
                reasons.append("voice_unverified")
            if voice.get("home") != voice_home_str:
                reasons.append("voice_home_mismatch")
            if voice.get("uid") != os.getuid():
                reasons.append("voice_uid_mismatch")
            if voice.get("state_present") is not True:
                reasons.append("voice_state_missing")
            else:
                if voice.get("state") != "running":
                    reasons.append("voice_not_running")
                if voice.get("fresh") is not True:
                    reasons.append("voice_status_stale")
                if voice.get("code_sha") != CHECKOUT_BASE:
                    reasons.append("voice_source_mismatch")
                v_agents = voice.get("active_agents")
                v_work = voice.get("active_work_count")
                if type(v_agents) is not int or v_agents < 0:
                    reasons.append("voice_active_agents_unknown")
                elif v_agents > 0:
                    reasons.append("voice_busy")
                if type(v_work) is not int or v_work < 0:
                    reasons.append("voice_active_work_unknown")
                elif v_work > 0:
                    reasons.append("voice_busy")
                voice_idle = (
                    type(v_agents) is int
                    and v_agents == 0
                    and type(v_work) is int
                    and v_work == 0
                    and voice.get("fresh") is True
                    and voice.get("state") == "running"
                    and voice.get("code_sha") == CHECKOUT_BASE
                )
            if provenance_ok:
                try:
                    voice_plan = host.voice_cli_plan(
                        stopping=True,
                        expected_pid=voice["pid"],
                        expected_birth=voice["birth"],
                    )
                except Refused as err:
                    reasons.append(str(err))
                except Exception:
                    reasons.append("voice_cli_scope_unknown")
            else:
                reasons.append("voice_cli_scope_unknown")
            profiles_info = plan.get("profiles") or {}
            if (
                "voice_busy" in reasons
                and provenance_ok
                and voice_plan is not None
                and profiles_info.get("unaccounted_others_count") == 1
                and profiles_info.get("unknown_or_foreign_count") == 2
            ):
                # operator_readiness marks a busy Voice as unverified, which adds
                # 'other_gateway_running' for that single Voice process only.
                voice_busy_only_provenance_ok = True
        deduped = sorted(
            {r for r in reasons if isinstance(r, str) and REASON_RE.fullmatch(r)}
        )
        if voice_busy_only_provenance_ok:
            deduped = [r for r in deduped if r != "other_gateway_running"]
        busy_only = {"root_busy", "backend_busy", "voice_busy"}
        voice_proven_idle = (
            voice_live
            and voice_idle
            and provenance_ok
            and voice_plan is not None
        )
        only_root_busy = bool(deduped) and set(deduped) <= ROOT_BUSY_REASONS
        if not deduped:
            if voice_live:
                cooperation = "available"
                eligible = True
            else:
                cooperation = "not_needed"
                eligible = False
            queue_eligible = False
            voice_queue_eligible = False
        elif set(deduped) <= busy_only:
            cooperation = "busy"
            eligible = False
            if not voice_live:
                queue_eligible = only_root_busy
                voice_queue_eligible = False
            else:
                voice_queue_eligible = only_root_busy and voice_proven_idle
                queue_eligible = voice_queue_eligible
        elif only_root_busy:
            cooperation = "busy"
            eligible = False
            if not voice_live:
                queue_eligible = True
                voice_queue_eligible = False
            else:
                voice_queue_eligible = voice_proven_idle
                queue_eligible = voice_queue_eligible
        else:
            cooperation = "unsupported"
            eligible = False
            queue_eligible = False
            voice_queue_eligible = False
        return {
            "voice_cooperation": cooperation,
            "voice_eligible": eligible,
            "voice_queue_eligible": voice_queue_eligible,
            "queue_eligible": queue_eligible,
            "voice_proven_idle": voice_proven_idle,
            "voice_running": voice_live,
            "voice_idle": voice_idle,
            "root_idle": root_idle,
            "root_pid": root_pid,
            "voice": voice,
            "voice_cli_plan": voice_plan,
            "reasons": deduped,
            "op_mod": op_mod,
        }

    def run(self, operation, action):
        require(
            operation in OPERATIONS and _is_canonical_uuid(action),
            "invalid_action",
        )
        if operation == "receipt":
            action_receipt_path = self.store / action / "receipt.json"
            queue_rec = self._read_queue_record_readonly()
            matching_queue = (
                queue_rec
                if queue_rec is not None
                and (
                    queue_rec.get("action") == action
                    or queue_rec.get("linked_action") == action
                )
                else None
            )
            if action_receipt_path.exists() or action_receipt_path.is_symlink():
                rec = json.loads(read(action_receipt_path))
                if matching_queue is not None:
                    rec = {
                        **rec,
                        "queue": _queue_public_summary(
                            matching_queue, linked_receipt=rec
                        ),
                    }
                return rec
            if matching_queue is not None:
                q_state = matching_queue.get("state")
                state_map = {
                    "queued": "queued",
                    "running": "queue_running",
                    "done": "queue_done",
                    "failed": "queue_failed",
                    "expired": "queue_expired",
                    "cancelled": "queue_cancelled",
                }
                return {
                    "schema": 1,
                    "action": action,
                    "state": state_map.get(q_state, "unknown"),
                    "source": matching_queue.get("source", SOURCE),
                    "payload": matching_queue.get("payload_sha256", PAYLOAD_SHA256),
                    "checkout_base": matching_queue.get(
                        "checkout_base", CHECKOUT_BASE
                    ),
                    "file_baseline_source": matching_queue.get(
                        "file_baseline_source", FILE_BASELINE_SOURCE
                    ),
                    "prior_action": matching_queue.get("prior_action"),
                    "reason": matching_queue.get("outcome_reason")
                    or matching_queue.get("last_waiting_reason"),
                    "queue": _queue_public_summary(matching_queue),
                }
            return json.loads(read(action_receipt_path))
        if operation == "inspect":
            # Strictly read-only: no lock creation, no store writes, no stops.
            host = self.factory(self.home, self.core)
            binding = self.binding(host)
            queue_rec = self._read_queue_record_readonly()
            try:
                prior_action = self.baseline(host, current_action=action)
            except Refused as err:
                if queue_rec is not None and queue_rec.get("state") in (
                    "running",
                    "done",
                    "failed",
                ):
                    linked_action = queue_rec.get("linked_action") or queue_rec.get(
                        "action"
                    )
                    linked_rec = self._read_action_receipt_readonly(linked_action)
                    root_pid = (
                        linked_rec["pid"]
                        if isinstance(linked_rec, dict)
                        and type(linked_rec.get("pid")) is int
                        else None
                    )
                    return {
                        "schema": 1,
                        "action": action,
                        "state": "inspected",
                        "source": SOURCE,
                        "payload": PAYLOAD_SHA256,
                        "checkout_base": CHECKOUT_BASE,
                        "file_baseline_source": FILE_BASELINE_SOURCE,
                        "prior_action": queue_rec.get("prior_action"),
                        "binding_digest": digest(canonical(binding)),
                        "pid": root_pid,
                        "voice_cooperation": "unsupported",
                        "voice_eligible": False,
                        "voice_queue_eligible": False,
                        "queue_eligible": False,
                        "voice_running": False,
                        "voice_idle": False,
                        "root_idle": False,
                        "readiness_reasons": [_safe_reason(str(err))],
                        "queue": _queue_public_summary(
                            queue_rec, linked_receipt=linked_rec
                        ),
                    }
                raise
            info = self._inspect_readiness(host)
            out = {
                "schema": 1,
                "action": action,
                "state": "inspected",
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "checkout_base": CHECKOUT_BASE,
                "file_baseline_source": FILE_BASELINE_SOURCE,
                "prior_action": prior_action,
                "binding_digest": digest(canonical(binding)),
                "pid": info["root_pid"],
                "voice_cooperation": info["voice_cooperation"],
                "voice_eligible": info["voice_eligible"],
                "voice_queue_eligible": info["voice_queue_eligible"],
                "queue_eligible": info["queue_eligible"],
                "voice_running": info["voice_running"],
                "voice_idle": info["voice_idle"],
                "root_idle": info["root_idle"],
                "readiness_reasons": info["reasons"],
            }
            if queue_rec is not None:
                linked_action = queue_rec.get("linked_action") or queue_rec.get(
                    "action"
                )
                linked_rec = self._read_action_receipt_readonly(linked_action)
                out["queue"] = _queue_public_summary(
                    queue_rec, linked_receipt=linked_rec
                )
            return out
        if not self.store.exists() and not self.store.is_symlink():
            require(
                False,
                "missing_prior_receipt"
                if operation
                in (
                    "stage",
                    "stageWithVoice",
                    "queueWhenIdle",
                    "queueWhenIdleWithVoice",
                )
                else "missing_action",
            )
        owned(self.store, directory=True)
        fd = os.open(
            self.store / "maintenance.lock",
            os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW,
            0o600,
        )
        try:
            require(os.fstat(fd).st_uid == os.getuid(), "unowned_lock")
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                raise Refused("maintenance_busy") from None
            return self._run(operation, action)
        finally:
            os.close(fd)

    def _run(self, operation, action):
        directory = self.store / action
        receipt_path = directory / "receipt.json"
        if operation in ("stage", "stageWithVoice") and (
            directory.exists() or directory.is_symlink()
        ):
            return json.loads(read(receipt_path))
        host = self.factory(self.home, self.core)
        binding = self.binding(host)
        if operation in ("queueWhenIdle", "queueWhenIdleWithVoice"):
            require(
                not directory.exists() and not directory.is_symlink(),
                "queue_already_pending",
            )
            existing_queue = self._read_queue_record_readonly()
            if existing_queue is not None:
                require(
                    existing_queue.get("state") not in ("queued", "running")
                    and existing_queue.get("action") != action,
                    "queue_already_pending",
                )
            prior_action = self.baseline(host, current_action=action)
            protected = self.protected_state()
            info = self._inspect_readiness(host)
            use_voice = operation == "queueWhenIdleWithVoice"
            if use_voice:
                non_busy = [
                    r for r in info["reasons"] if r not in ROOT_BUSY_REASONS
                ]
                if not info["voice_running"]:
                    reason = non_busy[0] if non_busy else "voice_not_running"
                    raise Refused(reason)
                if not info["voice_proven_idle"]:
                    reason = non_busy[0] if non_busy else "voice_not_eligible"
                    raise Refused(reason)
                if non_busy:
                    raise Refused(non_busy[0])
            else:
                if info["voice_running"]:
                    raise Refused("other_gateway_running")
                non_busy = [
                    r for r in info["reasons"] if r not in ROOT_BUSY_REASONS
                ]
                if non_busy:
                    raise Refused(non_busy[0])
            self.baseline(
                host, current_action=action, expected_prior_action=prior_action
            )
            require(self.protected_state() == protected, "protected_state_changed")
            runner_bytes = _self_source_bytes()
            runner_sha256 = digest(runner_bytes)
            if not self.queue_dir.exists() and not self.queue_dir.is_symlink():
                self.queue_dir.mkdir(mode=0o700)
            owned(self.queue_dir, directory=True)
            if (
                self.queue_runner_path.exists()
                or self.queue_runner_path.is_symlink()
            ):
                owned(self.queue_runner_path)
                replace(self.queue_runner_path, runner_bytes, 0o600)
            else:
                write_new(self.queue_runner_path, runner_bytes, 0o600)
            require(
                digest(read(self.queue_runner_path)) == runner_sha256,
                "queue_runner_hash_mismatch",
            )
            now = int(self._clock())
            expires = now + QUEUE_TTL_SECONDS
            queue_rec = {
                "schema": 1,
                "action": action,
                "linked_action": action,
                "state": "queued",
                "consent": {
                    "voice": use_voice,
                    "auto_rollback": True,
                },
                "created_at": _iso_utc(now),
                "expires_at": _iso_utc(expires),
                "created_epoch": now,
                "expires_epoch": expires,
                "runner_sha256": runner_sha256,
                "payload_sha256": PAYLOAD_SHA256,
                "source": SOURCE,
                "checkout_base": CHECKOUT_BASE,
                "file_baseline_source": FILE_BASELINE_SOURCE,
                "prior_action": prior_action,
                "binding": binding,
                "last_check_at": _iso_utc(now),
                "last_waiting_reason": info["reasons"][0] if info["reasons"] else None,
                "outcome_reason": None,
            }
            had_previous_queue = existing_queue is not None
            self._write_queue_record(queue_rec)
            try:
                host.install_queue_job(self.queue_runner_path, action)
            except Exception:
                try:
                    host.uninstall_queue_job()
                except Exception:
                    pass
                if had_previous_queue:
                    self._write_queue_record(existing_queue)
                elif self.queue_path.exists():
                    self.queue_path.unlink()
                raise
            return {
                "schema": 1,
                "action": action,
                "state": "queued",
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "checkout_base": CHECKOUT_BASE,
                "file_baseline_source": FILE_BASELINE_SOURCE,
                "prior_action": prior_action,
                "pid": info["root_pid"],
                "queue": _queue_public_summary(queue_rec),
            }
        if operation == "cancelQueue":
            queue_rec = self._read_queue_record()
            require(
                queue_rec.get("action") == action
                and queue_rec.get("source") == SOURCE
                and queue_rec.get("payload_sha256") == PAYLOAD_SHA256
                and queue_rec.get("binding") == binding,
                "binding_changed",
            )
            if queue_rec.get("state") == "running":
                raise Refused("queue_running")
            require(queue_rec.get("state") == "queued", "queue_not_cancellable")
            host.uninstall_queue_job()
            now = int(self._clock())
            queue_rec["state"] = "cancelled"
            queue_rec["outcome_reason"] = "cancelled"
            queue_rec["last_check_at"] = _iso_utc(now)
            self._write_queue_record(queue_rec)
            return {
                "schema": 1,
                "action": action,
                "state": "queue_cancelled",
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "checkout_base": CHECKOUT_BASE,
                "file_baseline_source": FILE_BASELINE_SOURCE,
                "prior_action": queue_rec.get("prior_action"),
                "queue": _queue_public_summary(queue_rec),
            }
        if operation == "stage":
            prior_action = self.baseline(host, current_action=action)
            pid = host.idle()
            directory.mkdir(mode=0o700)
            write_new(directory / "manifest.json", canonical(self.release))
            write_new(directory / "LICENSE", self.release["license"].encode())
            write_new(directory / "NOTICE", self.release["notice"].encode())
            for index, (name, entry) in enumerate(
                sorted(self.release["files"].items())
            ):
                if entry["old"] is not None:
                    data = read(self.core / name)
                    require(digest(data) == entry["old"], "target_conflict")
                    write_new(directory / f"backup-{index}", data)
            value = {
                "schema": 1,
                "action": action,
                "state": "staged",
                "binding": binding,
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "checkout_base": CHECKOUT_BASE,
                "file_baseline_source": FILE_BASELINE_SOURCE,
                "prior_action": prior_action,
                "prior_source": PRIOR_SOURCE,
                "prior_payload": PRIOR_PAYLOAD_SHA256,
                "feature": self.release["feature"],
                "features": self.release.get("features", [self.release["feature"]]),
                "pid": pid,
                "consumers": getattr(host, "admitted", []),
                "protected": self.protected_state(),
            }
            write_new(receipt_path, canonical(value))
            return value
        if operation == "stageWithVoice":
            # Full pre-stop verification BEFORE any directory creation or stop.
            prior_action = self.baseline(host, current_action=action)
            protected = self.protected_state()
            info = self._inspect_readiness(host)
            if not info["voice_running"]:
                reason = info["reasons"][0] if info["reasons"] else "voice_not_running"
                raise Refused(reason)
            if (
                not info["voice_eligible"]
                or info["voice_cooperation"] != "available"
                or info["voice_cli_plan"] is None
            ):
                reason = info["reasons"][0] if info["reasons"] else "voice_not_eligible"
                raise Refused(reason)
            # Recheck all 28 preimages + protected state right before recording intent.
            self.baseline(
                host, current_action=action, expected_prior_action=prior_action
            )
            require(self.protected_state() == protected, "protected_state_changed")
            v = info["voice"]
            v_plan = {
                k: info["voice_cli_plan"][k]
                for k in ("kind", "label", "scope", "path", "home", "core")
            }
            # Record durable pending intent BEFORE stopping Voice.
            directory.mkdir(mode=0o700)
            write_new(directory / "manifest.json", canonical(self.release))
            write_new(directory / "LICENSE", self.release["license"].encode())
            write_new(directory / "NOTICE", self.release["notice"].encode())
            voice_record = {
                "profile": "voice",
                "home": str(self.home / "profiles" / "voice"),
                "was_running": True,
                "state": "stopping",
                "original_pid": v["pid"],
                "original_birth": v["birth"],
                "original_uid": v["uid"],
                "code_sha": CHECKOUT_BASE,
                "cli_plan": v_plan,
                "restored_pid": None,
                "restored_birth": None,
                "restored_uid": None,
                "restored_source": None,
            }
            value = {
                "schema": 1,
                "action": action,
                "state": "pausing_voice",
                "binding": binding,
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "checkout_base": CHECKOUT_BASE,
                "file_baseline_source": FILE_BASELINE_SOURCE,
                "prior_action": prior_action,
                "prior_source": PRIOR_SOURCE,
                "prior_payload": PRIOR_PAYLOAD_SHA256,
                "feature": self.release["feature"],
                "features": self.release.get("features", [self.release["feature"]]),
                "pid": info["root_pid"],
                "consumers": [],
                "protected": protected,
                "voice": voice_record,
            }
            write_new(receipt_path, canonical(value))
            # Stop ONLY the verified standalone 'voice' profile via public CLI.
            host.voice_stop(v["pid"], v["birth"], expected_plan=v_plan)
            # Record Voice cleanly stopped durably before canonical stage.
            value["voice"]["state"] = "stopped"
            value["state"] = "voice_stopped_staging"
            replace(receipt_path, canonical(value))
            # Run UNCHANGED canonical stage checks (host.idle() still refuses any
            # running other gateway!). No automatic start if staging refuses.
            self.baseline(
                host, current_action=action, expected_prior_action=prior_action
            )
            self.preserved(value)
            pid = host.idle()
            for index, (name, entry) in enumerate(
                sorted(self.release["files"].items())
            ):
                if entry["old"] is not None:
                    data = read(self.core / name)
                    require(digest(data) == entry["old"], "target_conflict")
                    write_new(directory / f"backup-{index}", data)
            value["state"] = "staged"
            value["pid"] = pid
            value["consumers"] = getattr(host, "admitted", [])
            value["voice"]["state"] = "paused"
            replace(receipt_path, canonical(value))
            return value
        value = json.loads(read(receipt_path))
        if operation == "renew":
            # Read-only completion proof can retire an older App's terminal
            # action (schema 1 prior 564 or schema 2 successor). It never
            # selects that source for installation.
            fixed = ("uid", "core", "home", "device", "inode", "supervisor")
            require(
                value["action"] == action
                and all(value["binding"][k] == binding[k] for k in fixed),
                "binding_changed",
            )
            require(
                value["state"]
                in (
                    "activated_awaiting_feature",
                    "rolled_back_running",
                    "cancelled_voice_restored",
                ),
                "not_verified_terminal",
            )
            previous_bytes = read(directory / "manifest.json")
            require(
                digest(previous_bytes) == value["payload"], "staged_payload_changed"
            )
            previous = json.loads(previous_bytes)
            require(
                isinstance(previous, dict)
                and previous.get("schema") in (1, 2)
                and previous.get("source") == value["source"]
                and isinstance(previous.get("files"), dict)
                and set(previous["files"]) <= ALLOWED
                and bool(previous["files"]),
                "unreviewed_terminal_manifest",
            )
            revision = (
                "old"
                if value["state"] in ("rolled_back_running", "cancelled_voice_restored")
                else "new"
            )
            if previous["schema"] == 2:
                prev_prior = previous.get("prior_overlay")
                require(
                    isinstance(prev_prior, dict)
                    and isinstance(prev_prior.get("files"), dict)
                    and set(prev_prior["files"]) <= ALLOWED,
                    "unreviewed_terminal_manifest",
                )
                for name, meta in prev_prior["files"].items():
                    if name not in previous["files"]:
                        self._check_file(name, meta["expected"])
            for name, entry in previous["files"].items():
                self._check_file(name, entry[revision])
            voice = value.get("voice")
            if isinstance(voice, dict) and voice.get("was_running") is True:
                require(
                    voice.get("state") == "restored"
                    and type(voice.get("restored_pid")) is int
                    and voice["restored_pid"] > 1
                    and type(voice.get("restored_birth")) is int,
                    "voice_not_restored",
                )
                op_mod = _load_operator_readiness()
                pid = host.running_with_verified_voice(
                    voice["restored_pid"],
                    voice["restored_birth"],
                    voice_probe_code=op_mod.VOICE_PROBE,
                    expected_base=CHECKOUT_BASE,
                )
            else:
                pid = host.running()
            return {
                **value,
                "state": "terminal_verified",
                "revision": revision,
                "pid": pid,
            }
        require(
            value["binding"] == binding and value["action"] == action, "binding_changed"
        )
        require(
            digest(read(directory / "manifest.json")) == PAYLOAD_SHA256,
            "staged_payload_changed",
        )
        prior_action = value.get("prior_action")
        require(
            _is_canonical_uuid(prior_action) and prior_action != action,
            "prior_receipt_changed",
        )
        if operation == "reconcileVoice":
            # Explicit observation of durable intent, NEVER a CLI retry. Unknown
            # observations leave both the original intent and its target intact.
            require(
                value.get("schema") == 1
                and value.get("source") == SOURCE
                and value.get("payload") == PAYLOAD_SHA256,
                "source_mismatch",
            )
            voice = value.get("voice")
            require(
                isinstance(voice, dict)
                and voice.get("profile") == "voice"
                and voice.get("was_running") is True
                and voice.get("home") == str(self.home / "profiles" / "voice")
                and type(voice.get("original_uid")) is int
                and voice["original_uid"] == os.getuid()
                and type(voice.get("original_pid")) is int
                and voice["original_pid"] > 1
                and type(voice.get("original_birth")) is int
                and voice.get("code_sha") == CHECKOUT_BASE
                and isinstance(voice.get("cli_plan"), dict),
                "voice_binding_mismatch",
            )
            pending_stop = (
                value.get("state") == "pausing_voice"
                and voice.get("state") == "stopping"
            )
            pending_restore = (
                value.get("state") == "restoring_voice"
                and voice.get("state") == "restoring"
            )
            require(pending_stop or pending_restore, "read_receipt_no_retry")
            target = value.get("voice_restore_target")
            if pending_restore:
                require(
                    target in (
                        "activated_awaiting_feature", "rolled_back_running",
                        "cancelled_voice_restored",
                    ),
                    "voice_restore_target_invalid",
                )
            is_new = pending_restore and target == "activated_awaiting_feature"

            def check_core():
                if is_new:
                    require(value.get("active_source") == SOURCE, "source_mismatch")
                    self.hashes("new")
                    self.verify_prior_receipt(
                        host, current_action=action, expected_prior_action=prior_action
                    )
                else:
                    if target == "rolled_back_running":
                        require(
                            value.get("active_source") == FILE_BASELINE_SOURCE,
                            "source_mismatch",
                        )
                    self.baseline(
                        host, current_action=action, expected_prior_action=prior_action
                    )
                self.preserved(value)

            check_core()
            if pending_stop:
                host.voice_stopped(
                    expected_pid=voice["original_pid"],
                    expected_birth=voice["original_birth"],
                )
                plan = host.voice_cli_plan(stopping=False)
                root_pid = host.running()
            else:
                op_mod = _load_operator_readiness()
                restored = host.voice_running(
                    voice_probe_code=op_mod.VOICE_PROBE,
                    expected_base=CHECKOUT_BASE,
                    previous_pid=voice["original_pid"],
                    previous_birth=voice["original_birth"],
                )
                plan = host.voice_cli_plan(
                    stopping=True, expected_pid=restored["pid"],
                    expected_birth=restored["birth"],
                )
                root_pid = host.running_with_verified_voice(
                    restored["pid"], restored["birth"],
                    voice_probe_code=op_mod.VOICE_PROBE,
                    expected_base=CHECKOUT_BASE,
                )
            require(
                {k: plan[k] for k in ("kind", "label", "scope", "path", "home", "core")}
                == voice["cli_plan"],
                "voice_cli_plan_changed",
            )
            snap = host.snapshot()
            root = snap.get("gateway") or {}
            require(
                root.get("code_sha") == CHECKOUT_BASE
                and type(root.get("active_agents")) is int
                and root["active_agents"] >= 0
                and type(root.get("active_work_count")) is int
                and root["active_work_count"] >= 0
                and all(
                    type(b.get("turns")) is int and b["turns"] >= 0
                    for b in snap.get("backends", []) if b.get("running")
                ),
                "unknown_work",
            )
            check_core()
            value["pid"] = root_pid
            if pending_stop:
                value["state"] = "voice_stopped_staging"
                voice["state"] = "stopped"
            else:
                value["state"] = target
                value["active_source"] = SOURCE if is_new else FILE_BASELINE_SOURCE
                voice.update(
                    state="restored", restored_pid=restored["pid"],
                    restored_birth=restored["birth"], restored_uid=restored["uid"],
                    restored_source=value["active_source"],
                )
            replace(receipt_path, canonical(value))
            return value
        if operation == "restoreVoice":
            voice = value.get("voice")
            require(
                isinstance(voice, dict)
                and voice.get("profile") == "voice"
                and voice.get("was_running") is True,
                "voice_not_applicable",
            )
            require(
                voice.get("state") in ("paused", "stopped"),
                "read_receipt_no_retry",
            )
            require(
                voice.get("home") == str(self.home / "profiles" / "voice")
                and voice.get("original_uid") == os.getuid()
                and isinstance(voice.get("cli_plan"), dict),
                "voice_binding_mismatch",
            )
            current_state = value.get("state")
            require(
                current_state
                in (
                    "activated_awaiting_feature",
                    "rolled_back_running",
                    "staged",
                    "voice_stopped_staging",
                ),
                "read_receipt_no_retry",
            )
            is_new_core = current_state == "activated_awaiting_feature"
            if is_new_core:
                require(value.get("active_source") == SOURCE, "source_mismatch")
                self.hashes("new")
                self.verify_prior_receipt(
                    host, current_action=action, expected_prior_action=prior_action
                )
            else:
                if current_state == "rolled_back_running":
                    require(
                        value.get("active_source") == FILE_BASELINE_SOURCE,
                        "source_mismatch",
                    )
                self.baseline(
                    host, current_action=action, expected_prior_action=prior_action
                )
            self.preserved(value)
            host.running()
            host.voice_stopped(
                expected_pid=voice.get("original_pid"),
                expected_birth=voice.get("original_birth"),
            )
            op_mod = _load_operator_readiness()
            target_state = (
                current_state
                if current_state in ("activated_awaiting_feature", "rolled_back_running")
                else "cancelled_voice_restored"
            )
            value["state"] = "restoring_voice"
            value["voice_restore_target"] = target_state
            value["voice"]["state"] = "restoring"
            replace(receipt_path, canonical(value))
            restored = host.voice_start(
                voice_probe_code=op_mod.VOICE_PROBE,
                expected_base=CHECKOUT_BASE,
                expected_plan=voice["cli_plan"],
                previous_pid=voice.get("original_pid"),
                previous_birth=voice.get("original_birth"),
            )
            root_pid = host.running_with_verified_voice(
                restored["pid"],
                restored["birth"],
                voice_probe_code=op_mod.VOICE_PROBE,
                expected_base=CHECKOUT_BASE,
            )
            if is_new_core:
                self.hashes("new")
                self.verify_prior_receipt(
                    host, current_action=action, expected_prior_action=prior_action
                )
            else:
                self.baseline(
                    host, current_action=action, expected_prior_action=prior_action
                )
            self.preserved(value)
            value["state"] = target_state
            value["pid"] = root_pid
            value["active_source"] = SOURCE if is_new_core else FILE_BASELINE_SOURCE
            value["voice"]["state"] = "restored"
            value["voice"]["restored_pid"] = restored["pid"]
            value["voice"]["restored_birth"] = restored["birth"]
            value["voice"]["restored_uid"] = restored["uid"]
            value["voice"]["restored_source"] = (
                SOURCE if is_new_core else FILE_BASELINE_SOURCE
            )
            replace(receipt_path, canonical(value))
            return value
        if hasattr(host, "admitted"):
            host.admitted = value.get("consumers", [])
        allowed = {
            "apply": "staged",
            "activate": "applied_awaiting_activation",
            "rollback": "applied_awaiting_activation",
            "activateRollback": "rolled_back_stopped",
        }
        require(value["state"] == allowed[operation], "read_receipt_no_retry")
        if operation in ("activate", "activateRollback"):
            self.preserved(value)
            old = operation == "activateRollback"
            revision = "old" if old else "new"
            self.hashes(revision)
            if old:
                self.baseline(
                    host, current_action=action, expected_prior_action=prior_action
                )
            else:
                self.verify_prior_receipt(
                    host, current_action=action, expected_prior_action=prior_action
                )
            host.stopped()
            value["state"] = "activating_rollback" if old else "activating"
            replace(receipt_path, canonical(value))
            pid = host.start()
            self.hashes(revision)
            self.preserved(value)
            value.update(
                state="rolled_back_running" if old else "activated_awaiting_feature",
                pid=pid,
                active_source=FILE_BASELINE_SOURCE if old else SOURCE,
                checkout_base=CHECKOUT_BASE,
            )
            replace(receipt_path, canonical(value))
            return value
        if operation == "rollback":
            self.hashes("new")
            self.verify_prior_receipt(
                host, current_action=action, expected_prior_action=prior_action
            )
            self.preserved(value)
            for index, (_, entry) in enumerate(sorted(self.release["files"].items())):
                if entry["old"] is not None:
                    require(
                        digest(read(directory / f"backup-{index}")) == entry["old"],
                        "backup_changed",
                    )
        if operation == "apply":
            self.baseline(
                host, current_action=action, expected_prior_action=prior_action
            )
            self.preserved(value)
            host.idle()
            require(
                getattr(host, "admitted", []) == value.get("consumers", []),
                "consumers_changed",
            )
            value["state"] = "stopping"
            replace(receipt_path, canonical(value))
            try:
                host.stop()
            except Refused as error:
                if str(error) != "gateway_stop_refused":
                    raise
                # The gateway's own guard refused the stop before anything was
                # stopped. Only when the SAME gateway is provably still running
                # and Core is untouched does the action return to "staged";
                # any doubt leaves "stopping" exactly as before.
                try:
                    still = host.running()
                    self.baseline(
                        host,
                        current_action=action,
                        expected_prior_action=prior_action,
                    )
                    self.preserved(value)
                    unchanged = still == value.get("pid")
                except Exception:
                    unchanged = False
                if unchanged:
                    value["state"] = "staged"
                    replace(receipt_path, canonical(value))
                raise
            self.preserved(value)
        with self.stopped_lock(host):
            # Fence producer/user read races between prior validation, stop, and
            # Core writes while holding both maintenance.lock and gateway.lock.
            if operation == "apply":
                self.baseline(
                    host, current_action=action, expected_prior_action=prior_action
                )
            else:
                self.hashes("new")
                self.verify_prior_receipt(
                    host, current_action=action, expected_prior_action=prior_action
                )
            self.preserved(value)
            value["state"] = "applying" if operation == "apply" else "rolling_back"
            replace(receipt_path, canonical(value))
            allowed_dirs = {self.core / rel for rel in ALLOWED_NEW_DIRS}
            for index, (name, entry) in enumerate(
                sorted(self.release["files"].items())
            ):
                host.stopped()
                path = self.core / name
                if operation == "apply":
                    if not path.parent.exists():
                        require(path.parent in allowed_dirs, "unexpected_directory")
                        path.parent.mkdir(mode=0o755)
                    owned(path.parent, directory=True)
                    if entry["old"] is not None:
                        require(digest(read(path)) == entry["old"], "target_changed")
                    else:
                        require(
                            not path.exists() and not path.is_symlink(),
                            "target_changed",
                        )
                    data = base64.b64decode(entry["bytes"], validate=True)
                    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o644
                    replace(path, data, mode)
                elif entry["old"] is None:
                    owned(path)
                    path.unlink()
                else:
                    data = read(directory / f"backup-{index}")
                    require(digest(data) == entry["old"], "backup_changed")
                    owned(path)
                    replace(path, data, stat.S_IMODE(path.stat().st_mode))
            self.hashes("new" if operation == "apply" else "old")
            if operation == "rollback":
                self.baseline(
                    host, current_action=action, expected_prior_action=prior_action
                )
            else:
                self.verify_prior_receipt(
                    host, current_action=action, expected_prior_action=prior_action
                )
            self.preserved(value)
            value["state"] = (
                "applied_awaiting_activation"
                if operation == "apply"
                else "rolled_back_stopped"
            )
            replace(receipt_path, canonical(value))
        return value

    def _write_refusal_note(self, host, action):
        """Keep the CLI's own refusal text beside the queue. Local file only."""
        try:
            note = getattr(host, "last_cli_refusal", None)
            if not isinstance(note, dict):
                return
            data = canonical(
                {
                    "action": action,
                    "at": _iso_utc(int(self._clock())),
                    "args": note.get("args"),
                    "returncode": note.get("returncode"),
                    "stderr": note.get("stderr"),
                }
            )
            path = self.queue_dir / "last-refusal.json"
            if path.exists() or path.is_symlink():
                owned(path)
                replace(path, data, 0o600)
            else:
                write_new(path, data, 0o600)
        except Exception:
            pass

    def _discard_staged_action(self, action):
        """Remove a staged action that never stopped anything or wrote Core.

        Only the files staging itself created are removed, and only while the
        receipt still says "staged" with no paused Voice. Returns True when the
        directory is gone, so the queue can stage afresh later.
        """
        try:
            directory = self.store / action
            owned(directory, directory=True)
            rec = json.loads(read(directory / "receipt.json"))
            voice = rec.get("voice") if isinstance(rec, dict) else None
            if (
                not isinstance(rec, dict)
                or rec.get("action") != action
                or rec.get("state") != "staged"
                or (isinstance(voice, dict) and voice.get("was_running") is True)
            ):
                return False
            names = sorted(p.name for p in directory.iterdir())
            staged = re.compile(r"^(receipt\.json|manifest\.json|LICENSE|NOTICE|backup-[0-9]{1,4})$")
            if not all(staged.fullmatch(name) for name in names):
                return False
            for name in names:
                if name != "receipt.json":
                    owned(directory / name)
                    (directory / name).unlink()
            (directory / "receipt.json").unlink()
            directory.rmdir()
            return True
        except Exception:
            return False

    def _safe_uninstall_queue_job(self, host=None):
        try:
            target = host if host is not None else self.factory(self.home, self.core)
            target.uninstall_queue_job()
        except Exception:
            pass

    def run_queue_tick(self, action, *, scheduled=False, runner_path=None):
        """Internal scheduled queue tick. Never accepted via SSH OPERATIONS."""
        require(
            scheduled is True and _is_canonical_uuid(action),
            "invalid_action",
        )
        require(
            self.store.exists() or self.store.is_symlink(), "missing_queue"
        )
        owned(self.store, directory=True)
        require(
            self.queue_dir.exists() or self.queue_dir.is_symlink(), "missing_queue"
        )
        owned(self.queue_dir, directory=True)
        qfd = os.open(
            self.queue_lock_path,
            os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW,
            0o600,
        )
        try:
            require(os.fstat(qfd).st_uid == os.getuid(), "unowned_lock")
            try:
                fcntl.flock(qfd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                return {
                    "schema": 1,
                    "action": action,
                    "state": "noop_locked",
                    "source": SOURCE,
                    "payload": PAYLOAD_SHA256,
                }
            mfd = os.open(
                self.store / "maintenance.lock",
                os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW,
                0o600,
            )
            try:
                require(os.fstat(mfd).st_uid == os.getuid(), "unowned_lock")
                try:
                    fcntl.flock(mfd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                except BlockingIOError:
                    return {
                        "schema": 1,
                        "action": action,
                        "state": "noop_locked",
                        "source": SOURCE,
                        "payload": PAYLOAD_SHA256,
                    }
                return self._run_queue_tick_locked(action, runner_path=runner_path)
            finally:
                os.close(mfd)
        finally:
            os.close(qfd)

    def _run_queue_tick_locked(self, action, *, runner_path=None):
        queue_rec = self._read_queue_record()
        require(
            queue_rec.get("action") == action
            and queue_rec.get("source") == SOURCE
            and queue_rec.get("payload_sha256") == PAYLOAD_SHA256,
            "invalid_queue_record",
        )
        now = int(self._clock())
        state = queue_rec.get("state")
        if state in ("done", "failed", "expired", "cancelled"):
            self._safe_uninstall_queue_job()
            return {
                "schema": 1,
                "action": action,
                "state": "queue_" + state,
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "queue": _queue_public_summary(queue_rec),
            }
        if state == "running":
            queue_rec["state"] = "failed"
            queue_rec["outcome_reason"] = "interrupted_while_running"
            queue_rec["last_check_at"] = _iso_utc(now)
            self._write_queue_record(queue_rec)
            self._safe_uninstall_queue_job()
            return {
                "schema": 1,
                "action": action,
                "state": "queue_failed",
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "reason": "interrupted_while_running",
                "queue": _queue_public_summary(queue_rec),
            }
        require(state == "queued", "invalid_queue_record")

        # Verify copied runner path & hash before any admission or execution.
        try:
            require(
                self.queue_runner_path.exists()
                or self.queue_runner_path.is_symlink(),
                "queue_runner_hash_mismatch",
            )
            if runner_path is not None:
                require(
                    Path(runner_path).resolve() == self.queue_runner_path.resolve(),
                    "queue_runner_path_mismatch",
                )
            actual_runner_sha = digest(read(self.queue_runner_path))
            require(
                actual_runner_sha == queue_rec["runner_sha256"],
                "queue_runner_hash_mismatch",
            )
        except Refused as err:
            reason = _safe_reason(str(err), "queue_runner_hash_mismatch")
            queue_rec["state"] = "failed"
            queue_rec["outcome_reason"] = reason
            queue_rec["last_check_at"] = _iso_utc(now)
            self._write_queue_record(queue_rec)
            self._safe_uninstall_queue_job()
            raise Refused(reason) from None

        if now >= queue_rec["expires_epoch"]:
            queue_rec["state"] = "expired"
            queue_rec["outcome_reason"] = "expired"
            queue_rec["last_check_at"] = _iso_utc(now)
            self._write_queue_record(queue_rec)
            self._safe_uninstall_queue_job()
            return {
                "schema": 1,
                "action": action,
                "state": "queue_expired",
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "reason": "expired",
                "queue": _queue_public_summary(queue_rec),
            }

        host = None
        try:
            host = self.factory(self.home, self.core)
            binding = self.binding(host)
            require(queue_rec.get("binding") == binding, "binding_changed")
            self.baseline(
                host,
                current_action=action,
                expected_prior_action=queue_rec.get("prior_action"),
            )
        except Refused as err:
            reason = _safe_reason(str(err))
            queue_rec["state"] = "failed"
            queue_rec["outcome_reason"] = reason
            queue_rec["last_check_at"] = _iso_utc(now)
            self._write_queue_record(queue_rec)
            self._safe_uninstall_queue_job(host)
            return {
                "schema": 1,
                "action": action,
                "state": "queue_failed",
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "reason": reason,
                "queue": _queue_public_summary(queue_rec),
            }

        use_voice = bool(queue_rec["consent"]["voice"])
        transient_reasons = (
            TRANSIENT_QUEUE_REASONS | TRANSIENT_VOICE_QUEUE_REASONS
            if use_voice
            else TRANSIENT_QUEUE_REASONS
        )
        info = self._inspect_readiness(host)
        reasons = list(info["reasons"])
        if reasons:
            if all(r in transient_reasons for r in reasons):
                queue_rec["last_check_at"] = _iso_utc(now)
                queue_rec["last_waiting_reason"] = reasons[0]
                self._write_queue_record(queue_rec)
                return {
                    "schema": 1,
                    "action": action,
                    "state": "queued",
                    "source": SOURCE,
                    "payload": PAYLOAD_SHA256,
                    "reason": reasons[0],
                    "queue": _queue_public_summary(queue_rec),
                }
            hard_reason = next(r for r in reasons if r not in transient_reasons)
            queue_rec["state"] = "failed"
            queue_rec["outcome_reason"] = hard_reason
            queue_rec["last_check_at"] = _iso_utc(now)
            self._write_queue_record(queue_rec)
            self._safe_uninstall_queue_job(host)
            return {
                "schema": 1,
                "action": action,
                "state": "queue_failed",
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "reason": hard_reason,
                "queue": _queue_public_summary(queue_rec),
            }

        if use_voice:
            if not (
                info["voice_running"]
                and info["voice_eligible"]
                and info["voice_cooperation"] == "available"
                and info["voice_cli_plan"] is not None
            ):
                reason = (
                    "voice_not_running"
                    if not info["voice_running"]
                    else "voice_not_eligible"
                )
                queue_rec["state"] = "failed"
                queue_rec["outcome_reason"] = reason
                queue_rec["last_check_at"] = _iso_utc(now)
                self._write_queue_record(queue_rec)
                self._safe_uninstall_queue_job(host)
                return {
                    "schema": 1,
                    "action": action,
                    "state": "queue_failed",
                    "source": SOURCE,
                    "payload": PAYLOAD_SHA256,
                    "reason": reason,
                    "queue": _queue_public_summary(queue_rec),
                }
        elif info["voice_running"]:
            queue_rec["state"] = "failed"
            queue_rec["outcome_reason"] = "other_gateway_running"
            queue_rec["last_check_at"] = _iso_utc(now)
            self._write_queue_record(queue_rec)
            self._safe_uninstall_queue_job(host)
            return {
                "schema": 1,
                "action": action,
                "state": "queue_failed",
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "reason": "other_gateway_running",
                "queue": _queue_public_summary(queue_rec),
            }

        # Server is idle and eligible: transition to running and execute the
        # exact existing stage -> apply -> activate (-> restoreVoice) sequence.
        queue_rec["state"] = "running"
        queue_rec["last_check_at"] = _iso_utc(now)
        queue_rec["last_waiting_reason"] = None
        self._write_queue_record(queue_rec)

        action_dir = self.store / action
        receipt_path = action_dir / "receipt.json"
        stage_op = "stageWithVoice" if use_voice else "stage"

        def _fail_terminal(reason_code):
            safe = _safe_reason(reason_code)
            queue_rec["state"] = "failed"
            queue_rec["outcome_reason"] = safe
            queue_rec["last_check_at"] = _iso_utc(int(self._clock()))
            self._write_queue_record(queue_rec)
            self._safe_uninstall_queue_job(host)
            linked = self._read_action_receipt_readonly(action)
            return {
                "schema": 1,
                "action": action,
                "state": "queue_failed",
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "reason": safe,
                "queue": _queue_public_summary(queue_rec, linked_receipt=linked),
            }

        # Step 1: stage / stageWithVoice
        try:
            self._run(stage_op, action)
        except Exception as err:
            reason = str(err) if isinstance(err, Refused) else "operation_unknown"
            if not action_dir.exists() and not action_dir.is_symlink():
                # No mutation began: transient busy returns cleanly to queued.
                if isinstance(err, Refused) and reason in transient_reasons:
                    queue_rec["state"] = "queued"
                    queue_rec["last_waiting_reason"] = reason
                    queue_rec["last_check_at"] = _iso_utc(int(self._clock()))
                    self._write_queue_record(queue_rec)
                    return {
                        "schema": 1,
                        "action": action,
                        "state": "queued",
                        "source": SOURCE,
                        "payload": PAYLOAD_SHA256,
                        "reason": reason,
                        "queue": _queue_public_summary(queue_rec),
                    }
            return _fail_terminal(reason)

        # Step 2: apply
        try:
            self._run("apply", action)
        except Exception as err:
            reason = str(err) if isinstance(err, Refused) else "operation_unknown"
            if reason == "gateway_stop_refused":
                self._write_refusal_note(host, action)
            current = self._read_action_receipt_readonly(action)
            if isinstance(current, dict) and current.get("state") == "staged":
                # Nothing was stopped and Core was not written.
                if use_voice:
                    # Bring Voice back; the action ends as a verified no-op
                    # ("cancelled_voice_restored") that never blocks later ones.
                    try:
                        self._run("restoreVoice", action)
                    except Exception:
                        pass
                elif self._discard_staged_action(action):
                    if reason == "gateway_stop_refused":
                        # Work began between the idle check and the stop.
                        # Wait and try again on the next tick.
                        queue_rec["state"] = "queued"
                        queue_rec["last_waiting_reason"] = reason
                        queue_rec["last_check_at"] = _iso_utc(int(self._clock()))
                        self._write_queue_record(queue_rec)
                        return {
                            "schema": 1,
                            "action": action,
                            "state": "queued",
                            "source": SOURCE,
                            "payload": PAYLOAD_SHA256,
                            "reason": reason,
                            "queue": _queue_public_summary(queue_rec),
                        }
            return _fail_terminal(reason)

        # Step 3: activate (on verification failure, run consented rollback path)
        try:
            final_receipt = self._run("activate", action)
        except Exception as err:
            act_reason = _safe_reason(
                str(err) if isinstance(err, Refused) else "operation_unknown"
            )
            try:
                current_rec = json.loads(read(receipt_path))
                if current_rec.get("state") == "activating":
                    # Only roll back if the failed activation left services
                    # provably stopped; never mutate over a live/unknown process.
                    rb_host = self.factory(self.home, self.core)
                    if hasattr(rb_host, "admitted"):
                        rb_host.admitted = current_rec.get("consumers", [])
                    rb_host.stopped()
                    current_rec["state"] = "applied_awaiting_activation"
                    current_rec["activation_failure_reason"] = act_reason
                    replace(receipt_path, canonical(current_rec))
                if current_rec.get("state") == "applied_awaiting_activation":
                    self._run("rollback", action)
                    self._run("activateRollback", action)
                    if use_voice:
                        self._run("restoreVoice", action)
            except Exception:
                # Leave the action ledger exactly as the existing code left it.
                pass
            return _fail_terminal(act_reason)

        # Step 4: restoreVoice if Voice was paused
        if use_voice:
            try:
                final_receipt = self._run("restoreVoice", action)
            except Exception as err:
                reason = str(err) if isinstance(err, Refused) else "operation_unknown"
                return _fail_terminal(reason)

        queue_rec["state"] = "done"
        queue_rec["outcome_reason"] = None
        queue_rec["last_check_at"] = _iso_utc(int(self._clock()))
        self._write_queue_record(queue_rec)
        self._safe_uninstall_queue_job(host)
        return {
            **final_receipt,
            "queue": _queue_public_summary(queue_rec, linked_receipt=final_receipt),
        }


def main():
    args = sys.argv[1:]
    engine = None
    action = args[1] if len(args) >= 2 else ""
    try:
        if len(args) == 3 and args[0] == "queueTick" and args[2] == "--scheduled":
            script = sys.argv[0]
            require(
                bool(script) and script not in ("-", "<stdin>"),
                "invalid_action",
            )
            engine = Maintenance(Path.home() / ".hermes", payload())
            result = engine.run_queue_tick(
                action, scheduled=True, runner_path=Path(script)
            )
        elif len(args) == 2:
            operation, action = args
            engine = Maintenance(Path.home() / ".hermes", payload())
            result = engine.run(operation, action)
        else:
            raise Refused("invalid_action")
    except Exception as error:
        result = {
            "schema": 1,
            "action": action,
            "state": "unknown",
            "source": SOURCE,
            "payload": PAYLOAD_SHA256,
            "reason": str(error) if isinstance(error, Refused) else "operation_unknown",
        }
        try:
            if engine is not None:
                previous = json.loads(read(engine.store / action / "receipt.json"))
                result = {**previous, "reason": result["reason"]}
            elif isinstance(error, Refused):
                result["state"] = "refused"
        except Exception:
            if isinstance(error, Refused):
                result["state"] = "refused"
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
