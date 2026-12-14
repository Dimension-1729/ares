"""Zero-network import/native closure proof, called only by isolated debug hook."""
import importlib
import json
from pathlib import Path
import sys


def run(root, llama, apk_path, native_lib_dir):
    from ares_local_runtime import runtime_service, ios_entrypoint
    root = Path(root)
    extracted = json.loads(runtime_service.extract_hermes_snapshot(
        archive_path=str(root / 'hermes-mobile-runtime.tgz'),
        manifest_path=str(root / 'hermes-mobile-runtime.manifest.json'),
        snapshot_root=str(root / 'snapshots')))
    # Match the normal runtime's real-filesystem source layout, not zipimport.
    source = extracted.get('source_dir') or extracted.get('source_path')
    if not source:
        raise RuntimeError('Verified snapshot extraction returned no source directory')
    sys.path.insert(0, source)
    home = root / 'home'
    home.mkdir(parents=True, exist_ok=True)
    environment = runtime_service.prepare_mobile_environment(
        str(home), source, native_lib_dir=native_lib_dir, apk_path=apk_path)
    cli = runtime_service.run_python_cli_selftest(str(home))
    result = json.loads(ios_entrypoint.selftest_json('{}'))
    # Android uses the existing JNI bridge, not the iOS ctypes ABI.
    from java import jclass
    native = jclass('com.hermesagent.ares.localprobe.LlamaNative')
    result['llamaJniLoaded'] = bool(json.loads(native.init()).get('ok'))
    result['pythonCliReady'] = bool(environment.get('python_cli_ready'))
    result['pythonCliSelfTest'] = {
        'ok': bool(cli.get('ok')), 'returncode': cli.get('returncode'),
        'nativeDependencyProof': cli.get('native_dependency_proof', {}),
    }
    imports = {}
    for name in ('run_agent', 'gateway', 'hermes_cli.web_server'):
        try:
            importlib.import_module(name)
            imports[name] = True
        except Exception as exc:
            imports[name] = False
            # Report exception class only; no environment, address or credential.
            imports[name + '_error'] = type(exc).__name__
    result['hermesImports'] = imports
    result['snapshotVerified'] = bool(extracted.get('ok'))
    result['ok'] = bool(result.get('ok')) and all(value is True for value in imports.values()) and result['snapshotVerified']
    # The existing selftest carries error strings. Keep only bounded results.
    result.pop('errors', None)
    result['ok'] = result['ok'] and result['llamaJniLoaded'] and result['pythonCliReady'] and bool(cli.get('ok'))
    native_proof = cli.get('native_dependency_proof', {})
    payload = {
        'ok': result['ok'], 'pythonVersion': sys.version.split()[0],
        'nativeModuleImports': all(result['modules'].values()),
        'sqliteFts5': result['sqlite3_fts5'], 'llamaJniLoaded': result['llamaJniLoaded'],
        'hermesImports': imports, 'snapshotVerified': result['snapshotVerified'],
        'pythonCliSelfTest': bool(cli.get('ok')), 'pythonCliReturncode': cli.get('returncode'),
        'nativeCryptoProof': {key: value for key, value in native_proof.items()
                              if isinstance(value, bool) or key == 'network_requests'},
    }
    (root / 'proof-result.json').write_text(json.dumps(payload, indent=2))
    return json.dumps(payload)
