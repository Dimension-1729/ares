"""Fail-closed inspection of the actual full Android candidate (never signs).

Requires local verified build inputs, not a self-asserted manifest alone. Stripped
JNI bytes are reproduced with the pinned NDK. This is not signing verification.
"""
from __future__ import annotations
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]

def digest(data):
    return hashlib.sha256(data).hexdigest()

def elf(data, abi='arm64-v8a'):
    machines = {'arm64-v8a': (2,183), 'armeabi-v7a': (1,40), 'x86_64': (2,62)}
    if len(data) < 64 or data[:4] != b'\x7fELF' or data[5] != 1:
        raise ValueError('Invalid ELF header')
    cls, machine = machines[abi]
    if data[4] != cls or struct.unpack_from('<H',data,18)[0] != machine:
        raise ValueError('Wrong ELF ABI')
    if struct.unpack_from('<H', data,16)[0] != 3:
        raise ValueError('ELF must be a shared DYN library')
    if cls == 2:
        offset = struct.unpack_from('<Q', data,32)[0]
        size, count = struct.unpack_from('<HH',data,54)
        fmt = '<IIQQQQQQ'
    else:
        offset = struct.unpack_from('<I',data,28)[0]
        size, count = struct.unpack_from('<HH',data,42)
        fmt = '<IIIIIIII'
    loads = 0
    if size < struct.calcsize(fmt) or not 0 < count < 1024:
        raise ValueError('Invalid ELF program header table')
    for i in range(count):
        header = struct.unpack_from(fmt,data,offset+i*size)
        if header[0] == 1:
            loads += 1
            alignment = header[-1]
            file_offset, virtual = (header[2], header[3]) if cls == 2 else (header[1],header[2])
            if alignment < 16384 or alignment & (alignment-1) or file_offset % 16384 != virtual % 16384:
                raise ValueError('ELF PT_LOAD is not 16KB aligned')
    if not loads:
        raise ValueError('ELF has no loadable segments')
    return loads

def equal_native(packaged, source, strip):
    raw = source.read_bytes()
    elf(raw)
    if packaged == raw:
        return 'identical'
    with tempfile.TemporaryDirectory(prefix='ares-strip-') as temp:
        out = Path(temp)/'library.so'
        subprocess.run([str(strip),'--strip-unneeded',str(source),'-o',str(out)],check=True,capture_output=True)
        if out.read_bytes() != packaged:
            raise ValueError(f'Packaged JNI differs from locked source and reproducible strip: {source.name}')
    return 'llvm-strip --strip-unneeded'

def verify_contract(contract, proof=False):
    if not all(contract.get(k) is True for k in ('fullPrivateCandidate','localRuntime','embeddedTailscale')) or contract.get('play') is not False or contract.get('parked') is not False:
        raise ValueError('Full candidate compiled build contract mismatch')
    if contract.get('githubUpgrade') is not (not proof):
        raise ValueError('Candidate/proof identity flag mismatch')


def verify_notice(data, expected, label):
    if not data or data != expected:
        raise ValueError('Missing/empty/changed licence: '+label)


