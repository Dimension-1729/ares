"""Negative fixtures for complete, host-specific reviewed artifact sets."""
import copy
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch
from typing import Any
from tools import prepare_tailscale_android as prepare


def library(abi, profile):
    cls, machine = {'arm64-v8a': (2, 183), 'armeabi-v7a': (1, 40), 'x86_64': (2, 62)}[abi]
    data = bytearray(120)
    data[:6] = b'\x7fELF' + bytes([cls, 1])
    struct.pack_into('<HH', data, 16, 3, machine)
    if cls == 2:
        struct.pack_into('<Q', data, 32, 64)
        struct.pack_into('<HH', data, 54, 56, 1)
        struct.pack_into('<IIQQQQQQ', data, 64, 1, 5, 0, 0, 0, 120, 120, 16384)
    else:
        struct.pack_into('<I', data, 28, 64)
        struct.pack_into('<HH', data, 42, 32, 1)
        struct.pack_into('<IIIIIIII', data, 64, 1, 0, 0, 0, 120, 120, 5, 16384)
    return bytes(data) + profile.encode()


class HostArtifactTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.module = self.root / 'native/tailscale'
        self.module.mkdir(parents=True)
        (self.module / 'fixture.go').write_text('package main')
        self.lock: dict[str, Any] = {'schema': 2, 'source_sha256': {'native/tailscale/fixture.go': prepare.sha(self.module / 'fixture.go')}, 'artifact_sets': {}}
        for host in ('darwin-arm64', 'linux-x86_64'):
            self.lock['artifact_sets'][host] = {'libraries': {abi: {'sha256': hashlib.sha256(library(abi, host)).hexdigest(), 'bytes': len(library(abi, host))} for abi in prepare.ABIS}}
        self.write_profile('linux-x86_64')
        self.host = patch.object(prepare, 'build_host', return_value='linux-x86_64')
        self.host.start()
        self.addCleanup(self.host.stop)

    def write_profile(self, host):
        for abi in prepare.ABIS:
            p = self.module / 'build/android' / abi / 'libares_tailscale.so'
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(library(abi, host))

    def verify(self):
        (self.module / 'android-artifacts.lock.json').write_text(json.dumps(self.lock))
        return prepare.verify_inputs(self.root)

    def test_both_complete_profiles_pass_and_report_selected_libraries(self):
        for host in ('linux-x86_64', 'darwin-arm64'):
            self.write_profile(host)
            with patch.object(prepare, 'build_host', return_value=host):
                result = self.verify()
                self.assertEqual(result['artifact_profile'], host)
                self.assertEqual(result['libraries'], self.lock['artifact_sets'][host]['libraries'])

    def test_other_hosts_and_old_schema_fail_closed(self):
        with patch.object(prepare, 'build_host', return_value='linux-aarch64'):
            with self.assertRaisesRegex(ValueError, 'Unreviewed'): self.verify()
        self.lock['schema'] = 1
        with self.assertRaisesRegex(ValueError, 'schema'): self.verify()

    def test_incomplete_or_extra_abi_set_rejected(self):
        original = copy.deepcopy(self.lock)
        for change in ('missing', 'extra'):
            self.lock = copy.deepcopy(original)
            libraries = self.lock['artifact_sets']['linux-x86_64']['libraries']
            if change == 'missing': del libraries['x86_64']
            else: libraries['unknown'] = libraries['x86_64']
            with self.assertRaisesRegex(ValueError, 'all three'): self.verify()

    def test_mixed_host_artifacts_wrong_host_and_unknown_hash_rejected(self):
        p = self.module / 'build/android/arm64-v8a/libares_tailscale.so'
        for data in (library('arm64-v8a', 'darwin-arm64'), library('arm64-v8a', 'linux-x86_64')[:-1] + b'X', b'stub'):
            p.write_bytes(data)
            with self.assertRaisesRegex(ValueError, 'locked Tailscale binary'): self.verify()
        self.write_profile('darwin-arm64')
        with self.assertRaisesRegex(ValueError, 'locked Tailscale binary'): self.verify()

    def test_missing_library_rejected(self):
        (self.module / 'build/android/x86_64/libares_tailscale.so').unlink()
        with self.assertRaisesRegex(ValueError, 'locked Tailscale binary'): self.verify()

    def test_source_drift_and_unlisted_source_rejected(self):
        (self.module / 'fixture.go').write_text('changed')
        with self.assertRaisesRegex(ValueError, 'source input changed'): self.verify()
        (self.module / 'extra.go').write_text('package main')
        with self.assertRaisesRegex(ValueError, 'Unpinned'): self.verify()

    def test_even_hash_approved_fixture_must_have_correct_abi_and_16kb_pages(self):
        p = self.module / 'build/android/arm64-v8a/libares_tailscale.so'
        for offset, value in ((18, 62), (113, 0)):
            data = bytearray(library('arm64-v8a', 'linux-x86_64'))
            data[offset] = value
            p.write_bytes(data)
            record = self.lock['artifact_sets']['linux-x86_64']['libraries']['arm64-v8a']
            record.update(sha256=prepare.sha(p), bytes=len(data))
            with self.assertRaises(ValueError): self.verify()


if __name__ == '__main__':
    unittest.main()
