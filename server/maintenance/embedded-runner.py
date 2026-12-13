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

    def _native(self, code, *args, env_override=None):
        self._check_interpreter()
        env = self._env()
        if env_override:
            env.update(env_override)
        result = subprocess.run(
            [str(self.python), "-I", "-B", "-c", code, str(self.core), *args],
            cwd=self.core,
            env=env,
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

    def other_gateways(self, expected_pid, expected_birth=None, *, allowed_voice=None):
        profiles = self.home / "profiles"
        if not profiles.exists() and not profiles.is_symlink():
            return
        self.owned(profiles, directory=True)
        voice_home = profiles / "voice"
        others = []
        for profile in profiles.iterdir():
            if not (profile.is_dir() or profile.is_symlink()):
                continue
            self.owned(profile, directory=True)
            is_allowed_voice = (
                allowed_voice is not None
                and profile == voice_home
                and profile.name == "voice"
                and profile.parent == profiles
            )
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
                        # and birth (or the explicitly verified restored Voice
                        # PID/birth during post-restore readback ONLY).
                        try:
                            record = json.loads(self.read(lock))
                        except ValueError:
                            self.require(False, "unknown_other_gateway")
                        root_match = (
                            expected_pid > 1
                            and expected_birth is not None
                            and not record.get("purpose")
                            and type(record.get("pid")) is int
                            and type(record.get("start_time")) is int
                            and record.get("pid") == expected_pid
                            and record.get("start_time") == expected_birth
                            and record.get("kind") == "hermes-gateway"
                            and record.get("hermes_home") == str(profile)
                        )
                        voice_match = (
                            is_allowed_voice
                            and not record.get("purpose")
                            and type(record.get("pid")) is int
                            and type(record.get("start_time")) is int
                            and record.get("pid") == allowed_voice[0]
                            and record.get("start_time") == allowed_voice[1]
                            and record.get("kind") == "hermes-gateway"
                            and record.get("hermes_home") == str(voice_home)
                        )
                        self.require(root_match or voice_match, "unknown_other_gateway")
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
                    if not (
                        is_allowed_voice
                        and record["pid"] == allowed_voice[0]
                        and record["start_time"] == allowed_voice[1]
                    ):
                        others.append(
                            {"pid": record["pid"], "birth": record["start_time"]}
                        )
        if others:
            self.require(
                self._native(PROCESS_PROBE, json.dumps(others)) == [],
                "other_gateway_running",
            )

    def _validate(self, value, *, idle=False, allowed_voice=None):
        if allowed_voice is not None:
            self.require(not idle, "invalid_action")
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
        self.other_gateways(
            root["pid"], root["birth"], allowed_voice=allowed_voice
        )
        if allowed_voice is None:
            self.require(value["others"] == [], "other_gateway_running")
        else:
            v_pid, v_birth = allowed_voice
            others = value["others"]
            self.require(
                len(others) == 1
                and isinstance(others[0], dict)
                and others[0].get("pid") == v_pid
                and others[0].get("birth") == v_birth
                and others[0].get("uid") == os.getuid(),
                "other_gateway_running",
            )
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

    def _voice_home(self):
        return self.home / "profiles" / "voice"

    def _voice_argv_matches_core(self, argv):
        if (
            not isinstance(argv, list)
            or not argv
            or not all(isinstance(a, str) for a in argv)
        ):
            return False
        exact = {
            str(self.core / "venv/bin/hermes"),
            str(self.core / ".hermes/bin/hermes"),
            str(self.core / "hermes_cli/main.py"),
            str(self.core / "gateway/run.py"),
        }
        needle = "sys.path.insert(0, " + repr(str(self.core)) + ")"
        return any(a in exact or needle in a for a in argv)

    def voice_cli_plan(self, *, stopping=False, expected_pid=None, expected_birth=None):
        voice_home = self._voice_home()
        self.owned(voice_home, directory=True)
        plan = self._native(CLI_PLAN, env_override={"HERMES_HOME": str(voice_home)})
        self.require(isinstance(plan, dict), "voice_cli_scope_unknown")
        self.require(
            plan.get("home") == str(voice_home)
            and plan.get("core") == str(self.core),
            "voice_cli_scope_unknown",
        )
        kind = plan.get("kind")
        self.require(kind in (None, "launchd", "systemd"), "voice_cli_scope_unknown")
        root_labels = {s["label"] for s in self.services}
        root_paths = {s["path"] for s in self.services}
        if kind == "launchd":
            self.require(
                plan.get("label") == "ai.hermes.gateway-voice"
                and plan.get("scope") == f"gui/{os.getuid()}"
                and isinstance(plan.get("path"), str)
                and plan["label"] not in root_labels
                and plan["path"] not in root_paths,
                "voice_cli_scope_unknown",
            )
            plist_path = Path(plan["path"])
            if plist_path.exists() or plist_path.is_symlink():
                self.owned(plist_path)
        elif kind == "systemd":
            self.require(
                plan.get("label") == "hermes-gateway-voice.service"
                and plan.get("scope") == "user"
                and isinstance(plan.get("path"), str)
                and plan["label"] not in root_labels
                and plan["path"] not in root_paths,
                "voice_cli_scope_unknown",
            )
            unit_path = Path(plan["path"])
            if unit_path.exists() or unit_path.is_symlink():
                self.owned(unit_path)
        else:
            self.require(
                plan.get("label") is None and plan.get("path") is None,
                "voice_cli_scope_unknown",
            )
        if stopping:
            self.require(
                type(expected_pid) is int
                and expected_pid > 1
                and type(expected_birth) is int
                and plan.get("pid") == expected_pid
                and plan.get("birth") == expected_birth,
                "voice_cli_process_changed",
            )
        else:
            self.require(plan.get("pid") is None, "voice_already_running")
        return {
            "kind": kind,
            "label": plan.get("label"),
            "scope": plan.get("scope"),
            "path": plan.get("path"),
            "home": plan["home"],
            "core": plan["core"],
            "pid": plan.get("pid"),
            "birth": plan.get("birth"),
        }

    def voice_stopped(self, *, expected_pid=None, expected_birth=None):
        voice_home = self._voice_home()
        self.owned(voice_home, directory=True)
        lock_path = voice_home / "gateway.lock"
        if lock_path.exists() or lock_path.is_symlink():
            self.owned(lock_path)
            fd = os.open(lock_path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
            try:
                try:
                    fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                except BlockingIOError:
                    self.require(False, "voice_not_stopped")
            finally:
                os.close(fd)
        candidates = []
        if type(expected_pid) is int and expected_pid > 1 and type(expected_birth) is int:
            candidates.append({"pid": expected_pid, "birth": expected_birth})
        pid_path = voice_home / "gateway.pid"
        if pid_path.exists() or pid_path.is_symlink():
            try:
                record = json.loads(self.read(pid_path))
            except (ValueError, UnicodeError):
                self.require(False, "invalid_voice_pid_record")
            self.require(
                isinstance(record, dict)
                and type(record.get("pid")) is int
                and record["pid"] > 1
                and type(record.get("start_time")) is int,
                "invalid_voice_pid_record",
            )
            pair = {"pid": record["pid"], "birth": record["start_time"]}
            if pair not in candidates:
                candidates.append(pair)
        if candidates:
            live = self._native(PROCESS_PROBE, json.dumps(candidates))
            self.require(live == [], "voice_not_stopped")
        snap = self.snapshot()
        self.require(snap["others"] == [], "voice_not_stopped")

    def voice_running(
        self,
        *,
        voice_probe_code,
        expected_base,
        previous_pid=None,
        previous_birth=None,
    ):
        voice_home = self._voice_home()
        self.owned(voice_home, directory=True)
        lock_path = voice_home / "gateway.lock"
        self.require(lock_path.exists() or lock_path.is_symlink(), "voice_not_running")
        self.owned(lock_path)
        fd = os.open(lock_path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        try:
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                held = False
            except BlockingIOError:
                held = True
        finally:
            os.close(fd)
        self.require(held, "voice_not_running")
        try:
            lock_rec = json.loads(self.read(lock_path))
        except (ValueError, UnicodeError):
            self.require(False, "voice_lock_mismatch")
        pid_path = voice_home / "gateway.pid"
        self.require(pid_path.exists() or pid_path.is_symlink(), "voice_not_running")
        try:
            pid_rec = json.loads(self.read(pid_path))
        except (ValueError, UnicodeError):
            self.require(False, "invalid_voice_pid_record")
        self.require(
            isinstance(lock_rec, dict)
            and isinstance(pid_rec, dict)
            and not lock_rec.get("purpose")
            and lock_rec.get("kind") == "hermes-gateway"
            and lock_rec.get("hermes_home") == str(voice_home)
            and pid_rec.get("kind") == "hermes-gateway"
            and pid_rec.get("hermes_home") == str(voice_home)
            and type(pid_rec.get("pid")) is int
            and pid_rec["pid"] > 1
            and type(pid_rec.get("start_time")) is int
            and lock_rec.get("pid") == pid_rec["pid"]
            and lock_rec.get("start_time") == pid_rec["start_time"]
            and self._voice_argv_matches_core(pid_rec.get("argv")),
            "voice_identity_mismatch",
        )
        v_pid = pid_rec["pid"]
        v_birth = pid_rec["start_time"]
        if previous_pid is not None and previous_birth is not None:
            self.require(
                (v_pid, v_birth) != (previous_pid, previous_birth),
                "voice_not_fresh_process",
            )
        state_path = voice_home / "gateway_state.json"
        self.require(state_path.exists() or state_path.is_symlink(), "voice_state_missing")
        self.read(state_path)
        v_probe = self._native(
            voice_probe_code, str(voice_home), str(v_pid), str(v_birth)
        )
        self.require(
            isinstance(v_probe, dict)
            and v_probe.get("alive") is True
            and v_probe.get("same_uid") is True
            and v_probe.get("uid") == os.getuid()
            and v_probe.get("birth_matches") is True
            and v_probe.get("birth") == v_birth
            and v_probe.get("native_owned") is True
            and v_probe.get("source_matches") is True
            and v_probe.get("gateway_cmdline_matches") is True
            and v_probe.get("profile_cmdline_matches") is True
            and v_probe.get("state_present") is True
            and v_probe.get("state_valid") is True
            and v_probe.get("state_pid_matches") is True
            and v_probe.get("state_birth_matches") is True
            and v_probe.get("state_home_matches") is True
            and v_probe.get("state") == "running"
            and v_probe.get("fresh") is True
            and v_probe.get("code_sha") == expected_base
            and type(v_probe.get("active_agents")) is int
            and v_probe["active_agents"] >= 0
            and type(v_probe.get("active_work_count")) is int
            and v_probe["active_work_count"] >= 0,
            "voice_restore_unverified",
        )
        return {
            "pid": v_pid,
            "birth": v_birth,
            "uid": v_probe["uid"],
            "home": str(voice_home),
            "code_sha": v_probe["code_sha"],
        }

    def voice_stop(self, expected_pid, expected_birth, *, expected_plan=None):
        self._check_interpreter()
        plan = self.voice_cli_plan(
            stopping=True, expected_pid=expected_pid, expected_birth=expected_birth
        )
        if expected_plan is not None:
            actual = {
                k: plan[k] for k in ("kind", "label", "scope", "path", "home", "core")
            }
            self.require(actual == expected_plan, "voice_cli_plan_changed")
        # Public canonical CLI for ONLY the explicitly approved 'voice' profile.
        # Preserves all HERMES environment/ancestry markers; no force or retries.
        result = subprocess.run(
            [
                str(self.python),
                "-B",
                "-m",
                "hermes_cli.main",
                "-p",
                "voice",
                "gateway",
                "stop",
            ],
            cwd=self.core,
            env=self._env(),
            stdin=subprocess.DEVNULL,
            capture_output=True,
            timeout=180,
        )
        self.require(result.returncode == 0, "voice_stop_refused")
        deadline = time.monotonic() + 90
        while True:
            try:
                self.voice_stopped(
                    expected_pid=expected_pid, expected_birth=expected_birth
                )
                return
            except Exception as error:
                if str(error) not in ("voice_not_stopped", "native_probe_unknown"):
                    raise
                self.require(time.monotonic() < deadline, "voice_stop_readback_unknown")
                time.sleep(0.2)

    def voice_start(
        self,
        *,
        voice_probe_code,
        expected_base,
        expected_plan=None,
        previous_pid=None,
        previous_birth=None,
    ):
        self._check_interpreter()
        self.voice_stopped(expected_pid=previous_pid, expected_birth=previous_birth)
        plan = self.voice_cli_plan(stopping=False)
        if expected_plan is not None:
            actual = {
                k: plan[k] for k in ("kind", "label", "scope", "path", "home", "core")
            }
            self.require(actual == expected_plan, "voice_cli_plan_changed")
        # Public canonical CLI for ONLY the explicitly approved 'voice' profile.
        # Preserves all HERMES environment/ancestry markers; never retries start.
        result = subprocess.run(
            [
                str(self.python),
                "-B",
                "-m",
                "hermes_cli.main",
                "-p",
                "voice",
                "gateway",
                "start",
            ],
            cwd=self.core,
            env=self._env(),
            stdin=subprocess.DEVNULL,
            capture_output=True,
            timeout=180,
        )
        self.require(result.returncode == 0, "voice_start_refused")
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            try:
                return self.voice_running(
                    voice_probe_code=voice_probe_code,
                    expected_base=expected_base,
                    previous_pid=previous_pid,
                    previous_birth=previous_birth,
                )
            except Exception:
                # Observation only; never repeat the start command.
                time.sleep(0.2)
        self.require(False, "voice_restore_readback_unknown")

    def running_with_verified_voice(
        self, voice_pid, voice_birth, *, voice_probe_code, expected_base
    ):
        live_voice = self.voice_running(
            voice_probe_code=voice_probe_code, expected_base=expected_base
        )
        self.require(
            live_voice["pid"] == voice_pid and live_voice["birth"] == voice_birth,
            "voice_process_mismatch",
        )
        return self._validate(
            self.snapshot(), allowed_voice=(voice_pid, voice_birth)
        )


PROCESS_ID = r"""
import json, sys
sys.path.insert(0, sys.argv[1])
import psutil
from gateway.status import get_process_start_time
p=psutil.Process(int(sys.argv[2]))
print(json.dumps({'pid':p.pid,'uid':p.uids().real,'birth':get_process_start_time(p.pid)}))
"""


PAYLOAD_B64 = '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'
PAYLOAD_SHA256 = 'afc3ea69a4519dc628c6d90190e958490a3dc9664d758e3aea24496b9096be3c'
OPERATOR_READINESS_B64 = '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'
OPERATOR_READINESS_SHA256 = 'eca144ff452fd5c10d7f0c262b432c3888feb312fdf7ab68f757daee1b84305e'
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
            # Recheck all 26 preimages + protected state right before recording intent.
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
