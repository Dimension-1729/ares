"""Validate generated Flutter Android registration before any Gradle/signing work."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
from urllib.parse import unquote, urljoin, urlparse

ROOT = Path(__file__).resolve().parents[1]
PUB_COMMAND = ['flutter', 'pub', 'get', '--offline', '--enforce-lockfile']


def package_root(config: Path, uri: str) -> Path:
    parsed = urlparse(urljoin(config.as_uri(), uri))
    if parsed.scheme != 'file' or parsed.netloc:
        raise ValueError('Package root must be a local file URI')
    return Path(unquote(parsed.path)).resolve()


def verify_dependencies(root: Path = ROOT) -> dict:
    """Read actual metadata, not the presence of a directory or a Gradle stub."""
    root = root.resolve()
    config = root / '.dart_tool/package_config.json'
    try:
        packages = json.loads(config.read_text())['packages']
        plugins = json.loads((root / '.flutter-plugins-dependencies').read_text())['plugins']['android']
        roots = {item['name']: package_root(config, item['rootUri']) for item in packages}
        if roots.get('hermes_android') != root:
            raise ValueError('App package root points outside this worktree (possibly an archived sibling)')
        android = {item['name']: item for item in plugins}
        tts = android.get('flutter_tts')
        if tts is None or tts.get('native_build') is not True or tts.get('dev_dependency') is not False:
            raise ValueError('Required flutter_tts Android native registration missing or disabled')
        for name, item in android.items():
            plugin_root = Path(item['path']).resolve()
            if roots.get(name) != plugin_root:
                raise ValueError(f'Plugin/package metadata path mismatch: {name}')
            if item.get('native_build', True) and not (plugin_root / 'android').is_dir():
                raise ValueError(f'Missing Android plugin directory: {name}')
        patch = root / 'third_party/flutter_tts_android'
        manifest = json.loads((patch / 'manifest.json').read_text())
        upstream = roots['flutter_tts'] / 'android/src/main/kotlin/com/eyedeadevelopment/fluttertts/FlutterTtsPlugin.kt'
        for path, digest in ((upstream, manifest['upstream_sha256']),
                             (patch / 'src/FlutterTtsPlugin.kt', manifest['patched_sha256'])):
            if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
                raise ValueError('Pinned flutter_tts Android source mismatch')
    except (OSError, KeyError, TypeError, ValueError) as exc:
        raise ValueError(f'Android dependency preflight failed: {exc}. Run '
                         f'flutter pub get --offline --enforce-lockfile in {root}; '
                         'do not skip required flutter_tts registration.') from exc
    return {'root': str(root), 'android_plugins': len(android),
            'flutter_tts': str(roots['flutter_tts']), 'pinned_tts_sources': True}


def prepare_dependencies(*, root: Path = ROOT, env: dict | None = None) -> dict:
    subprocess.run(PUB_COMMAND, cwd=root, env=env, check=True)
    return verify_dependencies(root)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prepare', action='store_true', help='Regenerate metadata with locked offline pub get')
    args = parser.parse_args()
    result = prepare_dependencies() if args.prepare else verify_dependencies()
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
