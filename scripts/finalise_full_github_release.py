"""Offline prepare / explicit finalise of the 5.3 full ARM64 GitHub draft.

No builds, signing, uploads, asset replacement or implicit publication. Finalise
re-verifies local payloads and downloads the exact draft asset set before edit.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

from scripts.publish_github_release import build_source_bundle, remote_tag_commit
from scripts.verify_release_apks import (
    APK_NAMES, committed_assets, committed_identity, git_blob, sdk_tools,
    tool_output, verify_badging, verify_packaged_assets, verify_release_apks,
    verify_signer,
)
from tools.verify_full_android_candidate import verify as verify_full

FULL = 'app-arm64-v8a-release.apk'
REMOTE = 'app-arm64-v8a-remote-release.apk'
RECEIPT = 'full-release-verification.json'
RUNTIME_SOURCE = 'ares-full-runtime-source-relink.zip'
REQUIRED = {
    FULL, REMOTE, 'app-armeabi-v7a-release.apk', 'app-x86_64-release.apk',
    'hermes-android-remote-source-relink.zip', 'SHA256SUMS-remote',
    'hermes-android-source-relink.zip', RUNTIME_SOURCE,
    'ares-5.3.10-linux-x86_64.tar.gz', 'Ares-5.3.10-x86_64.AppImage',
    'SHA256SUMS-linux',
}


def sha(path: Path) -> str:
    state = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            state.update(block)
    return state.hexdigest()


def write_new(path: Path, data: str) -> None:
    with path.open('x', encoding='utf-8') as stream:
        stream.write(data)


def checksum_table(directory: Path, names) -> str:
    return ''.join(f'{sha(directory / name)}  {name}\n' for name in sorted(names))


def verify_table(directory: Path, name: str, expected: set[str]) -> None:
    table = checksum_table(directory, expected)
    if name == 'SHA256SUMS-linux':
        table = table.replace('  ', '  ./')  # workflow runs sha256sum ./*
    if (directory / name).read_text() != table:
        raise ValueError(f'{name}: exact checksum table mismatch')


def source_materials(apk: Path, target: str, llama_source: Path) -> dict[str, bytes]:
    lock = json.loads(git_blob(Path('.'), target, 'android/local-runtime/runtime-artifacts.lock.json'))
    commit = lock['llama_jni']['llama_commit']
    # git archive resolves the exact locked object; never archive dirty worktree files.
    llama = subprocess.check_output(
        ['git', 'archive', '--format=tar.gz', commit], cwd=llama_source, timeout=120,
    )
    with zipfile.ZipFile(apk) as archive:
        runtime = archive.read('assets/local-runtime/hermes-mobile-runtime.tgz')
    if hashlib.sha256(runtime).hexdigest() != lock['hermes_fork']['archive_sha256']:
        raise ValueError('Source runtime hash mismatch')
    return {'hermes-mobile-runtime.tgz': runtime, 'llama.cpp-source.tar.gz': llama,
            'runtime-artifacts.lock.json': git_blob(Path('.'), target, 'android/local-runtime/runtime-artifacts.lock.json')}


def verify_bundle(path: Path, target: str, apks: list[Path]) -> None:
    with zipfile.ZipFile(path) as archive:
        if len(archive.namelist()) != len(set(archive.namelist())):
            raise ValueError('Duplicate source bundle entries')
        manifest = json.loads(archive.read('distribution-manifest.json'))
        source = archive.read('hermes-android-source.tar.gz')
        expected = subprocess.check_output(['git', 'archive', '--format=tar.gz', target])
        if source != expected or manifest.get('application_commit') != target:
            raise ValueError('Source bundle commit/source mismatch')
        if manifest.get('application_source_sha256') != hashlib.sha256(source).hexdigest():
            raise ValueError('Source archive hash mismatch')
        if manifest.get('apks') != [{'name': p.name, 'sha256': sha(p)} for p in apks]:
            raise ValueError('Source bundle APK hash/name mismatch')


def validate_report(report: dict) -> None:
    if report.get('verified_python_requirements') != 84 or report.get('verified_elf_count') != 92:
        raise ValueError('5.3 full runtime requires exactly 84 requirements and 92 ELF files')
    contract = report.get('compiled_contract', {})
    from tools.verify_full_android_candidate import verify_contract
    verify_contract(contract)


def checked_names(additional=()) -> set[str]:
    names = set(additional)
    if any(not name or Path(name).name != name or name in {RECEIPT, 'SHA256SUMS'} or name.endswith('.apk') or name in REQUIRED for name in names):
        raise ValueError('Additional native-gated assets must be unique non-APK basenames')
    return REQUIRED | names


def verify_payloads(directory: Path, target: str, llama_source: Path, additional=()) -> dict:
    asset_names = checked_names(additional)
    if committed_identity(Path('.'), target) != ('5.3.10', 6057):
        raise ValueError('This release gate is reserved for 5.3.10+6057 / full 60574')
    full = directory / FULL
    report = verify_full(full)
    validate_report(report)
    aapt, signer = sdk_tools()
    verify_badging(tool_output([str(aapt), 'dump', 'badging', str(full)]), 'arm64-v8a', '5.3.10', 60574)
    verify_signer(tool_output([str(signer), 'verify', '--print-certs', str(full)]))
    verify_packaged_assets(full, committed_assets(Path('.'), target))
    with tempfile.TemporaryDirectory(prefix='ares-remote-verify-') as tmp:
        staging = Path(tmp)
        for name in APK_NAMES:
            shutil.copyfile(directory / (REMOTE if name == FULL else name), staging / name)
        remote = verify_release_apks(staging, target)
    apks = sorted(directory.glob('*.apk'))
    if {p.name for p in apks} != {FULL, REMOTE, *set(APK_NAMES) - {FULL}}:
        raise ValueError('Expected exactly full ARM64 and three remote splits')
    verify_bundle(directory / 'hermes-android-source-relink.zip', target, apks)
    verify_bundle(directory / 'hermes-android-remote-source-relink.zip', target, [p for p in apks if p.name != FULL])
    with zipfile.ZipFile(directory / RUNTIME_SOURCE) as archive:
        materials = source_materials(full, target, llama_source)
        if sorted(archive.namelist()) != sorted(materials):
            raise ValueError('Runtime source/relink archive entry mismatch')
        for name, data in materials.items():
            if archive.read(name) != data:
                raise ValueError('Runtime source/relink bytes mismatch: ' + name)
    verify_table(directory, 'SHA256SUMS-remote', {REMOTE, *set(APK_NAMES) - {FULL}, 'hermes-android-remote-source-relink.zip'})
    # Linux workflow's sha256sum glob order is the same lexical order.
    verify_table(directory, 'SHA256SUMS-linux', {'ares-5.3.10-linux-x86_64.tar.gz', 'Ares-5.3.10-x86_64.AppImage'})
    report['apk'] = FULL  # receipt is path-independent, all other fields are actual inspection
    return {'application_commit': target, 'version_name': '5.3.10',
            'full_version_code': 60574, 'actual_artifact_profile': 'full-private-candidate',
            'full': report, 'remote': remote,
            'assets': {name: {'sha256': sha(directory / name), 'bytes': (directory / name).stat().st_size} for name in sorted(asset_names)},
            'qualification': 'Native/payload/source inspection; not installed-device smoke, legal clearance or store approval.'}


def prepare(directory: Path, full: Path, target: str, llama_source: Path, additional=()) -> None:
    asset_names = checked_names(additional)
    # Refuse all existing output names before writing anything. Do not replace
    # any draft assets, including the original remote checksum/source bundle.
    outputs = {FULL, RUNTIME_SOURCE, 'hermes-android-source-relink.zip', 'SHA256SUMS', RECEIPT}
    if any((directory / name).exists() for name in outputs):
        raise ValueError('Refusing to overwrite release outputs')
    if {p.name for p in directory.iterdir()} != asset_names - outputs:
        raise ValueError('Download the complete remote + Linux draft first; unexpected/missing asset')
    shutil.copyfile(full, directory / FULL)
    build_source_bundle(directory, target, sorted(directory.glob('*.apk')))
    with zipfile.ZipFile(directory / RUNTIME_SOURCE, 'x', compression=zipfile.ZIP_DEFLATED) as archive:
        for name, data in source_materials(directory / FULL, target, llama_source).items():
            archive.writestr(name, data)
    report = verify_payloads(directory, target, llama_source, additional)
    write_new(directory / RECEIPT, json.dumps(report, indent=2, sort_keys=True) + '\n')
    write_new(directory / 'SHA256SUMS', checksum_table(directory, asset_names | {RECEIPT}))


def verify_inventory(directory: Path, receipt: dict) -> None:
    expected = receipt.get('assets', {})
    if not REQUIRED <= set(expected):
        raise ValueError('Receipt mandatory asset inventory mismatch')
    asset_names = checked_names(set(expected) - REQUIRED)
    if {p.name for p in directory.iterdir()} != asset_names | {RECEIPT, 'SHA256SUMS'}:
        raise ValueError('Mandatory asset missing or unexpected asset')
    for name, record in expected.items():
        path = directory / name
        if not path.is_file() or path.stat().st_size <= 0 or record != {'sha256': sha(path), 'bytes': path.stat().st_size}:
            raise ValueError('Asset SHA/size mismatch: ' + name)
    verify_table(directory, 'SHA256SUMS', asset_names | {RECEIPT})


def finalise(directory: Path, target: str, llama_source: Path, repository: str) -> None:
    receipt = json.loads((directory / RECEIPT).read_text())
    verify_inventory(directory, receipt)
    additional = set(receipt['assets']) - REQUIRED
    if receipt != verify_payloads(directory, target, llama_source, additional):
        raise ValueError('Actual artifact receipt differs; do not rewrite an uploaded receipt')
    tag = 'v5.3.10'
    if remote_tag_commit(repository, tag) != target:
        raise ValueError('Remote tag does not match the verified source commit')
    def view():
        return json.loads(subprocess.check_output(['gh', 'release', 'view', tag, '--repo', repository, '--json', 'isDraft,isPrerelease,tagName,assets'], text=True))
    before = view()
    if before.get('isDraft') is not True or before.get('tagName') != tag:
        raise ValueError('Only the existing exact draft may be finalised')
    names = [a['name'] for a in before['assets']]
    if len(names) != len(set(names)) or set(names) != REQUIRED | additional | {RECEIPT, 'SHA256SUMS'}:
        raise ValueError('Remote mandatory asset inventory mismatch')
    with tempfile.TemporaryDirectory(prefix='ares-draft-download-') as tmp:
        downloaded = Path(tmp)
        subprocess.run(['gh', 'release', 'download', tag, '--repo', repository, '--dir', tmp], check=True)
        for name in names:
            if sha(downloaded / name) != sha(directory / name):
                raise ValueError('Downloaded draft SHA mismatch: ' + name)
    if view() != before or remote_tag_commit(repository, tag) != target:
        raise ValueError('Draft/tag changed during verification')
    subprocess.run(['gh', 'release', 'edit', tag, '--repo', repository,
                    '--draft=false', '--prerelease=false', '--latest=true'], check=True)
    after = view()
    if after.get('isDraft') is not False or after.get('isPrerelease') is not False or after.get('tagName') != tag:
        raise ValueError('Publication read-back failed')
    # Publishing rewrites each asset's download URL (untagged draft path ->
    # /download/<tag>/), so compare the durable identity, not whole records.
    if asset_identity(after['assets']) != asset_identity(before['assets']):
        raise ValueError('Publication read-back failed: asset set changed')
    for asset in after['assets']:
        if asset.get('digest') not in (None, 'sha256:' + sha(directory / asset['name'])):
            raise ValueError('Published asset digest mismatch: ' + asset['name'])


def asset_identity(assets) -> list:
    return sorted((a.get('name'), a.get('size'), a.get('digest'), a.get('state')) for a in assets)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--assets-dir', required=True, type=Path)
    parser.add_argument('--target', required=True)
    parser.add_argument('--llama-source', required=True, type=Path)
    parser.add_argument('--full-apk', type=Path)
    parser.add_argument('--finalise', action='store_true')
    parser.add_argument('--repo')
    parser.add_argument('--additional-asset', action='append', default=[],
                        help='Non-APK basename already cleared by its separate native release gates')
    args = parser.parse_args()
    head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip()
    if args.target != head:
        parser.error('Target must equal verified checkout HEAD')
    subprocess.run(['git', 'diff', '--exit-code', args.target, '--'], check=True)
    if args.finalise:
        if not args.repo or args.full_apk or args.additional_asset:
            parser.error('--finalise requires --repo and forbids --full-apk/--additional-asset')
        finalise(args.assets_dir, args.target, args.llama_source, args.repo)
    else:
        if not args.full_apk or args.repo:
            parser.error('Offline prepare requires --full-apk and forbids --repo')
        prepare(args.assets_dir, args.full_apk, args.target, args.llama_source, args.additional_asset)


if __name__ == '__main__':
    main()
