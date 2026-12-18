"""Distribution gates, using a text-XML stand-in for bundletool in unit tests."""
import json
import os
import re
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path
from unittest.mock import patch

from scripts import verify_play_bundle as v

ROOT = Path(__file__).resolve().parents[1]


def child(parent, path):
    node = parent.find(path)
    if node is None:
        raise AssertionError(f'Missing fixture element: {path}')
    return node


class VerifyPlayBundleTest(unittest.TestCase):
    def setUp(self):
        old = Path.cwd()
        os.chdir(ROOT)
        self.addCleanup(os.chdir, old)
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        self.bundle = self.dir / 'app-release.aab'
        self.xml = self.dir / 'merged.xml'
        match = re.search(r'^version:\s*([^\s+]+)\+(\d+)', Path('pubspec.yaml').read_text(), re.M)
        if match is None:
            self.fail('Missing pubspec version')
        self.version, base = match.groups()
        self.base = int(base)
        decoder = patch.object(v, '_packaged_manifest', side_effect=self.decode_fixture)
        decoder.start()
        self.addCleanup(decoder.stop)

    @staticmethod
    def decode_fixture(bundle, _tool):
        with zipfile.ZipFile(bundle) as z:
            return ET.fromstring(z.read(v.BASE_MANIFEST))

    def manifest(self, car):
        a = v.A
        root = ET.Element('manifest', {'package': v.PLAY_PACKAGE, a+'versionName': self.version,
                                       a+'versionCode': str(self.base + v.AUTOMOTIVE_OFFSET if car else self.base * 10 + 9)})
        ET.SubElement(root, 'uses-sdk', {a+'minSdkVersion': '33' if car else '24', a+'targetSdkVersion': '36'})
        app = ET.SubElement(root, 'application', {a+'label': 'Ares'})
        if car:
            ET.SubElement(root, 'uses-feature', {a+'name': v.CAR_FEATURE, a+'required': 'true'})
            activity = ET.SubElement(app, 'activity', {a+'name': '.MainActivity', a+'exported': 'true'})
            intent = ET.SubElement(activity, 'intent-filter')
            ET.SubElement(intent, 'action', {a+'name': 'android.intent.action.MAIN'})
            ET.SubElement(intent, 'category', {a+'name': 'android.intent.category.LAUNCHER'})
        else:
            for name in ('RECORD_AUDIO', 'POST_NOTIFICATIONS'):
                ET.SubElement(root, 'uses-permission', {a+'name': 'android.permission.'+name})
            for perm in sorted(v.PHONE_USE_PERMISSIONS):
                ET.SubElement(root, 'uses-permission', {a+'name': perm})
            ET.SubElement(app, 'receiver', {a+'name': '.PhoneMessageReceiver', a+'exported': 'false'})
            listener = ET.SubElement(app, 'service', {
                a+'name': v.PHONE_USE_NOTIFICATION_LISTENER,
                a+'exported': 'true',
                a+'permission': v.BIND_NOTIFICATION_LISTENER,
            })
            ET.SubElement(ET.SubElement(listener, 'intent-filter'), 'action', {a+'name': v.ACTION_NOTIFICATION_LISTENER})
        return root

    def pack(self, root):
        with zipfile.ZipFile(self.bundle, 'w') as z:
            z.writestr(v.BASE_MANIFEST, ET.tostring(root))
            z.writestr('base/dex/classes.dex', b'unittest')
            # Synthetic ZIP payload only; no claim that this fixture is installable.
            car = int(root.get(v.A + 'versionCode')) >= v.AUTOMOTIVE_OFFSET
            z.writestr('base/assets/ares-build-contract.json', json.dumps(dict(
                schema=1, fullPrivateCandidate=False, localRuntime=False,
                embeddedTailscale=True, githubUpgrade=False, play=True, parked=car)))
            for abi in ('arm64-v8a', 'armeabi-v7a', 'x86_64'):
                z.writestr(f'base/lib/{abi}/libares_tailscale.so', b'\x7fELFfixture')
            for relative in ('licenses/tailscale-BSD-3-Clause.txt', 'tailscale-linked-notices.txt'):
                z.writestr('base/assets/third_party/' + relative,
                           (ROOT / 'third_party' / relative).read_bytes())

    def verify(self, car, extra_manifest=None):
        return v.verify(self.bundle, extra_manifest, allow_unsigned=True, automotive=car)

    def test_positive_controls_and_identity(self):
        for car in (False, True):
            self.pack(self.manifest(car))
            result = self.verify(car)
            self.assertEqual(result['package'], v.PLAY_PACKAGE)
            self.assertEqual(result['version_code'], self.base + 1_000_000_000 if car else self.base * 10 + 9)
            self.assertFalse(result['signed'])
            with self.assertRaisesRegex(ValueError, 'unsigned'):
                v.verify(self.bundle, automotive=car)

    def test_mobile_bundle_upgrades_private_and_all_official_abi_codes(self):
        self.assertEqual(v._expected_code(6045, False), 60459)
        self.assertEqual(v._expected_code(6045, True), 1_000_006_045)
        self.assertEqual(v._expected_code(6046, False), 60469)
        self.assertEqual(v._expected_code(6046, True), 1_000_006_046)
        self.assertEqual(v._expected_code(6047, False), 60479)
        self.assertEqual(v._expected_code(6047, True), 1_000_006_047)
        self.assertEqual(v._expected_code(6048, False), 60489)
        self.assertEqual(v._expected_code(6048, True), 1_000_006_048)
        self.assertEqual(v._expected_code(6049, False), 60499)
        self.assertEqual(v._expected_code(6049, True), 1_000_006_049)
        self.assertEqual(v._expected_code(6050, False), 60509)
        self.assertEqual(v._expected_code(6050, True), 1_000_006_050)
        self.assertEqual(v._expected_code(6051, False), 60519)
        self.assertEqual(v._expected_code(6051, True), 1_000_006_051)
        self.assertEqual(v._expected_code(6052, False), 60529)
        self.assertEqual(v._expected_code(6052, True), 1_000_006_052)
        self.assertEqual(v._expected_code(6053, False), 60539)
        self.assertEqual(v._expected_code(6053, True), 1_000_006_053)
        self.assertEqual(v._expected_code(6054, False), 60549)
        self.assertEqual(v._expected_code(6054, True), 1_000_006_054)
        self.assertEqual(v._expected_code(6055, False), 60559)
        self.assertEqual(v._expected_code(6055, True), 1_000_006_055)
        self.assertEqual(v._expected_code(6056, False), 60569)
        self.assertEqual(v._expected_code(6056, True), 1_000_006_056)
        self.assertEqual(v._expected_code(6057, False), 60579)
        self.assertEqual(v._expected_code(6057, True), 1_000_006_057)
        self.assertEqual(v._expected_code(6058, False), 60589)
        self.assertEqual(v._expected_code(6058, True), 1_000_006_058)
        self.assertEqual(v._expected_code(6059, False), 60599)
        self.assertEqual(v._expected_code(6059, True), 1_000_006_059)
        self.assertEqual(v._expected_code(6061, False), 60619)
        self.assertEqual(v._expected_code(6061, True), 1_000_006_061)
        self.assertEqual(v._expected_code(6062, False), 60629)
        self.assertEqual(v._expected_code(6062, True), 1_000_006_062)
        expected = self.base * 10 + 9
        for stale in (self.base, self.base * 10 + 1, self.base * 10 + 2,
                      self.base * 10 + 3, expected - 1):
            with self.subTest(code=stale):
                root = self.manifest(False)
                root.set(v.A + 'versionCode', str(stale))
                self.pack(root)
                with self.assertRaisesRegex(ValueError, 'versionCode'):
                    self.verify(False)

    def test_external_xml_cannot_swap_tracks(self):
        for car in (True, False):
            self.pack(self.manifest(not car))
            self.xml.write_bytes(ET.tostring(self.manifest(car)))
            with self.assertRaisesRegex(ValueError, 'versionCode'):
                self.verify(car, self.xml)

    def test_per_track_requirements_fail_closed(self):
        for bad in ('package', 'id', 'optional', 'optimization', 'category', 'receiver', 'mic', 'debuggable', 'sdk'):
            with self.subTest(bad=bad):
                root = self.manifest(True)
                app = child(root, 'application')
                if bad == 'package': root.set('package', v.PLAY_PACKAGE+'.automotive.preview')
                if bad == 'id': root.set(v.A+'versionCode', str(self.base))
                if bad == 'optional': child(root, 'uses-feature').set(v.A+'required', 'false')
                if bad == 'optimization': ET.SubElement(child(app, 'activity'), 'meta-data', {v.A+'name':'distractionOptimized',v.A+'value':'true'})
                if bad == 'category': app.set(v.A+'appCategory','game')
                if bad == 'receiver': ET.SubElement(app, 'receiver', {v.A+'name':'.AutoMessageReceiver'})
                if bad == 'mic': ET.SubElement(root, 'uses-permission', {v.A+'name':'android.permission.RECORD_AUDIO'})
                if bad == 'debuggable': app.set(v.A+'debuggable', 'true')
                if bad == 'sdk': child(root, 'uses-sdk').set(v.A+'targetSdkVersion', '34')
                self.pack(root)
                with self.assertRaises(ValueError): self.verify(True)

    def test_previous_phone_manifest_with_android_auto_is_rejected(self):
        # Exact projection declarations from the pre-5.0.6 mobile fixture.
        root = self.manifest(False)
        app = child(root, 'application')
        app.remove(child(app, 'receiver'))
        for name in ('application', 'notification.SmallIcon'):
            ET.SubElement(app, 'meta-data', {v.A+'name': 'com.google.android.gms.car.'+name})
        ET.SubElement(app, 'receiver', {v.A+'name': '.AutoMessageReceiver', v.A+'exported': 'false'})
        self.pack(root)
        with self.assertRaisesRegex(ValueError, 'Android Auto'):
            self.verify(False)

    def test_each_android_auto_declaration_is_rejected_independently(self):
        declarations = [
            ('meta-data', 'com.google.android.gms.car.application'),
            ('meta-data', 'com.google.android.gms.car.notification.SmallIcon'),
            ('meta-data', 'com.google.android.gms.car.futureMetadata'),
            ('receiver', '.AutoMessageReceiver'),
            ('receiver', v.PLAY_PACKAGE + '.AutoMessageReceiver'),
            ('service', '.CarService'),
            ('receiver', 'android.support.car.CarReceiver'),
            ('category', 'androidx.car.app.category.MESSAGING'),
        ]
        for tag, name in declarations:
            with self.subTest(tag=tag, name=name):
                root = self.manifest(False)
                item = ET.SubElement(child(root, 'application'), tag, {v.A+'name': name})
                if tag == 'service':
                    intent = ET.SubElement(item, 'intent-filter')
                    ET.SubElement(intent, 'action', {v.A+'name': 'androidx.car.app.CarAppService'})
                self.pack(root)
                with self.assertRaisesRegex(ValueError, 'Android Auto'):
                    self.verify(False)

    def test_phone_overlay_removes_every_main_auto_declaration(self):
        tools = '{http://schemas.android.com/tools}'
        main = ET.parse(ROOT / 'android/app/src/main/AndroidManifest.xml').getroot()
        overlay = ET.parse(ROOT / 'android/app/src/play/AndroidManifest.xml').getroot()
        app = child(overlay, 'application')
        for item in child(main, 'application'):
            name = item.get(v.A+'name', '')
            if name.startswith('com.google.android.gms.car.') or name.endswith('.AutoMessageReceiver'):
                removal = child(app, f"{item.tag}[@{v.A}name='{item.get(v.A+'name')}']")
                self.assertEqual(removal.get(tools+'node'), 'remove')
        phone = child(app, f"receiver[@{v.A}name='.PhoneMessageReceiver']")
        self.assertEqual(phone.get(v.A+'exported'), 'false')

    def test_phone_use_overlays_keep_on_play_and_remove_on_parked(self):
        tools = '{http://schemas.android.com/tools}'
        main = ET.parse(ROOT / 'android/app/src/main/AndroidManifest.xml').getroot()
        play = ET.parse(ROOT / 'android/app/src/play/AndroidManifest.xml').getroot()
        parked = ET.parse(ROOT / 'android/app/src/parked/AndroidManifest.xml').getroot()
        main_perms = {e.get(v.A + 'name') for e in main.findall('uses-permission')}
        self.assertTrue(v.PHONE_USE_PERMISSIONS <= main_perms)
        # Play phone overlay keeps phone-use permissions and the notification listener, and
        # removes exactly one phone-use service: the accessibility service.
        play_removed = {
            e.get(v.A + 'name')
            for e in play.iter()
            if e.get(tools + 'node') == 'remove'
        }
        self.assertTrue(play_removed.isdisjoint(v.PHONE_USE_PERMISSIONS))
        self.assertEqual(play_removed & v.PHONE_USE_SERVICES, {v.PHONE_USE_ACCESSIBILITY_SERVICE})
        # Parked Automotive overlay must remove every phone-use permission and service.
        parked_removed_perms = {
            e.get(v.A + 'name')
            for e in parked.findall('uses-permission')
            if e.get(tools + 'node') == 'remove'
        }
        self.assertTrue(v.PHONE_USE_PERMISSIONS <= parked_removed_perms)
        parked_app = child(parked, 'application')
        for svc in v.PHONE_USE_SERVICES:
            removal = child(parked_app, f"service[@{v.A}name='{svc}']")
            self.assertEqual(removal.get(tools + 'node'), 'remove')

    def test_accessibility_service_xml_complies_with_play_policy(self):
        xml = ET.parse(ROOT / 'android/app/src/main/res/xml/ares_phone_use_accessibility.xml').getroot()
        self.assertEqual(xml.get(v.A + 'isAccessibilityTool'), 'false')
        self.assertEqual(xml.get(v.A + 'description'), '@string/ares_phone_use_accessibility_description')
        self.assertEqual(xml.get(v.A + 'summary'), '@string/ares_phone_use_accessibility_summary')

    def test_mobile_play_rejects_disallowed_permissions_and_rogue_services(self):
        for perm in (
            'android.permission.SEND_SMS',
            'android.permission.CALL_PHONE',
            'android.permission.WRITE_CALENDAR',
            'android.permission.WRITE_CONTACTS',
            'android.permission.ACCESS_BACKGROUND_LOCATION',
            'android.permission.QUERY_ALL_PACKAGES',
        ):
            with self.subTest(perm=perm):
                root = self.manifest(False)
                ET.SubElement(root, 'uses-permission', {v.A + 'name': perm})
                self.pack(root)
                with self.assertRaisesRegex(ValueError, 'disallowed permissions'):
                    self.verify(False)
        # Any accessibility service, including Ares's own, fails the mobile Play bundle.
        for name, perm, action in (
            (v.PHONE_USE_ACCESSIBILITY_SERVICE, v.BIND_ACCESSIBILITY, True),
            ('.RogueAccessibilityService', v.BIND_ACCESSIBILITY, False),
            ('.RogueAccessibilityService', '', True),
        ):
            with self.subTest(a11y=(name, perm, action)):
                root = self.manifest(False)
                app = child(root, 'application')
                attrs = {v.A + 'name': name, v.A + 'exported': 'true'}
                if perm:
                    attrs[v.A + 'permission'] = perm
                svc = ET.SubElement(app, 'service', attrs)
                if action:
                    ET.SubElement(ET.SubElement(svc, 'intent-filter'), 'action', {v.A + 'name': v.ACTION_ACCESSIBILITY})
                self.pack(root)
                with self.assertRaisesRegex(ValueError, 'declares an accessibility service'):
                    self.verify(False)
        # Rogue notification listener or missing BIND_NOTIFICATION_LISTENER_SERVICE.
        for bad_name, bad_perm in (
            ('.RogueNotificationListener', v.BIND_NOTIFICATION_LISTENER),
            (v.PHONE_USE_NOTIFICATION_LISTENER, ''),
        ):
            with self.subTest(bad_listener=(bad_name, bad_perm)):
                root = self.manifest(False)
                app = child(root, 'application')
                if bad_name == v.PHONE_USE_NOTIFICATION_LISTENER:
                    app.remove(child(app, f"service[@{v.A}name='{v.PHONE_USE_NOTIFICATION_LISTENER}']"))
                attrs = {v.A + 'name': bad_name, v.A + 'exported': 'true'}
                if bad_perm:
                    attrs[v.A + 'permission'] = bad_perm
                svc = ET.SubElement(app, 'service', attrs)
                ET.SubElement(ET.SubElement(svc, 'intent-filter'), 'action', {v.A + 'name': v.ACTION_NOTIFICATION_LISTENER})
                self.pack(root)
                with self.assertRaisesRegex(ValueError, 'unexpected notification listener'):
                    self.verify(False)

    def test_parked_automotive_rejects_phone_use_permissions_and_services(self):
        for perm in sorted(v.PHONE_USE_PERMISSIONS):
            with self.subTest(perm=perm):
                root = self.manifest(True)
                ET.SubElement(root, 'uses-permission', {v.A + 'name': perm})
                self.pack(root)
                with self.assertRaises(ValueError):
                    self.verify(True)
        for svc in sorted(v.PHONE_USE_SERVICES):
            with self.subTest(svc=svc):
                root = self.manifest(True)
                ET.SubElement(child(root, 'application'), 'service', {v.A + 'name': svc})
                self.pack(root)
                with self.assertRaises(ValueError):
                    self.verify(True)

    def test_mobile_phone_reply_receiver_must_be_private_and_present(self):
        for missing in (True, False):
            root = self.manifest(False)
            app = child(root, 'application')
            if missing:
                app.remove(child(app, 'receiver'))
            else:
                child(app, 'receiver').set(v.A+'exported', 'true')
            self.pack(root)
            with self.assertRaisesRegex(ValueError, 'private phone reply receiver'):
                self.verify(False)

    def test_update_install_authority_rejected_on_both_tracks(self):
        for car in (True, False):
            root = self.manifest(car)
            ET.SubElement(root, 'uses-permission-sdk-23', {v.A+'name':'android.permission.REQUEST_INSTALL_PACKAGES'})
            self.pack(root)
            with self.assertRaisesRegex(ValueError, 'package installation'): self.verify(car)
            root = self.manifest(car)
            ET.SubElement(child(root, 'application'), 'provider', {v.A+'authorities':v.PLAY_PACKAGE+'.update_provider'})
            self.pack(root)
            with self.assertRaisesRegex(ValueError, 'update provider'): self.verify(car)

    def test_version_code_limit(self):
        self.assertEqual(v._expected_code(1_100_000_000, True), 2_100_000_000)
        for base, car in ((0,True),(1_000_000_000,False),(1_100_000_001,True)):
            with self.assertRaises(ValueError): v._expected_code(base, car)

    def test_payload_rejects_profile_drift_and_missing_tailnet(self):
        contract_path = 'base/assets/ares-build-contract.json'
        for car in (False, True):
            for bad in ('missing-contract', 'localRuntime', 'embeddedTailscale',
                        'githubUpgrade', 'play', 'parked', 'fullPrivateCandidate',
                        'missing-abi', 'notice', 'private-runtime', 'non-elf'):
                with self.subTest(car=car, bad=bad):
                    self.pack(self.manifest(car))
                    with zipfile.ZipFile(self.bundle) as z:
                        entries = {n: z.read(n) for n in z.namelist()}
                    if bad == 'missing-contract':
                        del entries[contract_path]
                    elif bad in ('localRuntime', 'embeddedTailscale', 'githubUpgrade', 'play', 'parked', 'fullPrivateCandidate'):
                        contract = json.loads(entries[contract_path])
                        contract[bad] = not contract[bad]
                        entries[contract_path] = json.dumps(contract).encode()
                    elif bad == 'missing-abi':
                        del entries['base/lib/x86_64/libares_tailscale.so']
                    elif bad == 'notice':
                        entries['base/assets/third_party/tailscale-linked-notices.txt'] = b'stale'
                    elif bad == 'private-runtime':
                        entries['feature/lib/arm64-v8a/libpython3.14.so'] = b'private'
                    elif bad == 'non-elf':
                        entries['base/lib/arm64-v8a/libares_tailscale.so'] = b'not ELF'
                    with zipfile.ZipFile(self.bundle, 'w') as z:
                        for name, data in entries.items():
                            z.writestr(name, data)
                    with self.assertRaises(ValueError):
                        self.verify(car)

    def test_no_system_vpn_on_either_track(self):
        for car in (False, True):
            for by_action in (False, True):
                root = self.manifest(car)
                svc = ET.SubElement(child(root, 'application'), 'service', {v.A+'name': '.UnexpectedVpn'})
                if by_action:
                    ET.SubElement(ET.SubElement(svc, 'intent-filter'), 'action', {v.A+'name': 'android.net.VpnService'})
                else:
                    svc.set(v.A+'permission', 'android.permission.BIND_VPN_SERVICE')
                self.pack(root)
                with self.assertRaisesRegex(ValueError, 'system VPN'):
                    self.verify(car)

    def test_signature_integrity_and_pin_are_independent(self):
        ok = subprocess.CompletedProcess([], 4, stdout='jar verified, with signer errors.', stderr='')
        fingerprint = f'SHA256: {v.PRODUCTION_CERT_SHA256}\n'
        def cert(start_year, end_year):
            dates = f'Valid from: Sat Jan 01 00:00:00 UTC {start_year} until: Mon Dec 31 23:59:59 UTC {end_year}\n'
            return subprocess.CompletedProcess([], 0, stdout=dates + fingerprint, stderr='')
        pinned = cert(2000, 2200)
        with patch.dict(os.environ, {'JAVA_HOME':'/fixture'}):
            with patch.object(v.subprocess, 'run', side_effect=[ok, pinned]):
                v._verify_signer(self.bundle)
            for results, error in (([subprocess.CompletedProcess([], 16, stdout='jar verified', stderr='')], 'signature'),
                                   ([ok, cert(2000, 2001)], 'not currently valid'),
                                   ([ok, cert(2200, 2201)], 'not currently valid'),
                                   ([ok, subprocess.CompletedProcess([], 0, stdout='SHA256: 00', stderr='')], 'signer')):
                with patch.object(v.subprocess, 'run', side_effect=results), self.assertRaisesRegex(ValueError, error):
                    v._verify_signer(self.bundle)


if __name__ == '__main__':
    unittest.main()
