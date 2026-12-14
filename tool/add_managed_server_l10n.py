#!/usr/bin/env python3
"""Add the managed-server source messages to all source-ordered catalogs."""
import json
from pathlib import Path

MESSAGES = {
    'managed_server_title': 'Separate Ares-managed server',
    'managed_server_existing_core': 'The existing host updater follows its installed origin. It cannot install the Ares shared-context core. You can opt in to a separate managed server instead; the original connection is kept.',
    'managed_server_body': 'Opt-in installation over verified SSH, for non-root Linux/macOS accounts with Python 3.11+, git, bash and curl. This creates a separate private runtime and home. No provider credentials, history, profiles, services or existing Hermes installations are copied or changed. Configure providers separately. Android embedded runtimes, Docker/system installs and public listeners are not supported. Version 1 starts on loopback only; remote access requires a separately configured secure tunnel. No connection is added automatically. Existing managed versions and unknown/busy transactions are refused, not overwritten.',
    'managed_server_install': 'Install separate server',
    'managed_server_start': 'Start on loopback (separate consent)',
    'managed_server_receipt': 'Read existing action receipt',
    'managed_server_consent': 'Confirm the SSH account {identity} and independently verified host key:\n{fingerprint}\n\nInstall {release} only in ~/.local/share/ares-server. Downloads and dependency installation use the owned prefix. No root/sudo install or automatic migration. Closing this screen stops client admission but an already admitted remote step may finish; read its receipt instead of retrying. Installation does not activate the server.',
    'managed_server_start_consent': 'Start only the staged, verified Ares-managed server on authenticated loopback. This does not restart the original server, expose a public/LAN listener, configure a provider, enable sharing or add a connection. A new session is not the original chat. After a lost response, read the action receipt; do not start another copy.',
    'managed_server_progress': 'Operation admitted. Waiting for the exact durable receipt and native readback…',
    'managed_server_staged': 'Separate server staged. Authenticated runtime.describe and chat.bridge.describe passed in a disposable home. The managed instance is not started. Separate start consent is required.',
    'managed_server_ready': 'Managed instance started on loopback. Authenticated native readbacks passed; sharing remains off. Provider setup and a secure tunnel are separate. The original connection has not changed.',
    'managed_server_unknown': 'No verified result. The host, key, release download or receipt may be unavailable, or the owner changed. Do not retry the installation or start another copy. Read the existing action receipt on the same verified SSH account.',
    'managed_server_refused': 'Managed operation refused: {reason}. No compatibility or connection is claimed.',
    'whats_new_531_managed_server': 'Optional separate Ares-managed shared-context server installation over verified SSH. Existing servers, providers and history stay untouched. Installation and loopback activation require separate consent; no automatic migration or public listener.',
}
PLACEHOLDERS = {
    'managed_server_consent': {'identity': {'type': 'String'}, 'fingerprint': {'type': 'String'}, 'release': {'type': 'String'}},
    'managed_server_refused': {'reason': {'type': 'String'}},
}


def main():
    directory = Path('lib/l10n')
    for file in sorted(directory.glob('app_*.arb')):
        original = file.read_text()
        existing = json.loads(original)
        catalog = {}
        for key, value in MESSAGES.items():
            if key in existing:
                raise ValueError(f'already applied: {file}:{key}')
            catalog[key] = value
            if file.name == 'app_en.arb':
                catalog['@' + key] = {'description': 'Opt-in separate managed-server installer. No migration or automatic activation.',
                    **({'placeholders': PLACEHOLDERS[key]} if key in PLACEHOLDERS else {})}
        addition = json.dumps(catalog, ensure_ascii=False, indent=2)[1:-2]
        file.write_text(original.rstrip()[:-1].rstrip() + ',' + addition + '\n}\n')


if __name__ == '__main__':
    main()
