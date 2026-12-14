"""Hermetic dependency-registration regressions; no Flutter/Gradle/signing needed."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from tools import android_dependency_preflight as preflight
from tools import build_full_android_candidate as build


class AndroidDependencyPreflightTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name) / 'worktree'
        self.root.mkdir()
        (self.root / '.dart_tool').mkdir()
        self.plugin = Path(self.temp.name) / 'pub-cache/flutter_tts-4.2.5'
        source = self.plugin / 'android/src/main/kotlin/com/eyedeadevelopment/fluttertts'
        source.mkdir(parents=True)
        vendored = preflight.ROOT / 'third_party/flutter_tts_android'
        shutil.copytree(vendored, self.root / 'third_party/flutter_tts_android')
        # This hermetic fixture deliberately has its own upstream digest; the
        # offline integration check separately verifies the real cached source.
        (source / 'FlutterTtsPlugin.kt').write_text('unit-test upstream fixture')
        manifest_path = self.root / 'third_party/flutter_tts_android/manifest.json'
        manifest = json.loads(manifest_path.read_text())
        manifest['upstream_sha256'] = preflight.hashlib.sha256(b'unit-test upstream fixture').hexdigest()
        manifest_path.write_text(json.dumps(manifest))
        self.packages = {'packages': [
            {'name': 'hermes_android', 'rootUri': '../'},
            {'name': 'flutter_tts', 'rootUri': self.plugin.as_uri()}]}
        self.metadata = {'plugins': {'android': [
            {'name': 'flutter_tts', 'path': str(self.plugin),
             'native_build': True, 'dev_dependency': False, 'dependencies': []}]}}
        self.write_metadata()

    def write_metadata(self):
        (self.root / '.dart_tool/package_config.json').write_text(json.dumps(self.packages))
        (self.root / '.flutter-plugins-dependencies').write_text(json.dumps(self.metadata))

    def test_valid_actual_metadata_and_pinned_sources(self):
        self.assertEqual(preflight.verify_dependencies(self.root)['android_plugins'], 1)

    def test_missing_metadata_is_fatal_even_with_plugin_on_disk(self):
        for filename in ('.flutter-plugins-dependencies', '.dart_tool/package_config.json'):
            with self.subTest(filename=filename):
                (self.root / filename).unlink()
                with self.assertRaisesRegex(ValueError, 'offline --enforce-lockfile'):
                    preflight.verify_dependencies(self.root)
                self.write_metadata()

    def test_archived_sibling_app_root_is_rejected(self):
        self.packages['packages'][0]['rootUri'] = '../../archived-sibling/'
        self.write_metadata()
        with self.assertRaisesRegex(ValueError, 'App package root'):
            preflight.verify_dependencies(self.root)

    def test_required_tts_cannot_be_dropped_or_disabled(self):
        for plugins in ([], [dict(self.metadata['plugins']['android'][0], native_build=False)]):
            self.metadata['plugins']['android'] = plugins
            self.write_metadata()
            with self.assertRaisesRegex(ValueError, 'native registration'):
                preflight.verify_dependencies(self.root)

    def test_stale_plugin_path_is_rejected(self):
        plugin = self.metadata['plugins']['android'][0]
        plugin['path'] = str(plugin['path']) + '-other'
        self.write_metadata()
        with self.assertRaisesRegex(ValueError, 'path mismatch'):
            preflight.verify_dependencies(self.root)

    def test_missing_android_directory_is_rejected(self):
        shutil.rmtree(self.plugin / 'android')
        with self.assertRaisesRegex(ValueError, 'Missing Android plugin'):
            preflight.verify_dependencies(self.root)

    def test_tts_source_drift_is_fatal(self):
        (self.root / 'third_party/flutter_tts_android/src/FlutterTtsPlugin.kt').write_text('drift')
        with self.assertRaisesRegex(ValueError, 'source mismatch'):
            preflight.verify_dependencies(self.root)

    def test_offline_locked_preparation_precedes_validation(self):
        with patch.object(preflight.subprocess, 'run') as run:
            preflight.prepare_dependencies(root=self.root, env={'HOME': '/fixture'})
        run.assert_called_once_with(
            ['flutter', 'pub', 'get', '--offline', '--enforce-lockfile'],
            cwd=self.root, env={'HOME': '/fixture'}, check=True)

    def test_file_loaded_helper_uses_frozen_sibling_not_caller_tools(self):
        tools = self.root / 'tools'
        tools.mkdir()
        for filename in ('build_full_android_candidate.py', 'android_dependency_preflight.py',
                         'android_full_candidate_profile.json'):
            shutil.copy(build.ROOT / 'tools' / filename, tools / filename)
        code = '''
import importlib.util
import pathlib
import sys
import types
# A caller may already have an unrelated/archived tools module imported.
sys.modules['tools.android_dependency_preflight'] = types.ModuleType('wrong_preflight')
source = pathlib.Path(sys.argv[1]).resolve()
spec = importlib.util.spec_from_file_location('frozen_profile', source)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
assert module.ROOT == source.parents[1]
assert pathlib.Path(module.verify_dependencies.__code__.co_filename).parent == source.parent
module.build_configuration(proof=False, cache=module.ROOT)
'''
        subprocess.run([sys.executable, '-I', '-c', code, str(tools / 'build_full_android_candidate.py')],
                       cwd=self.temp.name, check=True, capture_output=True, text=True)

    def test_cli_prepares_before_configuration_or_build(self):
        events = []
        with patch.object(build, 'ROOT', self.root), \
             patch.object(sys, 'argv', ['candidate', '--runtime-cache', str(self.root)]), \
             patch.object(build, 'prepare_dependencies', side_effect=lambda **kw: events.append('pub')), \
             patch.object(build, 'build_configuration', side_effect=RuntimeError('stop before build')), \
             patch.object(build.subprocess, 'run') as run:
            with self.assertRaisesRegex(RuntimeError, 'stop before build'):
                build.main()
        self.assertEqual(events, ['pub'])
        run.assert_not_called()

    def test_build_configuration_fails_before_signing_with_missing_metadata(self):
        (self.root / '.flutter-plugins-dependencies').unlink()
        with patch.object(build, 'ROOT', self.root):
            with self.assertRaisesRegex(ValueError, 'dependency preflight failed'):
                build.build_configuration(proof=False, cache=self.root)


if __name__ == '__main__':
    unittest.main()
