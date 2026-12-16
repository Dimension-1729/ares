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
PAYLOAD_SHA256 = 'b6ecd3bf7daaa6e6be92c014b9f49b7be60a7b89e0d027e97ab76587ce8555f6'
OPERATOR_READINESS_B64 = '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'
OPERATOR_READINESS_SHA256 = 'eca144ff452fd5c10d7f0c262b432c3888feb312fdf7ab68f757daee1b84305e'
_SELF_SKELETON_B64 = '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'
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
