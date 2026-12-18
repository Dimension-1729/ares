"""Real filesystem/delta tests; lifecycle doubles are NOT native gateway proof."""

import base64
import contextlib
import fcntl
import hashlib
import importlib.util
import io
import json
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
TARGET_CORE = Path(
    os.environ.get(
        "ARES_MAINTENANCE_TARGET_CORE",
        str(Path.home() / ".hermes/cache/scratch/hermes-group-links-core"),
    )
)
_DEFAULT_BASELINE = Path.home() / ".hermes/cache/scratch/hermes-group-links-seed"
if not _DEFAULT_BASELINE.exists() and (Path.home() / ".hermes/hermes-agent").exists():
    _DEFAULT_BASELINE = Path.home() / ".hermes/hermes-agent"
BASELINE_CORE = Path(
    os.environ.get("ARES_MAINTENANCE_BASELINE_CORE", str(_DEFAULT_BASELINE))
)
SCRATCH = Path(os.environ.get("TMPDIR", tempfile.gettempdir())).resolve()
ACTUAL_PRIOR_ACTION = "46b6d44f-fc74-49ae-b6c2-a9381aa009be"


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
builder_module: Any = None


def _reconstruct_prior_manifest(baseline_repo, prior_paths, checkout_base, prior_source, notice):
    files = {}
    for path in prior_paths:
        r_old = subprocess.run(
            ["git", "-C", str(baseline_repo), "show", f"{checkout_base}:{path}"],
            capture_output=True,
        )
        old = r_old.stdout if r_old.returncode == 0 else None
        new = subprocess.check_output(
            ["git", "-C", str(baseline_repo), "show", f"{prior_source}:{path}"]
        )
        files[path] = {
            "old": hashlib.sha256(old).hexdigest() if old is not None else None,
            "new": hashlib.sha256(new).hexdigest(),
            "bytes": base64.b64encode(new).decode(),
        }
    lic = subprocess.check_output(
        ["git", "-C", str(baseline_repo), "show", f"{prior_source}:LICENSE"]
    )
    return {
        "schema": 1,
        "base": checkout_base,
        "source": prior_source,
        "feature": "kanban_completion_handoff_v1",
        "files": files,
        "license": lic.decode(),
        "notice": notice,
    }


class MaintenanceFilesTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        global runner, builder_module
        cls.temp = tempfile.TemporaryDirectory(
            prefix="ares-maintenance-tests-", dir=SCRATCH
        )
        cls.root = Path(cls.temp.name)
        builder_module = load(HERE / "build_candidate.py", "candidate_builder")
        cls.candidate = cls.root / "candidate"
        cls.candidate_second = cls.root / "candidate-second"
        with contextlib.redirect_stdout(io.StringIO()):
            if TARGET_CORE.exists():
                builder_module.build(
                    TARGET_CORE,
                    cls.candidate,
                    baseline_core=BASELINE_CORE,
                    target_sha=builder_module.TARGET,
                )
                builder_module.build(
                    TARGET_CORE,
                    cls.candidate_second,
                    baseline_core=BASELINE_CORE,
                    target_sha=builder_module.TARGET,
                )
            else:
                builder_module.build(
                    None,
                    cls.candidate,
                    target_sha=builder_module.TARGET,
                    reuse_payload_from=HERE / "embedded-runner.py",
                )
                builder_module.build(
                    None,
                    cls.candidate_second,
                    target_sha=builder_module.TARGET,
                    reuse_payload_from=HERE / "embedded-runner.py",
                )
        runner = load(cls.candidate / "maintenance.py", "built_maintenance")
        cls.release = runner.payload()
        cls.provider_baseline = subprocess.check_output(
            [
                "git",
                "-C",
                str(BASELINE_CORE),
                "show",
                f"{runner.CHECKOUT_BASE}:hermes_cli/auth.py",
            ]
        )
        # Checkout-750 preimages for every tracked path in the 23-path union.
        cls.base_750 = {}
        # 564 overlay bytes for every path present in 564 (17 prior + 4 tracked new).
        cls.overlay_564 = {}
        for name in sorted(runner.ALLOWED):
            r750 = subprocess.run(
                [
                    "git",
                    "-C",
                    str(BASELINE_CORE),
                    "show",
                    f"{runner.CHECKOUT_BASE}:{name}",
                ],
                capture_output=True,
            )
            if r750.returncode == 0:
                cls.base_750[name] = r750.stdout
            r564 = subprocess.run(
                [
                    "git",
                    "-C",
                    str(BASELINE_CORE),
                    "show",
                    f"{runner.FILE_BASELINE_SOURCE}:{name}",
                ],
                capture_output=True,
            )
            if r564.returncode == 0:
                cls.overlay_564[name] = r564.stdout
        cls.old = {
            name: cls.overlay_564[name]
            for name, entry in cls.release["files"].items()
            if entry["old"] is not None
        }
        cls.unchanged_prior = sorted(
            set(runner.PRIOR_ALLOWED) - set(runner.DELTA_ALLOWED)
        )
        cls.new_tracked = sorted(
            name
            for name in runner.DELTA_ALLOWED - runner.PRIOR_ALLOWED
            if cls.release["files"][name]["old"] is not None
        )
        cls.new_absent = sorted(
            name
            for name in runner.DELTA_ALLOWED
            if cls.release["files"][name]["old"] is None
        )
        cls.prior_manifest = _reconstruct_prior_manifest(
            BASELINE_CORE,
            builder_module.PRIOR_PATHS,
            runner.CHECKOUT_BASE,
            runner.PRIOR_SOURCE,
            builder_module.PRIOR_NOTICE,
        )
        cls.prior_manifest_bytes = runner.canonical(cls.prior_manifest)
        assert runner.digest(cls.prior_manifest_bytes) == runner.PRIOR_PAYLOAD_SHA256
        common = subprocess.check_output(
            ["git", "-C", str(BASELINE_CORE), "rev-parse", "--git-common-dir"],
            text=True,
        ).strip()
        cls.objects = (BASELINE_CORE / common).resolve() / "objects"

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def _write_prior_receipt(
        self,
        action_id=ACTUAL_PRIOR_ACTION,
        *,
        state="activated_awaiting_feature",
        source=None,
        payload_sha=None,
        active_source=None,
        binding_overrides=None,
        manifest_bytes=None,
        supervisor_identity=None,
    ):
        store = self.home / ".ares-maintenance"
        store.mkdir(mode=0o700, exist_ok=True)
        action_dir = store / action_id
        action_dir.mkdir(mode=0o700, exist_ok=True)
        st = self.core.stat()
        src = runner.PRIOR_SOURCE if source is None else source
        pay = runner.PRIOR_PAYLOAD_SHA256 if payload_sha is None else payload_sha
        act_src = runner.PRIOR_SOURCE if active_source is None else active_source
        binding = {
            "uid": os.getuid(),
            "core": str(self.core),
            "home": str(self.home),
            "device": st.st_dev,
            "inode": st.st_ino,
            "supervisor": (
                self.lifecycle.identity()
                if supervisor_identity is None
                else supervisor_identity
            ),
            "payload": pay,
            "source": src,
            "base": runner.CHECKOUT_BASE,
        }
        if binding_overrides:
            binding.update(binding_overrides)
        receipt = {
            "schema": 1,
            "action": action_id,
            "state": state,
            "binding": binding,
            "source": src,
            "payload": pay,
            "feature": "kanban_completion_handoff_v1",
            "pid": 12000,
            "consumers": [],
            "protected": self.engine.protected_state(),
            "active_source": act_src,
        }
        (action_dir / "manifest.json").write_bytes(
            self.prior_manifest_bytes if manifest_bytes is None else manifest_bytes
        )
        (action_dir / "LICENSE").write_text(self.prior_manifest["license"])
        (action_dir / "NOTICE").write_text(self.prior_manifest["notice"])
        (action_dir / "receipt.json").write_bytes(runner.canonical(receipt))
        return action_dir

    def _snapshot_tree(self, directory):
        return {
            str(p.relative_to(directory)): runner.digest(p.read_bytes())
            for p in sorted(directory.rglob("*"))
            if p.is_file()
        }

    def setUp(self):
        self.directory = Path(tempfile.mkdtemp(prefix="host-", dir=self.root))
        self.home = self.directory / ".hermes"
        self.core = self.home / "hermes-agent"
        self.core.mkdir(parents=True, mode=0o700)
        # Initialize a real 750 checkout with the authenticated 564 17-file overlay.
        for name, data in self.overlay_564.items():
            path = self.core / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        subprocess.run(["git", "init", "-q", str(self.core)], check=True)
        (self.core / ".git/objects/info/alternates").write_text(
            str(self.objects) + "\n"
        )
        subprocess.run(
            ["git", "-C", str(self.core), "read-tree", runner.CHECKOUT_BASE],
            check=True,
        )
        subprocess.run(
            ["git", "-C", str(self.core), "update-ref", "HEAD", runner.CHECKOUT_BASE],
            check=True,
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
        self.provider.parent.mkdir(parents=True, exist_ok=True)
        self.provider.write_bytes(
            self.provider_baseline + b"\n# unrelated synthetic provider patch\n"
        )
        self.sentinels.append(self.provider)
        self.before = {str(p): runner.digest(p.read_bytes()) for p in self.sentinels}
        self.lifecycle = LifecycleDouble()
        self.engine = runner.Maintenance(
            self.home, self.release, lambda *_: self.lifecycle
        )
        self.prior_action = ACTUAL_PRIOR_ACTION
        self.prior_dir = self._write_prior_receipt(self.prior_action)
        self.prior_snapshot = self._snapshot_tree(self.prior_dir)
        self.action = str(uuid.uuid4())

    def tearDown(self):
        self.assertEqual(
            self.before, {str(p): runner.digest(p.read_bytes()) for p in self.sentinels}
        )
        if self.prior_dir.exists() and not getattr(self, "_mutated_prior_dir", False):
            self.assertEqual(self.prior_snapshot, self._snapshot_tree(self.prior_dir))
        shutil.rmtree(self.directory)

    def stage(self):
        return self.engine.run("stage", self.action)

    def apply(self):
        self.stage()
        return self.engine.run("apply", self.action)

    def test_double_build_is_byte_identical_and_matches_committed_artifacts(self):
        for built_name, committed_name in (
            ("maintenance.py", "embedded-runner.py"),
            ("source-manifest.json", "source-manifest.json"),
            ("receipt.json", "candidate-receipt.json"),
            ("LICENSE", "LICENSE"),
            ("NOTICE", "NOTICE"),
        ):
            first = (self.candidate / built_name).read_bytes()
            second = (self.candidate_second / built_name).read_bytes()
            self.assertEqual(first, second, built_name)
            committed = (HERE / committed_name).read_bytes()
            self.assertEqual(first, committed, committed_name)
        self.assertEqual(
            (self.candidate / "manifest.json").read_bytes(),
            (self.candidate_second / "manifest.json").read_bytes(),
        )

    def test_builder_refuses_arbitrary_refs_unreviewed_sha_and_donor_drift(self):
        for bad_sha, pattern in (
            ("HEAD", "invalid_target_sha_literal"),
            ("fix/group-task-observation", "invalid_target_sha_literal"),
            ("18b1fff4", "invalid_target_sha_literal"),
            ("a" * 40, "unreviewed_target_sha"),
        ):
            with self.assertRaisesRegex(ValueError, pattern):
                builder_module.build(
                    TARGET_CORE,
                    self.directory / ("bad-" + bad_sha.replace("/", "_")),
                    baseline_core=BASELINE_CORE,
                    target_sha=bad_sha,
                )
        # Donor repo whose HEAD is 750 (not TARGET) must refuse donor_head_mismatch.
        with self.assertRaisesRegex(ValueError, "donor_head_mismatch"):
            builder_module.build(
                self.core,
                self.directory / "drift-out",
                baseline_core=BASELINE_CORE,
                target_sha=builder_module.TARGET,
            )

    def test_real_delta_apply_then_separate_activation(self):
        # Presence of Python bytecode cache under gateway/room_work/__pycache__
        # must not interfere with exact 23-path allowlist verification.
        pycache = self.core / "gateway/room_work/__pycache__"
        pycache.mkdir(parents=True)
        (pycache / "__init__.cpython-314.pyc").write_bytes(b"synthetic pyc")

        staged = self.stage()
        self.assertEqual(staged["state"], "staged")
        self.assertEqual(staged["prior_action"], self.prior_action)
        self.assertEqual(staged["checkout_base"], runner.CHECKOUT_BASE)
        self.assertEqual(staged["file_baseline_source"], runner.FILE_BASELINE_SOURCE)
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
        self.assertEqual(result["active_source"], runner.SOURCE)
        self.assertEqual(result["checkout_base"], runner.CHECKOUT_BASE)
        self.assertEqual(self.lifecycle.start_calls, 1)
        self.assertEqual(
            subprocess.check_output(
                ["git", "-C", str(self.core), "rev-parse", "HEAD"], text=True
            ).strip(),
            runner.CHECKOUT_BASE,
        )

    def test_payload_hash_and_path_allowlist(self):
        self.assertEqual(self.release["schema"], 2)
        self.assertEqual(self.release["checkout_base"], runner.CHECKOUT_BASE)
        self.assertEqual(
            self.release["file_baseline_source"], runner.FILE_BASELINE_SOURCE
        )
        self.assertEqual(set(self.release["files"]), runner.DELTA_ALLOWED)
        self.assertEqual(
            set(self.release["prior_overlay"]["files"]), runner.PRIOR_ALLOWED
        )
        self.assertEqual(
            set(self.release["files"]) | set(self.release["prior_overlay"]["files"]),
            runner.ALLOWED,
        )
        self.assertEqual(len(self.release["files"]), 18)
        self.assertEqual(len(self.release["prior_overlay"]["files"]), 17)
        self.assertEqual(len(runner.ALLOWED), 29)
        self.assertTrue({
            "gateway/hosted_room_kanban_workers.py",
            "gateway/session_authority.py",
            "gateway/session_controls.py",
            "gateway/session_kanban.py",
            "hermes_cli/kanban_db.py",
            "plugins/kanban/dashboard/attachment_stream.py",
            "plugins/kanban/dashboard/plugin_api.py",
        } <= set(self.release["files"]))
        self.assertIn(
            "Third-Party Credentials and Fork Notice", self.release["license"]
        )
        for name, entry in self.release["files"].items():
            self.assertEqual(
                runner.digest(base64.b64decode(entry["bytes"])), entry["new"]
            )
            self.assertNotIn("google", name)
            self.assertNotIn("auth.py", name)

    def test_prior_14_worker_files_byte_identical_and_stream_limit_rollback_restores_564(self):
        prior_14_worker_files = (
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
        ancestor = builder_module.PRIOR_TARGET_ANCESTOR
        if TARGET_CORE.exists():
            for path in prior_14_worker_files:
                expected_7ea = subprocess.check_output(
                    ["git", "-C", str(TARGET_CORE), "show", f"{ancestor}:{path}"]
                )
                actual = base64.b64decode(self.release["files"][path]["bytes"])
                self.assertEqual(actual, expected_7ea, f"prior 7ea worker file drifted: {path}")
        else:
            committed_sm = json.loads((HERE / "source-manifest.json").read_text())
            for path in prior_14_worker_files:
                actual = base64.b64decode(self.release["files"][path]["bytes"])
                self.assertEqual(
                    runner.digest(actual),
                    committed_sm["files"][path]["new"],
                    f"prior 7ea worker file digest drifted: {path}",
                )

        db_bytes = base64.b64decode(self.release["files"]["hermes_cli/kanban_db.py"]["bytes"])
        self.assertIn(b"KANBAN_ATTACHMENT_MAX_BYTES = 25 * 1024 * 1024", db_bytes)
        self.assertIn(b"KANBAN_STREAM_ATTACHMENT_MAX_BYTES = 256 * 1024 * 1024", db_bytes)
        plugin_bytes = base64.b64decode(
            self.release["files"]["plugins/kanban/dashboard/plugin_api.py"]["bytes"]
        )
        self.assertIn(b"KANBAN_STREAM_ATTACHMENT_MAX_BYTES", plugin_bytes)
        self.assertIn(b"plugins.kanban.dashboard.attachment_stream", plugin_bytes)

        helper_path = "plugins/kanban/dashboard/attachment_stream.py"
        helper_entry = self.release["files"][helper_path]
        self.assertIsNone(helper_entry["old"])
        self.assertNotIn(helper_path, self.base_750)
        self.assertNotIn(helper_path, self.overlay_564)
        helper_bytes = base64.b64decode(helper_entry["bytes"])
        self.assertIn(b"class StreamingAttachmentSink", helper_bytes)
        self.assertIn(b"class _OwnedAttachmentFile", helper_bytes)
        self.assertIn(b'"on_end": self._on_end', helper_bytes)

        # Plugin route preimage must come from validated 750/564 baseline (identical in both).
        plugin_750 = self.base_750["plugins/kanban/dashboard/plugin_api.py"]
        plugin_564 = self.overlay_564["plugins/kanban/dashboard/plugin_api.py"]
        self.assertEqual(plugin_750, plugin_564)
        self.assertEqual(
            self.release["files"]["plugins/kanban/dashboard/plugin_api.py"]["old"],
            runner.digest(plugin_564),
        )

        # Apply then rollback must write and remove the new helper, and restore 564 bytes for db and plugin route.
        self.assertFalse((self.core / helper_path).exists())
        self.stage()
        self.engine.run("apply", self.action)
        self.assertEqual(
            (self.core / "plugins/kanban/dashboard/plugin_api.py").read_bytes(),
            plugin_bytes,
        )
        self.assertEqual((self.core / helper_path).read_bytes(), helper_bytes)
        self.assertEqual((self.core / "hermes_cli/kanban_db.py").read_bytes(), db_bytes)
        self.engine.run("rollback", self.action)
        self.assertFalse((self.core / helper_path).exists())
        self.assertEqual(
            (self.core / "plugins/kanban/dashboard/plugin_api.py").read_bytes(),
            plugin_564,
        )
        self.assertEqual(
            (self.core / "hermes_cli/kanban_db.py").read_bytes(),
            self.overlay_564["hermes_cli/kanban_db.py"],
        )

    def test_wrong_payload_digest(self):
        with patch.object(runner, "PAYLOAD_SHA256", "0" * 64):
            with self.assertRaisesRegex(runner.Refused, "payload_digest"):
                runner.payload()

    def test_pristine_750_without_prior_receipt_refuses_without_writes(self):
        self._mutated_prior_dir = True
        shutil.rmtree(self.home / ".ares-maintenance")
        # Restore pristine 750 tree (remove gateway/room_work and restore 750 files).
        shutil.rmtree(self.core / "gateway/room_work")
        for name, data in self.base_750.items():
            (self.core / name).write_bytes(data)
        with self.assertRaisesRegex(runner.Refused, "missing_prior_receipt"):
            self.stage()
        self.assertFalse((self.home / ".ares-maintenance").exists())
        self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_pristine_750_even_with_564_receipt_refuses_target_conflict(self):
        shutil.rmtree(self.core / "gateway/room_work")
        for name, data in self.base_750.items():
            (self.core / name).write_bytes(data)
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.stage()
        self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_wrong_baseline(self):
        for wrong_head in (runner.FILE_BASELINE_SOURCE,):
            subprocess.run(
                ["git", "-C", str(self.core), "update-ref", "HEAD", wrong_head],
                check=True,
            )
            with self.assertRaisesRegex(runner.Refused, "unsupported_baseline"):
                self.stage()
            self.engine.hashes("old")
            self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_partial_overlay_even_one_byte_refuses(self):
        # 1. Mutate 1 byte in an UNCHANGED prior-17 file.
        unchanged = self.core / self.unchanged_prior[0]
        orig_unchanged = unchanged.read_bytes()
        unchanged.write_bytes(orig_unchanged + b" ")
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.stage()
        self.assertEqual(self.lifecycle.stop_calls, 0)
        unchanged.write_bytes(orig_unchanged)

        # 2. Mutate 1 byte in an overlapping prior-17/delta file.
        overlap = self.core / "gateway/hosted_rooms.py"
        orig_overlap = overlap.read_bytes()
        overlap.write_bytes(orig_overlap + b" ")
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.stage()
        self.assertEqual(self.lifecycle.stop_calls, 0)
        overlap.write_bytes(orig_overlap)

        # 3. Revert one prior-17 untracked file (missing gateway/room_work/policy.py).
        policy = self.core / "gateway/room_work/policy.py"
        orig_policy = policy.read_bytes()
        policy.unlink()
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.stage()
        self.assertEqual(self.lifecycle.stop_calls, 0)
        policy.write_bytes(orig_policy)

    def test_foreign_or_modified_new_targets_refuse_without_stop(self):
        # 1. Modified new tracked target file (not in prior-17).
        tracked = self.core / self.new_tracked[0]
        orig = tracked.read_bytes()
        tracked.write_bytes(orig + b"\n# local edit\n")
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.stage()
        self.assertEqual(self.lifecycle.stop_calls, 0)
        tracked.write_bytes(orig)

        # 2. Pre-existing foreign file at new absent target path.
        absent = self.core / self.new_absent[0]
        absent.write_text("# foreign pre-existing module\n")
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.stage()
        self.assertEqual(self.lifecycle.stop_calls, 0)
        absent.unlink()

        # 3. Pre-existing symlink at new absent target path.
        absent.symlink_to(self.core / "gateway/hosted_rooms.py")
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.stage()
        self.assertEqual(self.lifecycle.stop_calls, 0)
        absent.unlink()

    def test_staged_git_conflicts_on_prior_or_new_targets_refuse(self):
        for rel in (
            self.unchanged_prior[0],
            "gateway/room_work/policy.py",
            "gateway/hosted_rooms.py",
        ):
            subprocess.run(["git", "-C", str(self.core), "add", rel], check=True)
            with self.assertRaisesRegex(runner.Refused, "target_conflict"):
                self.stage()
            self.assertEqual(self.lifecycle.stop_calls, 0)
            subprocess.run(
                ["git", "-C", str(self.core), "reset", "-q", "HEAD", "--", rel],
                check=True,
            )
        # Cleanly passes again once index is restored.
        self.assertEqual(self.stage()["state"], "staged")

    def test_prior_receipt_validation_rejects_wrong_source_uid_binding_state_and_tamper(
        self,
    ):
        self._mutated_prior_dir = True
        cases = [
            ("wrong_source", dict(source="e" * 40), "invalid_prior_receipt"),
            ("wrong_payload", dict(payload_sha="f" * 64), "invalid_prior_receipt"),
            (
                "wrong_active_source",
                dict(active_source=runner.CHECKOUT_BASE),
                "invalid_prior_receipt",
            ),
            (
                "wrong_uid",
                dict(binding_overrides={"uid": os.getuid() + 1}),
                "invalid_prior_receipt",
            ),
            (
                "wrong_inode",
                dict(binding_overrides={"inode": -1}),
                "invalid_prior_receipt",
            ),
            (
                "wrong_home",
                dict(binding_overrides={"home": "/unowned/other"}),
                "invalid_prior_receipt",
            ),
            (
                "wrong_base",
                dict(binding_overrides={"base": "0" * 40}),
                "invalid_prior_receipt",
            ),
            (
                "wrong_supervisor",
                dict(supervisor_identity={"kind": "tampered"}),
                "invalid_prior_receipt",
            ),
            (
                "tampered_manifest",
                dict(manifest_bytes=self.prior_manifest_bytes + b" "),
                "invalid_prior_receipt",
            ),
            (
                "rolled_back_only",
                dict(
                    state="rolled_back_running",
                    active_source=runner.CHECKOUT_BASE,
                ),
                "missing_prior_receipt",
            ),
            ("uncompleted_staged", dict(state="staged"), "unfinished_prior_action"),
            ("uncompleted_applying", dict(state="applying"), "unfinished_prior_action"),
            (
                "uncompleted_applied",
                dict(state="applied_awaiting_activation"),
                "unfinished_prior_action",
            ),
        ]
        for label, kwargs, expected_reason in cases:
            with self.subTest(case=label):
                shutil.rmtree(self.prior_dir)
                self._write_prior_receipt(self.prior_action, **kwargs)
                with self.assertRaisesRegex(runner.Refused, expected_reason):
                    self.stage()
                self.assertEqual(self.lifecycle.stop_calls, 0)

        # Duplicate valid prior receipts refuse ambiguously.
        shutil.rmtree(self.prior_dir)
        self._write_prior_receipt(self.prior_action)
        dup_id = str(uuid.uuid4())
        dup_dir = self._write_prior_receipt(dup_id)
        with self.assertRaisesRegex(runner.Refused, "ambiguous_prior_receipt"):
            self.stage()
        shutil.rmtree(dup_dir)

        # Historical rolled-back action alongside the single valid 564 receipt is accepted.
        hist_id = str(uuid.uuid4())
        self._write_prior_receipt(
            hist_id,
            state="rolled_back_running",
            active_source=runner.CHECKOUT_BASE,
        )
        self.assertEqual(self.stage()["state"], "staged")

    def test_symlinked_prior_receipt_refuses(self):
        self._mutated_prior_dir = True
        rec = self.prior_dir / "receipt.json"
        other = self.prior_dir / "receipt.real.json"
        rec.rename(other)
        rec.symlink_to(other)
        with self.assertRaisesRegex(runner.Refused, "symlink"):
            self.stage()
        self.assertEqual(self.lifecycle.stop_calls, 0)

    def test_producer_race_between_stop_and_write_fenced_under_locks(self):
        # Tamper an unchanged prior-17 file during stop -> caught under stopped_lock
        # BEFORE state transitions to applying and BEFORE any Core write.
        self.stage()
        unchanged = self.core / self.unchanged_prior[0]
        orig = unchanged.read_bytes()
        real_stop = self.lifecycle.stop

        def race_during_stop():
            real_stop()
            unchanged.write_bytes(orig + b"\n# concurrent producer write\n")

        self.lifecycle.stop = race_during_stop
        with self.assertRaisesRegex(runner.Refused, "target_conflict"):
            self.engine.run("apply", self.action)
        self.assertEqual(self.engine.run("receipt", self.action)["state"], "stopping")
        self.assertEqual(self.lifecycle.start_calls, 0)
        # All 11 delta files are still at exact 564 preimages (zero writes occurred).
        for name, entry in self.release["files"].items():
            path = self.core / name
            if entry["old"] is None:
                self.assertFalse(path.exists())
            else:
                self.assertEqual(runner.digest(path.read_bytes()), entry["old"])
        unchanged.write_bytes(orig)
        # Because self.action is fenced in 'stopping', a new action must also refuse.
        self.lifecycle.state = "running"
        self.lifecycle.stop = real_stop
        with self.assertRaisesRegex(runner.Refused, "unfinished_prior_action"):
            self.engine.run("stage", str(uuid.uuid4()))

    def test_producer_race_tampering_prior_receipt_during_stop_fenced_under_locks(self):
        self._mutated_prior_dir = True
        self.stage()
        real_stop = self.lifecycle.stop

        def tamper_prior_during_stop():
            real_stop()
            (self.prior_dir / "manifest.json").write_bytes(
                self.prior_manifest_bytes + b" "
            )

        self.lifecycle.stop = tamper_prior_during_stop
        with self.assertRaisesRegex(runner.Refused, "invalid_prior_receipt"):
            self.engine.run("apply", self.action)
        self.assertEqual(self.engine.run("receipt", self.action)["state"], "stopping")
        self.assertEqual(self.lifecycle.start_calls, 0)
        for name, entry in self.release["files"].items():
            path = self.core / name
            if entry["old"] is None:
                self.assertFalse(path.exists())
            else:
                self.assertEqual(runner.digest(path.read_bytes()), entry["old"])

    def test_maintenance_lock_busy_refuses(self):
        lock_path = self.home / ".ares-maintenance/maintenance.lock"
        lock_path.touch(mode=0o600)
        with lock_path.open("r+") as handle:
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
            with self.assertRaisesRegex(runner.Refused, "maintenance_busy"):
                self.stage()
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

    def test_rollback_restart_restores_564_overlay_not_750_and_allows_new_action(self):
        self.apply()
        rolled = self.engine.run("rollback", self.action)
        self.assertEqual(rolled["state"], "rolled_back_stopped")
        # Confirm exact 564 overlay restored (NOT pristine 750) and new files removed.
        for name, data in self.overlay_564.items():
            self.assertEqual((self.core / name).read_bytes(), data, name)
        for name in self.new_absent:
            self.assertFalse((self.core / name).exists(), name)
        # Confirm overlapping file differs from 750 (proving 564, not 750, was restored).
        self.assertNotEqual(
            (self.core / "gateway/hosted_rooms.py").read_bytes(),
            self.base_750["gateway/hosted_rooms.py"],
        )

        restarted = self.engine.run("activateRollback", self.action)
        self.assertEqual(restarted["state"], "rolled_back_running")
        self.assertEqual(restarted["active_source"], runner.FILE_BASELINE_SOURCE)
        self.assertEqual(restarted["checkout_base"], runner.CHECKOUT_BASE)
        self.engine.hashes("old")
        self.assertEqual(self.engine.run("renew", self.action)["revision"], "old")
        self.assertEqual(self.engine.run("stage", str(uuid.uuid4()))["state"], "staged")
        self.assertEqual(self.lifecycle.start_calls, 1)

    def test_renew_retires_prior_schema1_43c_action_readonly(self):
        # Successor runner can verify and retire the completed 43c action 46b6d44f-...
        # without stopping/starting or mutating the prior receipt.
        renewed = self.engine.run("renew", self.prior_action)
        self.assertEqual(renewed["state"], "terminal_verified")
        self.assertEqual(renewed["revision"], "new")
        self.assertEqual(renewed["source"], runner.PRIOR_SOURCE)
        self.assertEqual(renewed["payload"], runner.PRIOR_PAYLOAD_SHA256)
        self.assertEqual((self.lifecycle.stop_calls, self.lifecycle.start_calls), (0, 0))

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
        self.assertEqual(self.lifecycle.start_calls, 0)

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
        for target_rel in (next(iter(self.old)), self.unchanged_prior[0]):
            path = self.core / target_rel
            orig = path.read_bytes()
            path.write_bytes(orig + b"\n# later change\n")
            before = {n: (self.core / n).read_bytes() for n in runner.ALLOWED}
            with self.assertRaisesRegex(runner.Refused, "target_conflict"):
                self.engine.run("rollback", self.action)
            self.assertEqual(
                before, {n: (self.core / n).read_bytes() for n in runner.ALLOWED}
            )
            path.write_bytes(orig)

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
        for rel in (next(iter(self.old)), self.unchanged_prior[0]):
            path = self.core / rel
            other = path.with_suffix(".original")
            path.rename(other)
            path.symlink_to(other)
            with self.assertRaises(runner.Refused):
                self.stage()
            self.assertEqual(self.lifecycle.stop_calls, 0)
            path.unlink()
            other.rename(path)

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
        for rel in (next(iter(self.old)), self.unchanged_prior[0]):
            path = self.core / rel
            orig = path.read_bytes()
            path.write_bytes(orig + b"\n# changed after apply\n")
            with self.assertRaisesRegex(runner.Refused, "target_conflict"):
                self.engine.run("activate", self.action)
            self.assertEqual(self.lifecycle.start_calls, 0)
            path.write_bytes(orig)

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
            + json.dumps(str(lock.parent))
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