def verify(apk: Path, *, proof=False, root=ROOT):
    from tools.prepare_tailscale_android import verify_inputs
    from tools.local_runtime.prepare_local_runtime_inputs import REQUIRED_NOTICE_FILES, _verify_file
    lock=json.loads((root/'android/local-runtime/runtime-artifacts.lock.json').read_text())
    native=verify_inputs(root)
    sdk=Path(os.environ['ANDROID_HOME'])
    buildtools=sdk/'build-tools/36.0.0'
    ndk=sdk/'ndk/28.2.13676358/toolchains/llvm/prebuilt'
    strip=next(ndk.glob('*/bin/llvm-strip'))
    staged=root/'build/local-runtime/staged'
    report={'apk':str(apk),'sha256':digest(apk.read_bytes()),'bytes':apk.stat().st_size,'native':{}}
    with zipfile.ZipFile(apk) as z:
        names=z.namelist()
        if len(set(names)) != len(names): raise ValueError('Duplicate APK entries')
        required=['lib/arm64-v8a/'+name for name in ('libares_tailscale.so','libares_llama.so','libhermes_python.so','libpython3.14.so')]
        required += ['assets/local-runtime/hermes-mobile-runtime.tgz','assets/ares-build-contract.json']
        missing=[name for name in required if name not in names]
        if missing: raise ValueError('Full candidate missing components: '+', '.join(missing))
        contract=json.loads(z.read('assets/ares-build-contract.json'))
        verify_contract(contract, proof)
        archive=z.read('assets/local-runtime/hermes-mobile-runtime.tgz')
        if digest(archive)!=lock['hermes_fork']['archive_sha256']: raise ValueError('Hermes archive hash mismatch')
        for rel in REQUIRED_NOTICE_FILES:
            data=z.read('assets/local-runtime/notices/'+Path(rel).name)
            verify_notice(data, (root/rel).read_bytes(), rel)
        for rel in ('third_party/licenses/tailscale-BSD-3-Clause.txt','third_party/tailscale-linked-notices.txt'):
            verify_notice(z.read('assets/'+rel), (root/rel).read_bytes(), rel)
        # Actual Flutter executable (debug kernel or release AOT), never source files.
        code=z.read('assets/flutter_assets/kernel_blob.bin' if proof else 'lib/arm64-v8a/libapp.so')
        for marker in (b'libares_tailscale.so',b'ares_ts_status_json',b'com.hermesagent.ares/local_runtime',b'runtimeCapabilities'):
            if marker not in code: raise ValueError('Compiled Dart feature path absent: '+marker.decode())
        dex=b''.join(z.read(n) for n in names if re.fullmatch(r'classes\d*\.dex',n))
        for marker in (b'com/hermesagent/ares/localruntime/LocalRuntimeBridge',b'com/hermesagent/ares/localprobe/LlamaNative',b'com/hermesagent/ares/localruntime/LocalRuntimeService'):
            if marker not in dex: raise ValueError('Runtime registration/JNI class absent: '+marker.decode())
        llama=staged/'llama-jni/arm64-v8a/libares_llama.so'
        _verify_file(llama,expected_sha256=lock['llama_jni']['sha256'],expected_bytes=lock['llama_jni']['bytes'])
        for name, source in [('libares_tailscale.so',root/'native/tailscale/build/android/arm64-v8a/libares_tailscale.so'),('libares_llama.so',llama),('libhermes_python.so',staged/'python-launcher/arm64-v8a/libhermes_python.so')]:
            data=z.read('lib/arm64-v8a/'+name)
            report['native'][name]={'sha256':digest(data),'transformation':equal_native(data,source,strip)}
        # Scan all packaged ELF, including native Python modules in nested IMY ZIPs.
        elfs={name:z.read(name) for name in names if name.endswith('.so')}
        nested={}
        metadata={}
        packaged_licences={}
        import email
        for name in names:
            if name.endswith('.imy'):
                with zipfile.ZipFile(io.BytesIO(z.read(name))) as sub:
                    for path in sub.namelist():
                        if '.dist-info/' in path and any(token in path.lower() for token in ('license','copying','notice')) and not path.endswith('/'):
                            packaged_licences[path]=sub.read(path)
                        if path.endswith('.dist-info/METADATA'):
                            record=email.message_from_bytes(sub.read(path))
                            key=re.sub(r'[-_.]+','-',record['Name']).lower()
                            metadata[key]=record['Version']
                        if path.endswith('.so'):
                            data=sub.read(path); elfs[name+'!'+path]=data; nested[path]=data
        requirements=(root/'android/local-runtime/requirements-hermes-mobile-android-314.lock').read_text()
        pins=re.findall(r'^([A-Za-z0-9_.-]+)==([^ \\]+)',requirements,re.M)
        if not pins: raise ValueError('Empty runtime requirement closure')
        for package,version in pins:
            key=re.sub(r'[-_.]+','-',package).lower()
            if metadata.get(key)!=version: raise ValueError('Packaged Python requirement missing/wrong version: '+package)
        report['verified_python_requirements']=len(pins)
        report['requirements_lock_sha256']=digest(requirements.encode())
        for wheel in lock['native_wheels']:
            path=staged/'wheels'/wheel['filename']
            _verify_file(path,expected_sha256=wheel['sha256'],expected_bytes=wheel['bytes'])
            with zipfile.ZipFile(path) as w:
                licences=[n for n in w.namelist() if '.dist-info/' in n and
                          any(token in n.lower() for token in ('license','copying','notice')) and not n.endswith('/')]
                if not licences: raise ValueError('Native wheel has no licence evidence: '+path.name)
                for name in licences:
                    verify_notice(packaged_licences.get(name,b''),w.read(name),name)
                modules=[n for n in w.namelist() if n.endswith('.so')]
                if not modules: raise ValueError('Native wheel silently stubbed: '+path.name)
                for name in modules:
                    matches=[v for k,v in nested.items() if Path(k).name==Path(name).name]
                    if not matches or w.read(name) not in matches: raise ValueError('Native wheel closure mismatch: '+name)
        for name,data in elfs.items(): elf(data)
        report['verified_elf_count']=len(elfs)
    badging=subprocess.check_output([str(buildtools/'aapt'),'dump','badging',str(apk)],text=True)
    expected='com.hermesagent.ares.localdebug' if proof else 'com.hermesagent.hermes_android'
    if not re.search("package: name='"+re.escape(expected)+"'",badging): raise ValueError('Wrong application id')
    if "native-code: 'arm64-v8a'" not in badging: raise ValueError('Wrong packaged ABI')
    manifest=subprocess.check_output([str(buildtools/'aapt'),'dump','xmltree',str(apk),'AndroidManifest.xml'],text=True)
    for marker in ('LocalRuntimeService',':local_hermes','android.permission.FOREGROUND_SERVICE_SPECIAL_USE'):
        if marker not in manifest: raise ValueError('Runtime manifest capability missing: '+marker)
    subprocess.run([str(buildtools/'zipalign'),'-c','-P','16','4',str(apk)],check=True,capture_output=True)
    report['zipalign']='16KB passed'
    report['compiled_contract']=contract
    report['qualification']='Payload/flag/ELF closure verified; runtime smoke and production signer verification are separate gates.'
    return report

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--apk',type=Path,required=True)
    p.add_argument('--proof-debug',action='store_true')
    args=p.parse_args()
    try: print(json.dumps(verify(args.apk,proof=args.proof_debug),indent=2))
    except (ValueError,KeyError,OSError,subprocess.SubprocessError,struct.error) as e: raise SystemExit('FULL CANDIDATE REJECTED: '+str(e))

if __name__=='__main__': main()
