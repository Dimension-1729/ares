"""Pure-Python regressions for Apple required-reason privacy manifests and Xcode wiring.

Verifies source-tree packaging only; does not replace native Xcode archive or
App Store Connect validation.
"""

from pathlib import Path
import plistlib
import re
import shutil
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]

USER_DEFAULTS_CATEGORY = "NSPrivacyAccessedAPICategoryUserDefaults"
USER_DEFAULTS_APP_ONLY_REASON = "CA92.1"
FILE_TIMESTAMP_CONTAINER_REASON = "C617.1"
DISALLOWED_UNREVIEWED_MANIFEST_KEYS = (
    "NSPrivacyTracking",
    "NSPrivacyTrackingDomains",
    "NSPrivacyCollectedDataTypes",
)


def validate_privacy_manifest(root: Path, platform: str) -> list[str]:
    """Return a list of validation errors for <platform>/Runner/PrivacyInfo.xcprivacy."""
    errors: list[str] = []
    manifest_path = root / platform / "Runner" / "PrivacyInfo.xcprivacy"
    if not manifest_path.is_file():
        return [f"{platform}: missing {manifest_path.relative_to(root)}"]
    try:
        data = plistlib.loads(manifest_path.read_bytes())
    except Exception as exc:
        return [f"{platform}: invalid plist ({exc})"]
    if not isinstance(data, dict):
        return [f"{platform}: manifest root must be a dict"]

    for forbidden in DISALLOWED_UNREVIEWED_MANIFEST_KEYS:
        if forbidden in data:
            errors.append(
                f"{platform}: unexpected unreviewed top-level key {forbidden}"
            )

    api_types = data.get("NSPrivacyAccessedAPITypes")
    if not isinstance(api_types, list) or not api_types:
        errors.append(f"{platform}: missing non-empty NSPrivacyAccessedAPITypes")
        return errors

    found_user_defaults = False
    for index, entry in enumerate(api_types):
        if not isinstance(entry, dict):
            errors.append(f"{platform}: NSPrivacyAccessedAPITypes[{index}] must be a dict")
            continue
        api_type = entry.get("NSPrivacyAccessedAPIType")
        reasons = entry.get("NSPrivacyAccessedAPITypeReasons")
        if not isinstance(api_type, str) or not api_type:
            errors.append(f"{platform}: entry {index} missing NSPrivacyAccessedAPIType")
            continue
        if (
            not isinstance(reasons, list)
            or not reasons
            or not all(isinstance(r, str) and r for r in reasons)
        ):
            errors.append(f"{platform}: entry {api_type} missing NSPrivacyAccessedAPITypeReasons")
            continue
        if api_type == USER_DEFAULTS_CATEGORY:
            found_user_defaults = True
            if USER_DEFAULTS_APP_ONLY_REASON not in reasons:
                errors.append(
                    f"{platform}: {USER_DEFAULTS_CATEGORY} missing {USER_DEFAULTS_APP_ONLY_REASON}"
                )
            if FILE_TIMESTAMP_CONTAINER_REASON in reasons:
                errors.append(
                    f"{platform}: {USER_DEFAULTS_CATEGORY} must not use file-timestamp reason {FILE_TIMESTAMP_CONTAINER_REASON}"
                )

    if not found_user_defaults:
        errors.append(f"{platform}: missing {USER_DEFAULTS_CATEGORY} entry")
    return errors


def _extract_section(pbxproj: str, section_name: str) -> str:
    pattern = (
        rf"/\* Begin {re.escape(section_name)} section \*/"
        rf"(.*?)"
        rf"/\* End {re.escape(section_name)} section \*/"
    )
    match = re.search(pattern, pbxproj, re.S)
    return match.group(1) if match else ""


