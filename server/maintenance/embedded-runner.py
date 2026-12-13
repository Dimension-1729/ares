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

"""Owner-scoped native CLI + supervisor lifecycle. Embedded into the pinned runner.

No live agent-side calls live here: the app sends this reviewed code over its
owner-approved SSH channel. Test launchd bootstrap is deliberately external-only.
"""

import json
import fcntl
import os
from pathlib import Path
import plistlib
import re
import shlex
import stat
import subprocess
import sys
import time

# Read-only native inventory. Native collectors may examine local process argv
# internally; ONLY this explicit metadata projection leaves the helper. No argv,
# environment, marker contents, config, prompts or plist body is returned.
PROBE = r"""
import json, os, sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import psutil
from gateway.status import get_process_start_time, runtime_status_is_stale, get_running_pid
from hermes_cli.gateway_migrate_backends import collect_backends
from hermes_cli.gateway_migrate_backends_host import SystemHost
home, core = Path(os.environ['HERMES_HOME']), Path(sys.argv[1])
host = SystemHost(home)
def process(pid):
    p = psutil.Process(pid)
    return {'pid': pid, 'uid': p.uids().real, 'birth': get_process_start_time(pid),
            'parents': [a.pid for a in p.parents()]}
def source(argv):
    exact = {str(core / 'venv/bin/hermes'), str(core / '.hermes/bin/hermes'),
             str(core / 'hermes_cli/main.py'), str(core / 'gateway/run.py')}
    return any(a in exact or ("sys.path.insert(0, " + repr(str(core))) in a for a in argv)
def running_backend_process(pid):
    if type(pid) is not int or pid <= 1:
        return None, False
    try:
        birth = get_process_start_time(pid)
        if birth is None:
            return None, False
        p = psutil.Process(pid)
        if p.status() == psutil.STATUS_ZOMBIE:
            return None, False
        uids = p.uids()
        uid = uids.real
        same_uid = uid == os.getuid() and uids.effective == os.getuid()
        parents = [a.pid for a in p.parents()]
        argv = None
        if same_uid:
            try:
                raw = p.cmdline()
                if isinstance(raw, list) and raw and all(isinstance(a, str) for a in raw):
                    argv = raw
            except Exception:
                argv = None
        after_uids = p.uids()
        if (not p.is_running() or p.status() == psutil.STATUS_ZOMBIE
                or after_uids.real != uid or after_uids.effective != uids.effective
                or get_process_start_time(pid) != birth):
            return None, False
        return {'pid': pid, 'uid': uid, 'birth': birth, 'parents': parents}, (
            same_uid and argv is not None and source(argv)
        )
    except Exception:
        return None, False
result = {'gateway': None, 'backends': [], 'others': []}
path = home / 'gateway_state.json'
record = json.loads(path.read_text()) if path.exists() else {}
pid = record.get('pid')
if type(pid) is int and psutil.pid_exists(pid) and psutil.Process(pid).status() != psutil.STATUS_ZOMBIE:
    p = process(pid)
    if p['birth'] == record.get('start_time'):
        p.update(home_matches=record.get('hermes_home') == str(home), native_owned=get_running_pid(home / 'gateway.pid', cleanup_stale=False) == pid,
                 resume_safe=record.get('argv') in ([str(core / 'hermes_cli/main.py'), 'gateway', 'run'], [str(core / 'gateway/run.py')]),
                 source_matches=source(record.get('argv') or []),
                 state=record.get('gateway_state'), code_sha=record.get('code_sha'), fresh=not runtime_status_is_stale(record),
                 updated_at=record.get('updated_at'), active_agents=record.get('active_agents'),
                 active_work_count=(len(record['active_work']) if isinstance(record.get('active_work'),list)
                                    else 0 if 'active_work' in record and record['active_work'] is None
                                              and record.get('active_agents') == 0 else None))
        result['gateway'] = p
for item in collect_backends():
    same = item.hermes_home == str(home)
    display_src = source(item.argv or [])
    if item.running:
        p, src = running_backend_process(item.pid)
    else:
        p, src = None, False
    if not (same or src or display_src): continue
    entry = {'supervisor': item.supervisor, 'unit': item.unit, 'scope': item.scope,
             'unit_path': item.unit_path, 'running': item.running,
             'home_matches': same, 'source_matches': src}
    if item.running and p is not None:
        turns = host.running_turns(item.pid, p['birth'])
        if get_process_start_time(item.pid) == p['birth']:
            p['turns'] = turns
            entry.update(p)
        else:
            entry['source_matches'] = False
    result['backends'].append(entry)
for directory in [home, *home.glob('profiles/*')]:
    path = directory / 'gateway.pid'
    if not path.exists(): continue
    if directory.is_symlink() or path.is_symlink(): raise ValueError('unsafe_pid_record')
    row = json.loads(path.read_text())
    pid = row.get('pid')
    if type(pid) is not int or row.get('start_time') is None: raise ValueError('unknown_pid_record')
    if psutil.pid_exists(pid) and get_process_start_time(pid) == row['start_time']:
        if not result['gateway'] or pid != result['gateway']['pid']:
            result['others'].append(process(pid))
print(json.dumps(result))
"""

