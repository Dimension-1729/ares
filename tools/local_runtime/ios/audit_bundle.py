"""Fail-closed Local Hermes packaging gate; accepts .app or .xcarchive, no upload.

Run after the normal official Runner archive, before export/submission. This is
an offline bundle/link/sign audit, NOT App Store Connect validation.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import subprocess


def audit(path: Path, platform: str, *, require_distribution: bool = False) -> dict:
    if path.suffix == ".xcarchive":
        apps = list((path / "Products/Applications").glob("*.app"))
        if len(apps) != 1:
            raise ValueError("Archive must contain one application")
        path = apps[0]
    framework_dir = path / "Frameworks"
    for name in ("Python", "AresLlama"):
        if not (framework_dir / f"{name}.framework" / name).is_file():
            raise ValueError(f"Bundled {name} missing")
    lock = json.loads((path / "hermes/runtime-artifacts.lock.json").read_text())
    archive = path / "hermes/hermes-mobile-runtime.tgz"
    hasher = hashlib.sha256()
    with archive.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            hasher.update(chunk)
    digest = hasher.hexdigest()
    if digest != lock["hermes_fork"]["archive_sha256"]:
        raise ValueError("Packaged Hermes archive digest mismatch")
    if list(path.rglob("*.so")):
        raise ValueError("Unwrapped native extension in application")
    frameworks = sorted(framework_dir.glob("*.framework"))
    identifiers = set()
    for fw in frameworks:
        info = plistlib.loads((fw / "Info.plist").read_bytes())
        identifier = info["CFBundleIdentifier"]
        if identifier in identifiers:
            raise ValueError(f"Duplicate bundle identifier {identifier}")
        identifiers.add(identifier)
        if info.get("CFBundlePackageType") != "FMWK":
            raise ValueError(f"Framework has wrong package type: {fw}")
        for required in ("CFBundleVersion", "CFBundleShortVersionString", "MinimumOSVersion"):
            if not info.get(required):
                raise ValueError(f"Framework missing {required}: {fw}")
        binary = fw / info["CFBundleExecutable"]
        subprocess.run(["codesign", "--verify", "--strict", str(fw)], check=True, capture_output=True)
        load = subprocess.check_output(["xcrun", "vtool", "-show-build", str(binary)], text=True)
        if f"platform {platform}\n" not in load:
            raise ValueError(f"Wrong Mach-O platform: {binary}")
        linked = subprocess.check_output(["otool", "-arch", "arm64", "-L", str(binary)], text=True)
        for line in linked.splitlines()[1:]:
            dep = line.strip().split(" ", 1)[0]
            if not dep.startswith(("@rpath/", "@loader_path/", "/System/Library/", "/usr/lib/")):
                raise ValueError(f"Non-distributable load command {dep}: {binary}")
    for marker in path.rglob("*.fwork"):
        target = marker.read_text().strip()
        if not target.startswith("Frameworks/") or ".." in target.split("/") or not (path / target).is_file():
            raise ValueError(f"Broken PEP 730 marker: {marker}")
    privacy_path = path / "PrivacyInfo.xcprivacy"
    if require_distribution and not privacy_path.is_file():
        raise ValueError("Bundled runtime privacy manifest missing")
    privacy_categories = []
    if privacy_path.is_file():
        privacy = plistlib.loads(privacy_path.read_bytes())
        privacy_categories = [entry["NSPrivacyAccessedAPIType"] for entry in privacy["NSPrivacyAccessedAPITypes"]]
        required_categories = {"NSPrivacyAccessedAPICategoryFileTimestamp", "NSPrivacyAccessedAPICategoryDiskSpace",
                               "NSPrivacyAccessedAPICategorySystemBootTime", "NSPrivacyAccessedAPICategoryUserDefaults"}
        if not required_categories.issubset(privacy_categories):
            raise ValueError("Bundled runtime privacy categories incomplete")
    app_info = plistlib.loads((path / "Info.plist").read_bytes())
    entry_binaries = [path / app_info["CFBundleExecutable"], *path.glob("*.dylib")]
    runner_links_python = False
    for binary in entry_binaries:
        linked = subprocess.check_output(["otool", "-arch", "arm64", "-L", str(binary)], text=True)
        runner_links_python |= "@rpath/Python.framework/Python" in linked
        for line in linked.splitlines()[1:]:
            dep = line.strip().split(" ", 1)[0]
            if not dep.startswith(("@rpath/", "@loader_path/", "@executable_path/", "/System/Library/", "/usr/lib/")):
                raise ValueError(f"Non-distributable app load command {dep}: {binary}")
    if not runner_links_python:
        raise ValueError("Runner does not link the bundled Python runtime")
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(path)], check=True, capture_output=True)
    signature = subprocess.run(["codesign", "-dv", "--verbose=4", str(path)], capture_output=True, text=True, check=True).stderr
    if require_distribution and (not any(s in signature for s in ("Authority=Apple Distribution:", "Authority=iPhone Distribution:")) or "TeamIdentifier=not set" in signature):
        raise ValueError("Not an Apple Distribution signed archive")
    return {"app": str(path), "frameworks": len(frameworks), "pep730_markers": len(list(path.rglob('*.fwork'))),
            "hermes_commit": lock["hermes_fork"]["fork_commit"], "hermes_sha256": digest,
            "platform": platform, "runner_links_python": runner_links_python,
            "version": app_info["CFBundleShortVersionString"], "build": app_info["CFBundleVersion"],
            "minimum_ios": app_info["MinimumOSVersion"], "deep_strict_signature_verified": True,
            "distribution_signature_required": require_distribution, "privacy_categories": privacy_categories}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--platform", choices=["IOS", "IOSSIMULATOR"], required=True)
    parser.add_argument("--require-distribution", action="store_true")
    args = parser.parse_args()
    print(json.dumps(audit(args.bundle, args.platform, require_distribution=args.require_distribution), indent=2))


if __name__ == "__main__":
    main()