def validate_xcode_resource_wiring(root: Path, platform: str) -> list[str]:
    """Verify PrivacyInfo.xcprivacy is wired into the Runner app target Resources build phase."""
    errors: list[str] = []
    pbx_path = root / platform / "Runner.xcodeproj" / "project.pbxproj"
    if not pbx_path.is_file():
        return [f"{platform}: missing {pbx_path.relative_to(root)}"]
    text = pbx_path.read_text(encoding="utf-8")

    expected_path = (
        "PrivacyInfo.xcprivacy"
        if platform == "ios"
        else "Runner/PrivacyInfo.xcprivacy"
    )
    file_refs_section = _extract_section(text, "PBXFileReference")
    file_ref_match = re.search(
        r"^\s*([0-9A-F]{24})\s*/\*\s*PrivacyInfo\.xcprivacy\s*\*/\s*=\s*\{([^}]+)\};",
        file_refs_section,
        re.M,
    )
    if not file_ref_match:
        return [f"{platform}: missing PBXFileReference for PrivacyInfo.xcprivacy"]
    file_ref_id, file_ref_body = file_ref_match.groups()
    if f"path = {expected_path};" not in file_ref_body:
        errors.append(
            f"{platform}: PBXFileReference path mismatch (expected path = {expected_path};)"
        )

    build_files_section = _extract_section(text, "PBXBuildFile")
    build_file_match = re.search(
        rf"^\s*([0-9A-F]{{24}})\s*/\*\s*PrivacyInfo\.xcprivacy in Resources\s*\*/\s*=\s*\{{\s*isa = PBXBuildFile;\s*fileRef = {file_ref_id}\b[^}}]*\}};",
        build_files_section,
        re.M,
    )
    if not build_file_match:
        errors.append(
            f"{platform}: missing PBXBuildFile linking {file_ref_id} into Resources"
        )
        return errors
    build_file_id = build_file_match.group(1)

    targets_section = _extract_section(text, "PBXNativeTarget")
    runner_target_match = re.search(
        r"([0-9A-F]{24})\s*/\*\s*Runner\s*\*/\s*=\s*\{.*?buildPhases\s*=\s*\((.*?)\);.*?name = Runner;",
        targets_section,
        re.S,
    )
    if not runner_target_match:
        errors.append(f"{platform}: could not locate Runner PBXNativeTarget")
        return errors
    phases_block = runner_target_match.group(2)
    res_phase_match = re.search(
        r"([0-9A-F]{24})\s*/\*\s*Resources\s*\*/", phases_block
    )
    if not res_phase_match:
        errors.append(f"{platform}: Runner target missing Resources build phase")
        return errors
    res_phase_id = res_phase_match.group(1)

    resources_section = _extract_section(text, "PBXResourcesBuildPhase")
    res_block_match = re.search(
        rf"{res_phase_id}\s*/\*\s*Resources\s*\*/\s*=\s*\{{.*?files\s*=\s*\((.*?)\);",
        resources_section,
        re.S,
    )
    if not res_block_match:
        errors.append(f"{platform}: could not locate Runner PBXResourcesBuildPhase {res_phase_id}")
        return errors
    if build_file_id not in res_block_match.group(1):
        errors.append(
            f"{platform}: Runner PBXResourcesBuildPhase does not include {build_file_id}"
        )

    groups_section = _extract_section(text, "PBXGroup")
    expected_group = "Runner" if platform == "ios" else "Resources"
    group_match = re.search(
        rf"[0-9A-F]{{24}}\s*/\*\s*{expected_group}\s*\*/\s*=\s*\{{.*?children\s*=\s*\((.*?)\);",
        groups_section,
        re.S,
    )
    if not group_match or file_ref_id not in group_match.group(1):
        errors.append(
            f"{platform}: PBXGroup {expected_group} missing fileRef {file_ref_id}"
        )

    return errors


def validate_info_plist_export_boundary(root: Path, platform: str) -> list[str]:
    """Ensure Info.plist stays valid and does not auto-set ITSAppUsesNonExemptEncryption."""
    plist_path = root / platform / "Runner" / "Info.plist"
    if not plist_path.is_file():
        return [f"{platform}: missing {plist_path.relative_to(root)}"]
    try:
        data = plistlib.loads(plist_path.read_bytes())
    except Exception as exc:
        return [f"{platform}: invalid Info.plist ({exc})"]
    if "ITSAppUsesNonExemptEncryption" in data:
        return [
            f"{platform}: Info.plist must not auto-set ITSAppUsesNonExemptEncryption without owner legal determination"
        ]
    return []