PROCESS_PROBE = r"""
import json, sys
sys.path.insert(0, sys.argv[1])
import psutil
from gateway.status import get_process_start_time
out=[]
for item in json.loads(sys.argv[2]):
    pid=item['pid']
    if psutil.pid_exists(pid) and get_process_start_time(pid)==item['birth']:
        p=psutil.Process(pid)
        if p.status()!=psutil.STATUS_ZOMBIE: out.append(pid)
print(json.dumps(out))
"""


CLI_PLAN = r"""
import json, os, sys
sys.path.insert(0, sys.argv[1])
from hermes_cli import gateway as gw
from gateway.status import get_running_pid, get_process_start_time
kind=gw._installed_service_kind()
path=label=scope=None
if kind=='launchd':
    path=str(gw.get_launchd_plist_path()); label=gw.get_launchd_label(); scope='gui/'+str(os.getuid())
elif kind=='systemd':
    system=gw._select_systemd_scope(False)
    path=str(gw.get_systemd_unit_path(system=system)); label=gw.get_service_name()+'.service'; scope='system' if system else 'user'
pid=get_running_pid(cleanup_stale=False)
print(json.dumps({'home':str(gw.get_hermes_home()), 'core':str(gw.PROJECT_ROOT),
                  'kind':kind,'path':path,'label':label,'scope':scope,'pid':pid,
                  'birth':get_process_start_time(pid) if pid else None}))
"""


