"""Capture real bridge v1 wire fixtures from an isolated native daemon + local HTTP model.

Run with the existing full Hermes test interpreter and --core pointing at the
frozen isolated worktree. No live profile, hosted model, deployment or core edits.
"""
import argparse
import asyncio
import base64
from http.server import ThreadingHTTPServer
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading


class _ModelServer(ThreadingHTTPServer):
    requests: list[dict]
    blocked: threading.Event
    release: threading.Event


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--core', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    core = args.core.resolve()
    commit = subprocess.check_output(['git', '-C', str(core), 'rev-parse', 'HEAD'], text=True).strip()
    if commit != 'e71e564eb4db842e6bd6555649115b3cea978be8':
        raise RuntimeError('Fixture must be exported from the reviewed frozen core')
    with tempfile.TemporaryDirectory(prefix='ares-shared-wire-', dir=os.environ['TMPDIR']) as directory:
        temporary = Path(directory)
        home, user = temporary / 'state', temporary / 'user'
        target = home / 'profiles' / 'ops'
        target.mkdir(parents=True)
        user.mkdir()
        os.environ.update(HOME=str(user), USERPROFILE=str(user), HERMES_HOME=str(home))
        sys.path.insert(0, str(core))
        from tests.gateway.fixtures.local_recovery_probe import Model, child_env, daemon, rpc
        from tests.gateway.test_chat_bridge_native import PNG, _socket, _terminal, _job  # ty: ignore[import-not-found] -- module is in the explicit frozen --core tree
        from tests.waiting import async_wait_until
        model = _ModelServer(('127.0.0.1', 0), Model)
        model.requests = []
        model.blocked, model.release = threading.Event(), threading.Event()
        threading.Thread(target=model.serve_forever, daemon=True).start()
        base = f'http://127.0.0.1:{model.server_port}/v1'
        for location, name in ((home, 'selected-source'), (target, 'target-ops')):
            (location / 'config.yaml').write_text(json.dumps({
                'gateway': {'multiplex_profiles': True},
                'model': {'provider': 'custom', 'default': name, 'base_url': base, 'supports_vision': True},
                'agent': {'image_input_mode': 'native'},
                'auxiliary': {'title_generation': {'enabled': False}}, 'platform_toolsets': {'cli': []}}))
            (location / '.env').write_text('OPENAI_API_KEY=loopback-only\n')
        env = child_env() | dict(HOME=str(user), USERPROFILE=str(user), HERMES_HOME=str(home),
            PYTHONPATH=str(core), OPENAI_API_KEY='loopback-only', OPENAI_BASE_URL=base, PYTHONUNBUFFERED='1')
        frames = []
        async def run(desc):
            async with _socket(home, desc) as ws:
                created = await rpc(ws, 'session.create', request_id='fixture-parent', source='cli', toolsets=[])
                sid = created['result']['session_id']
                common = {'session_id': sid, 'protocol': 1}
                async def capture(method, **params):
                    response = await rpc(ws, method, **params)
                    frames.append({'method': method, 'params': params, 'response': response})
                    return response
                await capture('chat.bridge.describe', **common)
                await capture('chat.bridge.settings', **common, enabled=True, targets=['ops'])
                await capture('chat.bridge.describe', **common)
                await rpc(ws, 'prompt.submit', session_id=sid, submission_id='before', text='BEFORE_PUBLIC_HISTORY')
                await async_wait_until(lambda: _terminal(home, 'before'), timeout=45, what='source history')
                document = await rpc(ws, 'file.attach', session_id=sid, name='notes.txt',
                    data_url='data:text/plain;base64,' + base64.b64encode(b'DOCUMENT_BYTES_SHARED_WITH_OPS').decode())
                image = await rpc(ws, 'image.attach_bytes', session_id=sid, filename='pixel.png', content_base64=base64.b64encode(PNG).decode())
                await rpc(ws, 'prompt.submit', session_id=sid, submission_id='tagged',
                    text='@ops TAGGED_CURRENT_REQUEST ' + document['result']['ref_text'],
                    attachments=[{'path': image['result']['path'], 'mime': image['result']['mime']}])
                stage = await capture('chat.bridge.stage', **common, stage_key='fixture-device', source_submission_id='tagged',
                    targets=[{'profile_id': 'ops'}], consent={'share_history': True, 'share_attachments': True, 'extra_model_usage': True})
                job_id = stage['result']['value']['jobs'][0]['job_id']
                await async_wait_until(lambda: _job(home).get('phase') == 'terminal', timeout=75, what='target dispatch')
                settled = await capture('chat.bridge.get', **common, job_id=job_id)
                await capture('chat.bridge.list', **common, cursor=None, limit=50)
                await capture('chat.bridge.stage', **common, stage_key='fixture-other-device', source_submission_id='tagged',
                    targets=[{'profile_id': 'ops'}], consent={'share_history': True, 'share_attachments': True, 'extra_model_usage': True})
                await capture('chat.bridge.stage', **common, stage_key='fixture-refused', source_submission_id='tagged',
                    targets=[{'profile_id': 'ops'}], consent={'share_history': False, 'share_attachments': True, 'extra_model_usage': True})
                for attachment in settled['result']['value']['job'].get('attachments', []):
                    await capture('chat.bridge.attachment', **common, job_id=job_id, attachment_id=attachment['id'], offset=0, limit=65536)
        try:
            with daemon(core, home, env, barrier=False) as (_, desc):
                asyncio.run(run(desc))
            requests = [r for r in model.requests if r.get('model') == 'target-ops']
            assert len(requests) == 1, requests
            wire = json.dumps(requests[0]['messages'])
            assert 'BEFORE_PUBLIC_HISTORY' in wire and 'DOCUMENT_BYTES_SHARED_WITH_OPS' in wire
            assert wire.count('TAGGED_CURRENT_REQUEST') == 1 and base64.b64encode(PNG).decode() in wire
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(json.dumps({'core_commit': commit, 'transport': 'hermes-gateway-v1',
                'target_model_requests': len(requests), 'frames': frames}, ensure_ascii=False, indent=2) + '\n')
            print(json.dumps({'output': str(args.output), 'core_commit': commit, 'frames': len(frames), 'target_model_requests': len(requests)}))
        finally:
            model.release.set()
            model.shutdown()
            model.server_close()

if __name__ == '__main__':
    main()