class ApplePrivacyManifestTest(unittest.TestCase):
    def test_ios_and_macos_manifests_declare_user_defaults_ca92_1(self):
        for platform in ("ios", "macos"):
            with self.subTest(platform=platform):
                self.assertEqual(validate_privacy_manifest(ROOT, platform), [])

    def test_ios_and_macos_xcode_projects_wire_privacy_manifest_in_runner_resources(self):
        for platform in ("ios", "macos"):
            with self.subTest(platform=platform):
                self.assertEqual(validate_xcode_resource_wiring(ROOT, platform), [])

    def test_native_runner_sources_justify_user_defaults_declarations(self):
        ios_refresh = (
            ROOT / "ios/Runner/FreeModelsBackgroundRefresh.swift"
        ).read_text(encoding="utf-8")
        ios_phone_use = (
            ROOT / "ios/Runner/PhoneUse/PhoneUseCore.swift"
        ).read_text(encoding="utf-8")
        macos_desktop = (
            ROOT / "macos/Runner/AresDesktopOS.swift"
        ).read_text(encoding="utf-8")
        self.assertIn("UserDefaults.standard", ios_refresh)
        self.assertIn("UserDefaults", ios_phone_use)
        self.assertIn("UserDefaults.standard", macos_desktop)

        # Since 5.5.0 the standard iOS Release/Debug/Profile configs compile
        # LocalRuntime (bundled Local Hermes), so no config excludes its sources.
        ios_pbx = (
            ROOT / "ios/Runner.xcodeproj/project.pbxproj"
        ).read_text(encoding="utf-8")
        self.assertEqual(ios_pbx.count("EXCLUDED_SOURCE_FILE_NAMES = ("), 0)
        self.assertEqual(ios_pbx.count("AresLocalModelDownloader.swift,"), 0)
        self.assertIn("AresLocalModelDownloader.swift in Sources", ios_pbx)

    def test_info_plists_omit_unreviewed_export_compliance_flag(self):
        for platform in ("ios", "macos"):
            with self.subTest(platform=platform):
                self.assertEqual(validate_info_plist_export_boundary(ROOT, platform), [])

    def test_synthetic_regressions_fail_on_missing_manifest_reason_or_wiring(self):
        with tempfile.TemporaryDirectory() as tmp:
            copy_root = Path(tmp)
            for platform in ("ios", "macos"):
                (copy_root / platform / "Runner").mkdir(parents=True)
                (copy_root / platform / "Runner.xcodeproj").mkdir(parents=True)
                shutil.copy2(
                    ROOT / platform / "Runner" / "PrivacyInfo.xcprivacy",
                    copy_root / platform / "Runner" / "PrivacyInfo.xcprivacy",
                )
                shutil.copy2(
                    ROOT / platform / "Runner" / "Info.plist",
                    copy_root / platform / "Runner" / "Info.plist",
                )
                shutil.copy2(
                    ROOT / platform / "Runner.xcodeproj" / "project.pbxproj",
                    copy_root / platform / "Runner.xcodeproj" / "project.pbxproj",
                )

            # Baseline copy passes.
            for platform in ("ios", "macos"):
                self.assertEqual(validate_privacy_manifest(copy_root, platform), [])
                self.assertEqual(validate_xcode_resource_wiring(copy_root, platform), [])
                self.assertEqual(validate_info_plist_export_boundary(copy_root, platform), [])

            # 1. Wrong reason (C617.1 instead of CA92.1) fails.
            ios_manifest = copy_root / "ios/Runner/PrivacyInfo.xcprivacy"
            wrong_reason = ios_manifest.read_text(encoding="utf-8").replace(
                USER_DEFAULTS_APP_ONLY_REASON, FILE_TIMESTAMP_CONTAINER_REASON
            )
            ios_manifest.write_text(wrong_reason, encoding="utf-8")
            errs = validate_privacy_manifest(copy_root, "ios")
            self.assertTrue(any("CA92.1" in e for e in errs), errs)
            self.assertTrue(any("C617.1" in e for e in errs), errs)

            # 2. Blanket unreviewed tracking key fails.
            ios_manifest.write_bytes(
                plistlib.dumps(
                    {
                        "NSPrivacyTracking": False,
                        "NSPrivacyAccessedAPITypes": [
                            {
                                "NSPrivacyAccessedAPIType": USER_DEFAULTS_CATEGORY,
                                "NSPrivacyAccessedAPITypeReasons": [USER_DEFAULTS_APP_ONLY_REASON],
                            }
                        ],
                    }
                )
            )
            errs = validate_privacy_manifest(copy_root, "ios")
            self.assertTrue(any("NSPrivacyTracking" in e for e in errs), errs)

            # 3. Missing manifest file fails.
            ios_manifest.unlink()
            errs = validate_privacy_manifest(copy_root, "ios")
            self.assertTrue(any("missing" in e for e in errs), errs)

            # 4. Missing resource wiring in PBXResourcesBuildPhase fails.
            macos_pbx = copy_root / "macos/Runner.xcodeproj/project.pbxproj"
            stripped = re.sub(
                r"^\s*B150CAFE0000000000000002 /\* PrivacyInfo\.xcprivacy in Resources \*/,\n",
                "",
                macos_pbx.read_text(encoding="utf-8"),
                flags=re.M,
            )
            macos_pbx.write_text(stripped, encoding="utf-8")
            errs = validate_xcode_resource_wiring(copy_root, "macos")
            self.assertTrue(any("PBXResourcesBuildPhase" in e for e in errs), errs)

            # 5. Adding ITSAppUsesNonExemptEncryption fails.
            ios_info = copy_root / "ios/Runner/Info.plist"
            parsed = plistlib.loads(ios_info.read_bytes())
            parsed["ITSAppUsesNonExemptEncryption"] = False
            ios_info.write_bytes(plistlib.dumps(parsed))
            errs = validate_info_plist_export_boundary(copy_root, "ios")
            self.assertTrue(any("ITSAppUsesNonExemptEncryption" in e for e in errs), errs)


if __name__ == "__main__":
    unittest.main()
