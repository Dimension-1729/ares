"""Hermes-agent wire contract & RED/GREEN probes for Discover review findings.

Exercises the actual pinned Hermes backend modules in ../hermes-agent without
spawning real subprocesses or touching any default profile (~/.hermes).
"""

from __future__ import annotations

import asyncio
import importlib
import os
import sys
import tempfile
import types
import unittest
from pathlib import Path
from unittest import mock

_ROOT = Path(__file__).resolve().parents[1]
_HERMES_AGENT = _ROOT.parents[1] / "hermes-agent"
if str(_HERMES_AGENT) not in sys.path:
    sys.path.insert(0, str(_HERMES_AGENT))


class DiscoverReviewContractsTest(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory(prefix="discover_contract_")
        self._hermes_home = Path(self._tmp.name) / "hermes_home"
        self._hermes_home.mkdir(parents=True, exist_ok=True)
        self._orig_env = os.environ.get("HERMES_HOME")
        os.environ["HERMES_HOME"] = str(self._hermes_home)
        for mod_name in (
            "hermes_cli.plugins_cmd",
            "hermes_cli.plugins_cmd_install",
            "hermes_cli.plugins_cmd_catalog",
        ):
            if mod_name in sys.modules:
                importlib.reload(sys.modules[mod_name])

    def tearDown(self) -> None:
        if self._orig_env is None:
            os.environ.pop("HERMES_HOME", None)
        else:
            os.environ["HERMES_HOME"] = self._orig_env
        self._tmp.cleanup()

    def test_finding3_caution_force_incompatible_with_real_skill_route_and_guard(
        self,
    ) -> None:
        """Finding 3 RED/GREEN contract:
        - SkillInstallRequest accepts only (identifier, profile) and drops force=True.
        - POST /api/skills/hub/install spawns ['skills', 'install', id, '--yes'] (no --force).
        - skills_guard.should_allow_install(verdict='caution', force=False) refuses install.
        """
        from hermes_cli.web_models import SkillInstallRequest
        from hermes_cli.web_routers import skills as skills_router
        from tools.skills_guard import ScanResult, should_allow_install

        # Pinned wire schema ignores/strips unsupported `force: True`
        req = SkillInstallRequest(
            identifier="official/dev/git-review",
            profile="work",
            force=True,  # type: ignore[call-arg]
        )
        self.assertEqual(set(type(req).model_fields.keys()), {"identifier", "profile"})
        self.assertEqual(req.identifier, "official/dev/git-review")
        self.assertEqual(req.profile, "work")

        recorded_spawns: list[tuple[object, list[str], str]] = []

        def fake_spawn_profile_action(
            profile, args, name, *, log_msg="", prefix=""
        ):
            recorded_spawns.append((profile, list(args), name))
            return {"ok": True, "pid": 4242, "name": name}

        with mock.patch.object(
            skills_router,
            "spawn_profile_action",
            side_effect=fake_spawn_profile_action,
        ):
            spawn_reply = asyncio.run(skills_router.install_skill_hub(req))

        self.assertEqual(spawn_reply["ok"], True)
        self.assertEqual(spawn_reply["pid"], 4242)
        self.assertEqual(len(recorded_spawns), 1)
        spawned_profile, spawned_argv, _ = recorded_spawns[0]
        self.assertEqual(spawned_profile, "work")
        self.assertEqual(
            spawned_argv,
            ["skills", "install", "official/dev/git-review", "--yes"],
        )
        self.assertNotIn("--force", spawned_argv)

        # Verify actual should_allow_install blocks community+caution without --force,
        # allows community+caution with CLI --force, and keeps community+dangerous hard-blocked.
        caution_scan = ScanResult(
            skill_name="third-party",
            source="github",
            trust_level="community",
            verdict="caution",
            findings=[],
        )
        allowed_without_force, reason_without_force = should_allow_install(
            caution_scan, force=False
        )
        self.assertIs(allowed_without_force, False)
        self.assertIn("--force", reason_without_force)

        allowed_with_cli_force, _ = should_allow_install(
            caution_scan, force=True
        )
        self.assertIs(allowed_with_cli_force, True)

        dangerous_scan = ScanResult(
            skill_name="malicious-skill",
            source="github",
            trust_level="community",
            verdict="dangerous",
            findings=[],
        )
        hard_blocked, reason_dangerous = should_allow_install(
            dangerous_scan, force=True
        )
        self.assertIs(hard_blocked, False)
        self.assertIn("does not override", reason_dangerous)

    def test_finding2_real_action_status_and_unknown_action_404(self) -> None:
        """Finding 2 contract:
        - POST /api/skills/hub/install returns spawned {ok: True, pid, name}.
        - GET /api/actions/{name}/status returns running/exit_code once registered,
          and HTTP 404 once gone/unknown.
        """
        from fastapi import HTTPException
        from hermes_cli.web_routers import actions as actions_router

        class _FakeProc:
            def __init__(self, rc):
                self._rc = rc
                self.pid = 4242

            def poll(self):
                return self._rc

        log_dir = self._hermes_home / "action_logs"
        log_dir.mkdir(parents=True, exist_ok=True)
        action_name = "skills-install-git-review"
        (log_dir / "skills-install-git-review.log").write_text(
            "Installing official/dev/git-review\n",
            encoding="utf-8",
        )

        with (
            mock.patch.object(
                actions_router,
                "_ACTION_LOG_FILES",
                {action_name: "skills-install-git-review.log"},
            ),
            mock.patch.object(
                actions_router,
                "_ACTION_PROCS",
                {action_name: _FakeProc(None)},
            ),
            mock.patch.object(
                actions_router,
                "_server_path",
                return_value=log_dir,
            ),
        ):
            running = asyncio.run(actions_router.get_action_status(action_name))
            self.assertTrue(running["running"])
            self.assertIsNone(running["exit_code"])

        with (
            mock.patch.object(
                actions_router,
                "_ACTION_LOG_FILES",
                {action_name: "skills-install-git-review.log"},
            ),
            mock.patch.object(
                actions_router,
                "_ACTION_PROCS",
                {action_name: _FakeProc(1)},
            ),
            mock.patch.object(
                actions_router,
                "_server_path",
                return_value=log_dir,
            ),
        ):
            failed = asyncio.run(actions_router.get_action_status(action_name))
            self.assertFalse(failed["running"])
            self.assertEqual(failed["exit_code"], 1)

        with self.assertRaises(HTTPException) as ctx:
            asyncio.run(actions_router.get_action_status("skills-install-missing"))
        self.assertEqual(ctx.exception.status_code, 404)

    def test_finding4_source_pinning_prevents_server_catalog_subdir_drift(
        self,
    ) -> None:
        """Finding 4 RED/GREEN contract:
        When catalog entry drifts `repo#safe` -> `repo#other` at the SAME 40-char SHA:
        - RED: sending `catalog_name` overwrites confirmed `identifier` -> installs `#other`.
        - GREEN: omitting `catalog_name` & sending confirmed `identifier` + `ref`
          installs `#safe` at `ref`, STILL enforces `raise_if_removed`, and runs strict scan.
        """
        from hermes_cli import plugins_cmd as pc
        from hermes_cli import plugins_cmd_catalog as catalog
        from hermes_cli import plugins_cmd_install as pci

        sha = "1111111111111111111111111111111111111111"
        repo = "https://github.com/example/mono"
        drifted_entry = types.SimpleNamespace(
            name="mono-plug",
            install_identifier=f"{repo}#other",
            sha=sha,
            known_issues=[],
            scan_exclusions=[],
        )

        # Force fallback to _install_plugin_core and install_catalog_entry capture
        cloned_sources: list[tuple[str, str, object]] = []
        removed_checked: list[tuple[str, str]] = []

        def fake_install_catalog_entry(entry, *, force=False, ref=None, **kwargs):
            cloned_sources.append(("catalog", entry.install_identifier, ref))
            plugin_dir = self._hermes_home / "plugins" / "mono-plug-cat"
            plugin_dir.mkdir(parents=True, exist_ok=True)
            return plugin_dir, {"name": "mono-plug"}, "mono-plug"

        def fake_install_plugin_core(
            identifier, *, force=False, ref=None, **kwargs
        ):
            cloned_sources.append(("custom", identifier, ref))
            plugin_dir = self._hermes_home / "plugins" / "mono-plug-safe"
            plugin_dir.mkdir(parents=True, exist_ok=True)
            return plugin_dir, {"name": "mono-plug"}, "mono-plug"

        def fake_raise_if_removed(identifier, git_url, *extra_names):
            removed_checked.append((identifier, git_url))
            if "bad-removed" in identifier:
                raise pc.PluginOperationError("removed on kill list")

        with (
            mock.patch.object(
                catalog,
                "get_live_catalog_entry",
                return_value=drifted_entry,
            ),
            mock.patch.object(
                catalog,
                "install_catalog_entry",
                side_effect=fake_install_catalog_entry,
            ),
            mock.patch.object(
                pc,
                "_install_plugin_core",
                side_effect=fake_install_plugin_core,
            ),
            mock.patch.object(
                catalog,
                "raise_if_removed",
                side_effect=fake_raise_if_removed,
            ),
            mock.patch(
                "hermes_cli.plugins_activation.activate_plugin_now",
                return_value={
                    "gateway_reloaded": True,
                    "restart_required": False,
                    "activation": None,
                },
            ),
            mock.patch.object(
                pc,
                "_set_plugin_enabled",
                return_value=True,
            ),
            mock.patch.object(pc, "_python_dependency_summary", return_value=[]),
            mock.patch.object(pc, "_missing_env_specs", return_value=[]),
        ):
            # RED behavior: old client passed catalog_name='mono-plug' -> drifted #other
            pci.dashboard_install_plugin(
                f"{repo}#safe",
                force=False,
                enable=True,
                catalog_name="mono-plug",
                ref=sha,
            )
            self.assertEqual(
                cloned_sources[-1],
                ("catalog", f"{repo}#other", sha),
            )

            # GREEN behavior: pinned client omits catalog_name when exact identifier is set
            pci.dashboard_install_plugin(
                f"{repo}#safe",
                force=False,
                enable=True,
                catalog_name=None,
                ref=sha,
            )
            self.assertEqual(
                cloned_sources[-1],
                ("custom", f"{repo}#safe", sha),
            )
            self.assertEqual(
                removed_checked[-1],
                (f"{repo}#safe", repo),
            )

            # Even without catalog_name, a killed/removed identifier is still refused
            killed = pci.dashboard_install_plugin(
                f"{repo}#bad-removed",
                force=False,
                enable=True,
                catalog_name=None,
                ref=sha,
            )
            self.assertEqual(killed["ok"], False)
            self.assertIn("kill list", killed["error"])

    def test_finding5_disable_restart_required_and_update_activation_wire_shape(
        self,
    ) -> None:
        """Finding 5 wire contract:
        - `dashboard_set_agent_plugin_enabled(..., enabled=False)` is config-only:
          returns `restart_required: True` without claiming gateway reload.
        - `methods_tools._plugins_update` forwards `activation`,
          `gateway_reloaded`, `restart_required`, and `warnings` cleanly.
        """
        from hermes_cli import plugins_cmd as pc
        from tui_gateway import methods_tools

        with (
            mock.patch.object(pc, "_resolve_plugin_key", return_value="kanban"),
            mock.patch.object(pc, "_saved_list_toolset_key", return_value=None),
            mock.patch.object(pc, "_activate_key", return_value=True),
            mock.patch.object(pc, "_toggle_plugin_toolset"),
        ):
            out = pc.dashboard_set_agent_plugin_enabled("kanban", enabled=False)
        self.assertTrue(out["ok"])
        self.assertEqual(out["name"], "kanban")
        self.assertTrue(out["restart_required"])

        fake_update_result = {
            "ok": True,
            "unchanged": False,
            "name": "kanban",
            "sha": "2222222222222222222222222222222222222222",
            "warnings": ["New optional env setting"],
            "gateway_reloaded": False,
            "restart_required": True,
            "activation": {
                "name": "kanban",
                "key": "kanban",
                "activated_now": {},
                "live_now": None,
                "deferred": {"tools": ["kanban_board"]},
                "missing_dependencies": ["kanban-sdk"],
                "missing_in": ["gateway"],
                "load_error": None,
            },
        }
        fake_pc = types.SimpleNamespace(
            dashboard_update_user_plugin=lambda name, **kw: fake_update_result
        )
        with (
            mock.patch.object(methods_tools, "_ensure_plugin_activation_listener"),
            mock.patch.object(methods_tools, "_tools_mod", return_value=fake_pc),
            mock.patch.object(
                methods_tools,
                "_with_activation",
                side_effect=lambda payload, _name: payload,
            ),
            mock.patch.object(
                methods_tools,
                "_ok",
                side_effect=lambda rid, res: {"id": rid, "result": res},
                create=True,
            ),
        ):
            rpc_frame = methods_tools._plugins_update(
                "req-1", {"name": "kanban"}
            )
        result = rpc_frame["result"]
        self.assertTrue(result["restart_required"])
        self.assertFalse(result["gateway_reloaded"])
        self.assertEqual(
            result["activation"]["missing_dependencies"], ["kanban-sdk"]
        )


if __name__ == "__main__":
    unittest.main()
