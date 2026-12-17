"""Reject a single long list, ring or audio dispatch in a measured simulator trace."""
from pathlib import Path
import json
import sys

stats = json.loads(Path(sys.argv[1]).read_bytes())['tasks']
bad = []
for name in ('list','ring','audio'):
    if name not in stats or stats[name]['count'] == 0:
        bad.append('No recorded '+name+' spans')
        continue
    x = stats[name]
    print(f"{name} · {x['count']} spans, {x['max']:.3f} ms maximum, {x['over33']} over 33 ms")
    if x['max'] > 33 or x['over33']:
        bad.append(name)
if bad:
    raise SystemExit('Main-thread regression · '+', '.join(bad))
print('No measured list, ring or audio dispatch took more than 33 ms.')
