#!/usr/bin/env python3
"""Pinned, owner-authorised SSH maintenance; never an in-band Core plugin.

Incremental successor over a verified 750 checkout carrying the authenticated
564 overlay (9133acad...). Never moves Git HEAD, never clears dirty bits, never
weakens baseline/consumer/busy/lock/ownership guards, and restores the exact
564 overlay on rollback.
"""

import base64
import contextlib
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import types
import uuid
import zlib

from lifecycle import Lifecycle, PROCESS_PROBE

PAYLOAD_B64 = None
PAYLOAD_SHA256 = None
OPERATOR_READINESS_B64 = None
OPERATOR_READINESS_SHA256 = None
CHECKOUT_BASE = "750c82d8c6ea29fe0d431cd71d4baef86692eb64"
BASE = CHECKOUT_BASE
FILE_BASELINE_SOURCE = "564bda68b45727d59f9aff3aab05787b59f43994"
PRIOR_SOURCE = FILE_BASELINE_SOURCE
PRIOR_PAYLOAD_SHA256 = "9133acad2d22a08d6eb438c6b4e4ce87fdc3e5d3548d9c1cffb70054791b0a1c"
SOURCE = "3495ad50f2a15193cc81de0ad2e77ff4ead62062"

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
    )
)
HEX64_RE = re.compile(r"^[0-9a-f]{64}$")
REASON_RE = re.compile(r"^[a-z0-9_]{1,64}$")
_OPERATOR_READINESS_CACHE = None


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
    def __init__(self, home, release, lifecycle_factory=lifecycle):
        self.home = Path(home)
        self.core = self.home / "hermes-agent"
        owned(self.home, directory=True)
        owned(self.core, directory=True)
        self.release, self.factory = release, lifecycle_factory
        self.store = self.home / ".ares-maintenance"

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
        if not deduped:
            if voice_live:
                cooperation = "available"
                eligible = True
            else:
                cooperation = "not_needed"
                eligible = False
        elif set(deduped) <= busy_only:
            cooperation = "busy"
            eligible = False
        else:
            cooperation = "unsupported"
            eligible = False
        return {
            "voice_cooperation": cooperation,
            "voice_eligible": eligible,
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
            return json.loads(read(self.store / action / "receipt.json"))
        if operation == "inspect":
            # Strictly read-only: no lock creation, no store writes, no stops.
            host = self.factory(self.home, self.core)
            binding = self.binding(host)
            prior_action = self.baseline(host, current_action=action)
            info = self._inspect_readiness(host)
            return {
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
                "voice_running": info["voice_running"],
                "voice_idle": info["voice_idle"],
                "root_idle": info["root_idle"],
                "readiness_reasons": info["reasons"],
            }
        if not self.store.exists() and not self.store.is_symlink():
            require(
                False,
                "missing_prior_receipt"
                if operation in ("stage", "stageWithVoice")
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
            host.stop()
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


def main():
    operation, action = sys.argv[1:]
    engine = None
    try:
        engine = Maintenance(Path.home() / ".hermes", payload())
        result = engine.run(operation, action)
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
