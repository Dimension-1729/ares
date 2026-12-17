"""Source regressions; these do not replace inspection of final signed artifacts."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]

REQUIRED_531_DISCLOSURES = (
    'Effective: 13 December 2026 (Ares 5.3.1)',
    'hermes_free_models_monitor.catalog_consent',
    'openrouter.ai',
    'inference-api.nousresearch.com',
    'ai-gateway.vercel.sh',
    'api.kilo.ai',
    'JobScheduler',
    'BGAppRefreshTask',
    'Bot context & sync',
    'target bot allowlist',
    'UTF-8 text, Markdown, CSV or JSON',
    'synchronises server-owned job status',
    'Optional managed-server installer',
    'installer.py',
    'never downloads or installs an Ares app/APK update',
    'non-secret local action ledger',
    'not saved to device storage',
    'peer Hermes gateway',
    '/api/cloud/*',
)


def validate_531_privacy_disclosures(policy: str) -> list[str]:
    """Return missing required 5.3.1 disclosure markers in PRIVACY.md."""
    return [marker for marker in REQUIRED_531_DISCLOSURES if marker not in policy]


class StorePolicySourcesTest(unittest.TestCase):
    def test_privacy_describes_current_android_profile_not_old_foundation(self):
        policy = (ROOT / 'PRIVACY.md').read_text(encoding='utf-8')
        for stale in ('Standard builds\ndo not package', 'Ares 5.1 supports an opt-in',
                      'auth key would be held', 'Node keys would remain'):
            self.assertNotIn(stale, policy)
        for text in ('including Google\nPlay', 'not available on iOS, macOS, Windows or Linux',
                     'public IP addresses', 'Headscale', 'Failed setup', 'no-backup',
                     'does not disable control-service', 'HTTP gateway and control URLs'):
            self.assertIn(text, policy)

    def test_privacy_covers_531_disclosures_and_rejects_missing_entries(self):
        policy = (ROOT / 'PRIVACY.md').read_text(encoding='utf-8')
        self.assertEqual(validate_531_privacy_disclosures(policy), [])
        for marker in ('openrouter.ai', 'Bot context & sync', 'installer.py',
                       'non-secret local action ledger', 'BGAppRefreshTask'):
            with self.subTest(missing=marker):
                missing = validate_531_privacy_disclosures(policy.replace(marker, ''))
                self.assertIn(marker, missing)

    def test_play_ci_selects_tailnet_without_private_runtime(self):
        workflow = (ROOT / '.github/workflows/release.yml').read_text()
        builds = [line for line in workflow.splitlines() if 'flutter build appbundle ' in line]
        self.assertEqual(len(builds), 2)
        for line in builds:
            for flag in ('ARES_PLAY_BUILD=true', 'ARES_LOCAL_RUNTIME=false',
                         'ARES_EMBEDDED_TAILSCALE=true'):
                self.assertIn('--dart-define=' + flag, line)
        self.assertEqual(workflow.count("ARES_LOCAL_RUNTIME: 'false'"), 2)
        self.assertEqual(workflow.count("ARES_EMBEDDED_TAILSCALE: 'true'"), 2)
        self.assertEqual(workflow.count("ARES_GITHUB_UPGRADE: 'false'"), 2)
        self.assertIn('scripts.test_store_policy_sources', workflow)

    def test_gradle_native_flags_remain_guarded(self):
        source = (ROOT / 'android/app/build.gradle.kts').read_text()
        for gate in ('require(!(localRuntime && playBuild))',
                     'require(!(localRuntime && parked))',
                     'require(localRuntime == dartFlag("ARES_LOCAL_RUNTIME"))',
                     'require(embeddedTailscale == embeddedTailscaleDart)',
                     'require(playBuild == dartFlag("ARES_PLAY_BUILD"))'):
            self.assertIn(gate, source)
        runtime = (ROOT / 'lib/core/services/tailnet_runtime.dart').read_text()
        self.assertIn('Platform.isAndroid', runtime)
        # 5.5.1: the node stays up in the background and is checked on resume;
        # PRIVACY.md says so.
        self.assertIn('recoverAfterResume()', runtime)
        self.assertNotIn('suspendForBackground()', runtime)
        privacy = (ROOT / 'PRIVACY.md').read_text()
        self.assertIn('keeps running while Ares is in\nthe background', privacy)


if __name__ == '__main__':
    unittest.main()
