#!/usr/bin/env python3
"""Static release-gate checks for the disabled embedded-tailnet foundation."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]


class TailnetFoundationTests(unittest.TestCase):
    def test_reviewed_upstream_and_no_logs_build_are_pinned(self):
        module = (ROOT / "native/tailscale/go.mod").read_text()
        build = (ROOT / "scripts/build_tailscale_android.sh").read_text()
        source = (ROOT / "native/tailscale/ares_tailscale.go").read_text()
        android = (ROOT / "native/tailscale/android_interfaces.go").read_text()
        self.assertIn("go 1.27.4", module)
        self.assertIn("20261207033324-dcbe4b848c05", module)
        self.assertIn("ts_omit_logtail", build)
        self.assertIn("EXPECTED_NDK=28.2.13676358", build)
        self.assertIn("-trimpath", build)
        self.assertIn("--build-id=none", build)
        self.assertIn("max-page-size=16384", build)
        self.assertIn("envknob.SetNoLogsNoSupport()", source)
        self.assertIn('tailscale.com/feature/androidbin', android)
        self.assertNotIn(".Loopback()", source, "must not expose LocalAPI")

    def test_native_packaging_defaults_on_but_requires_verified_payload(self):
        gradle = (ROOT / "android/app/build.gradle.kts").read_text()
        manifest = (ROOT / "android/app/src/main/AndroidManifest.xml").read_text()
        self.assertIn('embeddedTailscaleEnvironment != "false"', gradle)
        self.assertIn("if (embeddedTailscale)", gradle)
        self.assertIn("verifyEmbeddedTailscalePackaging", gradle)
        self.assertNotIn("BIND_VPN_SERVICE", manifest)
        self.assertNotIn("VpnService", manifest)

    def test_auth_key_has_no_plaintext_or_backup_serializer(self):
        connection = (ROOT / "lib/core/models/connection.dart").read_text()
        backup = (ROOT / "lib/core/services/config_backup.dart").read_text()
        settings = (ROOT / "lib/core/services/tailnet_settings.dart").read_text()
        self.assertNotIn("tailnetAuthKey", connection)
        self.assertNotIn("tailnet_auth_key", connection)
        self.assertNotIn("tailnet_auth_key", backup)
        self.assertIn("connection_tailnet_v1", settings)
        self.assertIn("CredentialStore", settings)
        self.assertIn("clearAuthKey", settings)


if __name__ == "__main__":
    unittest.main()
