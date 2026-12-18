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


QUEUE_JOB_LABEL = "ai.hermes.ares-maintenance-queue"
QUEUE_INTERVAL_SECONDS = 300


def _systemd_quote(value):
    escaped = str(value).replace("\\", "\\\\").replace('"', '\\"')
    return '"' + escaped + '"'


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
        if result.returncode != 0:
            # Kept for the caller's local refusal note. Never sent to the App.
            self.last_cli_refusal = {
                "args": list(args),
                "returncode": result.returncode,
                "stderr": bytes(result.stderr or b"")[-2000:].decode(
                    "utf-8", "replace"
                ),
            }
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
        try:
            self.cli("gateway", "stop")
        except Exception as error:
            if str(error) != "native_cli_refused":
                raise
            # The FIRST stop command said no (work started after the idle
            # check). Nothing has been stopped yet; the caller verifies that.
            self.require(False, "gateway_stop_refused")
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

    def _ensure_owned_dir(self, target_dir):
        target_dir = Path(target_dir)
        user_home = Path.home()
        self.owned(user_home, directory=True)
        rel = target_dir.relative_to(user_home)
        current = user_home
        for part in rel.parts:
            current = current / part
            if not current.exists() and not current.is_symlink():
                current.mkdir(mode=0o755)
            self.owned(current, directory=True)

    def _write_owned_file(self, path, data, mode=0o600):
        path = Path(path)
        self.owned(path.parent, directory=True)
        if path.exists() or path.is_symlink():
            self.owned(path)
        tmp = path.with_name(path.name + ".ares-tmp-" + os.urandom(8).hex())
        fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, mode)
        try:
            with os.fdopen(fd, "wb", closefd=False) as stream:
                stream.write(data)
                stream.flush()
                os.fsync(fd)
        finally:
            os.close(fd)
        os.replace(tmp, path)
        dir_fd = os.open(path.parent, os.O_RDONLY)
        try:
            os.fsync(dir_fd)
        finally:
            os.close(dir_fd)

    def install_queue_job(self, runner_path, action):
        self._check_interpreter()
        runner_path = Path(runner_path)
        self.owned(runner_path)
        self.require(
            isinstance(action, str)
            and bool(re.fullmatch(r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", action)),
            "invalid_action",
        )
        if sys.platform == "darwin":
            agents_dir = Path.home() / "Library/LaunchAgents"
            self._ensure_owned_dir(agents_dir)
            plist_path = agents_dir / f"{QUEUE_JOB_LABEL}.plist"
            scope = f"gui/{os.getuid()}"
            target = f"{scope}/{QUEUE_JOB_LABEL}"
            subprocess.run(
                ["/bin/launchctl", "bootout", target],
                stdin=subprocess.DEVNULL,
                capture_output=True,
                timeout=15,
            )
            plist_data = {
                "Label": QUEUE_JOB_LABEL,
                "ProgramArguments": [
                    str(self.python),
                    "-B",
                    str(runner_path),
                    "queueTick",
                    action,
                    "--scheduled",
                ],
                "StartInterval": QUEUE_INTERVAL_SECONDS,
                "RunAtLoad": False,
                "EnvironmentVariables": {
                    "HOME": str(Path.home()),
                    "HERMES_HOME": str(self.home),
                    "PYTHONDONTWRITEBYTECODE": "1",
                },
                "StandardOutPath": str(runner_path.parent / "queue-tick.log"),
                "StandardErrorPath": str(runner_path.parent / "queue-tick.log"),
            }
            self._write_owned_file(
                plist_path, plistlib.dumps(plist_data, sort_keys=True), 0o600
            )
            self.command(["/bin/launchctl", "bootstrap", scope, str(plist_path)])
            return {
                "platform": "darwin",
                "label": QUEUE_JOB_LABEL,
                "scope": scope,
                "path": str(plist_path),
                "interval": QUEUE_INTERVAL_SECONDS,
            }
        if sys.platform == "linux":
            unit_dir = Path.home() / ".config/systemd/user"
            self._ensure_owned_dir(unit_dir)
            service_path = unit_dir / f"{QUEUE_JOB_LABEL}.service"
            timer_path = unit_dir / f"{QUEUE_JOB_LABEL}.timer"
            exec_start = " ".join(
                [
                    _systemd_quote(self.python),
                    "-B",
                    _systemd_quote(runner_path),
                    "queueTick",
                    action,
                    "--scheduled",
                ]
            )
            service_text = (
                "[Unit]\n"
                "Description=Ares Server Maintenance Idle Queue Tick\n\n"
                "[Service]\n"
                "Type=oneshot\n"
                f"Environment={_systemd_quote('HOME=' + str(Path.home()))}\n"
                f"Environment={_systemd_quote('HERMES_HOME=' + str(self.home))}\n"
                'Environment="PYTHONDONTWRITEBYTECODE=1"\n'
                f"ExecStart={exec_start}\n"
            )
            timer_text = (
                "[Unit]\n"
                "Description=Ares Server Maintenance Idle Queue Timer\n\n"
                "[Timer]\n"
                f"OnBootSec={QUEUE_INTERVAL_SECONDS}\n"
                f"OnUnitActiveSec={QUEUE_INTERVAL_SECONDS}\n"
                "AccuracySec=30\n"
                f"Unit={QUEUE_JOB_LABEL}.service\n\n"
                "[Install]\n"
                "WantedBy=timers.target\n"
            )
            self._write_owned_file(service_path, service_text.encode(), 0o600)
            self._write_owned_file(timer_path, timer_text.encode(), 0o600)
            self.command(["/usr/bin/systemctl", "--user", "daemon-reload"])
            self.command(
                [
                    "/usr/bin/systemctl",
                    "--user",
                    "enable",
                    "--now",
                    f"{QUEUE_JOB_LABEL}.timer",
                ]
            )
            return {
                "platform": "linux",
                "label": QUEUE_JOB_LABEL,
                "scope": "user",
                "service_path": str(service_path),
                "timer_path": str(timer_path),
                "interval": QUEUE_INTERVAL_SECONDS,
            }
        self.require(False, "unsupported_supervisor")

    def uninstall_queue_job(self):
        if sys.platform == "darwin":
            plist_path = Path.home() / "Library/LaunchAgents" / f"{QUEUE_JOB_LABEL}.plist"
            target = f"gui/{os.getuid()}/{QUEUE_JOB_LABEL}"
            # Remove the plist BEFORE bootout: when the tick itself is the queue
            # job, bootout SIGTERMs this process, and a surviving plist would be
            # reloaded at every login.
            if plist_path.exists() or plist_path.is_symlink():
                self.owned(plist_path)
                plist_path.unlink()
            subprocess.run(
                ["/bin/launchctl", "bootout", target],
                stdin=subprocess.DEVNULL,
                capture_output=True,
                timeout=15,
            )
            return {"platform": "darwin", "label": QUEUE_JOB_LABEL, "uninstalled": True}
        if sys.platform == "linux":
            unit_dir = Path.home() / ".config/systemd/user"
            service_path = unit_dir / f"{QUEUE_JOB_LABEL}.service"
            timer_path = unit_dir / f"{QUEUE_JOB_LABEL}.timer"
            subprocess.run(
                [
                    "/usr/bin/systemctl",
                    "--user",
                    "disable",
                    "--now",
                    f"{QUEUE_JOB_LABEL}.timer",
                ],
                stdin=subprocess.DEVNULL,
                capture_output=True,
                timeout=15,
            )
            for unit_path in (timer_path, service_path):
                if unit_path.exists() or unit_path.is_symlink():
                    self.owned(unit_path)
                    unit_path.unlink()
            subprocess.run(
                ["/usr/bin/systemctl", "--user", "daemon-reload"],
                stdin=subprocess.DEVNULL,
                capture_output=True,
                timeout=15,
            )
            return {"platform": "linux", "label": QUEUE_JOB_LABEL, "uninstalled": True}
        self.require(False, "unsupported_supervisor")


PROCESS_ID = r"""
import json, sys
sys.path.insert(0, sys.argv[1])
import psutil
from gateway.status import get_process_start_time
p=psutil.Process(int(sys.argv[2]))
print(json.dumps({'pid':p.pid,'uid':p.uids().real,'birth':get_process_start_time(p.pid)}))
"""


PAYLOAD_B64 = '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'
PAYLOAD_SHA256 = 'd01c7c5307036725aed8947320c50a1080a9d6a757b25403d2cd93b6a5ba4fd5'
OPERATOR_READINESS_B64 = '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'
OPERATOR_READINESS_SHA256 = 'eca144ff452fd5c10d7f0c262b432c3888feb312fdf7ab68f757daee1b84305e'
_SELF_SKELETON_B64 = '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'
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
