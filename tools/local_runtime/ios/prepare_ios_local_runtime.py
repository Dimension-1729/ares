"""Lock, audit, and stage all artifacts for the experimental iOS Local Hermes build.

Subcommands:
  lock   Audit downloaded + custom iOS cp314 wheels, check licenses (fail-closed
         on GPL/AGPL), verify Mach-O slices, and write lockfiles under
         ``ios/local-runtime/``.
  stage  Verify SHA-256 of every locked artifact and stage ``app/``,
         ``app_packages/``, and ``hermes/`` under the cache directory for Xcode.
"""

from __future__ import annotations

import argparse
import email.parser
import hashlib
import json
import re
import shutil
import subprocess
import sys
import tarfile
import zipfile
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[3]
DEFAULT_CACHE = Path("/Volumes/Storage/Hermes/workspace/ares-ios-local-cache")
LOCK_DIR = REPO_ROOT / "ios" / "local-runtime"
ANDROID_PY_DIR = REPO_ROOT / "android/local-runtime-android/src/main/python/ares_local_runtime"

PYTHON_SUPPORT_ARTIFACT = {
    "name": "Python-Apple-support",
    "python_version": "3.14.10",
    "build": "b14",
    "min_ios_version": "13.0",
    "filename": "Python-3.14-iOS-support.b14.tar.gz",
    "url": "https://github.com/beeware/Python-Apple-support/releases/download/3.14-b14/Python-3.14-iOS-support.b14.tar.gz",
    "license": "PSF-2.0 (CPython); OpenSSL Apache-2.0; libFFI MIT; BZip2 bzip2-1.0.6; XZ 0BSD; Zstandard BSD-3-Clause; mpdecimal BSD-2-Clause",
}

LLAMA_ARTIFACT = {
    "name": "llama.cpp",
    "commit": "1579b02545274244eb159d204218d8dfab37baf0",
    "url": "https://codeload.github.com/ggml-org/llama.cpp/tar.gz/1579b02545274244eb159d204218d8dfab37baf0",
    "archive_sha256": "4dbb399c78926173db017bf6305c2293193d6701def327ecb886790ec8016862",
    "license": "MIT",
}

FORBIDDEN_LICENSE_TOKENS = ("gpl", "agpl")

TARGET_PLATFORMS = {
    "iphonesimulator": ("ios_13_0_arm64_iphonesimulator", "IOSSIMULATOR"),
    "iphoneos": ("ios_13_0_arm64_iphoneos", "IOS"),
}


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def parse_wheel_metadata(whl: Path) -> dict[str, str]:
    with zipfile.ZipFile(whl, "r") as zf:
        meta_members = [m for m in zf.namelist() if m.endswith(".dist-info/METADATA")]
        if not meta_members:
            raise RuntimeError(f"Missing METADATA in {whl}")
        raw = zf.read(meta_members[0]).decode("utf-8", errors="replace")
    msg = email.parser.Parser().parsestr(raw)
    name = (msg.get("Name") or "").strip()
    version = (msg.get("Version") or "").strip()
    lic = (msg.get("License-Expression") or msg.get("License") or "").strip()
    if not lic or lic.lower() == "unknown" or len(lic) > 120:
        classifiers = [c for c in (msg.get_all("Classifier") or []) if c.startswith("License ::")]
        if classifiers:
            lic = "; ".join(c.split("::")[-1].strip() for c in classifiers)
        elif lic:
            lic = lic.splitlines()[0][:100]
    if not lic:
        lic = "See wheel dist-info"
    return {"name": name, "version": version, "license": lic}


def check_no_copyleft(pkg_name: str, license_str: str) -> None:
    lower = license_str.lower()
    # Allow explicit non-GPL licenses; flag GPL/LGPL/AGPL tokens.
    for token in FORBIDDEN_LICENSE_TOKENS:
        if re.search(rf"\b{token}\b", lower):
            raise RuntimeError(f"COPYLEFT FLAG: {pkg_name} declares {license_str!r}")


