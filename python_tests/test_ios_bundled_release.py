"""Focused release/policy regressions; native runtime proof lives in RunnerTests."""
from __future__ import annotations
import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "android/local-runtime-android/src/main/python"))
from ares_local_runtime import ios_policy, mobile_config
from tools.local_runtime.ios.refresh_runtime import update_ios_pins
from tools.local_runtime.ios.audit_bundle import audit


class BundledIOSReleaseTests(unittest.TestCase):
    def test_http_policy_is_allowlist_not_desktop_denylist(self):
        for path in ("/api/files", "/api/hermes/update", "/api/messaging/catalog/foo/install",
                     "/api/desktop-plugins/reconcile", "/api/new-dangerous-feature", "/api/plugins/install",
                     "//api//plugins/install", "/api/profiles/import"):
            self.assertTrue(ios_policy.blocked_http_path(path), path)
        for path in ("/api/local-runtime/ready", "/api/sessions/abc/messages", "/api/config",
                     "/api/env", "/api/model/options", "/api/providers/validate"):
            self.assertFalse(ios_policy.blocked_http_path(path), path)

    def test_no_model_clears_only_stale_managed_default(self):
        original = {"model": {"provider": "ares-local", "default": "qwen3-0.6b-q8_0",
                               "context_length": 2048, "temperature": 0.3}}
        cfg, _ = mobile_config.merge_managed_config(original, local_base_url="", local_api_key="",
                model_id="qwen3-0.6b-q8_0", context_length=2048, workspace="/private/workspace",
                local_model_available=False)
        self.assertEqual(cfg["model"], {"temperature": 0.3})
        self.assertNotIn("ares-local", cfg["providers"])

    def test_no_executable_tools_are_allowlisted(self):
        self.assertTrue(ios_policy.ALLOWED_TOOLS)
        self.assertTrue(ios_policy.ALLOWED_TOOLS.isdisjoint({"terminal", "execute_code", "write_file",
            "patch", "skill_manage", "delegate_task", "manage_connections", "browser_exec"}))

    def test_refresh_updates_ios_only(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            lock = root / "ios/local-runtime/runtime-artifacts.lock.json"
            lock.parent.mkdir(parents=True)
            lock.write_text(json.dumps({"hermes_fork": {"license": "MIT"}}))
            catalog = root / "ios/Runner/LocalRuntime/AresLocalRuntimeContract.swift"
            catalog.parent.mkdir(parents=True)
            catalog.write_text('static let hermesForkCommit = "old"\nstatic let hermesForkBranch = "old"\n')
            built = dict(commit="a" * 40, branch="reviewed", archive_name="hermes-mobile-runtime.tgz",
                         archive_bytes=123, archive_sha256="b" * 64, file_count=12, bundled_plugins={})
            update_ios_pins(built, root)
            self.assertEqual(json.loads(lock.read_text())["hermes_fork"]["fork_commit"], built["commit"])
            self.assertIn(built["commit"], catalog.read_text())
            self.assertFalse((root / "android").exists())

    def test_privacy_manifest_declares_runtime_api_reasons(self):
        import plistlib
        privacy = plistlib.loads((ROOT / "ios/Runner/PrivacyInfo.xcprivacy").read_bytes())
        entries = privacy["NSPrivacyAccessedAPITypes"]
        actual = {e["NSPrivacyAccessedAPIType"]: set(e["NSPrivacyAccessedAPITypeReasons"]) for e in entries}
        self.assertEqual(actual, {
            "NSPrivacyAccessedAPICategoryFileTimestamp": {"C617.1"},
            "NSPrivacyAccessedAPICategoryDiskSpace": {"E174.1", "85F4.1"},
            "NSPrivacyAccessedAPICategorySystemBootTime": {"35F9.1"},
            "NSPrivacyAccessedAPICategoryUserDefaults": {"CA92.1"},
        })

    def test_bundle_gate_rejects_remote_only_app(self):
        with tempfile.TemporaryDirectory() as td:
            with self.assertRaisesRegex(ValueError, "Bundled Python missing"):
                audit(Path(td), "IOS")


if __name__ == "__main__":
    unittest.main()
