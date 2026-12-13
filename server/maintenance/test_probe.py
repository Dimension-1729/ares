"""Unit regressions for PROBE kernel-argv source attribution.

Tests execute the real PROBE code from lifecycle.py against synthetic scratch
paths and process doubles (plus one benign isolated Python child process that
never imports or runs Hermes). Explicitly NOT live native lifecycle proof.
"""

import contextlib
import io
import json
import os
from pathlib import Path
import plistlib
import shlex
import subprocess
import sys
import tempfile
import types
import unittest
from unittest.mock import patch

import psutil

import lifecycle
import test_runner as files

SCRATCH = Path(os.environ.get("TMPDIR", tempfile.gettempdir())).resolve()


def _reexec_kernel_argv(core: Path, *, extra_args=()):
    """Exact kernel argv shape produced by native venv_sync.relaunch_command."""
    launcher = str(core / "venv/bin/hermes")
    relaunch_argv = [
        launcher,
        "dashboard",
        "--host",
        "0.0.0.0",
        "--insecure",
        "--port",
        "9119",
        "--no-open",
        "--tui",
        *extra_args,
    ]
    code = (
        f"import sys, runpy; sys.path.insert(0, {str(core)!r}); "
        f"sys.argv = {relaunch_argv!r}; "
        "sys._hermes_relaunched = True; "
        f"runpy.run_path({launcher!r}, run_name='__main__')"
    )
    return ["/opt/homebrew/opt/python@3.14/bin/python3.14", "-I", "-c", code]


def _macos_ps_lossy_argv(kernel_argv):
    """Lossy split macOS _dashboard_cmdline_for_pid produces from ps + shlex."""
    command = " ".join(kernel_argv)
    try:
        return shlex.split(command)
    except ValueError:
        return command.split()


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
        euid = self._euid if not self._cmdline_called else (
            uid if self._uid_after_cmdline is not None else self._euid
        )
        return types.SimpleNamespace(real=uid, effective=euid, saved=uid)

    def parents(self):
        return [types.SimpleNamespace(pid=p) for p in self._parents]

    def is_running(self):
        return (
            self._running_after_cmdline if self._cmdline_called else self._running
        )

    def cmdline(self):
        self._cmdline_called = True
        self.cmdline_calls += 1
        if self._cmdline_error is not None:
            raise self._cmdline_error
        return list(self._cmdline) if isinstance(self._cmdline, list) else self._cmdline


def _make_backend_item(
    *,
    supervisor="launchd",
    running=True,
    pid=75614,
    argv=(),
    unit="ai.hermes.dashboard",
    scope=None,
    unit_path="/synthetic/Library/LaunchAgents/ai.hermes.dashboard.plist",
    hermes_home=None,
):
    return types.SimpleNamespace(
        supervisor=supervisor,
        running=running,
        pid=pid,
        argv=list(argv),
        unit=unit,
        scope=f"gui/{os.getuid()}" if scope is None else scope,
        unit_path=unit_path,
        hermes_home=hermes_home,
    )


class ProbeKernelArgvAttributionTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        files.MaintenanceFilesTest.setUpClass()

    @classmethod
    def tearDownClass(cls):
        files.MaintenanceFilesTest.tearDownClass()

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(
            prefix="ares-probe-tests-", dir=SCRATCH
        )
        self.root = Path(self.temp.name)
        self.home = self.root / ".hermes"
        self.core = self.home / "hermes-agent"
        self.core.mkdir(parents=True, mode=0o700)
        self.python = self.core / "venv/bin/python"
        self.python.parent.mkdir(parents=True)
        self.python.write_text("# synthetic interpreter, never executed\n")
        self.python.chmod(0o700)
        self.hermes = self.python.with_name("hermes")
        self.hermes.write_text("# synthetic launcher, never executed\n")
        self.hermes.chmod(0o700)
        self.launch_agents = self.root / "Library/LaunchAgents"
        self.launch_agents.mkdir(parents=True)
        for role in ("gateway", "dashboard"):
            plist = {
                "Label": "ai.hermes." + role,
                "KeepAlive": True,
                "EnvironmentVariables": {
                    "HERMES_HOME": str(self.home),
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
        self.gateway_pid = 10101
        self.gateway_wrapper_pid = 10100
        self.gateway_birth = 500001
        self.dashboard_pid = 75614
        self.dashboard_birth = 500002
        (self.home / "gateway_state.json").write_text(
            json.dumps(
                {
                    "pid": self.gateway_pid,
                    "start_time": self.gateway_birth,
                    "hermes_home": str(self.home),
                    "argv": [str(self.core / "hermes_cli/main.py"), "gateway", "run"],
                    "gateway_state": "running",
                    "code_sha": files.runner.BASE,
                    "updated_at": "2026-12-13T00:00:00+00:00",
                    "active_agents": 0,
                    "active_work": None,
                }
            )
        )

    def tearDown(self):
        self.temp.cleanup()

    def _run_probe(
        self,
        *,
        backends,
        processes,
        births,
        turns=0,
        extra_env=None,
        use_real_psutil=False,
    ):
        """Execute lifecycle.PROBE in-process with isolated synthetic modules."""
        gateway_mod = types.ModuleType("gateway")
        gateway_mod.__path__ = []
        status_mod = types.ModuleType("gateway.status")

        def get_process_start_time(pid):
            val = births.get(pid)
            if callable(val):
                return val(pid)
            return val

        status_mod.get_process_start_time = get_process_start_time
        status_mod.runtime_status_is_stale = lambda _record: False
        status_mod.get_running_pid = (
            lambda _path, cleanup_stale=False: self.gateway_pid
        )

        cli_mod = types.ModuleType("hermes_cli")
        cli_mod.__path__ = []
        collect_mod = types.ModuleType("hermes_cli.gateway_migrate_backends")
        collect_mod.collect_backends = lambda: list(backends)
        host_mod = types.ModuleType("hermes_cli.gateway_migrate_backends_host")

        class _SystemHost:
            def __init__(self, _home):
                pass

            def running_turns(self, pid, birth):
                if callable(turns):
                    return turns(pid, birth)
                return turns

        host_mod.SystemHost = _SystemHost

        modules = {
            "gateway": gateway_mod,
            "gateway.status": status_mod,
            "hermes_cli": cli_mod,
            "hermes_cli.gateway_migrate_backends": collect_mod,
            "hermes_cli.gateway_migrate_backends_host": host_mod,
        }

        if not use_real_psutil:
            psutil_mod = types.ModuleType("psutil")
            psutil_mod.STATUS_ZOMBIE = psutil.STATUS_ZOMBIE
            psutil_mod.NoSuchProcess = psutil.NoSuchProcess
            psutil_mod.AccessDenied = psutil.AccessDenied
            psutil_mod.ZombieProcess = psutil.ZombieProcess

            def _process(pid):
                proc = processes.get(pid)
                if proc is None:
                    raise psutil.NoSuchProcess(pid)
                if isinstance(proc, BaseException):
                    raise proc
                return proc

            psutil_mod.Process = _process
            psutil_mod.pid_exists = lambda pid: pid in processes and not isinstance(
                processes[pid], BaseException
            )
            modules["psutil"] = psutil_mod

        env = {"HERMES_HOME": str(self.home)}
        if extra_env:
            env.update(extra_env)

        stdout = io.StringIO()
        saved_path = list(sys.path)
        try:
            with (
                patch.dict(sys.modules, modules),
                patch.dict(os.environ, env, clear=False),
                patch.object(sys, "argv", ["-c", str(self.core)]),
                contextlib.redirect_stdout(stdout),
            ):
                exec(compile(lifecycle.PROBE, "<probe>", "exec"), {"__name__": "__main__"})
        finally:
            sys.path[:] = saved_path
        raw = stdout.getvalue()
        return json.loads(raw), raw

    def _validate_launchd(self, snapshot, *, dashboard_pid=None):
        """Run Lifecycle._validate(..., idle=True) using synthetic launchctl doubles."""
        dash_pid = self.dashboard_pid if dashboard_pid is None else dashboard_pid

        def fake_run(argv, **_kwargs):
            self.assertEqual(argv[:2], ["/bin/launchctl", "print"])
            target = argv[2]
            role = target.rsplit(".", 1)[1]
            program = "/usr/bin/osascript" if role == "gateway" else str(self.hermes)
            pid = self.gateway_wrapper_pid if role == "gateway" else dash_pid
            text = (
                f"path = {self.launch_agents / f'ai.hermes.{role}.plist'}\n"
                f"program = {program}\n"
                f"state = running\n"
                f"pid = {pid}\n"
            )
            return subprocess.CompletedProcess(argv, 0, text.encode(), b"")

        original_sig = files.runner.Lifecycle._signature

        def fake_sig(host, path):
            if str(path) == "/usr/bin/osascript":
                return {"path": str(path), "sha256": "synthetic_platform_binary"}
            return original_sig(host, path)

        with (
            patch.object(files.runner.sys, "platform", "darwin"),
            patch.object(files.runner.Path, "home", return_value=self.root),
            patch.object(files.runner.Lifecycle, "_signature", fake_sig),
            patch.object(files.runner.subprocess, "run", side_effect=fake_run),
        ):
            host = files.runner.lifecycle(self.home, self.core)
            return host._validate(snapshot, idle=True)

    def _base_processes_and_births(self, dash_proc=None, dash_birth=None):
        processes = {
            self.gateway_pid: _FakeProcess(
                self.gateway_pid, parents=(self.gateway_wrapper_pid, 1)
            ),
        }
        births = {
            self.gateway_pid: self.gateway_birth,
        }
        if dash_proc is not None:
            processes[self.dashboard_pid] = dash_proc
        if dash_birth is not None:
            births[self.dashboard_pid] = dash_birth
        return processes, births

    def test_reexec_launcher_with_macos_lossy_display_argv_is_attributed_from_kernel_argv(
        self,
    ):
        kernel_argv = _reexec_kernel_argv(
            self.core, extra_args=("--sentinel=DO_NOT_LEAK_ARGV",)
        )
        lossy_argv = _macos_ps_lossy_argv(kernel_argv)
        # Confirm lossy ps/shlex split really loses the exact repr path token.
        self.assertFalse(
            any(("sys.path.insert(0, " + repr(str(self.core))) in a for a in lossy_argv)
        )
        item = _make_backend_item(
            pid=self.dashboard_pid,
            argv=lossy_argv,
            hermes_home=str(self.home),
            unit_path=str(self.launch_agents / "ai.hermes.dashboard.plist"),
        )
        processes, births = self._base_processes_and_births(
            _FakeProcess(self.dashboard_pid, parents=(1,), cmdline=kernel_argv),
            self.dashboard_birth,
        )
        snapshot, raw = self._run_probe(
            backends=[item],
            processes=processes,
            births=births,
            extra_env={"ARES_SYNTHETIC_SECRET": "DO_NOT_LEAK_ENV"},
        )
        self.assertEqual(len(snapshot["backends"]), 1)
        backend = snapshot["backends"][0]
        self.assertTrue(backend["source_matches"])
        self.assertTrue(backend["home_matches"])
        self.assertEqual(backend["pid"], self.dashboard_pid)
        self.assertEqual(backend["uid"], os.getuid())
        self.assertEqual(backend["birth"], self.dashboard_birth)
        self.assertEqual(backend["turns"], 0)
        # No raw argv or environment leaks in probe output.
        for forbidden in (
            "DO_NOT_LEAK_ARGV",
            "DO_NOT_LEAK_ENV",
            "sys._hermes_relaunched",
            "runpy.run_path",
            '"argv"',
            '"env"',
        ):
            self.assertNotIn(forbidden, raw)
        # End-to-end launchd validation admits this snapshot.
        self.assertEqual(self._validate_launchd(snapshot), self.gateway_pid)

    def test_direct_console_kernel_argv_is_attributed_even_with_lossy_display_argv(
        self,
    ):
        kernel_argv = [
            "/opt/homebrew/opt/python@3.14/bin/python3.14",
            str(self.core / "venv/bin/hermes"),
            "dashboard",
            "--tui",
        ]
        item = _make_backend_item(
            pid=self.dashboard_pid,
            argv=["python3.14", "truncated-display", "dashboard"],
            hermes_home=str(self.home),
        )
        processes, births = self._base_processes_and_births(
            _FakeProcess(self.dashboard_pid, parents=(1,), cmdline=kernel_argv),
            self.dashboard_birth,
        )
        snapshot, _ = self._run_probe(
            backends=[item], processes=processes, births=births
        )
        self.assertTrue(snapshot["backends"][0]["source_matches"])
        self.assertEqual(self._validate_launchd(snapshot), self.gateway_pid)

    def test_foreign_home_reexec_backend_sharing_core_is_captured_and_refused(self):
        kernel_argv = _reexec_kernel_argv(self.core)
        lossy_argv = _macos_ps_lossy_argv(kernel_argv)
        own_item = _make_backend_item(
            pid=self.dashboard_pid,
            argv=lossy_argv,
            hermes_home=str(self.home),
        )
        voice_pid = 75699
        voice_item = _make_backend_item(
            pid=voice_pid,
            argv=lossy_argv,
            unit="ai.hermes.voice-dashboard",
            hermes_home=str(self.home / "profiles/voice"),
        )
        processes, births = self._base_processes_and_births(
            _FakeProcess(self.dashboard_pid, parents=(1,), cmdline=kernel_argv),
            self.dashboard_birth,
        )
        processes[voice_pid] = _FakeProcess(
            voice_pid, parents=(1,), cmdline=kernel_argv
        )
        births[voice_pid] = 500099
        snapshot, _ = self._run_probe(
            backends=[own_item, voice_item], processes=processes, births=births
        )
        by_pid = {b["pid"]: b for b in snapshot["backends"]}
        self.assertIn(voice_pid, by_pid)
        self.assertFalse(by_pid[voice_pid]["home_matches"])
        self.assertTrue(by_pid[voice_pid]["source_matches"])
        with self.assertRaisesRegex(files.runner.Refused, "foreign_consumer"):
            self._validate_launchd(snapshot)

    def test_other_source_and_prefix_collision_in_kernel_argv_are_refused(self):
        other_cores = [
            self.root / "other-hermes-agent",
            Path(str(self.core) + "-other"),
        ]
        # Even if display argv claims our core, kernel argv is authoritative.
        spoofed_display = [str(self.core / "venv/bin/hermes"), "dashboard"]
        for other_core in other_cores:
            kernel_argv = _reexec_kernel_argv(other_core)
            item = _make_backend_item(
                pid=self.dashboard_pid,
                argv=spoofed_display,
                hermes_home=str(self.home),
            )
            processes, births = self._base_processes_and_births(
                _FakeProcess(self.dashboard_pid, parents=(1,), cmdline=kernel_argv),
                self.dashboard_birth,
            )
            snapshot, _ = self._run_probe(
                backends=[item], processes=processes, births=births
            )
            self.assertFalse(snapshot["backends"][0]["source_matches"])
            with self.assertRaisesRegex(files.runner.Refused, "foreign_consumer"):
                self._validate_launchd(snapshot)

    def test_module_launch_and_broad_substring_in_kernel_argv_are_refused(self):
        rejected_argvs = [
            [sys.executable, "-m", "hermes_cli.main", "dashboard"],
            [sys.executable, "-I", "-c", f"print({str(self.core)!r})"],
            [sys.executable, "/tmp/unrelated.py", str(self.core)],
        ]
        for kernel_argv in rejected_argvs:
            item = _make_backend_item(
                pid=self.dashboard_pid,
                argv=[str(self.core / "venv/bin/hermes"), "dashboard"],
                hermes_home=str(self.home),
            )
            processes, births = self._base_processes_and_births(
                _FakeProcess(self.dashboard_pid, parents=(1,), cmdline=kernel_argv),
                self.dashboard_birth,
            )
            snapshot, _ = self._run_probe(
                backends=[item], processes=processes, births=births
            )
            self.assertFalse(snapshot["backends"][0]["source_matches"])
            with self.assertRaisesRegex(files.runner.Refused, "foreign_consumer"):
                self._validate_launchd(snapshot)

    def test_unreadable_kernel_argv_never_falls_back_to_display_argv_or_plist(self):
        # Even with matching display argv and owned plist, unreadable cmdline refuses.
        display_argv = [str(self.core / "venv/bin/hermes"), "dashboard", "--tui"]
        cases = [
            _FakeProcess(
                self.dashboard_pid,
                parents=(1,),
                cmdline_error=psutil.AccessDenied(self.dashboard_pid),
            ),
            _FakeProcess(
                self.dashboard_pid,
                parents=(1,),
                cmdline_error=OSError("unreadable"),
            ),
            _FakeProcess(self.dashboard_pid, parents=(1,), cmdline=[]),
        ]
        for proc in cases:
            item = _make_backend_item(
                pid=self.dashboard_pid,
                argv=display_argv,
                hermes_home=str(self.home),
            )
            processes, births = self._base_processes_and_births(
                proc, self.dashboard_birth
            )
            snapshot, _ = self._run_probe(
                backends=[item], processes=processes, births=births
            )
            self.assertFalse(snapshot["backends"][0]["source_matches"])
            with self.assertRaisesRegex(files.runner.Refused, "foreign_consumer"):
                self._validate_launchd(snapshot)

    def test_wrong_uid_is_refused_without_attributing_kernel_argv(self):
        kernel_argv = _reexec_kernel_argv(self.core)
        wrong_uid = os.getuid() + 1
        for uid, euid in ((wrong_uid, wrong_uid), (os.getuid(), wrong_uid)):
            proc = _FakeProcess(
                self.dashboard_pid,
                uid=uid,
                euid=euid,
                parents=(1,),
                cmdline=kernel_argv,
            )
            item = _make_backend_item(
                pid=self.dashboard_pid,
                argv=[str(self.core / "venv/bin/hermes"), "dashboard"],
                hermes_home=str(self.home),
            )
            processes, births = self._base_processes_and_births(
                proc, self.dashboard_birth
            )
            snapshot, _ = self._run_probe(
                backends=[item], processes=processes, births=births
            )
            self.assertEqual(proc.cmdline_calls, 0)
            self.assertFalse(snapshot["backends"][0]["source_matches"])
            with self.assertRaisesRegex(files.runner.Refused, "foreign_consumer"):
                self._validate_launchd(snapshot)

    def test_pid_replacement_and_recycled_birth_are_refused(self):
        kernel_argv = _reexec_kernel_argv(self.core)
        item = _make_backend_item(
            pid=self.dashboard_pid,
            argv=[str(self.core / "venv/bin/hermes"), "dashboard"],
            hermes_home=str(self.home),
        )

        # Case 1: birth changes between pre-read and post-cmdline verification.
        calls = {"n": 0}

        def recycled_birth(_pid):
            calls["n"] += 1
            return self.dashboard_birth if calls["n"] == 1 else self.dashboard_birth + 99

        processes, births = self._base_processes_and_births(
            _FakeProcess(self.dashboard_pid, parents=(1,), cmdline=kernel_argv),
            recycled_birth,
        )
        snapshot, _ = self._run_probe(
            backends=[item], processes=processes, births=births
        )
        self.assertFalse(snapshot["backends"][0]["source_matches"])
        self.assertIsNone(snapshot["backends"][0].get("birth"))
        with self.assertRaisesRegex(files.runner.Refused, "foreign_consumer"):
            self._validate_launchd(snapshot)

        # Case 2: psutil reports process no longer running / recycled after cmdline.
        processes, births = self._base_processes_and_births(
            _FakeProcess(
                self.dashboard_pid,
                parents=(1,),
                cmdline=kernel_argv,
                running=True,
                running_after_cmdline=False,
            ),
            self.dashboard_birth,
        )
        snapshot, _ = self._run_probe(
            backends=[item], processes=processes, births=births
        )
        self.assertFalse(snapshot["backends"][0]["source_matches"])
        with self.assertRaisesRegex(files.runner.Refused, "foreign_consumer"):
            self._validate_launchd(snapshot)

        # Case 3: birth changes while reading running_turns.
        turn_calls = {"n": 0}

        def birth_changes_after_turns(_pid):
            turn_calls["n"] += 1
            return (
                self.dashboard_birth
                if turn_calls["n"] <= 2
                else self.dashboard_birth + 77
            )

        processes, births = self._base_processes_and_births(
            _FakeProcess(self.dashboard_pid, parents=(1,), cmdline=kernel_argv),
            birth_changes_after_turns,
        )
        snapshot, _ = self._run_probe(
            backends=[item], processes=processes, births=births
        )
        self.assertFalse(snapshot["backends"][0]["source_matches"])
        with self.assertRaisesRegex(files.runner.Refused, "foreign_consumer"):
            self._validate_launchd(snapshot)

        # Case 4: vanished PID, zombie PID, or missing birth.
        for bad_proc, bad_birth in (
            (psutil.NoSuchProcess(self.dashboard_pid), self.dashboard_birth),
            (
                _FakeProcess(
                    self.dashboard_pid,
                    parents=(1,),
                    cmdline=kernel_argv,
                    status=psutil.STATUS_ZOMBIE,
                ),
                self.dashboard_birth,
            ),
            (
                _FakeProcess(self.dashboard_pid, parents=(1,), cmdline=kernel_argv),
                None,
            ),
        ):
            processes, births = self._base_processes_and_births(bad_proc, bad_birth)
            snapshot, _ = self._run_probe(
                backends=[item], processes=processes, births=births
            )
            self.assertFalse(snapshot["backends"][0]["source_matches"])
            with self.assertRaisesRegex(files.runner.Refused, "foreign_consumer"):
                self._validate_launchd(snapshot)

    def test_non_running_backend_never_gets_source_matches_true(self):
        item = _make_backend_item(
            running=False,
            pid=None,
            argv=[str(self.core / "venv/bin/hermes"), "dashboard", "--tui"],
            hermes_home=str(self.home),
        )
        processes, births = self._base_processes_and_births()
        snapshot, _ = self._run_probe(
            backends=[item], processes=processes, births=births
        )
        self.assertEqual(len(snapshot["backends"]), 1)
        self.assertFalse(snapshot["backends"][0]["running"])
        self.assertFalse(snapshot["backends"][0]["source_matches"])
        with self.assertRaisesRegex(files.runner.Refused, "unknown_consumer"):
            self._validate_launchd(snapshot)

    def test_real_benign_child_process_reexec_kernel_argv_on_host(self):
        """Real psutil.Process(pid).cmdline() against a benign Python -I -c child.

        Never imports or starts Hermes; exercises the real OS kernel argv API
        alongside a ps/shlex-lossy BackendItem.argv.
        """
        launcher = str(self.core / "venv/bin/hermes")
        relaunch_argv = [
            launcher,
            "dashboard",
            "--host",
            "0.0.0.0",
            "--insecure",
            "--port",
            "9119",
            "--no-open",
            "--tui",
            "--sentinel=DO_NOT_LEAK_REAL_ARGV",
        ]
        # Never calls runpy.run_path; blocks briefly after signalling readiness
        # while holding the exact native re-exec inline-source argv shape.
        benign_code = (
            "import sys, time; "
            "print('ready', flush=True); "
            "time.sleep(30)\n"
            "if False:\n"
            f"    import sys, runpy; sys.path.insert(0, {str(self.core)!r}); "
            f"sys.argv = {relaunch_argv!r}; "
            "sys._hermes_relaunched = True; "
            f"runpy.run_path({launcher!r}, run_name='__main__')"
        )
        proc = subprocess.Popen(
            [sys.executable, "-I", "-c", benign_code],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
        try:
            self.assertEqual(proc.stdout.readline().strip(), "ready")
            ps_out = subprocess.check_output(
                ["ps", "-p", str(proc.pid), "-o", "command="], text=True
            ).strip()
            try:
                lossy_argv = shlex.split(ps_out)
            except ValueError:
                lossy_argv = ps_out.split()
            self.assertFalse(
                any(
                    ("sys.path.insert(0, " + repr(str(self.core))) in a
                    for a in lossy_argv
                )
            )
            real_birth = round(psutil.Process(proc.pid).create_time() * 100)
            # Clear gateway_state.json so PROBE only evaluates this benign backend.
            (self.home / "gateway_state.json").unlink()
            item = _make_backend_item(
                pid=proc.pid,
                argv=lossy_argv,
                hermes_home=str(self.home),
            )
            snapshot, raw = self._run_probe(
                backends=[item],
                processes={},
                births={proc.pid: real_birth},
                use_real_psutil=True,
            )
            self.assertEqual(len(snapshot["backends"]), 1)
            backend = snapshot["backends"][0]
            self.assertTrue(backend["source_matches"])
            self.assertTrue(backend["home_matches"])
            self.assertEqual(backend["pid"], proc.pid)
            self.assertEqual(backend["uid"], os.getuid())
            self.assertEqual(backend["birth"], real_birth)
            self.assertNotIn("DO_NOT_LEAK_REAL_ARGV", raw)
            self.assertNotIn('"argv"', raw)
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=5)
            if proc.stdout:
                proc.stdout.close()


if __name__ == "__main__":
    unittest.main()
