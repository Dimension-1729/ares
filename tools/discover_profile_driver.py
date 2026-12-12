#!/usr/bin/env python3
"""Drive only AresShowcase35/emulator-5584 against the loopback PROFILE probe.

Build tools/discover_profile_main.dart with flutter build apk --profile first.
No live gateway or account is used. Produces raw frame/event receipts and a PNG.
"""
import argparse
import hashlib
import json
import pathlib
import statistics
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request

SERIAL = 'emulator-5584'
BASE = 'http://127.0.0.1:18764'


def adb(*args, binary=False):
    return subprocess.check_output(['adb', '-s', SERIAL, *args],
                                   text=not binary, timeout=30)


def request(path):
    with urllib.request.urlopen(BASE + path, timeout=10) as response:
        return json.load(response)


def wait(predicate, description, timeout=30):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            state = request('/probe/status')
            if predicate(state):
                return state
        except (urllib.error.URLError, TimeoutError, ConnectionError):
            pass
        time.sleep(.03)
    raise RuntimeError('Timed out joining ' + description)


def opened(phase):
    request('/probe/open?' + urllib.parse.urlencode({'phase': phase}))
    return wait(lambda state: any(e['event'] == 'first-route-frame' and
                e['phase'] == phase for e in state['events']), 'first frame ' + phase)


def actual_back():
    before = request('/probe/status')
    start = time.monotonic()
    adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
    after = wait(lambda state: state['catalogueStatus'] is None, 'physical Back')
    return {'phase': before['phase'], 'statusAtInput': before['catalogueStatus'],
            'hostInputToPopMs': round((time.monotonic() - start) * 1000, 2),
            'events': [e for e in after['events'] if e['event'] == 'back-completed'][-1]}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--apk', required=True, type=pathlib.Path)
    parser.add_argument('--out', default='artifacts/discover-profile', type=pathlib.Path)
    args = parser.parse_args()
    assert adb('emu', 'avd', 'name').splitlines()[0] == 'AresShowcase35'
    args.out.mkdir(parents=True, exist_ok=True)
    aapt = pathlib.Path.home() / 'Library/Android/sdk/build-tools/36.0.0/aapt'
    badging = subprocess.check_output([str(aapt), 'dump', 'badging', str(args.apk)], text=True)
    package = badging.split("package: name='")[1].split("'")[0]
    receipt = {'apkSha256': hashlib.sha256(args.apk.read_bytes()).hexdigest(),
               'package': package, 'serial': SERIAL, 'avd': 'AresShowcase35',
               'deviceAbi': adb('shell', 'getprop', 'ro.product.cpu.abi').strip(),
               'physicalInput': []}
    (args.out / 'badging.txt').write_text(badging)
    print(adb('install', '-r', str(args.apk)).strip(), flush=True)
    adb('shell', 'am', 'force-stop', package)
    adb('logcat', '-c')
    adb('forward', 'tcp:18764', 'tcp:8764')
    adb('shell', 'am', 'start', '-n', package + '/com.hermesagent.hermes_android.MainActivity')
    try:
        initial = wait(lambda state: any(e['event'] == 'shell-painted' for e in state['events']),
                       'profile shell')
        assert initial['profileMode'] is True
        opened('cold-delayed')
        wait(lambda state: any(e['event'] == 'catalogue-request-held' for e in state['events']),
             'held metadata')
        receipt['physicalInput'].append(actual_back())
        opened('reopen-inflight')
        request('/probe/release')
        receipt['physicalInput'].append(actual_back())
        opened('accepting-catalogue')
        loaded = wait(lambda state: state['catalogueStatus'] == 'ready' and
                      any(e.get('rows') == 3000 for e in state['events']),
                      'strict catalogue painted')
        assert any(e.get('rows') == 3000 for e in loaded['events'])
        time.sleep(.5)
        request('/probe/measure')
        request('/probe/measure')
        request('/probe/rebuild')
        time.sleep(.25)
        request('/probe/rebuild')
        time.sleep(.25)
        receipt['physicalInput'].append(actual_back())
        before_warm = request('/probe/status')['reads']
        warm = opened('warm-reopen')
        assert warm['cached'] is True
        time.sleep(.5)
        final = request('/probe/status')
        assert final['reads'] == before_warm, (before_warm, final['reads'])
        receipt['warmAdditionalMetadataReads'] = 0
        receipt['processingBackWasPending'] = (
            receipt['physicalInput'][1]['statusAtInput'] == 'loading')
        (args.out / 'warm-reopen.png').write_bytes(adb('exec-out', 'screencap', '-p', binary=True))
        receipt['runtime'] = final
        phases = {}
        for frame in final['frames']:
            phases.setdefault(frame['phase'], []).append(frame)
        receipt['frameSummary'] = {
            phase: {metric: {'count': len(frames),
                            'median': statistics.median([f[metric] for f in frames]),
                            'max': max(f[metric] for f in frames),
                            'p95': sorted(f[metric] for f in frames)[int((len(frames)-1)*.95)]}
                    for metric in ['buildUs', 'rasterUs', 'totalUs']}
            for phase, frames in phases.items()}
        receipt['crashLog'] = adb('logcat', '-b', 'crash', '-d')
        receipt['qualifiedPass'] = (receipt['processingBackWasPending'] and
                                    'FATAL EXCEPTION' not in receipt['crashLog'])
        print(json.dumps({key: value for key, value in receipt.items()
                          if key not in ['runtime', 'crashLog']}, indent=2), flush=True)
    finally:
        try:
            logs = adb('logcat', '-d', '-v', 'threadtime')
            (args.out / 'probe-logcat.txt').write_text('\n'.join(
                line for line in logs.splitlines() if 'DISCOVER_PROFILE' in line or 'E/flutter' in line))
            receipt['finalStatus'] = request('/probe/status')
        finally:
            (args.out / 'receipt.json').write_text(json.dumps(receipt, indent=2))
            adb('shell', 'am', 'force-stop', package)
            adb('forward', '--remove', 'tcp:18764')


if __name__ == '__main__':
    main()
