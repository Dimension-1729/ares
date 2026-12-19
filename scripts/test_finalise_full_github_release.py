"""Synthetic negative fixtures, not APK/build/device evidence."""
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from typing import Any
from unittest import mock
import zipfile

from scripts import finalise_full_github_release as gate
from scripts.publish_github_release import release_command
from scripts.verify_release_apks import verify_badging, verify_signer


class FullReleaseGateTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.target = 'a' * 40

    def inventory(self):
        for name in gate.REQUIRED:
            (self.root / name).write_bytes(('synthetic fixture ' + name).encode())
        receipt = {'assets': {n: {'sha256': gate.sha(self.root/n), 'bytes': (self.root/n).stat().st_size} for n in gate.REQUIRED}}
        (self.root/gate.RECEIPT).write_text(json.dumps(receipt))
        (self.root/'SHA256SUMS').write_text(gate.checksum_table(self.root, gate.REQUIRED | {gate.RECEIPT}))
        return receipt

    def test_ci_53_preserves_original_splits_and_stages_remote_names(self):
        from scripts import publish_github_release as publisher
        old = Path.cwd()
        self.addCleanup(__import__('os').chdir, old)
        __import__('os').chdir(self.root)
        (self.root/'pubspec.yaml').write_text('version: 5.3.0+6041\n')
        for name in publisher.APK_NAMES:
            (self.root/name).write_bytes(('fixture ' + name).encode())
        expected_names = {gate.REMOTE, 'app-armeabi-v7a-release.apk', 'app-x86_64-release.apk', 'SHA256SUMS-remote', 'hermes-android-remote-source-relink.zip'}
        def bundle(directory, target, apks):
            path = directory/'hermes-android-source-relink.zip'
            path.write_text(json.dumps([p.name for p in apks]))
            return path
        def read(command, **kwargs):
            if command[0] == 'git':
                return self.target
            return json.dumps({'isDraft': True, 'tagName': 'v5.3.0', 'assets': [{'name': n} for n in sorted(expected_names)]})
        with mock.patch('sys.argv', ['publisher', '--tag', 'v5.3.0', '--target', self.target, '--assets-dir', str(self.root)]), mock.patch.dict('os.environ', {'GITHUB_REPOSITORY': 'fixture/repo'}), mock.patch.object(publisher, 'remote_tag_commit', return_value=self.target), mock.patch.object(publisher, 'verify_release_apks', return_value={'qualification': 'synthetic fixture seam'}) as verify, mock.patch.object(publisher, 'build_source_bundle', side_effect=bundle), mock.patch.object(publisher.subprocess, 'check_output', side_effect=read), mock.patch.object(publisher.subprocess, 'run') as create:
            publisher.main()
            verify.assert_called_once_with(self.root, self.target)
            self.assertIn('--draft=true', create.call_args.args[0])
            self.assertIn('--latest=false', create.call_args.args[0])
        stage = self.root/'github-draft'
        self.assertEqual({p.name for p in stage.iterdir()}, expected_names)
        self.assertEqual((stage/gate.REMOTE).read_bytes(), (self.root/gate.FULL).read_bytes())
        self.assertIn(gate.REMOTE, json.loads((stage/'hermes-android-remote-source-relink.zip').read_text()))
        gate.verify_table(stage, 'SHA256SUMS-remote', expected_names - {'SHA256SUMS-remote'})

    def test_53_is_draft_not_latest_including_rc(self):
        for tag in ('v5.3.0', 'v5.3.0-rc.1', 'v5.3.1', 'v5.3.2', 'v5.3.3', 'v5.3.4', 'v5.3.5', 'v5.3.6', 'v5.3.7', 'v5.3.8', 'v5.3.9', 'v5.3.10', 'v5.4.0', 'v5.4.1', 'v5.5.0', 'v5.5.2', 'v5.5.2-rc.1', 'v5.5.3', 'v5.5.4', 'v5.5.5'):
            command = release_command(tag, self.target, [])
            self.assertIn('--draft=true', command)
            self.assertIn('--latest=false', command)
            self.assertNotIn('--draft=false', command)
            self.assertNotIn('--clobber', command)

    def test_current_candidate_reaches_payload_verifier(self):
        with mock.patch.object(gate, 'committed_identity', return_value=('5.5.5', 6066)), \
             mock.patch.object(gate, 'verify_full', side_effect=RuntimeError('payload-verifier-reached')):
            with self.assertRaisesRegex(RuntimeError, 'payload-verifier-reached'):
                gate.verify_payloads(self.root, self.target, Path('fixture'))

    def test_predecessor_identity_refused_before_reading_payload(self):
        for old_identity in (('5.3.0', 6041), ('5.3.1', 6045), ('5.3.2', 6046), ('5.3.3', 6047), ('5.3.3', 6048), ('5.3.4', 6049), ('5.3.4', 6050), ('5.3.4', 6051), ('5.3.5', 6052), ('5.3.6', 6053), ('5.3.7', 6054), ('5.3.8', 6055), ('5.3.9', 6056), ('5.3.10', 6057)):
            with self.subTest(old_identity=old_identity), \
                 mock.patch.object(gate, 'committed_identity', return_value=old_identity), \
                 mock.patch.object(gate, 'verify_full') as payload:
                with self.assertRaisesRegex(ValueError, 'reserved'):
                    gate.verify_payloads(self.root, self.target, Path('fixture'))
                payload.assert_not_called()

    def test_only_new_full_code_passes_badging_before_signer(self):
        report = {'verified_python_requirements': 84, 'verified_elf_count': 92,
                  'compiled_contract': {'fullPrivateCandidate': True, 'localRuntime': True,
                      'embeddedTailscale': True, 'play': False, 'parked': False, 'githubUpgrade': True}}
        for code in (60447, 60454, 60464, 60474, 60484, 60494, 60502, 60504, 60512, 60514, 60522, 60524, 60532, 60534, 60542, 60544, 60552, 60554, 60562, 60564, 60572, 60574, 60582, 60584, 60592, 60594, 60602, 60604, 60622, 60624, 60632, 60634, 60642, 60644, 60645, 60649, 60662, 60664):
            metadata = (f"package: name='com.hermesagent.hermes_android' versionCode='{code}' "
                        "versionName='5.5.5'\nnative-code: 'arm64-v8a'\n")
            with self.subTest(code=code), \
                 mock.patch.object(gate, 'committed_identity', return_value=('5.5.5', 6066)), \
                 mock.patch.object(gate, 'verify_full', return_value=report), \
                 mock.patch.object(gate, 'sdk_tools', return_value=(Path('aapt'), Path('signer'))), \
                 mock.patch.object(gate, 'tool_output', return_value=metadata), \
                 mock.patch.object(gate, 'verify_signer', side_effect=RuntimeError('badging-passed')) as signer:
                if code == 60664:
                    with self.assertRaisesRegex(RuntimeError, 'badging-passed'):
                        gate.verify_payloads(self.root, self.target, Path('fixture'))
                else:
                    with self.assertRaisesRegex(ValueError, 'versionCode'):
                        gate.verify_payloads(self.root, self.target, Path('fixture'))
                    signer.assert_not_called()

    def test_linux_assets_match_current_marketing_version(self):
        self.assertIn('ares-5.5.5-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertIn('Ares-5.5.5-x86_64.AppImage', gate.REQUIRED)
        self.assertNotIn('ares-5.5.0-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.4.1-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.4.0-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.10-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.9-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.8-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.7-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.6-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.5-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.4-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.3-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.2-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.1-linux-x86_64.tar.gz', gate.REQUIRED)
        self.assertNotIn('ares-5.3.0-linux-x86_64.tar.gz', gate.REQUIRED)

    def test_inventory_accepts_only_actual_hashes(self):
        gate.verify_inventory(self.root, self.inventory())

    def test_wrong_sha_rejected(self):
        receipt = self.inventory()
        receipt['assets'][gate.FULL]['sha256'] = 'b'*64
        with self.assertRaisesRegex(ValueError, 'SHA/size'):
            gate.verify_inventory(self.root, receipt)

    def test_changed_binary_rejected(self):
        receipt = self.inventory()
        (self.root/gate.FULL).write_bytes(b'different binary')
        with self.assertRaisesRegex(ValueError, 'SHA/size'):
            gate.verify_inventory(self.root, receipt)

    def test_every_mandatory_asset_required(self):
        receipt = self.inventory()
        for name in gate.REQUIRED:
            with self.subTest(name=name):
                path = self.root/name
                data = path.read_bytes()
                path.unlink()
                with self.assertRaisesRegex(ValueError, 'Mandatory asset'):
                    gate.verify_inventory(self.root, receipt)
                path.write_bytes(data)

    def test_unlisted_asset_and_manifest_omission_rejected(self):
        receipt = self.inventory()
        del receipt['assets'][gate.RUNTIME_SOURCE]
        with self.assertRaisesRegex(ValueError, 'inventory'):
            gate.verify_inventory(self.root, receipt)
        receipt = self.inventory()
        (self.root/'unexpected.apk').write_bytes(b'fixture')
        with self.assertRaisesRegex(ValueError, 'Mandatory asset'):
            gate.verify_inventory(self.root, receipt)

    def test_checksum_cannot_omit_or_relabel_full(self):
        receipt = self.inventory()
        (self.root/'SHA256SUMS').write_text('')
        with self.assertRaisesRegex(ValueError, 'checksum'):
            gate.verify_inventory(self.root, receipt)

    def test_no_overwrite_even_before_payload_verification(self):
        (self.root/gate.FULL).write_bytes(b'previous artifact')
        with mock.patch.object(gate, 'verify_payloads') as verify:
            with self.assertRaisesRegex(ValueError, 'overwrite'):
                gate.prepare(self.root, Path('unused'), self.target, Path('unused'))
            verify.assert_not_called()
        self.assertEqual((self.root/gate.FULL).read_bytes(), b'previous artifact')

    def test_profile_and_closure_fail_closed(self):
        report: dict[str, Any] = {'verified_python_requirements': 84, 'verified_elf_count': 92,
                  'compiled_contract': {'fullPrivateCandidate': True, 'localRuntime': True,
                                        'embeddedTailscale': True, 'play': False,
                                        'parked': False, 'githubUpgrade': True}}
        gate.validate_report(report)
        for key in report['compiled_contract']:
            wrong = copy.deepcopy(report)
            wrong['compiled_contract'][key] = not wrong['compiled_contract'][key]
            with self.subTest(key=key), self.assertRaises(ValueError):
                gate.validate_report(wrong)
        for key in ('verified_python_requirements', 'verified_elf_count'):
            wrong = copy.deepcopy(report)
            wrong[key] -= 1
            with self.assertRaises(ValueError):
                gate.validate_report(wrong)

    def test_wrong_code_or_signer_rejected_by_shared_production_gate(self):
        metadata = "package: name='com.hermesagent.hermes_android' versionCode='60412' versionName='5.3.0'\nnative-code: 'arm64-v8a'\n"
        with self.assertRaisesRegex(ValueError, 'versionCode'):
            verify_badging(metadata, 'arm64-v8a', '5.3.0', 60414)
        with self.assertRaisesRegex(ValueError, 'signer'):
            verify_signer('Signer #1 certificate SHA-256 digest: ' + '0'*64)

    def test_source_bundle_wrong_commit_hash_or_apk_rejected(self):
        apk = self.root/gate.FULL
        apk.write_bytes(b'fixture')
        source = b'synthetic git archive fixture'
        base = {'application_commit': self.target,
                'application_source_sha256': hashlib.sha256(source).hexdigest(),
                'apks': [{'name': apk.name, 'sha256': gate.sha(apk)}]}
        for key, value in (('application_commit', 'b'*40), ('application_source_sha256', 'b'*64), ('apks', [])):
            manifest = dict(base, **{key: value})
            path = self.root/'source.zip'
            with zipfile.ZipFile(path, 'w') as archive:
                archive.writestr('distribution-manifest.json', json.dumps(manifest))
                archive.writestr('hermes-android-source.tar.gz', source)
            with mock.patch.object(gate.subprocess, 'check_output', return_value=source):
                with self.subTest(key=key), self.assertRaises(ValueError):
                    gate.verify_bundle(path, self.target, [apk])

    def test_no_implicit_finalisation(self):
        with mock.patch('sys.argv', ['gate', '--assets-dir', str(self.root), '--target', self.target, '--llama-source', 'fixture', '--full-apk', 'fixture']), mock.patch.object(gate.subprocess, 'check_output', return_value=self.target), mock.patch.object(gate.subprocess, 'run'), mock.patch.object(gate, 'prepare') as prepare, mock.patch.object(gate, 'finalise') as finalise:
            gate.main()
            prepare.assert_called_once()
            finalise.assert_not_called()

    def test_published_release_never_edited(self):
        receipt = self.inventory()
        with mock.patch.object(gate, 'verify_payloads', return_value=receipt), mock.patch.object(gate, 'remote_tag_commit', return_value=self.target), mock.patch.object(gate.subprocess, 'check_output', return_value=json.dumps({'isDraft': False, 'tagName': 'v5.3.0', 'assets': []})), mock.patch.object(gate.subprocess, 'run') as write:
            with self.assertRaisesRegex(ValueError, 'exact draft'):
                gate.finalise(self.root, self.target, Path('fixture'), 'fixture/repo')
            write.assert_not_called()

    def test_downloaded_bytes_gate_publication_and_readback(self):
        for corrupt in (False, True):
            with self.subTest(corrupt=corrupt), tempfile.TemporaryDirectory() as tmp:
                old = self.root
                self.root = Path(tmp)
                receipt = self.inventory()
                names = sorted(p.name for p in self.root.iterdir())
                before = {'isDraft': True, 'isPrerelease': False, 'tagName': 'v5.5.5', 'assets': [{'name': n} for n in names]}
                after = dict(before, isDraft=False)
                def run(command, **kwargs):
                    if command[:3] == ['gh', 'release', 'download']:
                        dest = Path(command[command.index('--dir') + 1])
                        for name in names:
                            (dest/name).write_bytes((self.root/name).read_bytes())
                        if corrupt:
                            (dest/gate.FULL).write_bytes(b'wrong downloaded SHA')
                with mock.patch.object(gate, 'verify_payloads', return_value=receipt), mock.patch.object(gate, 'remote_tag_commit', return_value=self.target), mock.patch.object(gate.subprocess, 'check_output', side_effect=[json.dumps(before), json.dumps(before), json.dumps(after)]), mock.patch.object(gate.subprocess, 'run', side_effect=run) as commands:
                    if corrupt:
                        with self.assertRaisesRegex(ValueError, 'Downloaded draft SHA'):
                            gate.finalise(self.root, self.target, Path('fixture'), 'fixture/repo')
                        self.assertEqual(commands.call_count, 1)
                    else:
                        gate.finalise(self.root, self.target, Path('fixture'), 'fixture/repo')
                        edit = commands.call_args.args[0]
                        self.assertIn('--draft=false', edit)
                        self.assertIn('--latest=true', edit)
                self.root = old

    def _finalise_with_readback(self, mutate_after):
        receipt = self.inventory()
        names = sorted(p.name for p in self.root.iterdir())
        def record(n, url):
            return {'name': n, 'size': (self.root/n).stat().st_size, 'state': 'uploaded',
                    'digest': 'sha256:' + gate.sha(self.root/n), 'url': url + n}
        before = {'isDraft': True, 'isPrerelease': False, 'tagName': 'v5.5.5',
                  'assets': [record(n, 'https://github.com/o/r/releases/download/untagged-1/') for n in names]}
        # Real GitHub publication rewrites every asset URL to /download/<tag>/.
        after = dict(before, isDraft=False,
                     assets=[record(n, 'https://github.com/o/r/releases/download/v5.5.5/') for n in names])
        mutate_after(after)
        def run(command, **kwargs):
            if command[:3] == ['gh', 'release', 'download']:
                dest = Path(command[command.index('--dir') + 1])
                for name in names:
                    (dest/name).write_bytes((self.root/name).read_bytes())
        with mock.patch.object(gate, 'verify_payloads', return_value=receipt), mock.patch.object(gate, 'remote_tag_commit', return_value=self.target), mock.patch.object(gate.subprocess, 'check_output', side_effect=[json.dumps(before), json.dumps(before), json.dumps(after)]), mock.patch.object(gate.subprocess, 'run', side_effect=run):
            gate.finalise(self.root, self.target, Path('fixture'), 'fixture/repo')

    def test_readback_accepts_publication_url_rewrite(self):
        self._finalise_with_readback(lambda after: None)

    def test_readback_rejects_changed_published_digest_or_set(self):
        def wrong_digest(after):
            after['assets'][0]['digest'] = 'sha256:' + 'c'*64
        def missing(after):
            after['assets'].pop()
        for mutate in (wrong_digest, missing):
            with self.subTest(mutate=mutate.__name__), self.assertRaisesRegex(ValueError, 'read-back failed|digest mismatch'):
                self._finalise_with_readback(mutate)

    def test_optional_native_assets_are_hash_bound_not_extra_apks(self):
        receipt = self.inventory()
        path = self.root/'Ares.dmg'
        path.write_bytes(b'synthetic native-gated fixture')
        receipt['assets'][path.name] = {'sha256': gate.sha(path), 'bytes': path.stat().st_size}
        (self.root/gate.RECEIPT).write_text(json.dumps(receipt))
        (self.root/'SHA256SUMS').write_text(gate.checksum_table(self.root, set(receipt['assets']) | {gate.RECEIPT}))
        gate.verify_inventory(self.root, receipt)
        for name in ('../unsafe', 'extra.apk', gate.FULL, gate.RECEIPT):
            with self.assertRaises(ValueError):
                gate.checked_names([name])

    def test_linux_job_uploads_only_to_53_draft(self):
        workflow = (Path(__file__).resolve().parents[1]/'.github/workflows/release.yml').read_text()
        self.assertIn('--json isDraft --jq .isDraft', workflow)
        self.assertIn('gh release upload "$GITHUB_REF_NAME" dist/*', workflow)
        self.assertIn('scripts.test_finalise_full_github_release', workflow)


if __name__ == '__main__':
    unittest.main()