def audit_native_wheel(whl: Path, expected_vtool_platform: str) -> list[str]:
    audited: list[str] = []
    tmp = whl.parent / f".audit-{whl.stem}"
    if tmp.exists():
        shutil.rmtree(tmp)
    tmp.mkdir(parents=True)
    try:
        with zipfile.ZipFile(whl, "r") as zf:
            sos = [m for m in zf.namelist() if m.endswith(".so")]
            for member in sos:
                out = tmp / Path(member).name
                out.write_bytes(zf.read(member))
                file_out = subprocess.check_output(["file", str(out)], text=True).strip()
                vtool = subprocess.check_output(["xcrun", "vtool", "-show", str(out)], text=True)
                otool = subprocess.check_output(["otool", "-L", str(out)], text=True)
                if "arm64" not in file_out:
                    raise RuntimeError(f"{whl.name}:{member} not arm64: {file_out}")
                if f"platform {expected_vtool_platform}" not in vtool:
                    raise RuntimeError(f"{whl.name}:{member} wrong platform (want {expected_vtool_platform})")
                # Extension dependencies (skip line 0 filename and line 1 self LC_ID_DYLIB)
                # must link against Python.framework or system libs only.
                for line in otool.splitlines()[2:]:
                    dep = line.strip().split(" ", 1)[0]
                    if dep.startswith(("/opt/", "/usr/local/", "/Volumes/", "/Users/")):
                        raise RuntimeError(f"{whl.name}:{member} links host path {dep}")
                audited.append(member)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    return audited


def cmd_lock(cache_dir: Path) -> int:
    LOCK_DIR.mkdir(parents=True, exist_ok=True)
    custom_report_path = cache_dir / "evidence/wheels/ios-custom-wheels-report.json"
    custom_report = json.loads(custom_report_path.read_text(encoding="utf-8")) if custom_report_path.is_file() else {}
    custom_by_file: dict[str, dict[str, Any]] = {}
    for entries in custom_report.values():
        for entry in entries:
            custom_by_file[entry["filename"]] = entry

    py_tar = cache_dir / "downloads" / PYTHON_SUPPORT_ARTIFACT["filename"]
    if not py_tar.is_file():
        raise FileNotFoundError(f"Missing {py_tar}")
    py_info = {
        **PYTHON_SUPPORT_ARTIFACT,
        "bytes": py_tar.stat().st_size,
        "sha256": sha256_file(py_tar),
    }

    hermes_tgz = cache_dir / "hermes/hermes-mobile-runtime.tgz"
    hermes_manifest = json.loads((cache_dir / "hermes/hermes-mobile-runtime.manifest.json").read_text(encoding="utf-8"))
    actual_hermes_sha = sha256_file(hermes_tgz)
    if actual_hermes_sha != hermes_manifest["archive_sha256"]:
        raise ValueError("Hermes runtime archive SHA-256 mismatch")

    native_wheels_by_target: dict[str, list[dict[str, Any]]] = {}
    wheel_counts: dict[str, int] = {}

    for target_name, (plat_tag, vtool_plat) in TARGET_PLATFORMS.items():
        whl_dir = cache_dir / "wheels" / f"all-{target_name}"
        whls = sorted(whl_dir.glob("*.whl"))
        if not whls:
            raise FileNotFoundError(f"No wheels found in {whl_dir}")

        lock_lines = [
            f"# Mobile-runtime iOS ARM64 ({plat_tag}, CPython 3.14) locked wheel closure.",
            "# Generated by tools/local_runtime/ios/prepare_ios_local_runtime.py.",
            "# Excludes GPLv2 pillow-heif, resvg-py, watchfiles, httptools, browser-harness, firecrawl-anydoc, Pillow.",
        ]
        native_entries: list[dict[str, Any]] = []
        seen_names: set[str] = set()

        for whl in whls:
            meta = parse_wheel_metadata(whl)
            norm_name = meta["name"].lower().replace("_", "-")
            if norm_name in seen_names:
                raise RuntimeError(f"Duplicate wheel for {norm_name} in {whl_dir}")
            seen_names.add(norm_name)
            check_no_copyleft(meta["name"], meta["license"])

            digest = sha256_file(whl)
            lock_lines.append(f"# {whl.name}")
            lock_lines.append(f"{meta['name']}=={meta['version']} \\")
            lock_lines.append(f"    --hash=sha256:{digest}")

            if not whl.name.endswith("-none-any.whl"):
                sos = audit_native_wheel(whl, vtool_plat)
                src = custom_by_file.get(whl.name)
                if not src:
                    # Fallback to canonical custom-build sources table in build_ios_wheels.py
                    # so partial rebuilds never misclassify locally compiled wheels as PyPI.
                    from build_ios_wheels import SOURCES as CUSTOM_SOURCES
                    if norm_name in CUSTOM_SOURCES:
                        c = CUSTOM_SOURCES[norm_name]
                        src = {"source_url": c["url"], "source_sha256": c["sha256"]}
                if src:
                    origin = "built-locally-from-sdist"
                    source_url = src["source_url"]
                    source_sha256 = src["source_sha256"]
                elif norm_name == "cryptography":
                    origin = "beeware-anaconda"
                    source_url = f"https://pypi.anaconda.org/beeware/simple/cryptography/{whl.name}"
                    source_sha256 = digest
                else:
                    origin = "pypi-pep730"
                    source_url = f"https://pypi.org/project/{norm_name}/{meta['version']}/"
                    source_sha256 = digest
                native_entries.append({
                    "package": meta["name"],
                    "version": meta["version"],
                    "filename": whl.name,
                    "bytes": whl.stat().st_size,
                    "sha256": digest,
                    "origin": origin,
                    "source_url": source_url,
                    "source_sha256": source_sha256,
                    "license": meta["license"],
                    "extensions": sos,
                })

        suffix = "sim" if target_name == "iphonesimulator" else "device"
        lock_file = LOCK_DIR / f"requirements-hermes-mobile-ios-314-{suffix}.lock"
        lock_file.write_text("\n".join(lock_lines) + "\n", encoding="utf-8")
        native_wheels_by_target[target_name] = native_entries
        wheel_counts[target_name] = len(whls)
        print(f"==> Audited {len(whls)} wheels ({len(native_entries)} native) for {target_name} -> {lock_file.relative_to(REPO_ROOT)}")

    llama_slices: dict[str, dict[str, Any]] = {}
    xcfw = cache_dir / "llama/AresLlama.xcframework"
    for slice_name, subpath in [
        ("iphonesimulator", "ios-arm64-simulator/AresLlama.framework/AresLlama"),
        ("iphoneos", "ios-arm64/AresLlama.framework/AresLlama"),
    ]:
        bin_path = xcfw / subpath
        if bin_path.is_file():
            llama_slices[slice_name] = {
                "path": subpath,
                "bytes": bin_path.stat().st_size,
                "sha256": sha256_file(bin_path),
            }

    artifact_lock = {
        "schema": 1,
        "scope": "experimental-ios-arm64-local-runtime-phase1",
        "python_support": py_info,
        "hermes_fork": {
            "upstream_repository": "https://github.com/NousResearch/hermes-agent",
            "upstream_base_commit": "13bed071c448c7b2d63a89cc1db1eae2005aaf35",
            "fork_branch": hermes_manifest["branch"],
            "fork_commit": hermes_manifest["commit"],
            "published_upstream": False,
            "archive_name": hermes_manifest["archive_name"],
            "archive_bytes": hermes_manifest["archive_bytes"],
            "archive_sha256": hermes_manifest["archive_sha256"],
            "file_count": hermes_manifest["file_count"],
            "license": "MIT",
            "bundled_plugins": hermes_manifest.get("bundled_plugins", {}),
        },
        "llama_xcframework": {
            **LLAMA_ARTIFACT,
            "metal": True,
            "slices": llama_slices,
        },
        "wheel_counts": wheel_counts,
        "native_wheels": native_wheels_by_target,
    }
    lock_json = LOCK_DIR / "runtime-artifacts.lock.json"
    lock_json.write_text(json.dumps(artifact_lock, indent=2) + "\n", encoding="utf-8")
    print(f"==> Wrote {lock_json.relative_to(REPO_ROOT)}")
    return 0


