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
import uuid
import zlib

from lifecycle import Lifecycle

PAYLOAD_B64 = None
PAYLOAD_SHA256 = None
CHECKOUT_BASE = "750c82d8c6ea29fe0d431cd71d4baef86692eb64"
BASE = CHECKOUT_BASE
FILE_BASELINE_SOURCE = "564bda68b45727d59f9aff3aab05787b59f43994"
PRIOR_SOURCE = FILE_BASELINE_SOURCE
PRIOR_PAYLOAD_SHA256 = "9133acad2d22a08d6eb438c6b4e4ce87fdc3e5d3548d9c1cffb70054791b0a1c"
SOURCE = "7ea0a0119ba4102da3e38a081320c6c21e54ebab"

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
        "hermes_cli/kanban_source_provenance.py",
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
    ("stage", "apply", "activate", "rollback", "activateRollback", "renew", "receipt")
)
HEX64_RE = re.compile(r"^[0-9a-f]{64}$")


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

    def run(self, operation, action):
        require(
            operation in OPERATIONS and _is_canonical_uuid(action),
            "invalid_action",
        )
        if operation == "receipt":
            return json.loads(read(self.store / action / "receipt.json"))
        if not self.store.exists() and not self.store.is_symlink():
            require(
                False,
                "missing_prior_receipt" if operation == "stage" else "missing_action",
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
        if operation == "stage" and (directory.exists() or directory.is_symlink()):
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
                value["state"] in ("activated_awaiting_feature", "rolled_back_running"),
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
            revision = "old" if value["state"] == "rolled_back_running" else "new"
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
