#!/usr/bin/env python3
"""Ares owner-authorised SSH maintenance, not a Hermes plugin or native freeze API.

Fixed default-home, Linux user-systemd contract. Unknown launchers/platforms fail
closed. No update CLI, network, config writes, git reset/stash or automatic retry.
The release builder embeds the separately audited delta below.
"""

import base64
import contextlib
from datetime import datetime, timezone
import fcntl
import hashlib
import json
import os
from pathlib import Path

import shlex
import stat
import subprocess
import sys
import time
import uuid
import zlib

PAYLOAD_B64 = None
PAYLOAD_SHA256 = None
BASE = "750c82d8c6ea29fe0d431cd71d4baef86692eb64"
SOURCE = "564bda68b45727d59f9aff3aab05787b59f43994"
ALLOWED = frozenset(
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
OPERATIONS = frozenset(("stage", "apply", "activate", "rollback", "receipt"))


class Refused(Exception):
    pass


def require(test, reason):
    if not test:
        raise Refused(reason)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode()


def owned(path, *, directory=False):
    """No symlinks in ancestry; leaf is account-owned, private from other writers."""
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


def command(argv, *, cwd=None):
    env = dict(os.environ, GIT_OPTIONAL_LOCKS="0")
    result = subprocess.run(
        argv,
        cwd=cwd,
        stdin=subprocess.DEVNULL,
        env=env,
        capture_output=True,
        timeout=100,
        check=False,
    )
    require(
        result.returncode == 0 and len(result.stdout) < 1024 * 1024, "command_refused"
    )
    return result.stdout.decode().strip()


def payload():
    encoded = PAYLOAD_B64
    if not isinstance(encoded, str):
        raise Refused("unbuilt_runner")
    data = zlib.decompress(base64.b64decode(encoded))
    require(digest(data) == PAYLOAD_SHA256, "payload_digest")
    value = json.loads(data)
    require(
        value["schema"] == 1 and value["base"] == BASE and value["source"] == SOURCE,
        "payload_source",
    )
    require(set(value["files"]) == ALLOWED, "payload_paths")
    for entry in value["files"].values():
        require(
            digest(base64.b64decode(entry["bytes"], validate=True)) == entry["new"],
            "payload_digest",
        )
    return value


class UserSystemd:
    """Supported supervisor lifecycle; never send a signal to a guessed PID.

    This intentionally does not adopt custom/s6/system/launchd units. Discovery
    proves the exact unit, account, source launcher and home, before stop or start.
    """

    UNIT = "hermes-gateway.service"

    def __init__(self, home, core):
        require(sys.platform == "linux", "unsupported_supervisor")
        self.home, self.core = home, core
        self.unit = Path.home() / ".config/systemd/user" / self.UNIT
        self.definition = digest(read(self.unit))
        lines = read(self.unit).decode().splitlines()
        env = []
        starts = []
        for line in lines:
            if line.startswith("Environment="):
                env.extend(shlex.split(line.split("=", 1)[1]))
            if line.startswith("ExecStart="):
                starts.append(shlex.split(line.split("=", 1)[1]))
        require(
            [value for value in env if value.startswith("HERMES_HOME=")]
            == [f"HERMES_HOME={home}"],
            "foreign_home",
        )
        allowed = [
            [str(core / ".hermes/bin/hermes"), "gateway", "run"],
            [str(core / "venv/bin/python"), "-m", "hermes_cli.main", "gateway", "run"],
        ]
        require(len(starts) == 1 and starts[0] in allowed, "unsupported_launcher")
        self.argv = starts[0]
        self.launcher = Path(self.argv[0])
        self.launcher_digest = digest(read(self.launcher))
        # No custom drop-ins or aliases, no foreign unit adoption, no daemon-reload.
        state = self.status()
        require(
            state["FragmentPath"] == str(self.unit) and not state["DropInPaths"],
            "foreign_service",
        )
        require(
            state["KillSignal"] in ("15", "SIGTERM") and state["SendSIGKILL"] == "no",
            "force_stop_not_supported",
        )

    def status(self):
        require(digest(read(self.unit)) == self.definition, "service_changed")
        require(digest(read(self.launcher)) == self.launcher_digest, "launcher_changed")
        fields = (
            "LoadState",
            "ActiveState",
            "SubState",
            "MainPID",
            "ControlPID",
            "FragmentPath",
            "DropInPaths",
            "KillSignal",
            "SendSIGKILL",
        )
        text = command(
            [
                "/usr/bin/systemctl",
                "--user",
                "show",
                self.UNIT,
                "--property=" + ",".join(fields),
            ]
        )
        value = dict(line.split("=", 1) for line in text.splitlines())
        require(
            set(value) == set(fields) and value["LoadState"] == "loaded",
            "unknown_supervisor",
        )
        require(
            value["FragmentPath"] == str(self.unit) and not value["DropInPaths"],
            "foreign_service",
        )
        require(
            value["KillSignal"] in ("15", "SIGTERM") and value["SendSIGKILL"] == "no",
            "force_stop_not_supported",
        )
        return value

    def identity(self):
        return {
            "kind": "systemd_user",
            "unit_sha256": self.definition,
            "launcher_sha256": self.launcher_digest,
            "unit": str(self.unit),
            "argv": self.argv,
        }

    def running(self):
        state = self.status()
        require(
            state["ActiveState"] == "active"
            and state["SubState"] == "running"
            and state["ControlPID"] == "0",
            "unknown_supervisor",
        )
        pid = int(state["MainPID"])
        require(pid > 1, "unknown_process")
        proc = Path("/proc") / str(pid)
        require(proc.stat().st_uid == os.getuid(), "foreign_process")

        # MainPID plus kernel cgroup membership names the exact owned service;
        # it is not a process-name/argv scan. Native launchers exec Python, so
        # comparing live argv with ExecStart would reject genuine PM launchers.
        cgroups = (proc / "cgroup").read_text().splitlines()
        require(
            any(line.split(":", 2)[-1].endswith("/" + self.UNIT) for line in cgroups),
            "foreign_process",
        )
        record = json.loads(read(self.home / "gateway.pid"))
        require(
            record.get("pid") == pid
            and record.get("kind") == "hermes-gateway"
            and record.get("hermes_home") == str(self.home)
            and record.get("argv")
            == [str(self.core / "hermes_cli/main.py"), "gateway", "run"],
            "unknown_process",
        )
        # Native gateway.status records /proc stat field 22 on Linux. sys.argv
        # is intentionally normalized by _record_argv and is NOT kernel argv.
        proc_stat = (proc / "stat").read_text().rsplit(")", 1)[1].split()
        require(
            type(record.get("start_time")) is int
            and record["start_time"] == int(proc_stat[19]),
            "process_changed",
        )
        require(self.status()["MainPID"] == str(pid), "process_changed")
        env = (proc / "environ").read_bytes().split(b"\0")
        require(f"HERMES_HOME={self.home}".encode() in env, "foreign_process")
        return pid

    def other_gateways(self, expected_pid):
        # A standalone profile using this checkout must not remain live while
        # the host service is maintained. Never stop it or adopt another unit.
        homes = [self.home]
        profiles = self.home / "profiles"
        if profiles.exists() or profiles.is_symlink():
            owned(profiles, directory=True)
            for profile in profiles.iterdir():
                if profile.is_dir() or profile.is_symlink():
                    owned(profile, directory=True)
                    homes.append(profile)
        for home in homes:
            lock = home / "gateway.lock"
            if home != self.home and (lock.exists() or lock.is_symlink()):
                # An independently held profile lock is not absence, even if
                # its PID file is missing or stale. Do not stop that consumer.
                owned(lock)
                descriptor = os.open(lock, os.O_RDWR | os.O_NOFOLLOW)
                try:
                    try:
                        fcntl.flock(descriptor, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    except BlockingIOError:
                        raise Refused("unknown_other_gateway") from None
                finally:
                    os.close(descriptor)
            path = home / "gateway.pid"
            if not path.exists() and not path.is_symlink():
                continue
            record = json.loads(read(path))
            pid = record.get("pid")
            require(
                type(pid) is int and pid > 1 and type(record.get("start_time")) is int,
                "unknown_other_gateway",
            )
            if pid == expected_pid:
                continue
            process = Path("/proc") / str(pid)
            try:
                fields = (process / "stat").read_text().rsplit(")", 1)[1].split()
            except FileNotFoundError:
                continue  # A stale PID record, not a live process.
            require(process.stat().st_uid == os.getuid(), "unknown_other_gateway")
            require(int(fields[19]) != record["start_time"], "other_gateway_running")

    def idle(self):
        pid = self.running()
        self.other_gateways(pid)
        state = json.loads(read(self.home / "gateway_state.json"))
        require(type(state.get("pid")) is int and state["pid"] == pid, "unknown_work")
        stamp = state.get("updated_at")
        if isinstance(stamp, str):
            parsed = datetime.fromisoformat(stamp.replace("Z", "+00:00"))
            stamp = (
                parsed if parsed.tzinfo else parsed.replace(tzinfo=timezone.utc)
            ).timestamp()
        require(
            type(stamp) in (int, float) and 0 <= time.time() - stamp <= 10,
            "unknown_work",
        )
        require(
            state.get("kind") == "hermes-gateway"
            and state.get("hermes_home") == str(self.home)
            and state.get("gateway_state") == "running"
            and state.get("code_sha") == BASE,
            "unknown_work",
        )
        require(
            type(state.get("active_agents")) is int
            and isinstance(state.get("active_work"), list),
            "unknown_work",
        )
        require(state["active_agents"] == 0 and state["active_work"] == [], "busy")
        return pid

    def stop(self):
        self.idle()
        command(["/usr/bin/systemctl", "--user", "stop", self.UNIT])
        self.stopped()

    def stopped(self):
        state = self.status()
        require(
            state["ActiveState"] == "inactive"
            and state["SubState"] == "dead"
            and state["MainPID"] == "0"
            and state["ControlPID"] == "0",
            "not_stopped",
        )
        self.other_gateways(0)

    def start(self):
        self.stopped()
        command(["/usr/bin/systemctl", "--user", "start", self.UNIT])
        deadline = time.monotonic() + 30
        while True:
            try:
                return self.running()
            except FileNotFoundError:
                # Type=simple returns before native boot publishes gateway.pid.
                pass
            except Refused as error:
                if str(error) not in ("unknown_supervisor", "unknown_process"):
                    raise
            require(time.monotonic() < deadline, "activation_readback_unknown")
            # Observational bounded polling only. Never repeats systemctl start.
            time.sleep(0.2)


class Maintenance:
    def __init__(self, home, release, lifecycle_factory=UserSystemd):
        self.home = Path(home)
        self.core = self.home / "hermes-agent"
        owned(self.home, directory=True)
        owned(self.core, directory=True)
        self.release = release
        self.factory = lifecycle_factory
        self.store = self.home / ".ares-maintenance"

    def baseline(self):
        owned(self.core / ".git", directory=True)
        require(
            command(
                ["/usr/bin/git", "-c", "core.fsmonitor=false", "rev-parse", "HEAD"],
                cwd=self.core,
            )
            == BASE,
            "unsupported_baseline",
        )
        # Git metadata is never changed. Unrelated provider/local edits survive.
        dirty = command(
            [
                "/usr/bin/git",
                "-c",
                "core.fsmonitor=false",
                "status",
                "--porcelain",
                "--untracked-files=all",
                "--",
                *sorted(ALLOWED),
            ],
            cwd=self.core,
        )
        require(not dirty, "target_conflict")
        self.hashes("old")

    def hashes(self, revision):
        for name, entry in self.release["files"].items():
            path = self.core / name
            # Validate existing ancestors even for an intentionally absent new file.
            ancestor = path.parent
            while not ancestor.exists() and not ancestor.is_symlink():
                ancestor = ancestor.parent
            owned(ancestor, directory=True)
            expected = entry[revision]
            if expected is None:
                require(not path.exists() and not path.is_symlink(), "target_conflict")
            else:
                require(digest(read(path)) == expected, "target_conflict")

    def binding(self, lifecycle):
        st = owned(self.core, directory=True)
        return {
            "uid": os.getuid(),
            "core": str(self.core),
            "home": str(self.home),
            "device": st.st_dev,
            "inode": st.st_ino,
            "supervisor": lifecycle.identity(),
            "payload": PAYLOAD_SHA256,
            "source": SOURCE,
            "base": BASE,
        }

    @contextlib.contextmanager
    def stopped_lock(self, lifecycle):
        lifecycle.stopped()
        path = self.home / "gateway.lock"
        # After supervisor STOP proof only, acquire the same cooperative native
        # POSIX lock inode (normal shutdown may have removed the old file). Never
        # replace an existing inode, and never treat this as a live atomic pause.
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
            lifecycle.stopped()
            yield
        finally:
            os.close(fd)

    def run(self, operation, action):
        require(
            operation in OPERATIONS and str(uuid.UUID(action)) == action,
            "invalid_action",
        )
        if operation == "receipt":
            # Observational only: never discover, stop, apply, start or "repair".
            return json.loads(read(self.store / action / "receipt.json"))
        if not self.store.exists():
            require(operation == "stage", "missing_action")
            self.store.mkdir(mode=0o700)
        owned(self.store, directory=True)
        lock_path = self.store / "maintenance.lock"
        fd = os.open(lock_path, os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW, 0o600)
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
        if operation == "stage" and directory.exists():
            return json.loads(read(receipt_path))  # Idempotent; never re-stage.
        lifecycle = self.factory(self.home, self.core)
        binding = self.binding(lifecycle)
        if operation == "stage":
            self.baseline()
            pid = lifecycle.idle()
            directory.mkdir(mode=0o700)
            write_new(directory / "manifest.json", canonical(self.release))
            write_new(directory / "LICENSE", self.release["license"].encode())
            write_new(directory / "NOTICE", self.release["notice"].encode())
            for index, (name, entry) in enumerate(
                sorted(self.release["files"].items())
            ):
                if entry["old"] is not None:
                    write_new(directory / f"backup-{index}", read(self.core / name))
            value = {
                "schema": 1,
                "action": action,
                "state": "staged",
                "binding": binding,
                "source": SOURCE,
                "payload": PAYLOAD_SHA256,
                "feature": self.release["feature"],
                "pid": pid,
            }
            write_new(receipt_path, canonical(value))
            return value
        value = json.loads(read(receipt_path))
        require(
            value["binding"] == binding and value["action"] == action, "binding_changed"
        )
        require(
            digest(read(directory / "manifest.json")) == PAYLOAD_SHA256,
            "staged_payload_changed",
        )
        allowed = {
            "apply": "staged",
            "activate": "applied_awaiting_activation",
            "rollback": "applied_awaiting_activation",
        }
        require(value["state"] == allowed[operation], "read_receipt_no_retry")
        if operation == "activate":
            self.hashes("new")
            lifecycle.stopped()
            value["state"] = "activating"
            replace(receipt_path, canonical(value))
            # Once admitted, a disconnect cannot redirect this to another host.
            pid = lifecycle.start()
            self.hashes("new")
            value.update(state="activated_awaiting_feature", pid=pid)
            replace(receipt_path, canonical(value))
            return value
        if operation == "rollback":
            # Validate EVERY snapshot before restoring ANY file. Corruption or
            # later local changes may never produce a partially accepted rollback.
            self.hashes("new")
            for index, (_, entry) in enumerate(sorted(self.release["files"].items())):
                if entry["old"] is not None:
                    require(
                        digest(read(directory / f"backup-{index}")) == entry["old"],
                        "backup_changed",
                    )
        if operation == "apply":
            self.baseline()
            lifecycle.idle()
            value["state"] = "stopping"
            replace(receipt_path, canonical(value))
            lifecycle.stop()
        # No code write occurs until the exact supervisor is down AND the existing
        # native runtime lock is acquired. No force/retry path exists.
        with self.stopped_lock(lifecycle):
            self.hashes("old" if operation == "apply" else "new")
            value["state"] = "applying" if operation == "apply" else "rolling_back"
            replace(receipt_path, canonical(value))
            for index, (name, entry) in enumerate(
                sorted(self.release["files"].items())
            ):
                lifecycle.stopped()
                path = self.core / name
                if operation == "apply":
                    if not path.parent.exists():
                        require(
                            path.parent == self.core / "gateway/room_work",
                            "unexpected_directory",
                        )
                        path.parent.mkdir(mode=0o755)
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
                    path.unlink()
                else:
                    data = read(directory / f"backup-{index}")
                    require(digest(data) == entry["old"], "backup_changed")
                    replace(path, data, stat.S_IMODE(path.stat().st_mode))
            self.hashes("new" if operation == "apply" else "old")
            value["state"] = (
                "applied_awaiting_activation"
                if operation == "apply"
                else "rolled_back_stopped"
            )
            replace(receipt_path, canonical(value))
        return value


def main():
    operation, action = sys.argv[1:]
    try:
        engine = Maintenance(Path.home() / ".hermes", payload())
        result = engine.run(operation, action)
    except Exception as error:
        # Do not mislabel an uncertain effect "refused". A durable transitional
        # state survives. Receipt never retries it. Only safe reason codes escape.
        result = {
            "schema": 1,
            "action": action,
            "state": "unknown",
            "source": SOURCE,
            "payload": PAYLOAD_SHA256,
            "reason": str(error) if isinstance(error, Refused) else "operation_unknown",
        }
        try:
            path = engine.store / action / "receipt.json"
            previous = json.loads(read(path))
            result = {**previous, "reason": result["reason"]}
        except Exception:
            if isinstance(error, Refused):
                result["state"] = "refused"
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
