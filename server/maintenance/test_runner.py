"""Real filesystem/delta tests; lifecycle doubles are NOT native gateway proof."""

import base64
import contextlib
import fcntl
import importlib.util
import io

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
import uuid
from unittest.mock import patch
from typing import Any

HERE = Path(__file__).resolve().parent
CORE = Path("/Volumes/Storage/Hermes/workspace/hermes-group-completion-wake")
SCRATCH = Path(os.environ["TMPDIR"]).resolve()


def load(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class LifecycleDouble:
    """Explicit unit double; no real native status, process or stop evidence."""

    def __init__(self):
        self.state = "running"
        self.busy = False
        self.unknown = False
        self.stop_calls = 0
        self.start_calls = 0
        self.stop_refused = False

    def identity(self):
        return {"kind": "unit_test_double", "unit_sha256": "test"}

    def idle(self):
        runner.require(not self.unknown, "unknown_work")
        runner.require(not self.busy, "busy")
        runner.require(self.state == "running", "not_running")
        return 12345

    def stopped(self):
        runner.require(self.state == "stopped", "not_stopped")

    def stop(self):
        self.idle()
        self.stop_calls += 1
        runner.require(not self.stop_refused, "stop_refused")
        self.state = "stopped"

    def start(self):
        self.stopped()
        self.start_calls += 1
        self.state = "running"
        return 12346

    def running(self):
        runner.require(self.state == "running", "not_running")
        return 12346


runner: Any = None


class MaintenanceFilesTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        global runner
        cls.temp = tempfile.TemporaryDirectory(
            prefix="ares-maintenance-tests-", dir=SCRATCH
        )
        cls.root = Path(cls.temp.name)
        builder = load(HERE / "build_candidate.py", "candidate_builder")
        cls.candidate = cls.root / "candidate"
        with contextlib.redirect_stdout(io.StringIO()):
            builder.build(CORE, cls.candidate)
        runner = load(cls.candidate / "maintenance.py", "built_maintenance")
        cls.release = runner.payload()
        cls.provider_baseline = subprocess.check_output(
            ["git", "-C", str(CORE), "show", f"{runner.BASE}:hermes_cli/auth.py"]
        )
        cls.old = {}
        for name, entry in cls.release["files"].items():
            if entry["old"] is not None:
                cls.old[name] = subprocess.check_output(
                    ["git", "-C", str(CORE), "show", f"{runner.BASE}:{name}"]
                )
        common = subprocess.check_output(
            ["git", "-C", str(CORE), "rev-parse", "--git-common-dir"], text=True
        ).strip()
        cls.objects = (CORE / common).resolve() / "objects"

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def setUp(self):
        self.directory = Path(tempfile.mkdtemp(prefix="host-", dir=self.root))
        self.home = self.directory / ".hermes"
        self.core = self.home / "hermes-agent"
        self.core.mkdir(parents=True, mode=0o700)
        for name, data in self.old.items():
            path = self.core / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        subprocess.run(["git", "init", "-q", str(self.core)], check=True)
        (self.core / ".git/objects/info/alternates").write_text(
            str(self.objects) + "\n"
        )
        subprocess.run(
            ["git", "-C", str(self.core), "read-tree", runner.BASE], check=True
        )
        subprocess.run(
            ["git", "-C", str(self.core), "update-ref", "HEAD", runner.BASE], check=True
        )
        # Synthetic-only sentinels; no credentials or user content are imported.
        self.sentinels = []
        for name in [
            "config.yaml",
            ".env",
            "profiles/fixture/config.yaml",
            "history/fixture.json",
        ]:
            path = self.home / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("synthetic sentinel: " + name + "\n")
            self.sentinels.append(path)
        self.provider = self.core / "hermes_cli/auth.py"
        self.provider.write_bytes(
            self.provider_baseline + b"\n# unrelated synthetic provider patch\n"
        )
        self.sentinels.append(self.provider)
        self.before = {str(p): runner.digest(p.read_bytes()) for p in self.sentinels}
        self.lifecycle = LifecycleDouble()
        self.engine = runner.Maintenance(
            self.home, self.release, lambda *_: self.lifecycle
        )
        self.action = str(uuid.uuid4())

    def tearDown(self):
        self.assertEqual(
            self.before, {str(p): runner.digest(p.read_bytes()) for p in self.sentinels}
        )
        shutil.rmtree(self.directory)

    def stage(self):
        return self.engine.run("stage", self.action)

    def apply(self):
        self.stage()
        return self.engine.run("apply", self.action)

    def test_real_delta_apply_then_separate_activation(self):
        self.assertEqual(self.stage()["state"], "staged")
        self.engine.hashes("old")
        self.assertEqual(self.lifecycle.stop_calls, 0)
        result = self.engine.run("apply", self.action)
        self.assertEqual(result["state"], "applied_awaiting_activation")
        self.engine.hashes("new")
        self.assertEqual(
            (self.lifecycle.stop_calls, self.lifecycle.start_calls), (1, 0)
        )
        result = self.engine.run("activate", self.action)
        self.assertEqual(result["state"], "activated_awaiting_feature")
        self.assertEqual(self.lifecycle.start_calls, 1)
        self.assertEqual(
            subprocess.check_output(
                ["git", "-C", str(self.core), "rev-parse", "HEAD"], text=True
            ).strip(),
            runner.BASE,
        )

    def test_payload_hash_and_path_allowlist(self):
        self.assertEqual(set(self.release["files"]), runner.ALLOWED)
        self.assertEqual(len(self.release["files"]), 17)
        self.assertIn(
            "Third-Party Credentials and Fork Notice", self.release["license"]
        )
        for name, entry in self.release["files"].items():
            self.assertEqual(
                runner.digest(base64.b64decode(entry["bytes"])), entry["new"]
            )
            self.assertNotIn("google", name)

    def test_wrong_payload_digest(self):
        with patch.object(runner, "PAYLOAD_SHA256", "0" * 64):
            with self.assertRaisesRegex(runner.Refused, "payload_digest"):
                runner.payload()

    def test_wrong_baseline(self):
        subprocess.run(
            ["git", "-C", str(self.core), "update-ref", "HEAD", self.release["source"]],
            check=True,
        )
        with self.assertRaisesRegex(runner.Refused, "unsupported_baseline"):
            self.stage()
        self.engine.hashes("old")
        self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_local_target_conflict(self):
        path = self.core / next(iter(self.old))
        path.write_bytes(path.read_bytes() + b"\n# local change\n")
        before = path.read_bytes()
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.stage()
        self.assertEqual(path.read_bytes(), before)
        self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_conflict_after_staging_does_not_stop(self):
        self.stage()
        path = self.core / next(iter(self.old))
        path.write_bytes(path.read_bytes() + b"\n# later change\n")
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.engine.run("apply", self.action)
        self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_busy_and_unknown_do_not_stop_or_write_source(self):
        for attribute in ("busy", "unknown"):
            setattr(self.lifecycle, attribute, True)
            with self.assertRaises(runner.Refused):
                self.stage()
            setattr(self.lifecycle, attribute, False)
            self.engine.hashes("old")
            self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_rollback_restart_is_old_core_and_allows_a_new_verified_action(self):
        self.apply()
        self.engine.run("rollback", self.action)
        restarted = self.engine.run("activateRollback", self.action)
        self.assertEqual(restarted["state"], "rolled_back_running")
        self.assertEqual(restarted["active_source"], runner.BASE)
        self.engine.hashes("old")
        self.assertEqual(self.engine.run("renew", self.action)["revision"], "old")
        self.assertEqual(self.engine.run("stage", str(uuid.uuid4()))["state"], "staged")
        self.assertEqual(self.lifecycle.start_calls, 1)

    def test_terminal_proof_is_readonly_and_cannot_clear_unfinished_states(self):
        self.stage()
        with self.assertRaisesRegex(runner.Refused, "not_verified_terminal"):
            self.engine.run("renew", self.action)
        self.engine.run("apply", self.action)
        with self.assertRaisesRegex(runner.Refused, "not_verified_terminal"):
            self.engine.run("renew", self.action)
        self.engine.run("activate", self.action)
        before = {n: (self.core / n).read_bytes() for n in runner.ALLOWED}
        self.assertEqual(
            self.engine.run("renew", self.action)["state"], "terminal_verified"
        )
        self.assertEqual(
            before, {n: (self.core / n).read_bytes() for n in runner.ALLOWED}
        )
        self.assertEqual(
            (self.lifecycle.stop_calls, self.lifecycle.start_calls), (1, 1)
        )

    def test_future_runner_can_verify_old_terminal_but_cannot_reapply_it(self):
        self.apply()
        self.engine.run("activate", self.action)
        previous_payload = runner.PAYLOAD_SHA256
        previous_source = runner.SOURCE
        with (
            patch.object(runner, "PAYLOAD_SHA256", "0" * 64),
            patch.object(runner, "SOURCE", "e" * 40),
        ):
            result = self.engine.run("renew", self.action)
            self.assertEqual(result["payload"], previous_payload)
            self.assertEqual(result["source"], previous_source)
            with self.assertRaisesRegex(runner.Refused, "binding_changed"):
                self.engine.run("apply", self.action)
        self.engine.hashes("new")

    def test_later_settings_change_blocks_before_stop_and_is_not_overwritten(self):
        self.stage()
        config = self.home / "config.yaml"
        changed = config.read_bytes() + b"# owner changed settings\n"
        config.write_bytes(changed)
        with self.assertRaisesRegex(runner.Refused, "protected_state_changed"):
            self.engine.run("apply", self.action)
        self.assertEqual(config.read_bytes(), changed)
        self.engine.hashes("old")
        self.assertEqual(self.lifecycle.stop_calls, 0)
        self.before[str(config)] = runner.digest(changed)

    def test_native_stop_config_effect_blocks_source_apply_without_restoring_settings(
        self,
    ):
        self.stage()
        config = self.home / "config.yaml"
        changed = config.read_bytes() + b"# unexpected native CLI config effect\n"
        real_stop = self.lifecycle.stop

        def stop_with_config_effect():
            real_stop()
            config.write_bytes(changed)

        self.lifecycle.stop = stop_with_config_effect
        with self.assertRaisesRegex(runner.Refused, "protected_state_changed"):
            self.engine.run("apply", self.action)
        self.engine.hashes("old")
        self.assertEqual(config.read_bytes(), changed)
        self.before[str(config)] = runner.digest(changed)
        self.assertEqual(self.lifecycle.start_calls, 0)

    def test_busy_after_staging(self):
        self.stage()
        self.lifecycle.busy = True
        with self.assertRaisesRegex(runner.Refused, "busy"):
            self.engine.run("apply", self.action)
        self.engine.hashes("old")
        self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_refused_stop_does_not_apply(self):
        self.stage()
        self.lifecycle.stop_refused = True
        with self.assertRaisesRegex(runner.Refused, "stop_refused"):
            self.engine.run("apply", self.action)
        self.engine.hashes("old")
        self.assertEqual(self.engine.run("receipt", self.action)["state"], "stopping")

    def test_receipt_and_replay_never_reapply_or_restart(self):
        self.apply()
        for _ in range(3):
            self.assertEqual(
                self.engine.run("receipt", self.action)["state"],
                "applied_awaiting_activation",
            )
        with self.assertRaisesRegex(runner.Refused, "read_receipt_no_retry"):
            self.engine.run("apply", self.action)
        self.assertEqual(
            (self.lifecycle.stop_calls, self.lifecycle.start_calls), (1, 0)
        )

    def test_stage_replay_is_readonly(self):
        first = self.stage()
        self.lifecycle.unknown = True
        self.assertEqual(self.stage(), first)
        self.engine.hashes("old")

    def test_exact_rollback_remains_stopped(self):
        self.apply()
        result = self.engine.run("rollback", self.action)
        self.assertEqual(result["state"], "rolled_back_stopped")
        self.engine.hashes("old")
        self.assertEqual(self.lifecycle.start_calls, 0)

    def test_rollback_refuses_later_user_changes_before_any_write(self):
        self.apply()
        path = self.core / next(iter(self.old))
        path.write_bytes(path.read_bytes() + b"\n# later change\n")
        before = {n: (self.core / n).read_bytes() for n in runner.ALLOWED}
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.engine.run("rollback", self.action)
        self.assertEqual(
            before, {n: (self.core / n).read_bytes() for n in runner.ALLOWED}
        )

    def test_corrupt_backup_refuses_all_rollback_writes(self):
        self.apply()
        backups = sorted((self.engine.store / self.action).glob("backup-*"))
        backups[-1].write_text("corrupt synthetic snapshot")
        with self.assertRaisesRegex(runner.Refused, "backup_changed"):
            self.engine.run("rollback", self.action)
        self.engine.hashes("new")

    def test_partial_apply_is_fenced_and_partial_rollback_refused(self):
        self.stage()
        real_replace = runner.replace
        count = 0

        def fail_after_one(path, data, mode=0o600):
            nonlocal count
            if str(path).startswith(str(self.core)):
                count += 1
                if count == 2:
                    raise OSError("synthetic disk fault")
            return real_replace(path, data, mode)

        with patch.object(runner, "replace", fail_after_one):
            with self.assertRaises(OSError):
                self.engine.run("apply", self.action)
        self.assertEqual(self.engine.run("receipt", self.action)["state"], "applying")
        for operation in ("apply", "rollback", "activate"):
            with self.assertRaisesRegex(runner.Refused, "read_receipt_no_retry"):
                self.engine.run(operation, self.action)
        self.assertEqual(self.lifecycle.state, "stopped")
        self.assertEqual(self.lifecycle.start_calls, 0)

    def test_source_and_target_symlinks_refused(self):
        path = self.core / next(iter(self.old))
        other = path.with_suffix(".original")
        path.rename(other)
        path.symlink_to(other)
        with self.assertRaises(runner.Refused):
            self.stage()
        self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_unowned_writable_path_refused(self):
        self.core.chmod(0o777)
        with self.assertRaisesRegex(runner.Refused, "unowned_path"):
            self.stage()
        self.core.chmod(0o700)

    def test_native_runtime_lock_blocks_apply(self):
        self.stage()
        path = self.home / "gateway.lock"
        path.touch(mode=0o600)
        with path.open("r+") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            with self.assertRaisesRegex(runner.Refused, "runtime_lock_busy"):
                self.engine.run("apply", self.action)
        self.engine.hashes("old")
        self.assertEqual(self.lifecycle.state, "stopped")

    def test_changed_supervisor_binding_refused(self):
        self.stage()
        self.lifecycle.identity = lambda: {"kind": "changed"}
        with self.assertRaisesRegex(runner.Refused, "binding_changed"):
            self.engine.run("apply", self.action)
        self.engine.hashes("old")
        self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_invalid_operation_uuid_and_unstaged_activation(self):
        for operation, action in [
            ("shell", self.action),
            ("stage", ";touch injected"),
            ("activate", self.action),
        ]:
            with self.assertRaises((runner.Refused, ValueError, FileNotFoundError)):
                self.engine.run(operation, action)
        self.engine.hashes("old")

    def test_post_apply_hash_change_refuses_start(self):
        self.apply()
        path = self.core / next(iter(self.old))
        path.write_bytes(path.read_bytes() + b"\n# changed after apply\n")
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.engine.run("activate", self.action)
        self.assertEqual(self.lifecycle.start_calls, 0)

    def test_no_second_activation(self):
        self.apply()
        self.engine.run("activate", self.action)
        with self.assertRaisesRegex(runner.Refused, "read_receipt_no_retry"):
            self.engine.run("activate", self.action)
        self.assertEqual(self.lifecycle.start_calls, 1)


class SystemdDefinitionContractTest(unittest.TestCase):
    """Synthetic systemctl replies only; NOT native Linux lifecycle evidence."""

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(
            prefix="ares-unit-contract-", dir=SCRATCH
        )
        self.root = Path(self.temporary.name)
        self.home = self.root / ".hermes"
        self.core = self.home / "hermes-agent"
        self.launcher = self.core / ".hermes/bin/hermes"
        self.launcher.parent.mkdir(parents=True)
        self.launcher.write_text("# synthetic launcher fixture, never executed\n")
        python = self.core / "venv/bin/python"
        python.parent.mkdir(parents=True)
        python.write_text("# synthetic interpreter fixture, never executed\n")
        python.chmod(0o700)
        self.unit = self.root / ".config/systemd/user/hermes-gateway.service"
        self.unit.parent.mkdir(parents=True)
        self.unit.write_text(
            '[Service]\nEnvironment="HERMES_HOME='
            + str(self.home)
            + '"\nExecStart='
            + str(self.launcher)
            + " gateway run\n"
        )
        self.reply = {
            "LoadState": "loaded",
            "ActiveState": "active",
            "SubState": "running",
            "MainPID": "12345",
            "ControlPID": "0",
            "FragmentPath": str(self.unit),
            "DropInPaths": "",
            "KillSignal": "15",
            "SendSIGKILL": "no",
        }
        self.stack = contextlib.ExitStack()
        self.stack.enter_context(patch.object(runner.sys, "platform", "linux"))
        self.stack.enter_context(
            patch.object(runner.Path, "home", return_value=self.root)
        )
        self.stack.enter_context(
            patch.object(
                runner,
                "command",
                side_effect=lambda *_args, **_kwargs: "\n".join(
                    key + "=" + value for key, value in self.reply.items()
                ),
            )
        )

    def tearDown(self):
        self.stack.close()
        self.temporary.cleanup()

    def make(self):
        return runner.lifecycle(self.home, self.core)

    def test_exact_owned_definition_and_launcher_are_bound(self):
        native = self.make()
        self.assertEqual(
            native.identity()["services"][0]["launcher"]["sha256"],
            runner.digest(self.launcher.read_bytes()),
        )

    def test_normal_native_termination_policy_is_not_reconfigured(self):
        self.reply["SendSIGKILL"] = "yes"
        native = self.make()
        self.assertTrue(native._service(native.services[0])["running"])
        self.assertEqual(self.reply["SendSIGKILL"], "yes")

    def test_duplicate_home_override_is_refused(self):
        self.unit.write_text(
            self.unit.read_text() + 'Environment="HERMES_HOME=/unowned/other"\n'
        )
        with self.assertRaisesRegex(runner.Refused, "foreign_home"):
            self.make()

    def test_execution_only_launcher_symlink_is_resolved_and_frozen(self):
        other = self.launcher.with_name("other")
        self.launcher.rename(other)
        self.launcher.symlink_to(other)
        native = self.make()
        self.assertEqual(native.services[0]["launcher"]["path"], str(other.resolve()))
        other.write_text("# changed behind execution-only symlink\n")
        with self.assertRaisesRegex(runner.Refused, "launcher_changed"):
            native._service(native.services[0])

    def test_later_launcher_changes_are_refused(self):
        native = self.make()
        self.launcher.write_text("# changed after admission\n")
        with self.assertRaisesRegex(runner.Refused, "launcher_changed"):
            native._service(native.services[0])

    def test_start_polls_native_identity_without_reissuing_start(self):
        native = self.make()
        with (
            patch.object(native, "stopped"),
            patch.object(
                native,
                "running",
                side_effect=[
                    FileNotFoundError(),
                    runner.Refused("unknown_process"),
                    12346,
                ],
            ),
            patch.object(runner.time, "sleep"),
            patch.object(native, "command") as sent,
        ):
            self.assertEqual(native.start(), 12346)
        sent.assert_called_once_with(
            ["/usr/bin/systemctl", "--user", "start", "hermes-gateway.service"]
        )

    def test_start_readback_deadline_never_restarts_again(self):
        native = self.make()
        with (
            patch.object(native, "stopped"),
            patch.object(native, "running", side_effect=FileNotFoundError()),
            patch.object(runner.time, "monotonic", side_effect=[0, 61]),
            patch.object(native, "command") as sent,
        ):
            with self.assertRaisesRegex(runner.Refused, "activation_readback_unknown"):
                native.start()
        self.assertEqual(sent.call_count, 1)

    def test_missing_profile_pid_with_held_lock_is_unknown(self):
        native = self.make()
        lock = self.home / "profiles/synthetic/gateway.lock"
        lock.parent.mkdir(parents=True)
        lock.touch(mode=0o600)
        with lock.open("r+") as handle:
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
            with self.assertRaisesRegex(runner.Refused, "unknown_other_gateway"):
                native.other_gateways(0)

    def test_known_multiplexer_profile_lock_is_attributed_by_exact_pid_birth_home(self):
        native = self.make()
        lock = self.home / "profiles/synthetic/gateway.lock"
        lock.parent.mkdir(parents=True)
        lock.write_text(
            '{"pid":12345,"start_time":56789,"kind":"hermes-gateway","hermes_home":'
            + __import__("json").dumps(str(lock.parent))
            + "}"
        )
        with lock.open("r+") as handle:
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
            native.other_gateways(12345, 56789)
            with self.assertRaisesRegex(runner.Refused, "unknown_other_gateway"):
                native.other_gateways(12345, 56790)
            with self.assertRaisesRegex(runner.Refused, "unknown_other_gateway"):
                native.other_gateways(0)

    def test_malformed_profile_pid_is_unknown(self):
        native = self.make()
        path = self.home / "profiles/synthetic/gateway.pid"
        path.parent.mkdir(parents=True)
        path.write_text('{"pid":true,"start_time":1}')
        with self.assertRaisesRegex(runner.Refused, "unknown_other_gateway"):
            native.other_gateways(0)

    def test_later_effective_service_changes_are_refused(self):
        native = self.make()
        self.reply["DropInPaths"] = "/synthetic/new-dropin.conf"
        with self.assertRaisesRegex(runner.Refused, "unknown_supervisor"):
            native._service(native.services[0])
        self.reply["DropInPaths"] = ""
        self.reply["SendSIGKILL"] = "yes"
        self.assertTrue(native._service(native.services[0])["running"])


if __name__ == "__main__":
    unittest.main()
