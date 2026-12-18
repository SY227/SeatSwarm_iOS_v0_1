"""Aggregate independent simulator trials. Refuse missing, repeated or cross-revision profiles."""
import hashlib
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[4]/'ci'))
import ost_runtime as audit


def summarize(root):
    observed = set()
    revision = None
    rows = []
    for preset in 'ABC':
        marker, = root.rglob(preset+'.result')
        expected = marker.read_text().strip().split()[0]
        rejected = False
        for name in [*audit.VENUES, 'rush']:
            folder = marker.parent/preset/name
            raw = (folder/'ClarityTiming.json').read_bytes()
            key = hashlib.sha256(raw).digest()
            if key in observed:
                raise ValueError('Duplicate live trial '+str(folder))
            observed.add(key)
            try:
                current = audit.profile(folder,preset)
            except audit.LosingTrial:
                rejected = True
                current = json.loads((folder/'source.json').read_bytes())['commit']
            if revision is None:
                revision = current
            if current != revision:
                raise ValueError('Mixed live revisions')
            data = json.loads(raw)
            waits = sorted(data['audioWait'])
            counts = data['counters']
            rows.append([preset, name, len(waits), round(waits[math.ceil(len(waits)*.99)-1],3),
                         round(max(waits),3), counts['staleCues'], counts['mixCalm'], counts['mixRipple'],
                         counts['mixFinale'], counts['mixDucked'], counts['duckRelease'], counts.get('mixUnsafe',0)])
        if expected != ('REJECTED' if rejected else 'PASS') or (preset=='A' and rejected):
            raise ValueError('Inconsistent preset outcome '+preset)
    print('## OST v2 live profiles')
    print('| Preset | Route | Cues | Wait p99 ms | Max ms | Dropped | Calm | Ripple | Finale | Ducked | Restored | Unsafe |')
    print('|'+' --- |'*12)
    for row in rows:
        print('| '+' | '.join(map(str,row))+' |')
    print('INV-192/193 · 21 distinct traces verified for',revision or 'local sources')


if __name__ == '__main__':
    summarize(Path(sys.argv[1]))
