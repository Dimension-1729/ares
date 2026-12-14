#!/usr/bin/env python3
"""Bounded anonymous catalogue capture; no inference, cookies or saved keys."""
import datetime
import hashlib
import json
import pathlib
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / 'artifacts/free-models'
SOURCES = {
    'openrouter': 'https://openrouter.ai/api/v1/models?limit=500&offset=0&output_modalities=all',
    'nous': 'https://inference-api.nousresearch.com/v1/models',
    'vercel': 'https://ai-gateway.vercel.sh/v1/models',
    'kilo': 'https://api.kilo.ai/api/gateway/models',
}
KEEP = {'id', 'name', 'canonical_slug', 'aliases', 'pricing', 'isFree', 'billing_mode',
        'architecture', 'context_length', 'context_window', 'supported_parameters',
        'per_request_limits', 'synthesizedFreeVariant', 'top_provider', 'modalities', 'type', 'reasoning', 'endpoints'}

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise RuntimeError('Unexpected redirect; capture stopped')


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    opener = urllib.request.build_opener(NoRedirect)
    capture = {'captured_at_utc': datetime.datetime.now(datetime.timezone.utc).isoformat(), 'sources': SOURCES}
    summary = {}
    for name, url in SOURCES.items():
        rows, hashes, pages, declared = [], [], 0, None
        next_url = url
        while next_url:
            if pages >= 20 or not next_url.startswith('https://openrouter.ai/' if name == 'openrouter' else url):
                raise RuntimeError('Pagination bound or origin violation')
            request = urllib.request.Request(next_url, headers={'Accept': 'application/json', 'User-Agent': 'Ares-FreeModelsContractCapture/1'})
            with opener.open(request, timeout=15) as response:
                body = response.read(8 * 1024 * 1024 + 1)
                if response.status != 200 or len(body) > 8 * 1024 * 1024:
                    raise RuntimeError('HTTP or byte bound failure')
            data = json.loads(body)
            batch = data['data']
            if not isinstance(batch, list) or not batch:
                raise RuntimeError('Ambiguous/malformed catalogue')
            rows.extend(batch)
            hashes.append(hashlib.sha256(body).hexdigest())
            pages += 1
            declared = data.get('total_count', declared)
            link = (data.get('links') or {}).get('next')
            next_url = urllib.parse.urljoin(next_url, link) if link else None
        identifiers = [row['id'] for row in rows]
        if len(set(identifiers)) != len(rows) or (declared is not None and declared != len(rows)):
            raise RuntimeError('Incomplete or duplicate catalogue')
        capture[name] = {'data': [{k: v for k, v in row.items() if k in KEEP} for row in rows]}
        summary[name] = {'url': url, 'anonymous': True, 'rows': len(rows), 'pages': pages,
                         'declared_total': declared, 'response_sha256': hashes}
    (OUT / 'public-catalogs.json').write_text(json.dumps(capture, ensure_ascii=False, separators=(',', ':')) + '\n')
    report = {'captured_at_utc': capture['captured_at_utc'], 'catalogues': summary,
              'scope': 'Anonymous model catalogue GETs only. Full source rows retained with safe public metadata fields; no inference calls.'}
    (OUT / 'source-contracts.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))

if __name__ == '__main__':
    main()
