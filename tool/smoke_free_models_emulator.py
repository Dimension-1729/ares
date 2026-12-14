#!/usr/bin/env python3
"""Isolated emulator-only JobScheduler -> production headless Dart smoke.

Uses an explicitly labelled no-auth loopback metadata fixture. Catalogue GETs
remain the production public sources. Never selects or invokes a model.
"""
import hashlib
import json
import os
import pathlib
import subprocess
import threading
import time
import xml.etree.ElementTree as ET
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / os.environ.get('ARES_FREE_MODELS_SMOKE_DIR', 'artifacts/free-models')
SERIAL = 'emulator-5582'
PKG = 'com.hermesagent.hermes_android.dev'
PORT = 8871


def adb(*args, check=True):
    result = subprocess.run(['adb', '-s', SERIAL, *args], capture_output=True, text=True, timeout=30)
    if check and result.returncode:
        raise RuntimeError(result.stdout + result.stderr)
    return result.stdout + result.stderr


class Metadata(BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass

    def do_GET(self):
        path = self.path.split('?')[0]
        if path == '/openapi.json':
            body = {'paths': {'/api/config': {'get': {'parameters': [
                {'name': 'include_defaults', 'in': 'query', 'schema': {'type': 'boolean'}}]}}}}
        elif path == '/api/model/options':
            body = {'provider': 'openrouter', 'model': '', 'providers': [
                {'slug': 'openrouter', 'name': 'OpenRouter', 'is_current': True, 'models': []}]}
        elif path == '/api/model/info':
            body = {'provider': 'openrouter', 'model': ''}
        elif path == '/api/model/auxiliary':
            body = {'tasks': []}
        elif path == '/api/config':
            body = {'fallback_providers': []}
        elif path.endswith('/custom-endpoints'):
            body = {'endpoints': []}
        elif path == '/api/me':
            body = {'username': 'Emulator fixture'}
        else:
            body = {}
        data = json.dumps(body).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)


def prefs():
    return ET.fromstring(adb('exec-out', 'run-as', PKG, 'cat', 'shared_prefs/FlutterSharedPreferences.xml'))


def install_prefs(root):
    target = OUT / 'emulator-fixture-preferences.xml'
    ET.ElementTree(root).write(target, encoding='utf-8', xml_declaration=True)
    adb('push', str(target), '/data/local/tmp/ares-free-models-preferences.xml')
    adb('shell', 'run-as', PKG, 'mkdir', '-p', 'shared_prefs')
    adb('shell', 'run-as', PKG, 'cp', '/data/local/tmp/ares-free-models-preferences.xml', 'shared_prefs/FlutterSharedPreferences.xml')
    actual = prefs()
    assert ET.tostring(actual) == ET.tostring(root)