class Lifecycle:
    """One frozen topology: native manual daemon, user-systemd or both launchd jobs."""

    def __init__(self, home, core, *, read, require, command, owned, digest):
        self.home, self.core = Path(home), Path(core)
        self.read, self.require, self.command = read, require, command
        self.owned, self.digest = owned, digest
        self.python = self.core / "venv/bin/python"
        require(self.python.exists(), "native_interpreter_missing")
        # Interpreter symlinks are legitimate native venv layout, never write
        # targets. Freeze the resolved executable identity, UID and permissions.
        self.executable = self._signature(self.python)
        self.kind = "manual"
        self.services = []
        if sys.platform == "darwin":
            directory = Path.home() / "Library/LaunchAgents"
            for label in ("ai.hermes.gateway", "ai.hermes.dashboard"):
                path = directory / (label + ".plist")
                if path.exists() or path.is_symlink():
                    self.services.append(self._launchd_definition(path, label))
            if self.services:
                require(
                    any(s["label"] == "ai.hermes.gateway" for s in self.services),
                    "unknown_gateway_service",
                )
                self.kind = "launchd"
        elif sys.platform == "linux":
            directory = Path.home() / ".config/systemd/user"
            for label in ("hermes-gateway.service", "hermes-dashboard.service"):
                path = directory / label
                if path.exists() or path.is_symlink():
                    self.services.append(self._systemd_definition(path, label))
            if self.services:
                require(
                    any(s["label"] == "hermes-gateway.service" for s in self.services),
                    "unknown_gateway_service",
                )
                self.kind = "systemd"
        else:
            require(False, "unsupported_supervisor")
        self.admitted = []

    def _signature(self, path):
        executable = Path(path).resolve(strict=True)
        info = executable.stat()
        self.require(
            info.st_uid in (0, os.getuid())
            and stat.S_ISREG(info.st_mode)
            and not info.st_mode & 0o022,
            "unowned_interpreter",
        )
        self.require(info.st_size <= 64 * 1024 * 1024, "unknown_interpreter")
        return {
            "path": str(executable),
            "device": info.st_dev,
            "inode": info.st_ino,
            "size": info.st_size,
            "mtime": info.st_mtime_ns,
            "sha256": self.digest(executable.read_bytes()),
        }

    def _check_interpreter(self):
        self.require(
            self._signature(self.python) == self.executable, "interpreter_changed"
        )

    def _launchd_definition(self, path, label):
        raw = self.read(path)
        data = plistlib.loads(raw)
        self.require(data.get("Label") == label, "foreign_service")
        env = data.get("EnvironmentVariables") or {}
        self.require(
            isinstance(env, dict)
            and env.get("HERMES_HOME", str(self.home)) == str(self.home)
            and env.get("HOME", str(Path.home())) == str(Path.home()),
            "foreign_home",
        )
        args = data.get("ProgramArguments") or []
        self.require(
            isinstance(args, list) and all(isinstance(a, str) for a in args),
            "unknown_launcher",
        )
        program = data.get("Program") or (args[0] if args else None)
        if label.startswith("ai.hermes.gateway"):
            # Native record + actual ancestry must additionally prove the child
            # of the osascript supervisor; never equate supervisor PID with Core.
            allowed = [
                str(self.core / "venv/bin/hermes"),
                str(self.core / ".hermes/bin/hermes"),
                "/usr/bin/osascript",
            ]
        else:
            allowed = [
                str(self.core / "venv/bin/hermes"),
                str(self.core / ".hermes/bin/hermes"),
            ]
        self.require(program in allowed, "unknown_launcher")
        self.require(isinstance(program, str), "unknown_launcher")
        program = str(program)
        if program != "/usr/bin/osascript":
            self.read(Path(program).resolve(strict=True))
            self.require(
                "dashboard" in args
                if label.startswith("ai.hermes.dashboard")
                else ("gateway" in args and "run" in args),
                "unknown_launcher",
            )
        return {
            "label": label,
            "path": str(path),
            "digest": self.digest(raw),
            "program": program,
            "role": "gateway" if label.startswith("ai.hermes.gateway") else "dashboard",
            "launcher": self._signature(Path(program)),
            "scope": f"gui/{os.getuid()}",
        }

    def _systemd_definition(self, path, label):
        raw = self.read(path)
        environment, starts = [], []
        for line in raw.decode().splitlines():
            if line.startswith("Environment="):
                environment += shlex.split(line.split("=", 1)[1])
            elif line.startswith("ExecStart="):
                starts.append(shlex.split(line.split("=", 1)[1]))
        self.require(
            [v for v in environment if v.startswith("HERMES_HOME=")]
            == [f"HERMES_HOME={self.home}"],
            "foreign_home",
        )
        self.require(
            len(starts) == 1
            and starts[0]
            and starts[0][0]
            in (
                str(self.core / ".hermes/bin/hermes"),
                str(self.core / "venv/bin/hermes"),
                str(self.python),
            ),
            "unknown_launcher",
        )
        self.require(
            ("gateway" in starts[0] and "run" in starts[0])
            if label.startswith("hermes-gateway")
            else "dashboard" in starts[0],
            "unknown_launcher",
        )
        if starts[0][0] != str(self.python):
            self.read(Path(starts[0][0]).resolve(strict=True))
        return {
            "label": label,
            "path": str(path),
            "digest": self.digest(raw),
            "program": starts[0][0],
            "role": "gateway" if label.startswith("hermes-gateway") else "dashboard",
            "launcher": self._signature(Path(starts[0][0])),
            "scope": "user",
        }

    def identity(self):
        return {
            "kind": self.kind,
            "services": self.services,
            "interpreter": self.executable,
        }

    def _env(self):
        # Do NOT remove delegated/context/security markers. Native refusal wins.
        return dict(
            os.environ,
            HERMES_HOME=str(self.home),
            PYTHONDONTWRITEBYTECODE="1",
            PYTHONPATH=str(self.core),
        )

    def _native(self, code, *args):
        self._check_interpreter()
        result = subprocess.run(
            [str(self.python), "-I", "-B", "-c", code, str(self.core), *args],
            cwd=self.core,
            env=self._env(),
            stdin=subprocess.DEVNULL,
            capture_output=True,
            timeout=35,
        )
        self.require(
            result.returncode == 0 and len(result.stdout) <= 1024 * 1024,
            "native_probe_unknown",
        )
        try:
            return json.loads(result.stdout)
        except (ValueError, UnicodeError):
            self.require(False, "native_probe_unknown")

    def snapshot(self):
        value = self._native(PROBE)
        self.require(
            isinstance(value, dict)
            and isinstance(value.get("backends"), list)
            and isinstance(value.get("others"), list),
            "native_probe_unknown",
        )
        return value

    def cli_plan(self, *, stopping=False):
        plan = self._native(CLI_PLAN)
        self.require(
            plan["home"] == str(self.home) and plan["core"] == str(self.core),
            "native_cli_scope_unknown",
        )
        if plan["kind"] is not None:
            self.require(
                any(
                    s["role"] == "gateway"
                    and s["path"] == plan["path"]
                    and s["label"] == plan["label"]
                    and s["scope"] == plan["scope"]
                    for s in self.services
                ),
                "native_cli_scope_unknown",
            )
        if stopping:
            self.require(
                {"pid": plan["pid"], "birth": plan["birth"]} in self.admitted,
                "native_cli_process_changed",
            )
        return plan

    def cli(self, *args):
        self._check_interpreter()
        self.cli_plan(stopping=args == ("gateway", "stop"))
        # These args originate ONLY in fixed methods below. No remote/UI command.
        result = subprocess.run(
            [
                str(self.python),
                "-B",
                "-m",
                "hermes_cli.main",
                *args,
            ],
            cwd=self.core,
            env=self._env(),
            stdin=subprocess.DEVNULL,
            capture_output=True,
            timeout=100,
        )
        self.require(result.returncode == 0, "native_cli_refused")

    def _service(self, service):
        self.require(
            self._signature(Path(service["program"])) == service["launcher"],
            "launcher_changed",
        )
        self.require(
            self.digest(self.read(Path(service["path"]))) == service["digest"],
            "service_changed",
        )
        if self.kind == "systemd":
            fields = "LoadState,ActiveState,SubState,MainPID,ControlPID,FragmentPath,DropInPaths"
            text = self.command(
                [
                    "/usr/bin/systemctl",
                    "--user",
                    "show",
                    service["label"],
                    "--property=" + fields,
                ]
            )
            value = dict(line.split("=", 1) for line in text.splitlines())
            self.require(
                value.get("LoadState") == "loaded"
                and value.get("FragmentPath") == service["path"]
                and value.get("DropInPaths") == "",
                "unknown_supervisor",
            )
            return {
                "loaded": True,
                "running": value.get("ActiveState") == "active",
                "stopped": value.get("ActiveState") == "inactive"
                and value.get("SubState") == "dead"
                and value.get("MainPID") == "0"
                and value.get("ControlPID") == "0",
                "pid": int(value.get("MainPID") or 0),
            }
        target = service["scope"] + "/" + service["label"]
        proc = subprocess.run(
            ["/bin/launchctl", "print", target], capture_output=True, timeout=10
        )
        if proc.returncode:
            # A dead/inaccessible GUI domain is UNKNOWN, not evidence of STOP.
            absent = (
                proc.returncode in (3, 113) and b"Could not find service" in proc.stderr
            )
            self.require(absent, "unknown_supervisor")
            domain = subprocess.run(
                ["/bin/launchctl", "print", service["scope"]],
                capture_output=True,
                timeout=10,
            )
            self.require(domain.returncode == 0, "unknown_supervisor")
            return {"loaded": False, "running": False, "stopped": True, "pid": 0}
        text = proc.stdout.decode()

        def field(name):
            match = re.search(r"^\s*" + re.escape(name) + r" = (.+)$", text, re.M)
            return match.group(1).strip().strip('"') if match else None

        self.require(
            field("path") == service["path"] and field("program") == service["program"],
            "foreign_service",
        )
        pid = int(field("pid") or 0)
        return {
            "loaded": True,
            "running": field("state") == "running" and pid > 1,
            "stopped": False,
            "pid": pid,
        }

    def other_gateways(self, expected_pid, expected_birth=None):
        profiles = self.home / "profiles"
        if not profiles.exists() and not profiles.is_symlink():
            return
        self.owned(profiles, directory=True)
        others = []
        for profile in profiles.iterdir():
            if not (profile.is_dir() or profile.is_symlink()):
                continue
            self.owned(profile, directory=True)
            lock = profile / "gateway.lock"
            if lock.exists() or lock.is_symlink():
                self.owned(lock)
                fd = os.open(lock, os.O_RDWR | os.O_NOFOLLOW)
                try:
                    try:
                        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    except BlockingIOError:
                        # The real 750 multiplexer holds each served profile's
                        # lock without a profile gateway.pid. Attribute ONLY a
                        # native lock record of the already-verified root PID
                        # and birth. Empty/stale/foreign holders remain UNKNOWN.
                        self.require(
                            expected_pid > 1 and expected_birth is not None,
                            "unknown_other_gateway",
                        )
                        try:
                            record = json.loads(self.read(lock))
                        except ValueError:
                            self.require(False, "unknown_other_gateway")
                        self.require(
                            expected_pid > 1
                            and expected_birth is not None
                            and type(record.get("pid")) is int
                            and type(record.get("start_time")) is int
                            and record.get("pid") == expected_pid
                            and record.get("start_time") == expected_birth
                            and record.get("kind") == "hermes-gateway"
                            and record.get("hermes_home") == str(profile),
                            "unknown_other_gateway",
                        )
                finally:
                    os.close(fd)
            path = profile / "gateway.pid"
            if path.exists() or path.is_symlink():
                record = json.loads(self.read(path))
                self.require(
                    type(record.get("pid")) is int
                    and record["pid"] > 1
                    and type(record.get("start_time")) is int,
                    "unknown_other_gateway",
                )
                if record["pid"] != expected_pid:
                    others.append({"pid": record["pid"], "birth": record["start_time"]})
        if others:
            self.require(
                self._native(PROCESS_PROBE, json.dumps(others)) == [],
                "other_gateway_running",
            )

    def _validate(self, value, *, idle=False):
        root = value["gateway"]

        self.require(
            isinstance(root, dict)
            and root.get("uid") == os.getuid()
            and root.get("birth") is not None
            and root.get("home_matches") is True
            and root.get("native_owned") is True
            and root.get("state") == "running"
            and root.get("fresh") is True
            and root.get("source_matches") is True,
            "unknown_process",
        )
        self.other_gateways(root["pid"], root["birth"])
        self.require(value["others"] == [], "other_gateway_running")
        if self.kind == "manual":
            self.require(root.get("resume_safe") is True, "unknown_launcher")
        allowed = {(s["label"], s["scope"]) for s in self.services}
        statuses = {s["label"]: self._service(s) for s in self.services}
        self.require(
            all(state["running"] for state in statuses.values()), "unknown_supervisor"
        )
        for service in self.services:
            if service["role"] == "dashboard":
                self.require(
                    any(
                        b.get("running")
                        and b.get("unit") == service["label"]
                        and b.get("scope") == service["scope"]
                        for b in value["backends"]
                    ),
                    "unknown_consumer",
                )
        gateway_label = next(
            (s["label"] for s in self.services if s["role"] == "gateway"), None
        )
        if self.services:
            owner = statuses[gateway_label]
            self.require(
                owner["running"]
                and (owner["pid"] == root["pid"] or owner["pid"] in root["parents"]),
                "foreign_process",
            )
        for backend in value["backends"]:
            self.require(
                backend.get("home_matches") is True
                and backend.get("source_matches") is True,
                "foreign_consumer",
            )
            self.require(
                (backend.get("unit"), backend.get("scope")) in allowed,
                "unknown_consumer",
            )
            if backend.get("running"):
                self.require(
                    backend.get("uid") == os.getuid()
                    and backend.get("birth") is not None,
                    "foreign_process",
                )
                owner = statuses[backend["unit"]]
                self.require(
                    owner["running"]
                    and (
                        owner["pid"] == backend["pid"]
                        or owner["pid"] in backend["parents"]
                    ),
                    "foreign_process",
                )
                if idle:
                    self.require(type(backend.get("turns")) is int, "unknown_work")
                    self.require(backend["turns"] == 0, "busy")
        if idle:
            # The actual 750 checkout producer heartbeats every 30s and defines
            # staleness in gateway.status. Even when an authenticated 564
            # overlay is active, Git HEAD remains 750c82d8... so code_sha is 750;
            # never relax code_sha or pretend Git HEAD moved.
            self.require(root.get("fresh") is True, "unknown_work")
            self.require(
                root.get("state") == "running"
                and root.get("code_sha") == "750c82d8c6ea29fe0d431cd71d4baef86692eb64"
                and type(root.get("active_agents")) is int
                and type(root.get("active_work_count")) is int,
                "unknown_work",
            )
            self.require(
                root["active_agents"] == 0 and root["active_work_count"] == 0, "busy"
            )
        return root["pid"]

    def idle(self):
        value = self.snapshot()
        pid = self._validate(value, idle=True)
        self.admitted = [
            {k: p[k] for k in ("pid", "birth")}
            for p in [
                value["gateway"],
                *[b for b in value["backends"] if b.get("running")],
            ]
        ]
        # Freeze supervisor wrappers too, including osascript, so surviving
        # wrappers/children cannot be mistaken for an inactive Core process.
        for service in self.services:
            status = self._service(service)
            if status["pid"] > 1 and status["pid"] not in [
                p["pid"] for p in self.admitted
            ]:
                child = self._native(PROCESS_ID, str(status["pid"]))
                self.require(child.get("uid") == os.getuid(), "foreign_process")
                self.admitted.append({"pid": child["pid"], "birth": child["birth"]})
        return pid

    def running(self):
        return self._validate(self.snapshot())

    def stop(self):
        previous = list(self.admitted)
        self.idle()
        self.require(not previous or previous == self.admitted, "consumers_changed")
        # Preserve native non-TTY busy/session guards. NEVER --yes/--interrupt.
        self.cli("gateway", "stop")
        for service in self.services:
            if service["role"] == "gateway" and self.kind == "launchd":
                # The native CLI normally unloads it. For a declared wrapper
                # still loaded, stop that EXACT owned job; never a guessed PID.
                if self._service(service)["loaded"]:
                    self.command(
                        [
                            "/bin/launchctl",
                            "bootout",
                            service["scope"] + "/" + service["label"],
                        ]
                    )
            if service["role"] == "dashboard":
                fresh = self.snapshot()
                for backend in fresh["backends"]:
                    self.require(
                        backend.get("home_matches") is True
                        and backend.get("source_matches") is True,
                        "foreign_consumer",
                    )
                    if backend.get("running"):
                        self.require(type(backend.get("turns")) is int, "unknown_work")
                        self.require(backend["turns"] == 0, "busy")
                if self.kind == "launchd":
                    self.command(
                        [
                            "/bin/launchctl",
                            "bootout",
                            service["scope"] + "/" + service["label"],
                        ]
                    )
                else:
                    self.command(
                        ["/usr/bin/systemctl", "--user", "stop", service["label"]]
                    )
        # The supported backend CLI is home-scoped, invoked without any force or
        # restart option AFTER its KeepAlive supervisor is stopped/unloaded.
        if any(s["role"] == "dashboard" for s in self.services):
            self.cli("dashboard", "--stop")
        deadline = time.monotonic() + 90
        while True:
            try:
                self.stopped()
                return
            except Exception as error:
                if str(error) not in ("not_stopped", "native_probe_unknown"):
                    raise
                self.require(time.monotonic() < deadline, "stop_readback_unknown")
                time.sleep(0.2)

    def stopped(self):
        self.other_gateways(0)
        for service in self.services:
            self.require(self._service(service)["stopped"], "not_stopped")
        live = self._native(PROCESS_PROBE, json.dumps(self.admitted))
        self.require(live == [], "not_stopped")
        value = self.snapshot()
        self.require(
            value["gateway"] is None
            and value["others"] == []
            and not any(b.get("running") for b in value["backends"]),
            "not_stopped",
        )

    def start(self):
        self.stopped()
        if self.kind == "manual":
            plan = self.cli_plan()
            self.require(
                plan["kind"] is None and plan["pid"] is None, "native_cli_scope_unknown"
            )
            subprocess.Popen(
                [
                    str(self.python),
                    "-B",
                    "-m",
                    "hermes_cli.main",
                    "gateway",
                    "run",
                ],
                cwd=self.core,
                env=self._env(),
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
        else:
            # Start the frozen existing definitions directly. Native `gateway
            # start` may regenerate a plist/unit; maintenance must not rewrite
            # the owner's launcher or its environment. These public supervisor
            # verbs execute the SAME native CLI already bound by ExecStart.
            for service in self.services:
                if self.kind == "launchd":
                    self.command(
                        [
                            "/bin/launchctl",
                            "bootstrap",
                            service["scope"],
                            service["path"],
                        ]
                    )
                    self.command(
                        [
                            "/bin/launchctl",
                            "kickstart",
                            service["scope"] + "/" + service["label"],
                        ]
                    )
                else:
                    self.command(
                        ["/usr/bin/systemctl", "--user", "start", service["label"]]
                    )
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            try:
                return self.running()
            except Exception:
                # Observation only; never repeat any start/bootstrap command.
                time.sleep(0.2)
        self.require(False, "activation_readback_unknown")


PROCESS_ID = r"""
import json, sys
sys.path.insert(0, sys.argv[1])
import psutil
from gateway.status import get_process_start_time
p=psutil.Process(int(sys.argv[2]))
print(json.dumps({'pid':p.pid,'uid':p.uids().real,'birth':get_process_start_time(p.pid)}))
"""


PAYLOAD_B64 = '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'
PAYLOAD_SHA256 = '4748d36ef17ba0d6fde89c1424a34333c2aef296ad4f19ae1c9c0f79016beb3c'
CHECKOUT_BASE = "750c82d8c6ea29fe0d431cd71d4baef86692eb64"
BASE = CHECKOUT_BASE
FILE_BASELINE_SOURCE = "564bda68b45727d59f9aff3aab05787b59f43994"
PRIOR_SOURCE = FILE_BASELINE_SOURCE
PRIOR_PAYLOAD_SHA256 = "9133acad2d22a08d6eb438c6b4e4ce87fdc3e5d3548d9c1cffb70054791b0a1c"
SOURCE = "18b1fff45306c3b7aa7ac608655158dd81606a5d"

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
        "gateway/hosted_room_observation.py",
        "gateway/hosted_rooms.py",
        "gateway/session_group_controls.py",
        "gateway/session_hosted_rpc.py",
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
