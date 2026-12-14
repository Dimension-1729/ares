"""Exercise mobile wire payloads against frozen native validators and store.

Usage: python validate_task_allocation.py CORE OUTPUT [MOBILE_WIRE_CAPTURE]
Requires isolated HOME/HERMES_HOME/HERMES_RUNTIME_DIR below TMPDIR. No gateway,
worker, dispatcher or model is started. Core checkout is read-only.
"""
import json
import os
from pathlib import Path
import subprocess
import sys

core, output = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
scratch = Path(os.environ['TMPDIR']).resolve()
for name in ('HOME', 'HERMES_HOME', 'HERMES_RUNTIME_DIR'):
    if not Path(os.environ[name]).resolve().is_relative_to(scratch):
        raise RuntimeError('Isolate ' + name)
sha = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=core, text=True).strip()
if sha != '2527abef2e6afafd396fe144e8ee436dd21dbd39':
    raise RuntimeError('Wrong frozen core: ' + sha)
sys.dont_write_bytecode = True
sys.path.insert(0, str(core))
from plugins.kanban.dashboard import plugin_api as api

# Bootstrap a native serialized fixture; on verification consume the actual
# production Dart transport's captured JSON body, not reconstructed UI values.
create = {'title': 'Allocation contract task', 'body': 'Native validation', 'assignee': 'workbot'}
reassign = {'profile': 'researchbot', 'reclaim_first': True}
board = 'default'
if len(sys.argv) > 3:
    wire = json.loads(Path(sys.argv[3]).read_text())
    create = wire['create']['body']
    reassign = wire['reassign']['body']
    board = wire['create']['board']
    assert board == wire['reassign']['board'] == 'default'
    assert set(create) <= set(api.CreateTaskBody.model_fields)
    assert set(reassign) <= set(api.ReassignBody.model_fields)
    assert create['assignee'] == 'workbot'
    assert reassign['profile'] == 'researchbot'
    assert reassign['reclaim_first'] is True

# Validate the actual serialized payload even if a delegated environment's
# inherited path fence correctly refuses the scratch store below its live root.
create_model = api.CreateTaskBody.model_validate(create)
reassign_model = api.ReassignBody.model_validate(reassign)
print(json.dumps({'native_validators': True, 'core_commit': sha,
                  'create_keys': sorted(create), 'reassign_keys': sorted(reassign)}), flush=True)
# The active isolated store is the only filesystem mutation target. Do not
# remove or override HERMES_DELEGATED_CHILD_CONTEXT to get around its fence.
from agent.delegation_context import kanban_path_is_fenced
from hermes_cli import kanban_db
if kanban_path_is_fenced(kanban_db.kanban_db_path(board=board)):
    print(json.dumps({'native_store_verified': False, 'blocked_by_inherited_write_fence': True}), flush=True)
    raise SystemExit(2)
created = api.create_task(create_model, board=board)
task_id = created['task']['id']
before = api.get_task(task_id, board=board, run_state_type=None, run_state_name=None)
assigned = api.reassign_task_endpoint(task_id, reassign_model, board=board)
after = api.get_task(task_id, board=board, run_state_type=None, run_state_name=None)
assert before['task']['assignee'] == create['assignee']
assert after['task']['assignee'] == reassign['profile']
assert before['task']['title'] == create['title']
assert before['task']['body'] == create['body']
assert not before['runs'] and not after['runs'], 'Never launch a worker for validation'
assert 'room_id' not in api.CreateTaskBody.model_fields
assert 'session_id' not in api.CreateTaskBody.model_fields
output.parent.mkdir(parents=True, exist_ok=True)
output.write_text(json.dumps({
    'core_commit': sha,
    'create': created,
    'before': before,
    'reassign': assigned,
    'after': after,
    'boards': api.list_boards(include_archived=False),
}, indent=2) + '\n')
print(json.dumps({'validated': True, 'core_commit': sha, 'task': task_id,
                  'status': after['task']['status'], 'assignee': after['task']['assignee'],
                  'runs': len(after['runs']), 'room_provenance_supported': False}))