def run_job(label):
    adb('logcat', '-c')
    launched = adb('shell', 'cmd', 'jobscheduler', 'run', '-f', PKG, '47291')
    deadline = time.monotonic() + 55
    log = ''
    while time.monotonic() < deadline:
        time.sleep(1)
        log = adb('logcat', '-d', '-s', 'AresFreeModels:I', 'flutter:I', '*:S')
        if 'Headless cleanup' in log:
            break
    log = '\n'.join(line for line in log.splitlines() if 'The Dart VM service' not in line)
    (OUT / f'android-{label}-logcat.txt').write_text(launched + '\n' + log)
    assert 'JobScheduler headless start' in log, log
    assert 'FreeModels headless Dart entrypoint' in log, log
    assert 'Headless cleanup; reschedule=false' in log, log
    return log


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    assert 'AresShowcase35' in adb('emu', 'avd', 'name'), 'Refuse an unowned emulator'
    source_commit = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    subprocess.run(['git', 'diff', '--exit-code', '--', 'lib', 'android', 'ios', 'tool/smoke_free_models_emulator.py'], cwd=ROOT, check=True, capture_output=True)
    apk = ROOT / 'build/app/outputs/flutter-apk/app-debug.apk'
    apk_hash = hashlib.sha256(apk.read_bytes()).hexdigest()
    installed_path = adb('shell', 'pm', 'path', PKG).strip().split('package:', 1)[1]
    assert adb('shell', 'sha256sum', installed_path).split()[0] == apk_hash, 'Installed APK differs from local debug artifact'
    adb('shell', 'am', 'force-stop', PKG)
    root = ET.Element('map')
    connection = {'id': 'free-models-smoke', 'label': 'Emulator metadata fixture', 'host': '127.0.0.1',
                  'port': PORT, 'dashboard_port': PORT, 'dashboard_proxied': True,
                  'single_login': True, 'sign_in_method': 'none', 'use_https': False}
    ET.SubElement(root, 'string', name='flutter.saved_connections').text = 'VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu!' + json.dumps([json.dumps(connection)])
    ET.SubElement(root, 'boolean', name='flutter.hermes_free_models_monitor.catalog_consent', value='true')
    ET.SubElement(root, 'string', name='flutter.hermes_notification_prefs').text = json.dumps({'enabled': True, 'kinds': {'newFreeModels': True, 'assignedFreeModelUnavailable': False}})
    install_prefs(root)
    server = ThreadingHTTPServer(('127.0.0.1', PORT), Metadata)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        adb('reverse', f'tcp:{PORT}', f'tcp:{PORT}')
        adb('shell', 'pm', 'grant', PKG, 'android.permission.POST_NOTIFICATIONS')
        adb('shell', 'am', 'start', '-n', f'{PKG}/com.hermesagent.hermes_android.MainActivity')
        time.sleep(6)
        jobs = adb('shell', 'dumpsys', 'jobscheduler')
        (OUT / 'android-scheduled-jobs.txt').write_text('\n'.join(line for line in jobs.splitlines() if PKG in line or '47291' in line))
        assert '47291' in jobs
        adb('shell', 'input', 'keyevent', 'KEYCODE_HOME')
        time.sleep(2)
        adb('shell', 'am', 'kill', PKG)
        time.sleep(2)
        # Clear any automatic foreground/initial-periodic seed only after its
        # process is gone. The forced cold job must seed from an empty fixture.
        fresh = prefs()
        for node in list(fresh):
            if 'hermes_free_models_monitor.state.' in node.attrib.get('name', ''):
                fresh.remove(node)
        install_prefs(fresh)
        assert not any('hermes_free_models_monitor.state.' in node.attrib.get('name', '') for node in prefs().findall('string'))
        run_job('silent-seed')
        current = prefs()
        states = [v for v in current.findall('string') if 'hermes_free_models_monitor.state.' in v.attrib.get('name', '')]
        assert states, 'No production baseline was persisted'
        state = json.loads(states[0].text)
        baseline = state['baselines']['openrouter']
        assert baseline['hasSeededBaseline'] and baseline['records'], state
        (OUT / 'android-seeded-state.json').write_text(json.dumps(state, indent=2) + '\n')
        # Controlled on-device baseline delta, NOT a claim of a real new listing.
        # Remove one current free entry from our emulator fixture baseline.
        removed = next(iter(baseline['records']))
        del baseline['records'][removed]
        states[0].text = json.dumps(state)
        adb('shell', 'am', 'kill', PKG)
        time.sleep(2)
        install_prefs(current)
        run_job('fixture-delta')
        notifications = adb('shell', 'dumpsys', 'notification', '--noredact')
        safe = '\n'.join(line for line in notifications.splitlines() if PKG in line or 'free model' in line.lower() or removed in line)
        (OUT / 'android-fixture-delta-notifications.txt').write_text(safe + '\n')
        assert 'new free model' in notifications.lower(), 'No physical local notification found'
        adb('shell', 'cmd', 'statusbar', 'expand-notifications')
        time.sleep(1)
        # Crop only the genuine Ares notification; never retain sibling-app
        # notifications from this disposable AVD's pre-existing data image.
        from io import BytesIO
        from PIL import Image
        image = Image.open(BytesIO(subprocess.check_output(['adb', '-s', SERIAL, 'exec-out', 'screencap', '-p'], timeout=15)))
        assert image.size == (1080, 2400)
        image.crop((42, 568, 1038, 882)).save(OUT / 'android-actual-local-alert.png')
        adb('shell', 'cmd', 'statusbar', 'collapse')
        adb('shell', 'am', 'kill', PKG)
        time.sleep(2)
        current = prefs()
        for node in current.findall('string'):
            if node.attrib.get('name') == 'flutter.hermes_notification_prefs':
                value = json.loads(node.text)
                value['enabled'] = False
                node.text = json.dumps(value)
        install_prefs(current)
        # Native preflight must refuse stale OS enrolment and remove the job.
        adb('shell', 'cmd', 'jobscheduler', 'run', '-f', PKG, '47291', check=False)
        time.sleep(3)
        final = adb('shell', 'dumpsys', 'jobscheduler')
        active = '\n'.join(line for line in final.splitlines() if 'JOB #' in line and PKG in line and '47291' in line)
        assert not active, active
        (OUT / 'android-smoke-result.json').write_text(json.dumps({'serial': SERIAL, 'source_commit': source_commit, 'apk_sha256': apk_hash, 'avd': 'AresShowcase35', 'production_entrypoint': True, 'silent_seed': True, 'physical_local_alert_from_controlled_baseline_delta': True, 'model_id': removed, 'optout_preflight_cancelled_job': True, 'limits': 'Loopback metadata fixture; real public catalogue. Forced OS job invocation, not natural timing or physical-device force-stop delivery.'}, indent=2) + '\n')
        print('PASS: OS job -> headless Dart -> silent real catalogue seed -> controlled baseline delta local notification -> opted-out native preflight cancellation')
    finally:
        server.shutdown()
        server.server_close()
        adb('reverse', '--remove', f'tcp:{PORT}', check=False)
        adb('shell', 'am', 'force-stop', PKG, check=False)

if __name__ == '__main__':
    main()
