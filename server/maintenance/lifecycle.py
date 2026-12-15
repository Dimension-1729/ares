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
