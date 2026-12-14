"""Offline unit tests for read-only operator-plan readiness preview.

All tests run strictly inside isolated tempDirs under TMPDIR with synthetic
plists, real OS flock locks, process doubles, and in-process VOICE_PROBE
execution (including against real baseline-750 gateway.status contracts).
No live user home, service CLI, or network call is ever invoked.
Explicitly NOT live native lifecycle or update acceptance proof.
"""

from __future__ import annotations

import contextlib
import fcntl
import hashlib
import io
import json
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import types
import unittest
from unittest.mock import patch

import psutil

import lifecycle
import operator_readiness as op
import runner as canonical_runner

HERE = Path(__file__).resolve().parent
SCRATCH = Path(os.environ.get("TMPDIR", tempfile.gettempdir())).resolve()
CORE_SOURCE = Path(
    os.environ.get(
        "ARES_NATIVE_CORE_SOURCE",
        "/Volumes/Storage/Hermes/workspace/hermes-group-completion-wake",
    )
)


class _FakeProcess:
    def __init__(
        self,
        pid,
        *,
        uid=None,
        euid=None,
        parents=(1,),
        cmdline=None,
        cmdline_error=None,
        status=psutil.STATUS_RUNNING,
        running=True,
        running_after_cmdline=None,
        uid_after_cmdline=None,
    ):
        self.pid = pid
        self._uid = os.getuid() if uid is None else uid
        self._euid = self._uid if euid is None else euid
        self._parents = list(parents)
        self._cmdline = cmdline
        self._cmdline_error = cmdline_error
        self._status = status
        self._running = running
        self._running_after_cmdline = (
            running if running_after_cmdline is None else running_after_cmdline
        )
        self._uid_after_cmdline = uid_after_cmdline
        self._cmdline_called = False
        self.cmdline_calls = 0

    def status(self):
        return self._status

    def uids(self):
        uid = (
            self._uid_after_cmdline
            if self._cmdline_called and self._uid_after_cmdline is not None
            else self._uid
        )
        euid = (
            self._euid
            if not self._cmdline_called
            else (uid if self._uid_after_cmdline is not None else self._euid)
        )
        return types.SimpleNamespace(real=uid, effective=euid, saved=uid)

    def parents(self):
        return [types.SimpleNamespace(pid=p) for p in self._parents]

    def is_running(self):
        return self._running_after_cmdline if self._cmdline_called else self._running

    def cmdline(self):
        self._cmdline_called = True
        self.cmdline_calls += 1
        if self._cmdline_error is not None:
            raise self._cmdline_error
        return list(self._cmdline) if isinstance(self._cmdline, list) else self._cmdline


def _voice_runtime_command_argv(core: Path, *, profile: str = "voice", extra_args=()):
    """Exact baseline-750 _launchers.runtime_command kernel argv shape."""
    bootstrap = (
        "import os, sys, runpy; "
        "os.environ.pop('PYTHONHOME', None); os.environ.pop('PYTHONPATH', None); "
        "os.environ.pop('VIRTUAL_ENV', None); "
        f"sys.path.insert(0, {str(core)!r}); "
        "sys._hermes_pin_default_home = True; "
        "import hermes_bootstrap; "
        "runpy.run_module('hermes_cli.main', run_name='__main__', alter_sys=True)"
    )
    return [
        "/opt/homebrew/opt/python@3.14/bin/python3.14",
        "-I",
        "-c",
        bootstrap,
        "--profile",
        profile,
        "gateway",
        "run",
        "--replace",
        *extra_args,
    ]


def _snapshot_tree(root: Path) -> dict[str, tuple[str, int, int, str]]:
    """Capture non-symlink filesystem metadata + file digests to prove zero writes."""
    state: dict[str, tuple[str, int, int, str]] = {}
    for dirpath, dirnames, filenames in os.walk(root, followlinks=False):
        dirnames.sort()
        filenames.sort()
        for name in filenames:
            p = Path(dirpath) / name
            rel = str(p.relative_to(root))
            st = p.lstat()
            if os.path.islink(p):
                state[rel] = ("link", st.st_size, st.st_mtime_ns, os.readlink(p))
            else:
                try:
                    digest = hashlib.sha256(p.read_bytes()).hexdigest()
                except OSError:
                    digest = "<unreadable>"
                state[rel] = ("file", st.st_size, st.st_mtime_ns, digest)
    return state


class OperatorReadinessTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(
            prefix="ares-op-ready-", dir=SCRATCH
        )
        self.root = Path(self.temp.name)
        self.home = self.root / ".hermes"
        self.core = self.home / "hermes-agent"
        self.core.mkdir(parents=True, mode=0o700)
        self.python = self.core / "venv/bin/python"
        self.python.parent.mkdir(parents=True, mode=0o700)
        self.python.write_text("# synthetic interpreter, never executed\n")
        self.python.chmod(0o700)
        self.hermes = self.python.with_name("hermes")
        self.hermes.write_text("# synthetic launcher, never executed\n")
        self.hermes.chmod(0o700)

        # Synthetic secret/config sentinels that must NEVER be read or leaked.
        (self.home / "config.yaml").write_text("api_key: DO_NOT_LEAK_CONFIG\n")
        (self.home / ".env").write_text("SECRET_TOKEN=DO_NOT_LEAK_DOTENV\n")

        self.launch_agents = self.root / "Library/LaunchAgents"
        self.launch_agents.mkdir(parents=True, mode=0o700)
        for role in ("gateway", "dashboard"):
            plist = {
                "Label": "ai.hermes." + role,
                "KeepAlive": True,
                "EnvironmentVariables": {
                    "HERMES_HOME": str(self.home),
                    "HOME": str(self.root),
                    "SYNTHETIC_SECRET": "DO_NOT_LEAK_PLIST_ENV",
                },
                "ProgramArguments": (
                    ["/usr/bin/osascript", "-e", "synthetic wrapper"]
                    if role == "gateway"
                    else [str(self.hermes), "dashboard", "--tui"]
                ),
            }
            (self.launch_agents / f"ai.hermes.{role}.plist").write_bytes(
                plistlib.dumps(plist)
            )

        self.gateway_wrapper_pid = 10100
        self.root_pid = 75485
        self.root_birth = 500001
        self.dashboard_pid = 75614
        self.dashboard_birth = 500002
        self.voice_pid = 75900
        self.voice_birth = 500900

        self.root_active_agents: int | None = 0
        self.root_active_work_count: int | None = 0
        self.root_fresh = True
        self.root_state = "running"
        self.root_code_sha = canonical_runner.BASE
        self.root_source_matches = True
        self.root_home_matches = True
        self.root_native_owned = True
        self.root_parents = [self.gateway_wrapper_pid, 1]

        self.dashboard_source_matches = True
        self.dashboard_home_matches = True
        self.dashboard_turns: int | None = 0
        self.dashboard_unit = "ai.hermes.dashboard"
        self.dashboard_running = True
        self.extra_backends: list[dict] = []
        self.extra_others: list[dict] = []

        self.cli_plan_override: dict | None = None
        self.live_pids: dict[int, int] = {}
        self.voice_probe_processes: dict[int, _FakeProcess] = {}
        self.voice_probe_births: dict[int, int | None] = {}
        self.voice_native_running_pid: int | None = None
        self.voice_probe_override: dict | None = None

        self.open_locks: list[int] = []
        self.invoked_commands: list[list[str]] = []

    def tearDown(self):
        for fd in self.open_locks:
            with contextlib.suppress(OSError):
                os.close(fd)
        self.open_locks.clear()
        self.temp.cleanup()

    def _hold_lock(self, path: Path, payload: dict | str | bytes) -> int:
        path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        fd = os.open(path, os.O_RDWR | os.O_CREAT, 0o600)
        self.open_locks.append(fd)
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        os.ftruncate(fd, 0)
        os.lseek(fd, 0, os.SEEK_SET)
        if isinstance(payload, dict):
            data = json.dumps(payload).encode()
        elif isinstance(payload, str):
            data = payload.encode()
        else:
            data = payload
        os.write(fd, data)
        os.fsync(fd)
        return fd

    def _setup_live_voice(
        self,
        *,
        hold_lock: bool = True,
        write_pid: bool = True,
        write_state: bool = True,
        voice_pid: int | None = None,
        voice_birth: int | None = None,
        voice_uid: int | None = None,
        voice_euid: int | None = None,
        pid_record_override: dict | None = None,
        lock_record_override: dict | str | None = None,
        state_record_override: dict | None = None,
        cmdline: list[str] | None = None,
        native_owned: bool = True,
        in_live_table: bool = True,
        in_snapshot_others: bool = True,
    ) -> Path:
        v_pid = self.voice_pid if voice_pid is None else voice_pid
        v_birth = self.voice_birth if voice_birth is None else voice_birth
        v_uid = os.getuid() if voice_uid is None else voice_uid
        voice_home = self.home / "profiles/voice"
        voice_home.mkdir(parents=True, exist_ok=True, mode=0o700)
        (self.home / "profiles").chmod(0o700)
        voice_home.chmod(0o700)

        pid_rec = {
            "pid": v_pid,
            "kind": "hermes-gateway",
            "argv": [
                str(self.core / "hermes_cli/main.py"),
                "--profile",
                "voice",
                "gateway",
                "run",
                "--sentinel=DO_NOT_LEAK_PID_ARGV",
            ],
            "start_time": v_birth,
            "hermes_home": str(voice_home),
        }
        if pid_record_override is not None:
            pid_rec = pid_record_override
        if write_pid:
            (voice_home / "gateway.pid").write_text(json.dumps(pid_rec))
            (voice_home / "gateway.pid").chmod(0o600)

        lock_rec = (
            lock_record_override
            if lock_record_override is not None
            else {
                "pid": v_pid,
                "kind": "hermes-gateway",
                "argv": pid_rec.get("argv", []),
                "start_time": v_birth,
                "hermes_home": str(voice_home),
            }
        )
        if hold_lock:
            self._hold_lock(voice_home / "gateway.lock", lock_rec)

        if write_state:
            state_rec = (
                state_record_override
                if state_record_override is not None
                else {
                    "pid": v_pid,
                    "start_time": v_birth,
                    "hermes_home": str(voice_home),
                    "gateway_state": "running",
                    "code_sha": canonical_runner.BASE,
                    "updated_at": "2026-12-13T00:00:00+00:00",
                    "active_agents": 0,
                    "active_work": None,
                }
            )
            (voice_home / "gateway_state.json").write_text(json.dumps(state_rec))
            (voice_home / "gateway_state.json").chmod(0o600)

        if in_live_table:
            self.live_pids[v_pid] = v_birth
        if in_snapshot_others:
            self.extra_others.append(
                {"pid": v_pid, "uid": v_uid, "birth": v_birth, "parents": [1]}
            )

        kernel_argv = (
            cmdline
            if cmdline is not None
            else _voice_runtime_command_argv(
                self.core, extra_args=("--sentinel=DO_NOT_LEAK_KERNEL_ARGV",)
            )
        )
        self.voice_probe_processes[v_pid] = _FakeProcess(
            v_pid,
            uid=v_uid,
            euid=voice_euid,
            parents=(1,),
            cmdline=kernel_argv,
        )
        self.voice_probe_births[v_pid] = v_birth
        self.voice_native_running_pid = v_pid if native_owned else None
        return voice_home

    def _exec_voice_probe_inprocess(self, core_arg: str, voice_home_arg: str, pid_arg: str, birth_arg: str):
        """Execute real operator_readiness.VOICE_PROBE against isolated synthetic modules."""
        if self.voice_probe_override is not None:
            return dict(self.voice_probe_override)

        gateway_mod = types.ModuleType("gateway")
        gateway_mod.__path__ = []
        status_mod = types.ModuleType("gateway.status")

        def get_process_start_time(pid):
            val = self.voice_probe_births.get(pid)
            return val(pid) if callable(val) else val

        def looks_like_gateway_runtime_command_line(cmd: str | None) -> bool:
            return bool(cmd) and "gateway" in cmd and ("run" in cmd or "restart" in cmd)

        def profile_flag_value(cmd: str) -> str | None:
            toks = cmd.split()
            for i, tok in enumerate(toks):
                if tok.startswith("--profile="):
                    return tok.partition("=")[2].lower()
                if tok in ("-p", "--profile") and i + 1 < len(toks):
                    return toks[i + 1].lower()
            return None

        def command_line_names_hermes_home(cmd_lc: str, home_lc: str) -> bool:
            return f"hermes_home={home_lc}" in cmd_lc

        status_mod.get_process_start_time = get_process_start_time
        status_mod.get_running_pid = (
            lambda _path, cleanup_stale=False: self.voice_native_running_pid
        )
        status_mod.runtime_status_is_stale = lambda _rec: False
        status_mod.looks_like_gateway_runtime_command_line = (
            looks_like_gateway_runtime_command_line
        )
        status_mod.profile_flag_value = profile_flag_value
        status_mod.command_line_names_hermes_home = command_line_names_hermes_home

        psutil_mod = types.ModuleType("psutil")
        psutil_mod.STATUS_ZOMBIE = psutil.STATUS_ZOMBIE
        psutil_mod.NoSuchProcess = psutil.NoSuchProcess
        psutil_mod.AccessDenied = psutil.AccessDenied
        psutil_mod.ZombieProcess = psutil.ZombieProcess

        def _proc(pid):
            p = self.voice_probe_processes.get(pid)
            if p is None:
                raise psutil.NoSuchProcess(pid)
            if isinstance(p, BaseException):
                raise p
            return p

        psutil_mod.Process = _proc
        psutil_mod.pid_exists = lambda pid: pid in self.voice_probe_processes and not isinstance(
            self.voice_probe_processes[pid], BaseException
        )

        modules = {
            "gateway": gateway_mod,
            "gateway.status": status_mod,
            "psutil": psutil_mod,
        }
        stdout = io.StringIO()
        saved_path = list(sys.path)
        try:
            with (
                patch.dict(sys.modules, modules),
                patch.object(sys, "argv", ["-c", core_arg, voice_home_arg, pid_arg, birth_arg]),
                contextlib.redirect_stdout(stdout),
            ):
                exec(compile(op.VOICE_PROBE, "<voice_probe>", "exec"), {"__name__": "__main__"})
        finally:
            sys.path[:] = saved_path
        return json.loads(stdout.getvalue())

    def _build_snapshot(self):
        root = {
            "pid": self.root_pid,
            "uid": os.getuid(),
            "birth": self.root_birth,
            "parents": list(self.root_parents),
            "home_matches": self.root_home_matches,
            "native_owned": self.root_native_owned,
            "source_matches": self.root_source_matches,
            "resume_safe": True,
            "state": self.root_state,
            "code_sha": self.root_code_sha,
            "fresh": self.root_fresh,
            "updated_at": "2026-12-13T00:00:00+00:00",
            "active_agents": self.root_active_agents,
            "active_work_count": self.root_active_work_count,
        }
        dash = {
            "supervisor": "launchd",
            "unit": self.dashboard_unit,
            "scope": f"gui/{os.getuid()}",
            "unit_path": str(self.launch_agents / "ai.hermes.dashboard.plist"),
            "running": self.dashboard_running,
            "home_matches": self.dashboard_home_matches,
            "source_matches": self.dashboard_source_matches,
            "pid": self.dashboard_pid,
            "uid": os.getuid(),
            "birth": self.dashboard_birth,
            "parents": [1],
            "turns": self.dashboard_turns,
        }
        return {
            "gateway": root,
            "backends": [dash, *self.extra_backends],
            "others": list(self.extra_others),
        }

    def _run_readiness(
        self,
        *,
        allow_standalone_profile: str | None = None,
        runner_path: Path | str | None = None,
        snapshot_override: dict | None = None,
        use_cli: bool = False,
    ):
        def fake_subprocess_run(argv, **_kwargs):
            self.invoked_commands.append(list(argv))
            # Only read-only launchctl print is ever permitted here!
            self.assertEqual(argv[:2], ["/bin/launchctl", "print"])
            target = argv[2]
            if target == f"gui/{os.getuid()}":
                return subprocess.CompletedProcess(argv, 0, b"accessible domain", b"")
            role = target.rsplit(".", 1)[1]
            program = "/usr/bin/osascript" if role == "gateway" else str(self.hermes)
            pid = self.gateway_wrapper_pid if role == "gateway" else self.dashboard_pid
            text = (
                f"path = {self.launch_agents / f'ai.hermes.{role}.plist'}\n"
                f"program = {program}\n"
                f"state = running\n"
                f"pid = {pid}\n"
            )
            return subprocess.CompletedProcess(argv, 0, text.encode(), b"")

        orig_lifecycle = canonical_runner.lifecycle

        def make_host(home_p, core_p):
            host = orig_lifecycle(home_p, core_p)

            def fake_native(code, *args):
                if code == lifecycle.PROBE:
                    return (
                        snapshot_override
                        if snapshot_override is not None
                        else self._build_snapshot()
                    )
                if code == lifecycle.CLI_PLAN:
                    if self.cli_plan_override is not None:
                        return dict(self.cli_plan_override)
                    return {
                        "home": str(self.home),
                        "core": str(self.core),
                        "kind": "launchd",
                        "path": str(self.launch_agents / "ai.hermes.gateway.plist"),
                        "label": "ai.hermes.gateway",
                        "scope": f"gui/{os.getuid()}",
                        "pid": self.root_pid,
                        "birth": self.root_birth,
                    }
                if code == lifecycle.PROCESS_PROBE:
                    items = json.loads(args[0])
                    return [
                        item["pid"]
                        for item in items
                        if self.live_pids.get(item["pid"]) == item["birth"]
                    ]
                if code == op.VOICE_PROBE:
                    return self._exec_voice_probe_inprocess(
                        str(self.core), args[0], args[1], args[2]
                    )
                raise AssertionError(f"unexpected native probe code: {code[:60]!r}")

            host._native = fake_native
            return host

        original_sig = lifecycle.Lifecycle._signature

        def fake_sig(host_self, path):
            if str(path) == "/usr/bin/osascript":
                return {"path": str(path), "sha256": "synthetic_platform_binary"}
            return original_sig(host_self, path)

        with (
            patch.object(sys, "platform", "darwin"),
            patch.object(Path, "home", return_value=self.root),
            patch.object(lifecycle.Lifecycle, "_signature", fake_sig),
            patch.object(lifecycle.subprocess, "run", side_effect=fake_subprocess_run),
        ):
            if use_cli:
                buf = io.StringIO()
                argv = ["--home", str(self.home), "--core", str(self.core)]
                if runner_path is not None:
                    argv += ["--runner", str(runner_path)]
                if allow_standalone_profile is not None:
                    argv += ["--allow-standalone-profile", allow_standalone_profile]
                with (
                    patch.object(op, "check_operator_readiness", wraps=op.check_operator_readiness),
                    patch.object(canonical_runner, "lifecycle", side_effect=make_host),
                    contextlib.redirect_stdout(buf),
                ):
                    exit_code = op.main(argv)
                return json.loads(buf.getvalue()), exit_code, buf.getvalue()

            res = op.check_operator_readiness(
                self.home,
                core=self.core,
                runner_path=runner_path,
                allow_standalone_profile=allow_standalone_profile,
                lifecycle_factory=make_host,
            )
            return res, (0 if res["plan_ready"] else 1), json.dumps(res, sort_keys=True)

    # ---- Pre-Voice-stop gate tests (mock wrapper integration) ----

    def test_ready_preview_with_opted_in_verified_voice_sets_pending_voice_stop(self):
        self._setup_live_voice()
        before_tree = _snapshot_tree(self.root)
        voice_stop_calls = 0

        res, code, raw = self._run_readiness(allow_standalone_profile="voice")
        if res["plan_ready"] and res["canonical_admission_pending_voice_stop"]:
            voice_stop_calls += 1

        self.assertEqual(code, 0)
        self.assertTrue(res["plan_ready"])
        self.assertEqual(res["status"], "ready_for_voice_stop_plan")
        self.assertFalse(res["canonical_maintenance_admission"])
        self.assertTrue(res["canonical_admission_pending_voice_stop"])
        self.assertTrue(res["requires_canonical_runner_guards_after_voice_stop"])
        self.assertFalse(res["policy"]["mutating_actions_performed"])
        self.assertEqual(res["reasons"], [])
        self.assertTrue(res["voice"]["live"])
        self.assertTrue(res["voice"]["verified"])
        self.assertEqual(res["voice"]["pid"], self.voice_pid)
        self.assertEqual(voice_stop_calls, 1)

        # Zero user-file writes and zero secret/argv/env leaks.
        self.assertEqual(_snapshot_tree(self.root), before_tree)
        for forbidden in (
            "DO_NOT_LEAK_CONFIG",
            "DO_NOT_LEAK_DOTENV",
            "DO_NOT_LEAK_PLIST_ENV",
            "DO_NOT_LEAK_PID_ARGV",
            "DO_NOT_LEAK_KERNEL_ARGV",
            "ProgramArguments",
            '"argv"',
            '"env"',
        ):
            self.assertNotIn(forbidden, raw)

    def test_ready_preview_when_voice_already_stopped_sets_pending_false(self):
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 0)
        self.assertTrue(res["plan_ready"])
        self.assertEqual(res["status"], "ready_no_voice_stop_needed")
        self.assertFalse(res["canonical_maintenance_admission"])
        self.assertFalse(res["canonical_admission_pending_voice_stop"])
        self.assertFalse(res["voice"]["live"])

    def test_original_dashboard_source_false_blocks_before_mock_voice_stop(self):
        """Regression: prior wrapper stopped Voice THEN discovered foreign_consumer."""
        self._setup_live_voice()
        self.dashboard_source_matches = False
        voice_stop_called = False

        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        if res["plan_ready"]:
            voice_stop_called = True

        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertEqual(res["status"], "blocked")
        self.assertIn("foreign_backend_source", res["reasons"])
        self.assertFalse(voice_stop_called)
        self.assertTrue(res["canonical_admission_pending_voice_stop"])

    def test_live_mac_busy_root_and_unknown_work_blocks_before_mock_voice_stop(self):
        """Regression for real live snapshot: active_agents=4, active_work_count=None."""
        self._setup_live_voice()
        self.root_active_agents = 4
        self.root_active_work_count = None
        voice_stop_called = False

        res, code, raw = self._run_readiness(allow_standalone_profile="voice")
        if res["plan_ready"]:
            voice_stop_called = True

        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertEqual(res["status"], "blocked")
        self.assertIn("root_busy", res["reasons"])
        self.assertIn("root_active_work_unknown", res["reasons"])
        self.assertEqual(res["root"]["gateway"]["active_agents"], 4)
        self.assertIsNone(res["root"]["gateway"]["active_work_count"])
        self.assertTrue(res["root"]["gateway"]["busy"])
        self.assertTrue(res["root"]["gateway"]["work_unknown"])
        self.assertFalse(res["root"]["gateway"]["idle"])
        self.assertFalse(voice_stop_called)
        self.assertIn("active_agents=4", res["summary"])
        self.assertNotIn("DO_NOT_LEAK", raw)

    def test_missing_root_active_agents_or_backend_turns_stays_unknown(self):
        self._setup_live_voice()
        self.root_active_agents = None
        self.dashboard_turns = None
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("root_active_agents_unknown", res["reasons"])
        self.assertIn("backend_turns_unknown", res["reasons"])

    def test_busy_dashboard_backend_blocks_before_mock_voice_stop(self):
        self._setup_live_voice()
        self.dashboard_turns = 2
        voice_stop_called = False
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        if res["plan_ready"]:
            voice_stop_called = True
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("backend_busy", res["reasons"])
        self.assertFalse(voice_stop_called)

    # ---- Opt-in and profile boundary tests ----

    def test_opt_in_absent_rejects_live_voice(self):
        self._setup_live_voice()
        res, code, _ = self._run_readiness(allow_standalone_profile=None)
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertEqual(res["status"], "blocked")
        self.assertIn("voice_allowance_required", res["reasons"])
        self.assertIn("other_gateway_running", res["reasons"])
        self.assertTrue(res["voice"]["live"])
        self.assertFalse(res["voice"]["verified"])
        self.assertTrue(res["canonical_admission_pending_voice_stop"])

    def test_unsupported_opt_in_profile_names_are_refused(self):
        for bad in ("ops", "voice-2", "../voice", "*", "", "VOICE", "default"):
            res, code, _ = self._run_readiness(allow_standalone_profile=bad)
            self.assertEqual(code, 1, msg=f"expected block for {bad!r}")
            self.assertFalse(res["plan_ready"])
            self.assertEqual(res["reasons"], ["unsupported_standalone_profile"])

    def test_foreign_extra_profile_refused_even_with_voice_opt_in(self):
        self._setup_live_voice()
        ops_home = self.home / "profiles/ops"
        ops_home.mkdir(parents=True, exist_ok=True, mode=0o700)
        ops_pid, ops_birth = 76111, 501111
        ops_rec = {
            "pid": ops_pid,
            "kind": "hermes-gateway",
            "argv": [str(self.core / "hermes_cli/main.py"), "--profile", "ops", "gateway", "run"],
            "start_time": ops_birth,
            "hermes_home": str(ops_home),
        }
        (ops_home / "gateway.pid").write_text(json.dumps(ops_rec))
        self._hold_lock(ops_home / "gateway.lock", ops_rec)
        self.live_pids[ops_pid] = ops_birth
        self.extra_others.append(
            {"pid": ops_pid, "uid": os.getuid(), "birth": ops_birth, "parents": [1]}
        )

        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("unknown_other_gateway", res["reasons"])
        self.assertIn("other_gateway_running", res["reasons"])

    def test_foreign_backend_sharing_core_refused_even_with_voice_opt_in(self):
        self._setup_live_voice()
        self.extra_backends.append(
            {
                "supervisor": "launchd",
                "unit": "ai.hermes.voice-dashboard",
                "scope": f"gui/{os.getuid()}",
                "unit_path": str(self.launch_agents / "ai.hermes.voice-dashboard.plist"),
                "running": True,
                "home_matches": False,
                "source_matches": True,
                "pid": 75999,
                "uid": os.getuid(),
                "birth": 500999,
                "parents": [1],
                "turns": 0,
            }
        )
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("foreign_backend_home", res["reasons"])
        self.assertIn("unknown_backend_consumer", res["reasons"])

    def test_root_multiplexed_profile_lock_admitted_alongside_voice(self):
        self._setup_live_voice()
        mux_home = self.home / "profiles/ha"
        mux_home.mkdir(parents=True, exist_ok=True, mode=0o700)
        self._hold_lock(
            mux_home / "gateway.lock",
            {
                "pid": self.root_pid,
                "start_time": self.root_birth,
                "kind": "hermes-gateway",
                "hermes_home": str(mux_home),
            },
        )
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 0)
        self.assertTrue(res["plan_ready"])
        self.assertEqual(res["profiles"]["multiplexed_count"], 1)

    # ---- Voice strict identity / metadata / kernel fail-closed tests ----

    def test_voice_wrong_uid_refused_without_reading_cmdline(self):
        wrong_uid = os.getuid() + 1
        self._setup_live_voice(voice_uid=wrong_uid, voice_euid=wrong_uid)
        proc = self.voice_probe_processes[self.voice_pid]
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("voice_uid_mismatch", res["reasons"])
        self.assertEqual(proc.cmdline_calls, 0)

    def test_voice_recycled_pid_and_birth_mismatch_refused(self):
        self._setup_live_voice()
        # Live birth differs from recorded birth -> recycled PID!
        self.voice_probe_births[self.voice_pid] = self.voice_birth + 42
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("voice_birth_mismatch", res["reasons"])

    def test_voice_stale_pid_record_while_lock_held_refused(self):
        self._setup_live_voice(in_live_table=False, in_snapshot_others=False)
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("voice_pid_record_stale", res["reasons"])
        self.assertTrue(res["voice"]["stale_pid_record"])

    def test_voice_live_pid_without_held_lock_refused(self):
        self._setup_live_voice(hold_lock=False)
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("voice_lock_not_held", res["reasons"])

    def test_voice_ambiguous_lock_corrupt_or_maintenance_purpose_refused(self):
        self._setup_live_voice(lock_record_override="{not-json")
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("ambiguous_voice_lock", res["reasons"])

        # Maintenance reservation purpose on lock must refuse.
        self.tearDown()
        self.setUp()
        voice_home = self.home / "profiles/voice"
        self._setup_live_voice(
            lock_record_override={
                "pid": self.voice_pid,
                "start_time": self.voice_birth,
                "kind": "hermes-gateway",
                "hermes_home": str(voice_home),
                "purpose": "browse-reconcile",
            }
        )
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("voice_lock_mismatch", res["reasons"])

    def test_voice_wrong_source_and_prefix_collision_refused(self):
        for bad_core in (
            self.root / "other-hermes-agent",
            Path(str(self.core) + "-other"),
        ):
            self.tearDown()
            self.setUp()
            self._setup_live_voice(cmdline=_voice_runtime_command_argv(bad_core))
            res, code, _ = self._run_readiness(allow_standalone_profile="voice")
            self.assertEqual(code, 1)
            self.assertFalse(res["plan_ready"])
            self.assertIn("voice_source_mismatch", res["reasons"])

    def test_voice_wrong_profile_cmdline_or_not_native_owned_refused(self):
        self._setup_live_voice(
            cmdline=_voice_runtime_command_argv(self.core, profile="ops"),
            native_owned=False,
        )
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("voice_profile_mismatch", res["reasons"])
        self.assertIn("voice_not_native_owned", res["reasons"])

    def test_voice_symlink_metadata_fails_closed(self):
        real_dir = self.root / "outside-voice"
        real_dir.mkdir(mode=0o700)
        (self.home / "profiles").mkdir(parents=True, mode=0o700)
        (self.home / "profiles/voice").symlink_to(real_dir)
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("symlink", res["reasons"])
        self.assertIn("unsafe_voice_path", res["reasons"])

    def test_voice_inaccessible_pid_file_fails_closed(self):
        voice_home = self._setup_live_voice()
        pid_file = voice_home / "gateway.pid"
        pid_file.chmod(0o000)
        try:
            res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        finally:
            pid_file.chmod(0o600)
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("invalid_voice_pid_record", res["reasons"])

    def test_voice_busy_or_wrong_code_sha_in_voice_state_refused(self):
        voice_home = self.home / "profiles/voice"
        self._setup_live_voice(
            state_record_override={
                "pid": self.voice_pid,
                "start_time": self.voice_birth,
                "hermes_home": str(voice_home),
                "gateway_state": "running",
                "code_sha": "0" * 40,
                "updated_at": "2026-12-13T00:00:00+00:00",
                "active_agents": 1,
                "active_work": [{"id": "DO_NOT_LEAK_WORK_ID"}],
            }
        )
        res, code, raw = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("voice_busy", res["reasons"])
        self.assertIn("voice_source_mismatch", res["reasons"])
        self.assertNotIn("DO_NOT_LEAK_WORK_ID", raw)

    # ---- Root / CLI_PLAN / pinned runner / CLI / no-mutation tests ----

    def test_cli_plan_scope_or_pid_mismatch_blocks_preview(self):
        self._setup_live_voice()
        self.cli_plan_override = {
            "home": str(self.home),
            "core": str(self.core),
            "kind": "launchd",
            "path": str(self.launch_agents / "ai.hermes.gateway.plist"),
            "label": "ai.hermes.gateway",
            "scope": f"gui/{os.getuid()}",
            "pid": 99999,
            "birth": 111111,
        }
        res, code, _ = self._run_readiness(allow_standalone_profile="voice")
        self.assertEqual(code, 1)
        self.assertFalse(res["plan_ready"])
        self.assertIn("native_cli_process_mismatch", res["reasons"])

    def test_pinned_embedded_runner_path_and_symlink_runner_rejection(self):
        embedded = HERE / "embedded-runner.py"
        self.assertTrue(embedded.exists())
        self._setup_live_voice()
        res, code, _ = self._run_readiness(
            allow_standalone_profile="voice", runner_path=embedded
        )
        self.assertEqual(code, 0)
        self.assertTrue(res["plan_ready"])
        self.assertEqual(res["paths"]["runner"], str(embedded))
        self.assertEqual(
            res["paths"]["runner_sha256"],
            hashlib.sha256(embedded.read_bytes()).hexdigest(),
        )
        self.assertEqual(res["paths"]["expected_base"], canonical_runner.BASE)

        # Symlink runner path must fail closed.
        link = self.root / "runner-link.py"
        link.symlink_to(embedded)
        bad_res, bad_code, _ = self._run_readiness(
            allow_standalone_profile="voice", runner_path=link
        )
        self.assertEqual(bad_code, 1)
        self.assertFalse(bad_res["plan_ready"])
        self.assertIn("symlink", bad_res["reasons"])

    def test_cli_exit_codes_and_no_mutative_surface_or_writes(self):
        # Verify operator_readiness exposes no mutating methods at all.
        for forbidden_attr in ("stop", "start", "execute", "apply", "stage", "drain", "cancel", "restart"):
            self.assertFalse(hasattr(op, forbidden_attr))

        self._setup_live_voice()
        before_tree = _snapshot_tree(self.root)
        res_ok, exit_ok, _ = self._run_readiness(
            allow_standalone_profile="voice", use_cli=True
        )
        self.assertEqual(exit_ok, 0)
        self.assertTrue(res_ok["plan_ready"])
        self.assertEqual(_snapshot_tree(self.root), before_tree)

        # Every subprocess call must be read-only launchctl print.
        for cmd in self.invoked_commands:
            self.assertEqual(cmd[:2], ["/bin/launchctl", "print"])

        # CLI returns exit code 1 when blocked.
        self.root_active_agents = 2
        res_bad, exit_bad, _ = self._run_readiness(
            allow_standalone_profile="voice", use_cli=True
        )
        self.assertEqual(exit_bad, 1)
        self.assertFalse(res_bad["plan_ready"])
        self.assertEqual(_snapshot_tree(self.root), before_tree)

    def test_voice_probe_executes_against_real_baseline_750_gateway_status_contracts(self):
        """Verify VOICE_PROBE directly imports and calls real gateway.status functions."""
        if not (CORE_SOURCE / "gateway/status.py").exists():
            self.skipTest("ARES_NATIVE_CORE_SOURCE not present")

        voice_home = self.home / "profiles/voice"
        voice_home.mkdir(parents=True, exist_ok=True, mode=0o700)
        v_pid, v_birth = 75901, 500901
        kernel_argv = _voice_runtime_command_argv(self.core, profile="voice")
        pid_rec = {
            "pid": v_pid,
            "kind": "hermes-gateway",
            "argv": [str(self.core / "hermes_cli/main.py"), "--profile", "voice", "gateway", "run"],
            "start_time": v_birth,
            "hermes_home": str(voice_home),
        }
        (voice_home / "gateway.pid").write_text(json.dumps(pid_rec))
        self._hold_lock(voice_home / "gateway.lock", pid_rec)

        fake_proc = _FakeProcess(v_pid, parents=(1,), cmdline=kernel_argv)
        psutil_mod = types.ModuleType("psutil")
        psutil_mod.STATUS_ZOMBIE = psutil.STATUS_ZOMBIE
        psutil_mod.NoSuchProcess = psutil.NoSuchProcess
        psutil_mod.AccessDenied = psutil.AccessDenied
        psutil_mod.ZombieProcess = psutil.ZombieProcess
        psutil_mod.Process = lambda pid: fake_proc if pid == v_pid else (_ for _ in ()).throw(psutil.NoSuchProcess(pid))
        psutil_mod.pid_exists = lambda pid: pid == v_pid

        # Run VOICE_PROBE with real CORE_SOURCE on sys.path (isolated, read-only),
        # patching only process-table reads so no live host process is inspected.
        stdout = io.StringIO()
        saved_path = list(sys.path)
        saved_modules = {
            k: v
            for k, v in sys.modules.items()
            if k == "gateway" or k.startswith("gateway.") or k in ("hermes_constants", "process_identity", "hermes_cli")
            or k.startswith("hermes_cli.")
        }
        try:
            for k in list(saved_modules):
                sys.modules.pop(k, None)
            sys.path.insert(0, str(CORE_SOURCE))
            import gateway.status as real_status  # type: ignore

            with (
                patch.dict(sys.modules, {"psutil": psutil_mod}),
                patch.object(real_status, "_get_process_start_time", side_effect=lambda pid: v_birth if pid == v_pid else None),
                patch.object(real_status, "_read_process_cmdline", side_effect=lambda pid: " ".join(kernel_argv) if pid == v_pid else None),
                patch.object(real_status, "_pid_exists", side_effect=lambda pid: pid == v_pid),
                patch.object(
                    sys,
                    "argv",
                    ["-c", str(self.core), str(voice_home), str(v_pid), str(v_birth)],
                ),
                contextlib.redirect_stdout(stdout),
            ):
                # Re-point sys.argv[1] for source() check to self.core while real gateway.status is loaded.
                exec(compile(op.VOICE_PROBE, "<voice_probe_real>", "exec"), {"__name__": "__main__"})
        finally:
            for k in list(sys.modules):
                if (
                    k == "gateway"
                    or k.startswith("gateway.")
                    or k in ("hermes_constants", "process_identity", "hermes_cli")
                    or k.startswith("hermes_cli.")
                ):
                    sys.modules.pop(k, None)
            sys.modules.update(saved_modules)
            sys.path[:] = saved_path

        parsed = json.loads(stdout.getvalue())
        self.assertTrue(parsed["alive"])
        self.assertTrue(parsed["same_uid"])
        self.assertTrue(parsed["birth_matches"])
        self.assertTrue(parsed["source_matches"])
        self.assertTrue(parsed["gateway_cmdline_matches"])
        self.assertTrue(parsed["profile_cmdline_matches"])
        self.assertTrue(parsed["native_owned"])


if __name__ == "__main__":
    unittest.main()
