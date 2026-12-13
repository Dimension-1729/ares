"""HUMAN-EXTERNAL ONLY cleanup of two exact failed synthetic test daemons.

Not shipped in the runner, not an updater fallback, never clears action fences.
Uses SIGTERM only after exact recorded PID/birth/UID/synthetic-home checks.
"""
import json
import os
from pathlib import Path
import sys

EXPECTED = {
    '/private/var/folders/ll/v0lm4zvs0_s55pnfxh2xxj0c0000gn/T/ares-native-maintenance-6ynqa9gz': (59057, 179711792180),
    '/Volumes/Storage/Hermes/scratch/ares-native-maintenance-eyk1uwqz': (61490, 179711830151),
}


def main():
    if os.environ.get('HERMES_DELEGATED_CHILD_CONTEXT') or not sys.stdin.isatty() or not sys.stdout.isatty():
        raise SystemExit('Outside human interactive Terminal required; no signal attempted.')
    if input('Type DISCARD TEST DAEMONS to SIGTERM only the two abandoned synthetic fixtures: ') != 'DISCARD TEST DAEMONS':
        raise SystemExit('Not approved; no signal attempted.')
    import psutil
    for name, (pid, birth) in EXPECTED.items():
        if not psutil.pid_exists(pid):
            print(f'Synthetic PID {pid} already absent.')
            continue
        root = Path(name)
        assert root.stat().st_uid == os.getuid() and root.name.startswith('ares-native-maintenance-')
        home = root / 'user/.hermes'
        assert (home / '.env').read_text() == 'ARES_SYNTHETIC_SENTINEL=unchanged\n'
        row = json.loads((home / 'gateway_state.json').read_text())
        assert row['pid'] == pid and row['start_time'] == birth and row['hermes_home'] == str(home)
        assert row['kind'] == 'hermes-gateway' and row['active_agents'] == 0
        assert row['argv'][0] == str(home / 'hermes-agent/hermes_cli/main.py')
        assert pid not in (75485, 75468, 75614)
        sys.path.insert(0, str(home / 'hermes-agent'))
        from gateway.status import get_process_start_time
        process = psutil.Process(pid)
        if process.uids().real != os.getuid() or get_process_start_time(pid) != birth:
            print(f'PID {pid} was reused or changed owner; NOT signalled.')
            continue
        process.terminate()
        process.wait(timeout=60)  # No SIGKILL or timeout fallback.
        print(f'Owned synthetic PID {pid} stopped. Files/fences retained for review.')


if __name__ == '__main__':
    main()