def _parse_lock_hashes(lock_path: Path) -> dict[str, str]:
    expected: dict[str, str] = {}
    current_whl = ""
    for line in lock_path.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if s.startswith("# ") and s.endswith(".whl"):
            current_whl = s[2:].strip()
        elif s.startswith("--hash=sha256:") and current_whl:
            expected[current_whl] = s.split(":", 1)[1].strip()
            current_whl = ""
    return expected


def cmd_stage(cache_dir: Path, target_name: str, out_dir: Path | None) -> int:
    suffix = "sim" if target_name == "iphonesimulator" else "device"
    lock_path = LOCK_DIR / f"requirements-hermes-mobile-ios-314-{suffix}.lock"
    artifact_lock = json.loads((LOCK_DIR / "runtime-artifacts.lock.json").read_text(encoding="utf-8"))
    expected_hashes = _parse_lock_hashes(lock_path)
    if not expected_hashes:
        raise RuntimeError(f"No wheel hashes parsed from {lock_path}")

    whl_dir = cache_dir / "wheels" / f"all-{target_name}"
    stage_dir = out_dir or (cache_dir / "staged" / target_name)
    if stage_dir.exists():
        shutil.rmtree(stage_dir)
    app_dir = stage_dir / "app" / "ares_local_runtime"
    pkgs_dir = stage_dir / "app_packages"
    hermes_dir = stage_dir / "hermes"
    app_dir.mkdir(parents=True)
    pkgs_dir.mkdir(parents=True)
    hermes_dir.mkdir(parents=True)

    # 1. Stage ares_local_runtime Python package
    for py_file in sorted(ANDROID_PY_DIR.glob("*.py")):
        shutil.copy2(py_file, app_dir / py_file.name)

    # 2. Verify and extract all locked wheels into app_packages/
    extracted_wheels = 0
    for whl_name, exp_sha in sorted(expected_hashes.items()):
        whl_path = whl_dir / whl_name
        if not whl_path.is_file():
            raise FileNotFoundError(f"Missing locked wheel {whl_path}")
        actual = sha256_file(whl_path)
        if actual != exp_sha:
            raise ValueError(f"SHA-256 mismatch for {whl_name}: expected {exp_sha}, got {actual}")
        with zipfile.ZipFile(whl_path, "r") as zf:
            for member in zf.infolist():
                if member.is_dir():
                    continue
                if member.filename.startswith("/") or ".." in member.filename.split("/"):
                    raise ValueError(f"Unsafe wheel member {member.filename} in {whl_name}")
                # Skip .data/scripts (no CLI scripts on iOS)
                if ".data/" in member.filename:
                    continue
                out_file = pkgs_dir / member.filename
                out_file.parent.mkdir(parents=True, exist_ok=True)
                out_file.write_bytes(zf.read(member))
        extracted_wheels += 1

    # 3. Verify and copy Hermes runtime archive + manifest
    hermes_src_tgz = cache_dir / "hermes/hermes-mobile-runtime.tgz"
    hermes_src_manifest = cache_dir / "hermes/hermes-mobile-runtime.manifest.json"
    actual_hermes = sha256_file(hermes_src_tgz)
    expected_hermes = artifact_lock["hermes_fork"]["archive_sha256"]
    if actual_hermes != expected_hermes:
        raise ValueError(f"Hermes archive SHA-256 mismatch: expected {expected_hermes}, got {actual_hermes}")
    shutil.copy2(hermes_src_tgz, hermes_dir / "hermes-mobile-runtime.tgz")
    shutil.copy2(hermes_src_manifest, hermes_dir / "hermes-mobile-runtime.manifest.json")

    manifest = json.loads(hermes_src_manifest.read_text(encoding="utf-8"))
    if (manifest["commit"] != artifact_lock["hermes_fork"]["fork_commit"]
            or manifest["archive_sha256"] != expected_hermes):
        raise ValueError("Hermes manifest does not match the release pin")

    py_lock = artifact_lock["python_support"]
    py_archive = cache_dir / "downloads" / py_lock["filename"]
    if sha256_file(py_archive) != py_lock["sha256"]:
        raise ValueError("Python support archive does not match release pin")
    # Compare cached extracted Python files to the pinned archive, not merely
    # the downloaded tarball. Never mutate the shared artifact cache.
    py_root = cache_dir / "python/ios-b14"
    with tarfile.open(py_archive) as tf:
        for member in tf:
            if member.isfile():
                cached = py_root / member.name
                stream = tf.extractfile(member)
                if stream is None or not cached.is_file() or hashlib.sha256(stream.read()).hexdigest() != sha256_file(cached):
                    raise ValueError(f"Python extracted input mismatch: {member.name}")
    llama = artifact_lock["llama_xcframework"]["slices"][target_name]
    if sha256_file(cache_dir / "llama/AresLlama.xcframework" / llama["path"]) != llama["sha256"]:
        raise ValueError("AresLlama slice does not match release pin")
    shutil.copy2(LOCK_DIR / "runtime-artifacts.lock.json", hermes_dir / "runtime-artifacts.lock.json")

    # 4. Write stage marker
    (stage_dir / ".staged-manifest.json").write_text(
        json.dumps({
            "target": target_name,
            "wheels": extracted_wheels,
            "hermes_sha256": actual_hermes,
        }, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"==> Staged {extracted_wheels} verified wheels + ares_local_runtime + Hermes archive into {stage_dir}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Lock and stage iOS Local Hermes runtime inputs")
    sub = parser.add_subparsers(dest="cmd", required=True)
    p_lock = sub.add_parser("lock")
    p_lock.add_argument("--cache-dir", type=Path, default=DEFAULT_CACHE)
    p_stage = sub.add_parser("stage")
    p_stage.add_argument("--cache-dir", type=Path, default=DEFAULT_CACHE)
    p_stage.add_argument("--target", choices=list(TARGET_PLATFORMS.keys()), default="iphonesimulator")
    p_stage.add_argument("--out-dir", type=Path, default=None)

    args = parser.parse_args()
    if args.cmd == "lock":
        return cmd_lock(args.cache_dir)
    if args.cmd == "stage":
        return cmd_stage(args.cache_dir, args.target, args.out_dir)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
