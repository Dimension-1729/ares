"""Read-only diagnosis of the exact task-owned external launchd fixture."""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import re


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--artifact', type=Path, required=True)
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    allowed = Path('/Users/sam.russell/.hermes/scripts/ares-launchd-fixtures').resolve(strict=True)
    assert root.parent == allowed and root.name.startswith('ares-native-maintenance-')
    assert root.stat().st_uid == os.getuid()
    proof = json.loads((root / 'proof.json').read_text())
    assert proof['root'] == str(root)
    assert proof['proof'] == 'real_native_launchd_unique_fixture_not_live_services'
    home = root / 'user/.hermes'
    assert (home / '.env').read_text() == 'ARES_SYNTHETIC_SENTINEL=unchanged\n'
    os.environ.update(HOME=str(root / 'user'), HERMES_HOME=str(home), PYTHONDONTWRITEBYTECODE='1')
    spec = importlib.util.spec_from_file_location('fixture_readonly_artifact', args.artifact)
    assert spec and spec.loader
    runner = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(runner)
    host = runner.lifecycle(home, home / 'hermes-agent')
    host.kind = 'launchd'
    definitions = sorted((root / 'user/Library/LaunchAgents').glob('*.plist'))
    assert len(definitions) == 2
    for path in definitions:
        assert re.fullmatch(r'ai\.hermes\.(gateway|dashboard)\.ares-fixture-[0-9a-f]{32}', path.stem)
    host.services = [host._launchd_definition(path, path.stem) for path in definitions]
    # Only metadata projections and read-only native/service observations.
    snapshot = host.snapshot()
    output = {'snapshot': snapshot,
              'services': {service['role']: host._service(service) for service in host.services}}
    try:
        host._validate(snapshot)
        output['readiness'] = 'passed'
    except runner.Refused as error:
        output['readiness'] = str(error)
    print(json.dumps(output, indent=2))


if __name__ == '__main__':
    main()
