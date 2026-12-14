import copy
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch
from tools import build_full_android_candidate as build
from tools.verify_full_android_candidate import elf, verify_contract, verify_notice
from tools.prepare_tailscale_android import verify_inputs


class FullCandidateContractTests(unittest.TestCase):
    @patch.object(build, 'verify_dependencies')
    def test_full_candidate_and_isolated_proof_do_not_drop_flags_or_split(self, verify):
        with tempfile.TemporaryDirectory() as tmp:
            for proof in (False, True):
                env, command=build.build_configuration(proof=proof,cache=Path(tmp))
                for key in ('ARES_LOCAL_RUNTIME','ARES_EMBEDDED_TAILSCALE'):
                    self.assertEqual(env[key],'true')
                    self.assertIn('--dart-define='+key+'=true',command)
                self.assertEqual(env['ARES_GITHUB_UPGRADE'], 'false' if proof else 'true')
                self.assertNotIn('--split-per-abi',command)
                self.assertNotIn('ORG_GRADLE_PROJECT_android.injected.signing.store.password',env)
                self.assertEqual(env['ARES_BUILD_PROFILE'],'full-private-candidate')
        self.assertEqual(verify.call_count, 2)
        verify.assert_called_with(build.ROOT)

    def test_profile_flag_mismatch_or_missing_feature_is_fatal(self):
        profile=json.loads(build.PROFILE.read_text())
        for key in ('ARES_LOCAL_RUNTIME','ARES_EMBEDDED_TAILSCALE'):
            bad=copy.deepcopy(profile)
            bad['environment'][key]='false'
            with patch.object(Path,'read_text',return_value=json.dumps(bad)):
                with self.assertRaises(ValueError): build.build_configuration(proof=False,cache=Path('.'))
        bad=copy.deepcopy(profile)
        bad['dart_defines']['ARES_LOCAL_RUNTIME']='false'
        with patch.object(Path,'read_text',return_value=json.dumps(bad)):
            with self.assertRaises(ValueError): build.build_configuration(proof=False,cache=Path('.'))

    def test_elf_rejects_stubs_headers_wrong_abi_and_small_pages(self):
        valid=bytearray(120)
        valid[:6]=b'\x7fELF\x02\x01'
        struct.pack_into('<HH',valid,16,3,183)
        struct.pack_into('<Q',valid,32,64)
        struct.pack_into('<HH',valid,54,56,1)
        struct.pack_into('<IIQQQQQQ',valid,64,1,5,0,0,0,120,120,16384)
        self.assertEqual(elf(valid),1)
        for offset,value in ((0,0),(4,1),(18,62),(113,0)):
            bad=bytearray(valid); bad[offset]=value
            with self.assertRaises((ValueError,struct.error)): elf(bad)
        with self.assertRaises(ValueError): elf(b'stub')

    def test_locked_native_input_drift_or_missing_component_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            r=Path(tmp); (r/'native/tailscale').mkdir(parents=True)
            (r/'source').write_bytes(b'drift')
            (r/'native/tailscale/android-artifacts.lock.json').write_text(json.dumps({'source_sha256':{'source':'0'*64},'libraries':{}}))
            with self.assertRaisesRegex(ValueError,'source input changed'): verify_inputs(r)
            (r/'native/tailscale/new_feature.go').write_text('package main')
            with self.assertRaisesRegex(ValueError,'Unpinned Tailscale source input'): verify_inputs(r)

    def test_packaged_stub_flags_and_empty_or_altered_licences_rejected(self):
        valid={'fullPrivateCandidate':True,'localRuntime':True,'embeddedTailscale':True,
               'play':False,'parked':False,'githubUpgrade':True}
        verify_contract(valid)
        for flag in valid:
            bad=dict(valid); bad[flag]=not valid[flag]
            with self.assertRaises(ValueError): verify_contract(bad)
        for data in (b'',b'fake notice'):
            with self.assertRaises(ValueError): verify_notice(data,b'actual copyright','licence')

    def test_python_reflection_targets_survive_release_shrinking(self):
        import re
        root = build.ROOT
        python_sources = root / 'android/local-runtime-android/src/main/python'
        targets = set()
        for source in python_sources.rglob('*.py'):
            targets.update(re.findall(r'''jclass\(['"](com\.hermesagent\.[^'"]+)['"]\)''', source.read_text()))
        self.assertTrue(targets, 'No production Python reflection targets inspected')
        rules = (root / 'android/app/reflection-proguard-rules.pro').read_text()
        compact = re.sub(r'\s+', '', rules)
        for target in targets:
            self.assertIn('-keepclass' + target + '{*;}', compact,
                          'Python-loaded JNI class must survive R8: ' + target)
        gradle = (root / 'android/app/build.gradle.kts').read_text()
        self.assertIn('"reflection-proguard-rules.pro"', gradle)

    def test_default_native_and_dart_agree_and_all_abis_are_required(self):
        r=build.ROOT
        gradle=(r/'android/app/build.gradle.kts').read_text()
        dart=(r/'lib/core/services/tailnet_native.dart').read_text()
        self.assertIn('embeddedTailscaleEnvironment != "false"',gradle)
        self.assertIn('defaultValue: true',dart)
        self.assertNotIn('require(!(embeddedTailscale && parked))',gradle)
        self.assertIn('dependsOn(prepareEmbeddedTailscale)',gradle)
        self.assertIn('"arm64-v8a", "armeabi-v7a", "x86_64"',gradle)
        self.assertGreater((r/'third_party/tailscale-linked-notices.txt').stat().st_size,1000)

# The existing release/PR quality entrypoint must exercise profile rejection
# fixtures as well as full APK checks (unittest collects imported TestCases).
from tools.test_tailscale_artifact_profiles import HostArtifactTests
from tools.test_android_dependency_preflight import AndroidDependencyPreflightTests

if __name__=='__main__': unittest.main()
