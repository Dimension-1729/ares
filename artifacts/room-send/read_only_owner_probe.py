"""Read-only existing local-owner authentication; no ensure/start/send calls.
Prints only readiness booleans and matched-room metadata, never tokens/URLs/text.
"""
import asyncio
import json
import sys
from pathlib import Path
sys.path.insert(0, '/Users/sam.russell/.hermes/hermes-agent')
from tui_gateway.owner_forward import discover_owner, connect_owner
from hermes_cli.gateway_client import GatewayRPCError

async def main():
    home = Path('/Users/sam.russell/.hermes')
    endpoint = discover_owner(home)
    out = {'owner_discovered_ready': True}
    async with connect_owner(home, endpoint) as client:
        caps = await client.rpc('groups.capabilities')
        out['capabilities'] = {k: caps.get(k) for k in ('driver', 'persistent_process', 'protocol_version')}
        out['send_advertised'] = 'groups.send' in caps.get('methods', [])
        rooms = await client.rpc('groups.list', limit=100, offset=0)
        matches = [r for r in rooms.get('rooms', []) if str(r.get('name', '')).casefold() in ('the pantheon', 'pantheon')]
        out['matching_rooms'] = len(matches)
        out['matching_room_metadata'] = []
        for room in matches:
            state = await client.rpc('groups.state', room_id=room['room_id'])
            log = await client.rpc('groups.log', room_id=room['room_id'], limit=100)
            driver = state.get('driver_status') or {}
            out['matching_room_metadata'].append({
                'revision': (state.get('room') or {}).get('revision'),
                'member_count': len((state.get('room') or {}).get('members', [])),
                'driver': {k: driver.get(k) for k in ('running', 'working', 'blocked')},
                'pending_action_count': len(driver.get('pending_actions') or []),
                'log_kinds': [e.get('kind') for e in log.get('events', [])],
                'has_more': log.get('has_more'),
            })
    print(json.dumps(out, indent=2))

try:
    asyncio.run(main())
except GatewayRPCError as exc:
    print(json.dumps({'read_only_refused': True, 'code': exc.code, 'reason': str(exc) if str(exc).replace('_', '').isalnum() else 'redacted'}))
    raise SystemExit(1)
except Exception as exc:
    print(json.dumps({'read_only_probe_failed': type(exc).__name__}))
    raise SystemExit(1)
