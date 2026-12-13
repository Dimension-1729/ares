"""Fixture preparation checks; never start services or change process markers."""
import ast
import json
import os
import shlex
import subprocess
from pathlib import Path
import sys
import tempfile
import types
import unittest
from unittest.mock import Mock, patch
from typing import Any

from native_fixture import prepare_dashboard_dist, prepare_native_entry
from lifecycle import PROBE


class DashboardFixtureTest(unittest.TestCase):
    def test_console_entry_preserves_real_os_argv_for_unchanged_source_guard(self):
        with tempfile.TemporaryDirectory(dir=os.environ.get('TMPDIR')) as root:
            core = Path(root)
            entry = prepare_native_entry(core)
            shim = entry.parent / 'python'
            shim.write_text('#!/bin/sh\nexec ' + shlex.quote(sys.executable) + ' "$@"\n')
            shim.chmod(0o700)
            package = core / 'hermes_cli'
            package.mkdir()
            (package / '__init__.py').write_text('')
            # Unit-only CLI: inspect real process argv; never start a backend.
            (package / 'main.py').write_text(
                'def main():\n'
                '    import json, psutil\n'
                '    print(json.dumps(psutil.Process().cmdline()))\n'
            )
            env = dict(os.environ, PYTHONPATH=str(core))
            argv = json.loads(subprocess.check_output([str(entry), '--argv-only'], env=env, text=True))
            self.assertIn(str(entry), argv)
            function = next(node for node in ast.parse(PROBE).body
                            if isinstance(node, ast.FunctionDef) and node.name == 'source')
            scope: dict[str, Any] = {'core': core}
            exec(compile(ast.Module(body=[function], type_ignores=[]), '<production-source-guard>', 'exec'), scope)
            self.assertTrue(scope['source'](argv))
            # The obsolete module-exec launcher must remain rejected. Do not
            # weaken source attribution just because HOME happens to match.
            self.assertFalse(scope['source']([sys.executable, '-m', 'hermes_cli.main', 'dashboard']))

    def test_page_uses_native_canonical_dist_not_frontend_build_output(self):
        with tempfile.TemporaryDirectory(dir=os.environ.get('TMPDIR')) as root:
            core = Path(root)
            web = prepare_dashboard_dist(core)
            self.assertEqual(web, core / 'hermes_cli/web_dist')
            self.assertIn('Synthetic static page', (web / 'index.html').read_text())
            self.assertFalse((core / 'web/dist').exists())
            self.assertEqual(prepare_dashboard_dist(core), web)

    @unittest.skipUnless(os.environ.get('ARES_NATIVE_CORE_SOURCE'), 'requires explicit native source for offline preflight')
    def test_actual_native_skip_build_resolver_accepts_prepared_page_without_build(self):
        # Execute only the actual native dist-resolver function. Fake its import
        # dependencies, not its path logic; no server or native CLI is started.
        source = Path(os.environ['ARES_NATIVE_CORE_SOURCE']) / 'hermes_cli/main_dashboard.py'
        tree = ast.parse(source.read_text())
        function = next(node for node in tree.body if isinstance(node, ast.FunctionDef)
                        and node.name == '_resolve_dashboard_web_dist')
        with tempfile.TemporaryDirectory(dir=os.environ.get('TMPDIR')) as root:
            core = Path(root)
            prepare_dashboard_dist(core)
            package = types.ModuleType('hermes_cli')
            package.__path__ = []
            main = types.ModuleType('hermes_cli.main')
            vars(main)['PROJECT_ROOT'] = core
            builder = types.ModuleType('hermes_cli.main_web_build')
            build = Mock(side_effect=AssertionError('Unexpected recovery build'))
            vars(builder)['_build_web_ui'] = build
            scope: dict[str, Any] = {'Path': Path, 'sys': sys, 'os': types.SimpleNamespace(environ={}),
                     '_PRE_BUILD_HINT': 'offline test'}
            # This is an isolated namespace, not a cleared real environment.
            exec(compile(ast.Module(body=[function], type_ignores=[]), str(source), 'exec'), scope)
            with patch.dict(sys.modules, {'hermes_cli': package, 'hermes_cli.main': main,
                                         'hermes_cli.main_web_build': builder}):
                scope['_resolve_dashboard_web_dist'](types.SimpleNamespace(skip_build=True), False)
            build.assert_not_called()
