"""launchd framework doubles, explicitly NOT real bootstrap acceptance evidence."""

import contextlib

import json
import os
from pathlib import Path
import plistlib
import subprocess
import unittest
from unittest.mock import patch

import test_runner as files


class LaunchdFrameworkTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        files.MaintenanceFilesTest.setUpClass()

    @classmethod
    def tearDownClass(cls):
        files.MaintenanceFilesTest.tearDownClass()

    def setUp(self):
        self.fixture = files.MaintenanceFilesTest(
            "test_payload_hash_and_path_allowlist"
        )
        self.fixture.setUp()
        self.runner = files.runner
        self.home, self.core = self.fixture.home, self.fixture.core
        self.user = self.fixture.directory
        self.python = self.core / "venv/bin/python"
        self.python.parent.mkdir(parents=True)
        self.python.write_text("# synthetic interpreter, never executed\n")
        self.python.chmod(0o700)
        self.hermes = self.python.with_name("hermes")
        self.hermes.write_text("# synthetic launcher, never executed\n")
        self.directory = self.user / "Library/LaunchAgents"
        self.directory.mkdir(parents=True)
        for role in ("gateway", "dashboard"):
            data = {
                "Label": "ai.hermes." + role,
                "KeepAlive": True,
                "EnvironmentVariables": {
                    "HERMES_HOME": str(self.home),
                    "SYNTHETIC_SECRET": "DO_NOT_EXPORT",
                },
                "ProgramArguments": [
                    "/usr/bin/osascript",
                    "-e",
                    "synthetic opaque wrapper",
                ]
                if role == "gateway"
                else [str(self.hermes), "dashboard", "--tui"],
            }
            (self.directory / ("ai.hermes." + role + ".plist")).write_bytes(
                plistlib.dumps(data)
            )
        self.stack = contextlib.ExitStack()
        self.stack.enter_context(patch.object(self.runner.sys, "platform", "darwin"))
        self.stack.enter_context(
            patch.object(self.runner.Path, "home", return_value=self.user)
        )
        original = self.runner.Lifecycle._signature

        def signature(host, path):
            if str(path) == "/usr/bin/osascript":
                return {"path": str(path), "sha256": "synthetic_platform_binary"}
            return original(host, path)

        self.stack.enter_context(
            patch.object(self.runner.Lifecycle, "_signature", signature)
        )
        self.loaded = {"gateway": True, "dashboard": True}
        self.host = self.runner.lifecycle(self.home, self.core)
        # Rebind synthetic prior 564 receipt to this launchd host topology.
        self.fixture._write_prior_receipt(
            self.fixture.prior_action, supervisor_identity=self.host.identity()
        )
        self.fixture.prior_snapshot = self.fixture._snapshot_tree(
            self.fixture.prior_dir
        )
        self.real_run = subprocess.run
        self.stack.enter_context(
            patch.object(self.runner.subprocess, "run", side_effect=self.print_service)
        )
        self.root_pid = 101
        self.backend_turns = 0
        self.backend_home = True
        self.backend_unit = "ai.hermes.dashboard"
        self.parents = [100, 1]
        self.gone = False
        self.stack.enter_context(
            patch.object(self.host, "snapshot", side_effect=self.snapshot)
        )
        self.stack.enter_context(
            patch.object(self.host, "_native", side_effect=self.native)
        )

    def tearDown(self):
        self.stack.close()
        self.fixture.tearDown()

    def print_service(self, argv, **_kwargs):
        if argv[0] == "/usr/bin/git":
            return self.real_run(argv, **_kwargs)
        self.assertEqual(argv[:2], ["/bin/launchctl", "print"])
        target = argv[2]
        if target == f"gui/{os.getuid()}":
            return subprocess.CompletedProcess(argv, 0, b"accessible domain", b"")
        role = target.rsplit(".", 1)[1]
        if not self.loaded[role]:
            return subprocess.CompletedProcess(
                argv, 113, b"", b"Could not find service"
            )
        program = "/usr/bin/osascript" if role == "gateway" else str(self.hermes)
        pid = 100 if role == "gateway" else 200
        text = f"path = {self.directory / ('ai.hermes.' + role + '.plist')}\nprogram = {program}\nstate = running\npid = {pid}\n"
        return subprocess.CompletedProcess(argv, 0, text.encode(), b"")

    def snapshot(self):
        root = {
            "pid": self.root_pid,
            "uid": os.getuid(),
            "birth": 1001,
            "parents": self.parents,
            "home_matches": True,
            "source_matches": True,
            "native_owned": True,
            "fresh": True,
            "state": "running",
            "code_sha": files.runner.BASE,
            "active_agents": 0,
            "active_work_count": 0,
        }
        backend = {
            "pid": 200,
            "uid": os.getuid(),
            "birth": 2001,
            "parents": [1],
            "home_matches": self.backend_home,
            "source_matches": True,
            "running": True,
            "unit": self.backend_unit,
            "scope": f"gui/{os.getuid()}",
            "turns": self.backend_turns,
        }
        return {
            "gateway": root if self.loaded["gateway"] else None,
            "backends": [backend] if self.loaded["dashboard"] else [],
            "others": [],
        }

    def native(self, code, *args):
        if code == self.runner.PROCESS_ID:
            return {"pid": int(args[0]), "uid": os.getuid(), "birth": 1000}
        if code == self.runner.PROCESS_PROBE:
            return (
                []
                if self.gone
                else [
                    p["pid"]
                    for p in json.loads(args[0])
                    if self.loaded["gateway"] or self.loaded["dashboard"]
                ]
            )
        raise AssertionError("unexpected native probe")

    def test_native_cli_global_service_selection_is_refused_before_execution(self):
        foreign = {
            "home": str(self.home),
            "core": str(self.core),
            "kind": "launchd",
            "path": "/not-the-owned-fixture/ai.hermes.gateway.plist",
            "label": "ai.hermes.gateway",
            "scope": f"gui/{os.getuid()}",
            "pid": 101,
            "birth": 1001,
        }
        with patch.object(self.host, "_native", return_value=foreign):
            with self.assertRaisesRegex(
                self.runner.Refused, "native_cli_scope_unknown"
            ):
                self.host.cli("gateway", "stop")
        self.fixture.engine.hashes("old")

    def test_native_cli_changed_pid_is_refused_before_execution(self):
        self.host.admitted = [{"pid": 101, "birth": 1001}]
        changed = {
            "home": str(self.home),
            "core": str(self.core),
            "kind": "launchd",
            "path": str(self.directory / "ai.hermes.gateway.plist"),
            "label": "ai.hermes.gateway",
            "scope": f"gui/{os.getuid()}",
            "pid": 999,
            "birth": 9001,
        }
        with patch.object(self.host, "_native", return_value=changed):
            with self.assertRaisesRegex(
                self.runner.Refused, "native_cli_process_changed"
            ):
                self.host.cli("gateway", "stop")

    def test_actual_wrapper_child_shape_is_admitted_without_pid_equality_guess(self):
        self.assertEqual(self.host.idle(), 101)
        self.assertIn({"pid": 100, "birth": 1000}, self.host.admitted)
        self.assertNotIn("DO_NOT_EXPORT", json.dumps(self.host.identity()))
        self.assertNotIn("ProgramArguments", json.dumps(self.host.identity()))

    def test_gateway_not_descended_from_its_owned_wrapper_is_refused(self):
        self.parents = [999, 1]
        with self.assertRaisesRegex(self.runner.Refused, "foreign_process"):
            self.host.idle()

    def test_busy_unknown_or_foreign_dashboard_refuses_before_any_stop(self):
        for turns in (None, 1):
            self.backend_turns = turns
            with patch.object(self.host, "cli") as sent:
                with self.assertRaises(self.runner.Refused):
                    self.host.stop()
                sent.assert_not_called()
        self.backend_turns = 0
        self.backend_home = False
        with self.assertRaisesRegex(self.runner.Refused, "foreign_consumer"):
            self.host.idle()

    def test_unknown_backend_of_same_checkout_is_never_adopted(self):
        self.backend_unit = "unowned-other-service"
        with self.assertRaisesRegex(self.runner.Refused, "unknown_consumer"):
            self.host.idle()

    def test_gateway_unloaded_but_dashboard_keepalive_is_not_stop_proof(self):
        self.loaded["gateway"] = False
        with self.assertRaisesRegex(self.runner.Refused, "not_stopped"):
            self.host.stopped()
        self.fixture.engine.hashes("old")

    def test_public_noninterrupting_stop_then_both_exact_services_gone(self):
        sent = []

        def cli(*args):
            sent.append(args)
            if args == ("gateway", "stop"):
                self.loaded["gateway"] = False

        def operation(argv):
            self.assertEqual(argv[:2], ["/bin/launchctl", "bootout"])
            self.assertEqual(argv[2], f"gui/{os.getuid()}/ai.hermes.dashboard")
            self.loaded["dashboard"] = False
            self.gone = True
            return ""

        with (
            patch.object(self.host, "cli", side_effect=cli),
            patch.object(self.host, "command", side_effect=operation),
        ):
            self.host.stop()
        self.assertEqual(sent, [("gateway", "stop"), ("dashboard", "--stop")])
        self.host.stopped()

    def test_stop_refusal_does_not_change_source_or_restart(self):
        self.fixture.engine.factory = lambda *_: self.host
        self.fixture.stage()
        with patch.object(
            self.host, "cli", side_effect=self.runner.Refused("native_cli_refused")
        ):
            with self.assertRaisesRegex(self.runner.Refused, "gateway_stop_refused"):
                self.fixture.engine.run("apply", self.fixture.action)
        self.fixture.engine.hashes("old")
        # The same gateway is still running, so the action is back at "staged"
        # and can be applied later instead of being stuck at "stopping".
        self.assertEqual(
            self.fixture.engine.run("receipt", self.fixture.action)["state"], "staged"
        )

    def test_separate_activation_bootstraps_both_frozen_definitions_once(self):
        self.loaded = {"gateway": False, "dashboard": False}
        self.gone = True
        operations = []

        def operation(argv):
            operations.append(argv)
            self.assertNotIn("-k", argv)
            if argv[1] == "bootstrap":
                role = Path(argv[3]).stem.rsplit(".", 1)[1]
                self.loaded[role] = True
                self.root_pid = 102
            return ""

        with patch.object(self.host, "command", side_effect=operation):
            self.assertEqual(self.host.start(), 102)
        self.assertEqual(
            [a[1] for a in operations],
            ["bootstrap", "kickstart", "bootstrap", "kickstart"],
        )

    def test_changed_plist_is_not_stopped_or_bootstrapped(self):
        path = self.directory / "ai.hermes.dashboard.plist"
        path.write_bytes(path.read_bytes() + b"\n")
        with self.assertRaisesRegex(self.runner.Refused, "service_changed"):
            self.host.idle()

    def test_inaccessible_domain_is_unknown_not_service_absence(self):
        with patch.object(
            self.runner.subprocess,
            "run",
            return_value=subprocess.CompletedProcess(
                [], 125, b"", b"domain unavailable"
            ),
        ):
            with self.assertRaisesRegex(self.runner.Refused, "unknown_supervisor"):
                self.host._service(self.host.services[0])


if __name__ == "__main__":
    unittest.main()
